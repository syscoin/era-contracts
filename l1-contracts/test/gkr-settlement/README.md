# Direct GKR/WHIR settlement qualification

`ZKsyncOSGkrVerifier` adapts the generated pessimistic GKR/WHIR verifier to
Executor's existing `IVerifier` interface. Submit the full wire proof to the
generated verifier. Its authenticated callback records the batch hash. Then
submit exactly one batch to Executor with an empty proof word array. Executor
computes the 32-byte public input from its stored batches and chain configuration.
The adapter requires an exact match, including the low 32 bits.

The adapter binds a deployed verifier address, its runtime code hash and a fixed
recursion hash. Reproduce the wrap creation bytecode, setup contract code, setup
runtime hash, final PC and constructor arguments before authorizing a deployment.
The generated verifier takes the predicted adapter address as its registry. A
deployer can use two consecutive CREATE nonces to deploy the verifier followed
by its adapter. Reproduce the expected verifier runtime **including immutables**
independently before passing its hash to the adapter. Derive the recursion hash
from the release guest and the approved schedule. A new guest or verifier uses
a new adapter. The stored receipt attests proof verification. Batch data
availability remains a separate condition enforced by the DA validator.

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
