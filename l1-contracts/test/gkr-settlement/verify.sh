#!/usr/bin/env bash
set -euo pipefail

[[ $# == 0 ]] || { echo "Usage: $0" >&2; exit 2; }
l1=$(cd "$(dirname "$0")/../.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
cd "$scratch"
contracts=contracts/state-transition
mkdir -p "$contracts/verifiers" "$contracts/chain-interfaces" test
cp "$l1/$contracts/verifiers/ZKsyncOSGkrVerifier.sol" "$contracts/verifiers/"
cp "$l1/$contracts/chain-interfaces/IVerifier.sol" "$contracts/chain-interfaces/"
tests="$l1/test/foundry/l1/unit/concrete/state-transition/verifiers"
cp "$tests/GkrTestConstants.sol" "$tests/ZKsyncOSGkrVerifier.t.sol" test/
cp "$l1/test/gkr-settlement/Release5757.t.sol" test/
cp -R "$l1/../lib/forge-std/src" forge-std
# Build the exported adapter once. Even unused remappings change Solidity metadata.
env -i PATH="$PATH" HOME="$HOME" FOUNDRY_OFFLINE="${FOUNDRY_OFFLINE:-false}" FOUNDRY_AUTO_DETECT_REMAPPINGS=false \
  ZKSYS_5757_PROFILE="$(<"$l1/../tools/zksync-os-genesis-gen/qualification/5757-v33.2.json")" \
  forge test --root "$scratch" --contracts contracts --use "${ERA_SOLC:-0.8.28}" \
    --evm-version prague --optimize --optimizer-runs 9999999 -vv
if [[ -n ${GKR_ARTIFACT_DIR:-} ]]; then
  mkdir -- "$GKR_ARTIFACT_DIR"
  cp out/ZKsyncOSGkrVerifier.sol/ZKsyncOSGkrVerifier.json "$GKR_ARTIFACT_DIR/adapter.json"
fi
