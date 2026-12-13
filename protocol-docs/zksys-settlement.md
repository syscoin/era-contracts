# Direct zkSYS settlement

The worker produces a native Ext6 proof for a single batch. Core verifies the proof
under its active recursion profile before admitting a proof receipt. The ordinary
DA index and the proof index are separate.

Submit the committed batches and an empty proof array to Executor. Executor derives
the full 32-byte statement from both states, the chain configuration and the batch
output. The verifier queries NEVM precompile `0x67` with `receipt(bytes32)` and the
ID `keccak256(abi.encode(recursionHash, statement))`. A valid response echoes the
nonzero ID. Missing receipts return zero. The verifier stores no local receipts, so
its next call reads the current branch after a rollback. The DA validator continues
to check batch data separately.

## Binding a deployment

Build the adapter with the [qualification harness](../l1-contracts/test/gkr-settlement/README.md).
Deploy it with the pinned recursion hash from the approved guest and schedule.
The adapter's verification key hash is
`keccak256(abi.encode(address(0x67), recursionHash))`. Check its runtime and key
against the release pins before registration. Changing the recursion hash requires
a new adapter.

A receipt authenticates the statement under the native profile. It conveys no
prover identity, assignment or entitlement to rewards.
