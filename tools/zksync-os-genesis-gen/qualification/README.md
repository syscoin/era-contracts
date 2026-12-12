# Direct zkSYS 5757 RC1 development rehearsal

The `5757-v33.2.json` file pins the experimental Compact64 genesis, guest, recursion and verifier sources for zkSYS 5757 settling directly on NEVM 57. The profile uses the 46 system contracts from the Syscoin fork of Matter Labs Era v33.2, full pubdata and Syscoin PoDA scheme 5. The only added genesis storage entry activates the authenticated 5757 account profile. SystemContext obtains settlement chain 57 through the registered first batch. The genesis has no funded example accounts.

## Reproduce the registration inputs

Use the pinned Era fork with the direct genesis generator and its locked dependencies. Build the ordinary Foundry artifacts in `l1-contracts/out` and `da-contracts/out` using the repository's compiler configuration. From `tools/zksync-os-genesis-gen`, run:

```bash
cargo run --locked --release -- --syscoin-direct-5757 --output-file /tmp/genesis-5757.json
sha256sum /tmp/genesis-5757.json
```

The output path must be new. The release generator authenticates the original system-contract state commitment before adding the marker. The 5757 JSON is 8f977775…013c16 (SHA-256). The server genesis loader measured 92 leaves, SMT root 9ea207ce…fca286 and state commitment d373df44…f94eff. The registration check is the nine-word Solidity hash `stored_batch_zero_hash` in the pin file.

Build the guest from the `os` revision in the pin file using its pinned platform tooling and `proving,production,multiblock-batch,zksys-5757` features. Use the `airbender` revision and its checked-in recursive verifier binaries, and set FSV_DIR to tools/gkr_verifier/full_statement_verifiers in that checkout. Enable AB_V33_WRAP22_BENCH=1, AB_V33_COMPACT64_BENCH=1 and AB_V33_POW32_21_BENCH=1 when compiling the CLI. Use this setup only for offline testing. The sealed worker requires explicit `--rc1-benchmark` selection for this profile.

```bash
cli trusted-params --backend cpu --target compression --soundness-mode pessimistic-conjecture \
  --bin "$GUEST/app.bin" --text "$GUEST/app.text" --output "$TRUSTED" --nevm-recursion-hash
```

Match the full trusted file digest and the printed NEVM recursion hash to the pin file. This configuration uses a fixed zero-unrolled-prefix schedule. The digest of the whole program and the NEVM recursion hash cover different inputs.

## Rehearse the deployment in memory

Use a new artifacts directory. Point `GKR_RC1_DIR` to the generated RC1 verifier directory containing `setup.json` and `src/GkrWhirVerifier.sol`. The script checks both file digests and compiles the verifier and receipt adapter. Supply a raw proof and its independently computed 32-byte statement. The default upstream control uses a different verifier.

```bash
ERA=$(pwd)
QUAL="$ERA/tools/zksync-os-genesis-gen/qualification"
export GKR_RC1_DIR
RECURSION=$(jq -er .recursion_hash "$QUAL/5757-v33.2.json")
xxd -p "$PROOF" | tr -d '\n' > "$PROOF_HEX"
GKR_ARTIFACT_DIR="$ARTIFACTS" "$ERA/l1-contracts/test/gkr-settlement/verify.sh" "$AIRBENDER" "$PROOF_HEX" "$STATEMENT" "$RECURSION"
cd "$SYSGETH"
test "$(git rev-parse HEAD)" = "$(jq -er .sysgeth "$QUAL/5757-v33.2.json")"
go run "$QUAL/plan.go" -profile "$QUAL/5757-v33.2.json" -genesis /tmp/genesis-5757.json \
  -guest "$GUEST" -trusted "$TRUSTED" -artifacts "$ARTIFACTS" -deployer "$DEPLOYER" -nonce "$NONCE" \
  -proof "$PROOF" -statement "$STATEMENT"
```

`AIRBENDER` must contain the pinned split binary verifier source listed in the profile. `SYSGETH` is the public Syscoin go-ethereum checkout. `DEPLOYER` is a public address and `NONCE` its intended first CREATE nonce. For a code-only rehearsal use the synthetic address `0x0000000000000000000000000000000000005757`, nonce 0. These values confer no deployment authority. The tool executes all three constructors on the stock Syscoin mainnet Liberty VM, checks full runtime sizes and reads the deployed adapter's `verificationKeyHash()`. It has no RPC, wallet or signing dependency. With both proof arguments it also checks the verifier output and the adapter receipt.

## Inputs required before registration

The final three addresses, runtime hashes and adapter verification key hash depend on the approved deployer and its reserved nonces. The pinned recursion is derived before these inputs are chosen. Registering on NEVM additionally requires the approved ecosystem contracts or deployment plan (Bridgehub, CTM, ValidatorTimelock), governor, upgrade authority and delay, per-edge operators, base-token routing and fee settings, and the corresponding diamond initialization. The registered event, factory preimages, on-chain batch-zero hash, and contract runtimes must be checked at an authenticated native-finalized block. That event supplies the real GenesisUpgrade for the first proof. A 5757 Ethereum-reference signing fixture or a private chain registration produces a different first-batch statement.

## Regression tests

With the same build outputs and absolute paths, run
`"$QUAL/test.sh" "$SYSGETH" "$GUEST" "$TRUSTED" "$ARTIFACTS"`.
This checks genesis output safety and its pinned digest, rejects mismatched inputs,
and compares two offline plans with consecutive starting nonces.
