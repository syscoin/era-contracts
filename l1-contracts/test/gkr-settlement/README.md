# Native settlement adapter checks

Initialize the repository's pinned `lib/forge-std` submodule, then run from the root
with Foundry and Solidity 0.8.28 installed.

```bash
GKR_ARTIFACT_DIR=/tmp/native-adapter l1-contracts/test/gkr-settlement/verify.sh
```

Use a new absolute output directory. The script builds the isolated adapter, runs
the two statement vectors with a mocked NEVM index and exports `adapter.json`.
The separate `NativeExecutorTest` runs the v33 Executor against synthetic committed
batches. Neither check executes the Core verifier or activates the NEVM precompile.

See [direct settlement](../../../protocol-docs/zksys-settlement.md) and the
[offline deployment planner](../../../tools/zksync-os-genesis-gen/qualification/README.md).
