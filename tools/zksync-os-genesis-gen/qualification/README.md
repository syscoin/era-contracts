# Direct zkSYS 5757 native development rehearsal

The `5757-v33.2.json` file pins the native Ext6 development genesis, guest, recursion and adapter for zkSYS 5757 settling directly on NEVM 57. The profile uses the 46 system contracts from the Syscoin fork of Matter Labs Era v33.2, full pubdata and Syscoin PoDA scheme 5. The only added genesis storage entry activates the authenticated 5757 account profile. SystemContext obtains settlement chain 57 through the registered first batch. The genesis has no funded example accounts.

## Reproduce the registration inputs

Build the L1 registration artifacts with the same remappings as genesis. From the repository root, with the pinned compiler and submodules installed, run

```bash
(
  unset FOUNDRY_REMAPPINGS FOUNDRY_AUTO_DETECT_REMAPPINGS
  export FOUNDRY_PROFILE=syscoin-direct-5757
  cd l1-contracts
  forge build contracts deploy-scripts/ctm/{DeployCTM,RegisterZKChain}.s.sol
)
(cd da-contracts && forge build contracts)
```

Use that L1 profile for the deployment and registration scripts as well. Remappings affect the compiler metadata inside runtime bytecode and therefore the implementation addresses. Build the settlement adapter separately with the isolated script below. From `tools/zksync-os-genesis-gen`, run

```bash
cargo run --locked --release -- --syscoin-direct-5757 --output-file /tmp/genesis-5757.json
sha256sum /tmp/genesis-5757.json
```

The output path must be new. The release generator authenticates the original system-contract state commitment before adding the marker. The 5757 JSON is 8f977775…013c16 (SHA-256). The server genesis loader measured 92 leaves, SMT root 9ea207ce…fca286 and state commitment d373df44…f94eff. The registration check is the nine-word Solidity hash `stored_batch_zero_hash` in the pin file.

The genesis tool uses `genesis_os`. Build the priced SHA-256 guest at the
pinned `os` revision on Linux x86-64 in `/home/runner/work/zksync-os/zksync-os`.
Use Python 3.11+, Rust nightly-2026-08-09 with rust-src and llvm-tools-preview,
`CARGO_HOME=/home/runner/.cargo` and `RUSTUP_HOME=/home/runner/.rustup`.
From the zkOS root run

```bash
cargo install cargo-binutils --version 0.4.0 --locked
cargo install cargo-airbender --git https://github.com/syscoin/airbender-platform --rev 1be25cd5a93ed40cba7669eba996b39688d64397 --locked --no-default-features
python3 zksync_os/reproduce/private_frame_guest.py --deployment 5757 "$PWD"
GUEST="$PWD/zksync_os/dist/canonical_frame_5757"
```

Match both guest image digests. A different build may require a different
recursion hash, adapter and receipt even for an identical statement.
Use the profile's `airbender` revision for both Core's verifier and the worker CLI.
In that checkout, set `TRUSTED` to a new absolute output path and `QUAL` to
Era's absolute `tools/zksync-os-genesis-gen/qualification` directory.

```bash
set -euo pipefail
PROFILE="$QUAL/5757-v33.2.json"
test "$(git rev-parse HEAD)" = "$(jq -er .airbender "$PROFILE")"
cargo build --locked --profile release-thin -p cli --features embedded_fsv
export RUST_MIN_STACK=134217728
CLI="$PWD/target/release-thin/cli"
"$CLI" trusted-params --backend cpu --bin "$GUEST/app.bin" --text "$GUEST/app.text" \
  --target recursion-unified --soundness-mode ethproofs-soundcalc --nevm-recursion-hash --output "$TRUSTED"
printf '%s  %s\n' "$(jq -er .trusted_params_sha256 "$PROFILE")" "$TRUSTED" | sha256sum --check -
"$CLI" check-native-profile --backend cpu --trusted-params "$TRUSTED" \
  --expected-recursion "$(jq -er .recursion_hash "$PROFILE")"
sha256sum "$CLI" "$PROFILE"
```

Supply the approved platform binary digest to the worker as `--cli-sha256`.
Use the same profile SHA-256 for the worker and publisher. The recursion hash
alone cannot distinguish the earlier raw exporter from NC4. Before release,
repeat these checks and the two-batch proof run with the official binaries.

The [prepaid vectors](../../../l1-contracts/test/gkr-settlement/README.md) start
from synthetic token and tank allocations. They exercise proof verification
after seeding the committed batch hashes. A real first batch needs its own
proof from the registered genesis and GenesisUpgrade.

## Use the 5757 release bundle

For tags containing the 5757 packaging script, the release workflow also publishes `zksys-5757.tar.gz`.
It contains `5757-v33.2.json` and the isolated `adapter.json`. The general L1 archive uses
different compiler remappings and cannot supply the pinned adapter. To reproduce the bundle
from the reviewed tag, run `tools/zksync-os-genesis-gen/qualification/package.sh zksys-5757.tar.gz`
from the repository root. The script checks the full profile and the adapter creation code
against `config.go`. After extracting a release bundle, use that directory as `ARTIFACTS`
and skip the isolated compilation below. Keep the deployment and runtime checks.

## Rehearse an adapter deployment

The [settlement protocol](../../../protocol-docs/zksys-settlement.md) uses one
adapter per recursion profile. Build and test the isolated artifact with the
repository's pinned `lib/forge-std` submodule. Use absolute paths for the guest
directory, trusted parameters, Syscoin go-ethereum checkout, generated genesis
and new artifact directory. From the repository root, run

```bash
QUAL="$PWD/tools/zksync-os-genesis-gen/qualification"
GKR_ARTIFACT_DIR="$ARTIFACTS" l1-contracts/test/gkr-settlement/verify.sh
cd "$SYSGETH"
test "$(git rev-parse HEAD)" = "$(jq -er .sysgeth "$QUAL/5757-v33.2.json")" || exit 1
go run "$QUAL/plan.go" "$QUAL/config.go" -profile "$QUAL/5757-v33.2.json" -genesis /tmp/genesis-5757.json \
  -guest "$GUEST" -trusted "$TRUSTED" -artifacts "$ARTIFACTS" \
  -deployer 0x0000000000000000000000000000000000005757 -nonce 0
```

The planner checks the exact profile bytes against the SHA-256 digest pinned in `config.go`.
It uses an in-memory VM and a synthetic deployer. It checks the adapter constructor,
runtime and key against the pinned profile. Changing the deployment nonce changes
the address but leaves the runtime and key unchanged.

Use `creates[0].init_code` verbatim as the CREATE input, including the constructor argument.
Check its Keccak-256 against `init_keccak256`. The 5757 genesis build and the default
build recorded in `AllContractsHashes.json` use remappings that change the adapter's
metadata. The registry's runtime template also lacks the immutable recursion hash.
Check the deployed code against `adapter_runtime_keccak256` before registration.

## Inputs required before registration

Confirm the active Core profile, NEVM proof-receipt fork and index at the intended
settlement height. The offline planner checks neither activation nor proof validity.
Use the authorized deployer and nonce for the final address. Registering on NEVM additionally requires the approved ecosystem contracts or deployment plan (Bridgehub, CTM, ValidatorTimelock), governor, upgrade authority and delay, per-edge operators, base-token routing and fee settings, and the corresponding diamond initialization. The registered event, factory preimages, on-chain batch-zero hash, and contract runtimes must be checked at an authenticated native-finalized block. That event supplies the real GenesisUpgrade for the first proof. A 5757 Ethereum-reference signing fixture or a private chain registration produces a different first-batch statement.

### Select the direct 5757 route

Stage the checked genesis at `configs/genesis/zksync-os/syscoin-direct-5757.json`.
Leave `latest.json` untouched. Keep the named L1 profile above for every script.
Use the same top-level `syscoin_5757_adapter` address in the two TOML files below.
It must be the approved CREATE deployment on chain 57.

1. In `l1-contracts/script-config/config-deploy-ctm.toml`, set `is_zk_sync_os = true`
   and `testnet_verifier = false`. `DeployCTM.runWithBridgehub` checks the adapter's
   runtime, key, genesis digest and ordered deployment bytecode hashes. It deploys the Syscoin DA validator and
   allows its scheme 5 pair. Complete the authorized CTM registration and handoff.
2. In `l1-contracts/script-config/register-zk-chain.toml`, set
   `chain.syscoin_5757_da_validator` from `deployed_addresses.blobs_zksync_os_l1_da_validator_addr`
   in `script-out/output-deploy-ctm.toml`. Use the native token sentinel
   `0x0000000000000000000000000000000000000001` and `validium_mode = false`.
   Set both `base_token_gas_price_multiplier_nominator` and
   `base_token_gas_price_multiplier_denominator` to 1. Under `[chain]`, give
   `validator_sender_operator_blobs_eth` (commit), `validator_sender_operator_prove`
   and `validator_sender_operator_execute` three distinct nonzero addresses.
   Use the registered proof submitter for the prove role. An assignment or
   payout does not grant a worker the right to submit directly.
   Set `chain.validator_sender_operator_eth` to the approved nonzero operator
   for precommit, revert and upgrade.
   Only the commit, prove and execute addresses are checked for distinctness.
   `RegisterZKChain.run(ctm, 5757)` checks the CTM version, adapter and batch zero,
   sets the DA pair and nominates the chain admin. The deployer remains admin
   until acceptance.
3. From `script-out/output-register-zk-chain.toml`, check `diamond_proxy_addr`
   and `chain_admin_addr` against the approved addresses. Confirm `getAdmin()`
   is the deployer and `getPendingAdmin()` is `chain_admin_addr` on the diamond.
   Check that the nominated contract's `owner()` equals `owner_address`. Have that owner call
   `ChainAdminOwnable.multicall([(diamond_proxy_addr, 0, acceptAdminCalldata)], true)`
   on `chain_admin_addr`, using `cast calldata 'acceptAdmin()'` for the inner call.
   The earlier Bridgehub acceptance targets a different contract.
   At an authenticated finalized block after acceptance, require the diamond's
   `getAdmin()` to equal `chain_admin_addr` and `getPendingAdmin()` to be zero.
   Verify that ValidatorTimelock reports the chain admin as the default admin
   and all six operator roles match the approved addresses on this diamond.

## Check the registered upgrade

Use the successful registration receipt from an authenticated, finalized NEVM block. At that block, confirm the approved Bridgehub and CTM registered the same diamond for 5757. Read `getL2SystemContractsUpgradeTxHash()` from the diamond and check `storedBatchHash(0)`, the adapter runtime and its verification key against the profile. Supply the block hash, diamond and upgrade hash from those independent reads. The offline checker uses the L1 package's ethers v5 dependency and the compiled artifacts. It checks the emitted transaction, empty factory dependencies, a zero test-only beacon, native SYS origin and metadata, and all ten implementation and proxy records against genesis. It cannot establish receipt inclusion or finality.

```bash
node "$QUAL/check-registration.cjs" "$GENESIS" "$RECEIPT" "$BLOCK_HASH" "$DIAMOND" "$UPGRADE_HASH" > GenesisUpgrade.json
```

Registration and DA selection are separate transactions. Before the first commit,
confirm the finalized setter receipt and manager approval for the exact validator
and scheme. At the finalized pairing block verify

```bash
pair=$(cast call "$DIAMOND" 'getDAValidatorPair()' --rpc-url "$NEVM_RPC" --block "$PAIR_BLOCK")
test "$pair" = "$(cast abi-encode 'pair(address,uint8)' "$DA_VALIDATOR" 5)" || exit 1
```

Generate batch one from this event and the matching genesis. A change to the registered upgrade requires a fresh witness, statement and proof.

## Regression tests

With the same build outputs and absolute paths, run
`"$QUAL/test.sh" "$SYSGETH" "$GUEST" "$TRUSTED" "$ARTIFACTS"`.
This checks genesis output safety and its pinned digest, rejects mismatched inputs,
and compares two offline plans with consecutive starting nonces.
