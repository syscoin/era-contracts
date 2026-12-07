# Private NEVM PoDA conformance

This check binds the signed `checkDA` transaction to the exact pubdata produced by
the two-block zkSync OS v0.5 guest and to the compiled Syscoin DA validator. Run it
against a disposable Syscoin Core regtest and its paired sysgeth on chain 31337.
It uses Foundry `cast` and Python 3.9+. The fork's Foundry build produces the
`SyscoinL1DAValidatorZKsyncOS.json` artifact.

Use the [two-block guest fixture](https://github.com/syscoin/zksync-os-server/blob/0724b20116e1f39df2365b8d2db572a0e57c9f14/lib/batch_types/tests/fixtures/v33_poda_two_block_pubdata.hex).
Set `RPC_URL` to the private loopback NEVM URL, `VALIDATOR` to the deployed
validator, `ARTIFACT` to the compiled JSON and `PUBDATA` to the hex fixture.
The funded Core test wallet must be loaded, and both chains must be mining.

```bash
check=(python3 da-contracts/test/nevm/check_poda.py
  --rpc-url "$RPC_URL" --validator "$VALIDATOR" --artifact "$ARTIFACT" --pubdata "$PUBDATA")
envelope=$("${check[@]}" --before-publication)
syscoin-cli -regtest -datadir="$CORE_DATADIR" -rpcport="$CORE_PORT" -rpcwallet="$CORE_WALLET" \
  syscoincreatenevmblob "$envelope" false blake2s
```

First run this on a fresh chain before publishing the blob. The checker requires
the two distinct errors for a missing blob and for a wrong commitment. Core
should return the raw blob ID below. Wait until the private NEVM precompile at
`0x0000000000000000000000000000000000000063` returns that exact ID, then send the
DA check with the private test keystore.

```bash
id=0x65071738435adffa932456421e374c86cb54bcc43268e6e255dec7156fdd93dd
commitment=0x44ac6188bb35470745f45039252771215b145084eb1ed2ac5c4e121e5a80a8b9
receipt=$(cast send --rpc-url "$RPC_URL" --keystore "$TEST_KEYSTORE" --legacy \
  --json "$VALIDATOR" 'checkDA(uint256,uint256,bytes32,bytes,uint256)' \
  6565 1 "$commitment" "$id" 0 | jq -r .transactionHash)
"${check[@]}" --receipt "$receipt"
```

To check restoration, cleanly stop both nodes at a recorded Core and NEVM block
hash. Restore their databases into fresh directories, then check both hashes at
the saved height, compare Core's `getnevmblobdata <id> true` data to the framed
bytes, and run the receipt check again against the restored RPC.

On Syscoin v5.1.3 the 406-byte fixture produced a 437-byte blob. Core mined it
at height 102. NEVM mined the successful check at block 105 for 29,383 gas.
Both block hashes at height 250, the blob and the receipt survived a cold
restore. The regtest had no ChainLock. A historical `eth_call` at block 5
echoed the ID after publication, even though the live pre-publication check had
reverted. Check the native publication receipt and block when its time matters.
Batch-proof verification and chain registration require their own checks.
