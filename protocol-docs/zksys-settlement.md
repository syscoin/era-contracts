# Direct zkSYS settlement

For a single batch, submit the complete wire proof to the generated GKR/WHIR verifier.
Its authenticated callback records the batch hash in `ZKsyncOSGkrVerifier`. The first
successful callback emits `BatchProofVerified`. Repeating it leaves the receipt unchanged.

Submit the batch to Executor with an empty proof word array. Executor computes the full
32-byte public input from its stored batches and chain configuration. The adapter
requires an exact receipt match, including the low 32 bits. The DA validator checks
batch data availability separately.

## Binding a deployment

The generated verifier uses the predicted adapter address as its registry. The
deployer can reserve two consecutive CREATE nonces for the verifier and adapter.
Reproduce the verifier creation code, setup code and runtime hash, final PC and
constructor arguments independently. Check the deployed verifier runtime hash
including immutables. Derive the recursion hash from the release guest and the
approved recursion schedule.

The adapter pins the verifier address, runtime hash and recursion hash. Changing the
guest or verifier requires a new adapter. The release planner also pins the adapter's
creation code, including compiler metadata. Even source comments can change that hash.

See the [qualification harness](../l1-contracts/test/gkr-settlement/README.md)
for the complete proof test.

## Private proof relay

On the private NEVM chain, the execution client authenticates the signed publication
witness against the previous paired Core block before EVM execution. The precompile
returns the proof wire for this transaction and digest. The relay checks that the
height and witness are present. Running it on an ordinary EVM would omit the client's
publication checks, so the constructor restricts it to the private network.

The relay forwards the wire to the pinned verifier and requires the expected batch
and recursion hash in its reply. A mismatch reverts the entire call, including the
receipt write and event. Publication alone cannot create a receipt.
