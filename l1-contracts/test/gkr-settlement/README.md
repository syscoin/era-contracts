# Native settlement adapter checks

Initialize the repository's pinned `lib/forge-std` submodule, then run from the root
with Foundry and Solidity 0.8.28 installed.

```bash
GKR_ARTIFACT_DIR=/tmp/native-adapter l1-contracts/test/gkr-settlement/verify.sh
```

Use a new absolute output directory. The script builds the isolated adapter, runs
the statement against a mocked NEVM index and exports `adapter.json`. The rollback check models
the same statement under a different recursion hash.
The separate `NativeExecutorTest` uses the measured outputs for two priced 5757
proofs, one tipped and one zero-tip. Each runs two prepaid token transfers from
the same synthetic funded state as batch 1 on an independent history. The
1,000-unit vector retains its lab adapter. Foundry mocks the index for all
three cases. Core verification and the NEVM precompile run separately in
integration tests.

See [direct settlement](../../../protocol-docs/zksys-settlement.md) and the
[offline deployment planner](../../../tools/zksync-os-genesis-gen/qualification/README.md).

## Direct 5757 registration

Start with the [qualified genesis](../../../tools/zksync-os-genesis-gen/qualification/README.md#reproduce-the-registration-inputs)
and the isolated adapter above. Initialize the pinned submodules and install
the L1 dependencies, including `blakejs`. Use Python 3.11+, Node.js and Foundry.
Put Solidity 0.8.28 on `PATH` or set `ERA_SOLC` to the compiler's absolute path.

```bash
python3 l1-contracts/test/gkr-settlement/registration.py \
  /tmp/genesis-5757.json /tmp/native-adapter/adapter.json
```

The test builds L1 and DA contracts offline in a temporary workspace. It runs
the deployment and registration scripts against its own loopback Anvil, then
checks the verifier, CTM, batch zero, DA pair and separate operator permissions.
It queues three priority requests through Bridgehub. At each inclusion block it
checks the deployed facet's tree height and compares request timestamps with
the corresponding block headers. The two reads live on the facet because
changing the shared interface changes bytecode pinned by the genesis check.
The test stops before batch publication and proof verification.
