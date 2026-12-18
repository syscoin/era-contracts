"""Exercise the direct 5757 deployment scripts on a new, private Anvil chain."""

import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import tomllib
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path

# SYSCOIN: Isolated Python excludes the script directory from its import path.
_spec = spec_from_file_location("registration_config", Path(__file__).resolve().with_name("registration_config.py"))
assert _spec is not None and _spec.loader is not None
config = module_from_spec(_spec)
_spec.loader.exec_module(config)


def stage(root, genesis):
    # Preserve the source paths used in compiler metadata without bringing over deployment state.
    for path in ("lib", "system-contracts/contracts", "l2-contracts/contracts", "da-contracts/contracts",
                 "da-contracts/lib", "l1-contracts/lib", "l1-contracts/contracts", "l1-contracts/deploy-scripts"):
        shutil.copytree(config.ROOT / path, root / path, symlinks=True,
                        ignore=shutil.ignore_patterns(".git", "node_modules"))
    for path in (config.PROFILE, config.PROFILE.parent / "check-registration.cjs",
                 config.PROFILE.parent / "registration-config.cjs",
                 "da-contracts/foundry.toml", "l1-contracts/foundry.toml", "l1-contracts/remappings.txt",
                 "l1-contracts/scripts/blake2s256.js"):
        (root / path).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(config.ROOT / path, root / path)
    (root / config.GENESIS).parent.mkdir(parents=True)
    (root / config.GENESIS).write_bytes(genesis)
    for directory in ("script-config", "script-out"):
        (root / "l1-contracts" / directory).mkdir()


def check_upgrade(l1, env, run, diamond, finalized, upgrade_hash, tx_fields):
    # The DA setter has a different receipt. Select the registration by its diamond event.
    topic = run("cast", "keccak", f"GenesisUpgrade(address,{tx_fields},uint256,bytes[])")
    [event] = json.loads(run("cast", "logs", "--json", "--from-block", "0", "--to-block", finalized,
                             "--address", diamond, topic))
    header = json.loads(run("cast", "block", event["blockNumber"], "--json"))
    assert header["hash"] == event["blockHash"]
    receipt = json.loads(run("cast", "rpc", "eth_getTransactionReceipt", event["transactionHash"]))
    saved = l1 / "registration-receipt.json"
    saved.write_text(json.dumps(receipt))
    checker = l1.parent / config.PROFILE.parent / "check-registration.cjs"
    command = ("node", checker, l1.parent / config.GENESIS, saved, header["hash"], diamond)
    assert json.loads(run(*command, upgrade_hash)) == event

    # Each negative must reach a checker assertion, including a separately read upgrade hash.
    def reject(expected):
        result = subprocess.run([*command, expected], cwd=l1, env=env, text=True, capture_output=True, timeout=30)
        assert result.returncode == 1 and "ERR_ASSERTION" in result.stderr and not result.stdout

    reject("0x" + bytes(32).hex())
    receipt["transactionHash"] = header["hash"]
    saved.write_text(json.dumps(receipt))
    reject(upgrade_hash)


def register(l1, env, node, pins, creation):
    def run(*args):
        assert node.poll() is None, "private Anvil exited"
        result = subprocess.run(args, cwd=l1, env=env, timeout=120, text=True, capture_output=True)
        if result.returncode:
            raise RuntimeError(f"{args[1]} failed: {result.stderr[-1200:]}")
        return result.stdout.strip()

    def invoke(script, sig, *args):
        run("forge", "script", "--offline", "--rpc-url", env["ETH_RPC_URL"], "--unlocked",
            "--sender", owner, "--broadcast", "--slow", "--legacy", "--ffi", "--non-interactive",
            "deploy-scripts/" + script, "--sig", sig, *args)

    def send(sender, *args):
        receipt = json.loads(run("cast", "send", "--legacy", "--json", "--unlocked", "--from", sender, *args))
        assert int(receipt["status"], 16) == 1
        return receipt

    block = "latest"

    def call(target, sig, *args):
        return run("cast", "call", "--block", block, target, sig, *args).lower()

    def output(name):
        return tomllib.loads((l1 / "script-out" / f"output-{name}.toml").read_text())

    assert "anvil" in run("cast", "rpc", "web3_clientVersion").lower()
    assert int(run("cast", "chain-id")) == pins["settlement_chain_id"] == config.NEVM_CHAIN
    assert run("cast", "block-number") == "0"
    owner, prover, executor, eth_operator = json.loads(run("cast", "rpc", "eth_accounts"))[:4]
    run("cast", "rpc", "anvil_setBlockTimestampInterval", str(config.ANVIL_BLOCK_SECONDS))
    adapter = send(prover, "--create", creation + pins["recursion_hash"][2:])["contractAddress"]
    runtime = run("cast", "keccak", run("cast", "code", adapter))
    assert runtime == pins["adapter_runtime_keccak256"], "wrong adapter runtime"
    assert call(adapter, "verificationKeyHash()(bytes32)") == pins["verification_key_hash"]
    assert call(adapter, "RECURSION_HASH()(bytes32)") == pins["recursion_hash"]

    def deployment(name):
        template = (config.TEMPLATES / f"{name}-deployment.toml").read_text()
        return template.replace("testnet_verifier = true", "testnet_verifier = false")

    cfg = l1 / "script-config"
    (cfg / "config-deploy-l1.toml").write_text(deployment("l1"))
    invoke("ecosystem/DeployL1CoreContracts.s.sol:DeployL1CoreContractsScript", "run()")
    core = output("deploy-l1")["deployed_addresses"]
    bridge = core["bridgehub"]["bridgehub_proxy_addr"]
    admin, governance = core["chain_admin"], core["governance_addr"]
    header = f'syscoin_5757_adapter = "{adapter}"\n'
    (cfg / "config-deploy-ctm.toml").write_text(header + deployment("ctm"))
    invoke("ctm/DeployCTM.s.sol:DeployCTMScript", "runWithBridgehub(address,bool)", bridge, "false")
    result = output("deploy-ctm")
    addresses = result["deployed_addresses"]
    ctm = addresses["state_transition"]["state_transition_proxy_addr"]
    da = addresses["blobs_zksync_os_l1_da_validator_addr"]
    assert addresses["state_transition"]["verifier_addr"].lower() == adapter
    version = call(ctm, "protocolVersion()")
    assert call(ctm, "protocolVersionVerifier(uint256)(address)", version) == adapter
    assert result["chain_creation_params"]["genesis_root"] == pins["genesis_state_commitment"]

    # Exercise the actual two-step ownership handoff before registering the CTM.
    targets = [bridge, core["bridges"]["shared_bridge_proxy_addr"],
               core["bridgehub"]["ctm_deployment_tracker_proxy_addr"]]
    accept = run("cast", "calldata", "acceptOwnership()")
    calls = [f"({t},0,{accept})" for t in targets if call(t, "owner()(address)") != governance.lower()]
    if calls:
        zero = "0x" + "00" * 32
        op = f"([{','.join(calls)}],{zero},{zero})"
        send(owner, governance, "scheduleTransparent(((address,uint256,bytes)[],bytes32,bytes32),uint256)", op, "0")
        send(owner, governance, "execute(((address,uint256,bytes)[],bytes32,bytes32))", op)
    invoke("ecosystem/RegisterCTM.s.sol:RegisterCTM", "registerCTM(address,address,bool)", bridge, ctm, "true")
    accept = run("cast", "calldata", "acceptAdmin()")
    send(owner, admin, "multicall((address,uint256,bytes)[],bool)", f"[({bridge},0,{accept})]", "true")

    edge = str(pins["edge_chain_id"])
    chain = (config.TEMPLATES / f"chain-{config.TEMPLATE_CHAIN}.toml").read_text()
    chain = chain.replace(f"chain_chain_id = {config.TEMPLATE_CHAIN}", f"chain_chain_id = {edge}")
    chain = chain.replace("bridgehub_create_new_chain_salt = 10000000", f"bridgehub_create_new_chain_salt = {edge}000")
    # The shared fixture aliases the ETH operator to the committer, hiding misassigned roles.
    chain = re.sub(r'(?m)^validator_sender_operator_eth = ".*"$', f'validator_sender_operator_eth = "{eth_operator}"', chain)
    (cfg / "register-zk-chain.toml").write_text(
        header + chain + f'\nvalidator_sender_operator_prove = "{prover}"\n'
        f'validator_sender_operator_execute = "{executor}"\nsyscoin_5757_da_validator = "{da}"\n')
    invoke("ctm/RegisterZKChain.s.sol:RegisterZKChainScript", "run(address,uint256)", ctm, edge)
    registered = output("register-zk-chain")
    diamond = registered["diamond_proxy_addr"]
    assert call(bridge, "getZKChain(uint256)(address)", edge) == diamond.lower()
    assert call(diamond, "getChainId()(uint256)") == edge
    assert call(diamond, "getChainTypeManager()(address)") == ctm.lower()
    assert call(diamond, "getVerifier()(address)") == adapter
    manager = addresses["l1_rollup_da_manager"]
    scheme = str(pins["da_commitment_scheme"])
    assert call(diamond, "getRollupDAManager()(address)") == manager.lower()
    assert call(manager, "isPairAllowed(address,uint8)(bool)", da, scheme) == "true"
    events = json.loads(run("cast", "logs", "--json", "--from-block", "0", "--address", diamond,
                            "NewL1DAValidator(address,address)"))
    assert len(events) == 1 and events[0]["topics"][2].endswith(da[2:].lower())
    # Bridgehub and diamond nominations each require their own acceptance.
    chain_admin = registered["chain_admin_addr"].lower()
    assert call(chain_admin, "owner()(address)") == owner
    assert call(diamond, "getAdmin()(address)") == owner
    assert call(diamond, "getPendingAdmin()(address)") == chain_admin
    handoff = send(owner, chain_admin, "multicall((address,uint256,bytes)[],bool)", f"[({diamond},0,{accept})]", "true")
    # The isolated Anvil fixture needs descendants before the handoff can be read at finality.
    run("cast", "rpc", "anvil_mine", "0x40")
    block = json.loads(run("cast", "block", "finalized", "--json"))["number"]
    assert int(block, 16) >= int(handoff["blockNumber"], 16)
    # Server resolves the mapping, protocol, DA and batch zero at a single finalized block.
    assert call(bridge, "getZKChain(uint256)(address)", edge) == diamond.lower()
    assert call(diamond, "getProtocolVersion()") == version
    assert call(diamond, "getDAValidatorPair()") == run("cast", "abi-encode", "pair(address,uint8)", da, scheme)
    assert call(diamond, "storedBatchHash(uint256)(bytes32)", "0") == pins["stored_batch_zero_hash"]
    assert call(diamond, "getAdmin()(address)") == chain_admin
    assert call(diamond, "getPendingAdmin()(address)") == "0x" + "00" * 20

    tx_fields = "(" + "uint256," * 10 + "uint256[4],bytes,bytes,uint256[],bytes,bytes)"
    check_upgrade(l1, env, run, diamond, block, call(diamond, "getL2SystemContractsUpgradeTxHash()(bytes32)"),
                  tx_fields)

    timelock = addresses["validator_timelock_addr"]
    roles = {"DEFAULT_ADMIN": chain_admin, "COMMITTER": owner, "PROVER": prover, "EXECUTOR": executor,
             "PRECOMMITTER": eth_operator, "REVERTER": eth_operator, "UPGRADER": eth_operator}
    for role, expected in roles.items():
        role_id = call(timelock, f"{role}_ROLE()(bytes32)")
        assert call(timelock, "getRoleMemberCount(address,bytes32)(uint256)", diamond, role_id) == "1", role
        assert call(timelock, "hasRole(address,bytes32,address)(bool)", diamond, role_id, expected) == "true", role

    # The direct priority guard reads absolute indices. Check live requests and the absent next slot.
    assert call(diamond, "getPriorityTreeHeight()(uint256)") == "0"
    assert call(diamond, "getTotalPriorityTxs()(uint256)") == "0"
    assert call(diamond, "getPriorityTransactionTimestamp(uint256)(uint256)", "0") == "0"
    unpause = run("cast", "calldata", "unpauseDeposits()")
    send(owner, chain_admin, "multicall((address,uint256,bytes)[],bool)", f"[({diamond},0,{unpause})]", "true")
    gas, price, pubdata = "3000000", "10000000000", "800"
    cost = int(call(bridge, "l2TransactionBaseCost(uint256,uint256,uint256,uint256)(uint256)",
                    edge, price, gas, pubdata).split()[0])
    # Server consumes the canonical transaction nonce as the queue index in its IMailbox binding.
    request_fields = f"(uint256,bytes32,uint64,{tx_fields},bytes[])"
    request_topic = run("cast", "keccak", "NewPriorityRequest" + request_fields)
    prior = []
    for i in range(3):
        request = f"({edge},{cost},{executor},0,0x,{gas},{pubdata},[],{owner})"
        receipt = send(owner, bridge,
                       "requestL2TransactionDirect((uint256,uint256,address,uint256,bytes,uint256,uint256,bytes[],address))",
                       request, "--gas-price", price, "--value", str(cost))
        requests = [log for log in receipt["logs"]
                    if log["address"].lower() == diamond.lower() and log["topics"] == [request_topic]]
        assert len(requests) == 1, "expected one mailbox NewPriorityRequest"
        tx_id, _, _, tx, _ = json.loads(run("cast", "abi-decode", "--json", "eventData()" + request_fields,
                                         requests[0]["data"]))
        assert int(tx_id) == int(tx[8]) == i, "priority ID and transaction nonce must match the queue index"
        header = json.loads(run("cast", "block", receipt["blockNumber"], "--json"))
        assert header["hash"] == receipt["blockHash"]
        prior.append(int(header["timestamp"], 16))
        block = receipt["blockNumber"]
        assert int(call(diamond, "getTotalPriorityTxs()(uint256)")) == i + 1
        assert int(call(diamond, "getPriorityTreeHeight()(uint256)")) == i.bit_length()
        for index, expected in enumerate([*prior, 0]):
            actual = call(diamond, "getPriorityTransactionTimestamp(uint256)(uint256)", str(index))
            assert int(actual.split()[0]) == expected
    print("5757 registration passed: adapter, CTM, upgrade receipt and two refusals, batch zero, DA, admin, roles and priority requests")


def main():
    if not __debug__ or len(sys.argv) != 3:
        sys.exit("Usage: python3 registration.py GENESIS_JSON ADAPTER_JSON (assertions required)")
    pins = json.loads((config.ROOT / config.PROFILE).read_bytes())
    assert pins["edge_chain_id"] == config.EDGE_CHAIN and pins["da_commitment_scheme"] == config.DA_SCHEME
    genesis = Path(sys.argv[1]).read_bytes()
    assert hashlib.sha256(genesis).hexdigest() == pins["genesis_sha256"], "wrong 5757 genesis"
    creation = json.loads(Path(sys.argv[2]).read_bytes())["bytecode"]["object"]
    with tempfile.TemporaryDirectory(prefix="era-registration-") as tmp, tempfile.TemporaryFile() as log:
        root = Path(tmp)
        l1 = root / "l1-contracts"
        stage(root, genesis)
        # Never inherit RPC, signer or broadcast settings from the caller.
        env = dict(PATH=os.environ["PATH"], HOME=tmp, TMPDIR=tmp, RAYON_NUM_THREADS="2",
                   NODE_PATH=os.pathsep.join(str(config.ROOT / d) for d in ("node_modules", "l1-contracts/node_modules")),
                   FOUNDRY_PROFILE=config.FOUNDRY_PROFILE, FOUNDRY_OFFLINE="true",
                   FOUNDRY_SOLC=os.environ.get("ERA_SOLC") or shutil.which("solc") or "0.8.28")
        for folder, profile in ((root / "da-contracts", "default"), (l1, env["FOUNDRY_PROFILE"])):
            subprocess.run(["forge", "build", "--offline", "--quiet", "contracts"], cwd=folder,
                           env={**env, "FOUNDRY_PROFILE": profile}, check=True, timeout=180)
        anvil = ["anvil", "--host", "127.0.0.1", "--port", "0", "--threads", "1", "--no-cors",
                 "--chain-id", str(config.NEVM_CHAIN), "--timestamp", str(config.ANVIL_TIMESTAMP),
                 "--gas-limit", str(config.ANVIL_GAS_LIMIT),
                 "--hardfork", "prague"]
        with subprocess.Popen(anvil, cwd=root, env=env, stdout=log, stderr=subprocess.STDOUT) as node:
            try:
                for _ in range(100):
                    match = re.search(rb"Listening on (127\.0\.0\.1:\d+)", os.pread(log.fileno(), 65536, 0))
                    if match:
                        env["ETH_RPC_URL"] = "http://" + match[1].decode()
                        register(l1, env, node, pins, creation)
                        return
                    time.sleep(0.1)
                raise TimeoutError("Anvil did not start")
            finally:
                node.terminate()


if __name__ == "__main__":
    main()
