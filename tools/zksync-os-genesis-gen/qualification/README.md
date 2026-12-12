# Direct zkSYS 5757 release inputs

The `5757-v33.2.json` file pins the release genesis, guest, recursion and verifier sources for zkSYS 5757 settling directly on NEVM 57. The profile uses the 46 system contracts from the Syscoin fork of Matter Labs Era v33.2, full pubdata and Syscoin PoDA scheme 5. The only added genesis storage entry activates the authenticated 5757 account profile. SystemContext obtains settlement chain 57 through the registered first batch. The genesis has no funded example accounts.

## Reproduce the registration inputs

Use the pinned Era fork with the mainnet release generator and its locked dependencies. Build the ordinary Foundry artifacts in `l1-contracts/out` and `da-contracts/out` using the repository's compiler configuration. From `tools/zksync-os-genesis-gen`, run:

```bash
cargo run --locked --release -- --syscoin-direct-5757 --output-file /tmp/genesis-5757.json
sha256sum /tmp/genesis-5757.json
```

The output path must be new. The release generator authenticates the original system-contract state commitment before adding the marker. The 5757 JSON is 8f977775…013c16 (SHA-256). The server genesis loader measured 92 leaves, SMT root 9ea207ce…fca286 and state commitment d373df44…f94eff. The registration check is the nine-word Solidity hash `stored_batch_zero_hash` in the pin file.

Build the guest from the `os` revision in the pin file using its pinned platform tooling and `proving,production,multiblock-batch,zksys-5757` features. Use the `airbender` revision and its checked-in recursive verifier binaries, then derive the trusted parameters:

```bash
cli trusted-params --backend cpu --target compression --soundness-mode pessimistic-conjecture \
  --bin "$GUEST/app.bin" --text "$GUEST/app.text" --output "$TRUSTED" --nevm-recursion-hash
```

Match the full trusted file digest and the printed NEVM recursion hash to the pin file. This configuration uses a fixed zero-unrolled-prefix schedule. The digest of the whole program and the NEVM recursion hash cover different inputs.

## Rehearse the deployment in memory

Use a new artifacts directory. The existing qualification script rebuilds the split verifier, setup and receipt adapter and runs their positive and negative proof controls.

```bash
ERA=$(pwd)
QUAL="$ERA/tools/zksync-os-genesis-gen/qualification"
GKR_ARTIFACT_DIR="$ARTIFACTS" "$ERA/l1-contracts/test/gkr-settlement/verify.sh" "$AIRBENDER"
cd "$SYSGETH"
test "$(git rev-parse HEAD)" = 8b32566e0c4305dcaf07c1753e9f336db4a25d88
go run "$QUAL/plan.go" -profile "$QUAL/5757-v33.2.json" -genesis /tmp/genesis-5757.json \
  -guest "$GUEST" -trusted "$TRUSTED" -artifacts "$ARTIFACTS" -deployer "$DEPLOYER" -nonce "$NONCE"
```

`AIRBENDER` must contain the pinned split binary verifier source listed in the profile. `SYSGETH` is the public Syscoin go-ethereum checkout. `DEPLOYER` is a public address and `NONCE` its intended first CREATE nonce. For a code-only rehearsal use the synthetic address `0x0000000000000000000000000000000000005757`, nonce 0. These values confer no deployment authority. The tool executes all three constructors on the stock Syscoin mainnet Liberty VM, checks full runtime sizes and reads the deployed adapter's `verificationKeyHash()`. It has no RPC, wallet or signing dependency. To check an actual release proof, add `-proof path/to/raw.bin -statement 0x…` with an independently derived 32-byte statement. This executes the raw verifier and checks the adapter's receipt.

## Inputs required before registration

The final three addresses, runtime hashes and adapter verification key hash depend on the approved deployer and its reserved nonces. The pinned recursion is derived before these inputs are chosen. Registering on NEVM additionally requires the approved ecosystem contracts or deployment plan (Bridgehub, CTM, ValidatorTimelock), governor, upgrade authority and delay, per-edge operators, base-token routing and fee settings, and the corresponding diamond initialization. The registered event, factory preimages, on-chain batch-zero hash, and contract runtimes must be checked at an authenticated native-finalized block. That event supplies the real GenesisUpgrade for the first proof. A 5757 Ethereum-reference signing fixture or a private chain registration produces a different first-batch statement.

## Regression tests

With the same build outputs and absolute paths, run
`"$QUAL/test.sh" "$SYSGETH" "$GUEST" "$TRUSTED" "$ARTIFACTS"`.
This checks genesis output safety and its pinned digest, rejects mismatched inputs,
and compares two offline plans with consecutive starting nonces.
