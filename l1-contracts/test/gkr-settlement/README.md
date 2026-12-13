# Native settlement adapter checks

Initialize the repository's pinned `lib/forge-std` submodule, then run from the root
with Foundry and Solidity 0.8.28 installed.

```bash
GKR_ARTIFACT_DIR=/tmp/native-adapter l1-contracts/test/gkr-settlement/verify.sh
```

Use a new absolute output directory. The script builds the isolated adapter, runs
the two statement vectors with a mocked NEVM index and exports `adapter.json`.
The separate `NativeExecutorTest` seeds the v33 Executor with the state roots
and output commitments measured on independent 320 and 3,840 transfer batches.
It checks both missing and present receipts against a mocked index. Both tests
leave Core verification and NEVM precompile execution to integration tests.

See [direct settlement](../../../protocol-docs/zksys-settlement.md) and the
[offline deployment planner](../../../tools/zksync-os-genesis-gen/qualification/README.md).
