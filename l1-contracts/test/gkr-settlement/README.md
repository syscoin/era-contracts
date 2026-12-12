# Direct GKR/WHIR settlement qualification

See [direct zkSYS settlement](../../../protocol-docs/zksys-settlement.md) for receipt semantics,
deployment inputs and the separate data availability check.

Run the public upstream control from this repository with
`l1-contracts/test/gkr-settlement/verify.sh /path/to/zksync-airbender`.
The checkout must contain upstream commit
`e4ae847b2aace4595d204a4858e2c2edaeb21c44`. The test extracts that commit's
generated pessimistic Osaka verifier, setup and public fixture. Forge builds the
Era adapter with solc 0.8.28 and the wrap with 0.8.38. Set `ERA_SOLC` and
`WRAP_SOLC` to local compiler paths for offline use.

To qualify a release proof, append three arguments. Supply a file containing
the unprefixed hex wire proof for the pinned level-9 setup frontier, the full
batch hash obtained from the settlement contract's inputs, and the expected
recursion hash. The public control and candidate both exercise the genuine
proof, a different batch hash, a different recursion hash and a modified proof
in a private EVM. The script does not broadcast transactions.

For the [RC1 development profile](../../../tools/zksync-os-genesis-gen/qualification/README.md), set `GKR_RC1_DIR` and provide all three proof arguments. The default public fixture cannot qualify that profile.
