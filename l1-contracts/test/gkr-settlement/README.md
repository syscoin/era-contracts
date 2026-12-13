# Native settlement adapter checks

Initialize the repository's pinned `lib/forge-std` submodule, then run from the root
with Foundry and Solidity 0.8.28 installed.

```bash
GKR_ARTIFACT_DIR=/tmp/native-adapter l1-contracts/test/gkr-settlement/verify.sh
```

Use a new absolute output directory. The script builds the isolated adapter, runs
the statement against a mocked NEVM index and exports `adapter.json`. The same
statement has distinct receipts for the fixed Linux guest and the earlier lab
build. The verifier must reject the lab receipt after rollback.
The separate `NativeExecutorTest` seeds the v33 Executor with the state roots
and output commitments measured on two independent 5757 batches. Each contains
two Pali-signed prepaid token transfers with key rotation. The release layout
uses 100 native units per gas. The 1,000-unit vector retains its lab adapter. Each starts from a synthetic funded
state and uses batch number 1. The tests check missing and present receipts
against a mocked index. Core verification and the NEVM precompile run separately
in integration tests.

See [direct settlement](../../../protocol-docs/zksys-settlement.md) and the
[offline deployment planner](../../../tools/zksync-os-genesis-gen/qualification/README.md).
