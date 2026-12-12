"""Check the real two-block guest fixture against a private Core-backed NEVM node."""

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
from urllib.parse import urlsplit

PRECOMPILE = "0x0000000000000000000000000000000000000063"
PUBDATA_SHA256 = "d668901ff4b0434f24ac1ba8eb1d3a3e9bbc1c92aa346a33c86b579fb7b041c5"
EXPECTED_ID = "0x65071738435adffa932456421e374c86cb54bcc43268e6e255dec7156fdd93dd"
EXPECTED_COMMITMENT = "0x44ac6188bb35470745f45039252771215b145084eb1ed2ac5c4e121e5a80a8b9"
CHECK_DA = "checkDA(uint256,uint256,bytes32,bytes,uint256)"


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def cast(*args):
    return subprocess.check_output(["cast", *args], text=True, timeout=30).strip()


def verify(args):
    require(urlsplit(args.rpc_url).hostname in {"localhost", "127.0.0.1", "::1"}, "Use a private loopback RPC")

    def rpc(method, *params):
        return json.loads(cast("rpc", "--rpc-url", args.rpc_url, method, *params))

    require(int(rpc("eth_chainId"), 16) == 31337, "Expected private NEVM chain 31337")
    data = bytes.fromhex(args.pubdata.read_text().strip().removeprefix("0x"))
    require(hashlib.sha256(data).hexdigest() == PUBDATA_SHA256, "Wrong two-block guest pubdata")
    envelope = len(data).to_bytes(8, "big") + bytes(23) + data
    blob_id = "0x" + hashlib.blake2s(envelope).hexdigest()
    commitment = cast("keccak", blob_id)
    require((blob_id, commitment) == (EXPECTED_ID, EXPECTED_COMMITMENT), "Guest commitment mismatch")
    runtime = json.loads(args.artifact.read_text())["deployedBytecode"]["object"]
    require(runtime.lower() == rpc("eth_getCode", args.validator, "latest").lower(), "Wrong validator runtime")

    def calldata(value):
        return cast("calldata", CHECK_DA, "6565", "1", value, blob_id, "0")

    def expect_revert(data, error):
        result = subprocess.run(
            ["cast", "call", "--rpc-url", args.rpc_url, "--data", data, args.validator],
            text=True, capture_output=True, timeout=30,
        )
        selector = cast("sig", error)
        require(
            result.returncode and selector in result.stderr.lower(),
            "Unexpected result or revert selector: " + result.stderr.strip(),
        )

    expect_revert(calldata("0x" + "00" * 32), "InvalidBlobsPublished(bytes32,bytes32)")
    valid_call = calldata(commitment)
    if args.before_publication:
        expect_revert(valid_call, "BitcoinDAVerificationFailed()")
        print(envelope.hex())
        return

    receipt = rpc("eth_getTransactionReceipt", args.receipt)
    require(receipt and int(receipt["status"], 16) == 1, "Missing or failed qualification receipt")
    block = rpc("eth_getBlockByNumber", receipt["blockNumber"], "false")
    require(block and block["hash"] == receipt["blockHash"], "Receipt is outside the canonical chain")
    tx = rpc("eth_getTransactionByHash", args.receipt)
    require(tx and tx["to"].lower() == args.validator.lower() and tx["input"] == valid_call, "Wrong DA transaction")
    for height in [receipt["blockNumber"], "latest"]:
        echoed = rpc("eth_call", json.dumps({"to": PRECOMPILE, "data": blob_id}), height)
        require(echoed == blob_id, "NEVM did not confirm the exact guest blob ID")
        rpc("eth_call", json.dumps({"to": args.validator, "data": valid_call}), height)
    print(f"Verified guest PoDA in NEVM block {int(receipt['blockNumber'], 16)} ({receipt['blockHash']})")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rpc-url", required=True)
    parser.add_argument("--pubdata", required=True, type=Path, help="Hex-encoded two-block v33 guest fixture")
    parser.add_argument("--artifact", required=True, type=Path, help="Built SyscoinL1DAValidatorZKsyncOS Foundry JSON")
    parser.add_argument("--validator", required=True)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--before-publication", action="store_true", help="Check negatives and print framed blob hex")
    mode.add_argument("--receipt", help="Check the actual mined checkDA transaction after publication or restore")
    verify(parser.parse_args())


if __name__ == "__main__":
    main()
