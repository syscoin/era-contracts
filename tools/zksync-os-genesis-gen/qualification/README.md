# Direct zkSYS 5757 native development rehearsal

The `5757-v33.2.json` file pins the native Ext6 development genesis, guest, recursion and adapter for zkSYS 5757 settling directly on NEVM 57. The profile uses the 46 system contracts from the Syscoin fork of Matter Labs Era v33.2, full pubdata and Syscoin PoDA scheme 5. The only added genesis storage entry activates the authenticated 5757 account profile. SystemContext obtains settlement chain 57 through the registered first batch. The genesis has no funded example accounts.

## Reproduce the registration inputs

Use the pinned Era fork with the direct genesis generator and its locked dependencies. Build the ordinary Foundry artifacts in `l1-contracts/out` and `da-contracts/out` using the repository's compiler configuration. From `tools/zksync-os-genesis-gen`, run:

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
In the [Airbender checkout](https://github.com/syscoin/zksync-airbender) used for NC4 export,
run the following with `TRUSTED` set to an absolute output file and `QUAL`
set to Era's absolute `tools/zksync-os-genesis-gen/qualification` directory.

```bash
test "$(git rev-parse HEAD)" = "$(jq -er .airbender "$QUAL/5757-v33.2.json")" || exit 1
cargo build --locked --profile release-thin -p cli --features embedded_fsv
export RUST_MIN_STACK=134217728
CLI="$PWD/target/release-thin/cli"
"$CLI" trusted-params --backend cpu --bin "$GUEST/app.bin" --text "$GUEST/app.text" \
  --target recursion-unified --soundness-mode ethproofs-soundcalc --nevm-recursion-hash --output "$TRUSTED"
"$CLI" check-native-profile --backend cpu --trusted-params "$TRUSTED" \
  --expected-recursion "$(jq -er .recursion_hash "$QUAL/5757-v33.2.json")"
```

Match the trusted file digest and the NEVM recursion hash to the pins.
Build the worker CLI from the Airbender revision pinned by Core. The earlier raw export has
the same recursion identity but a different wire format. Pin the SHA-256
of this qualification file in the worker and publisher.

The [prepaid vectors](../../../l1-contracts/test/gkr-settlement/README.md) start
from synthetic token and tank allocations. They exercise proof verification
after seeding the committed batch hashes. A real first batch needs its own
proof from the registered genesis and GenesisUpgrade.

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
test "$(git rev-parse HEAD)" = "$(jq -er .sysgeth "$QUAL/5757-v33.2.json")"
go run "$QUAL/plan.go" -profile "$QUAL/5757-v33.2.json" -genesis /tmp/genesis-5757.json \
  -guest "$GUEST" -trusted "$TRUSTED" -artifacts "$ARTIFACTS" \
  -deployer 0x0000000000000000000000000000000000005757 -nonce 0
```

This uses an in-memory VM and a synthetic deployer. It checks the adapter constructor,
runtime and key against the pinned profile. Changing the deployment nonce changes
the address but leaves the runtime and key unchanged.

## Inputs required before registration

Confirm the active Core profile, NEVM proof-receipt fork and index at the intended
settlement height. The offline planner checks neither activation nor proof validity.
Use the authorized deployer and nonce for the final address. Registering on NEVM additionally requires the approved ecosystem contracts or deployment plan (Bridgehub, CTM, ValidatorTimelock), governor, upgrade authority and delay, per-edge operators, base-token routing and fee settings, and the corresponding diamond initialization. The registered event, factory preimages, on-chain batch-zero hash, and contract runtimes must be checked at an authenticated native-finalized block. That event supplies the real GenesisUpgrade for the first proof. A 5757 Ethereum-reference signing fixture or a private chain registration produces a different first-batch statement.

## Regression tests

With the same build outputs and absolute paths, run
`"$QUAL/test.sh" "$SYSGETH" "$GUEST" "$TRUSTED" "$ARTIFACTS"`.
This checks genesis output safety and its pinned digest, rejects mismatched inputs,
and compares two offline plans with consecutive starting nonces.
