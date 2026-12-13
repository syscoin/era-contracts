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
# Keep the deployment build independent of test remappings and external imports.
flags=(--root "$scratch" --contracts contracts --use "${ERA_SOLC:-0.8.28}" --evm-version prague --optimize --optimizer-runs 9999999)
forge build "${flags[@]}"
cp out/ZKsyncOSGkrVerifier.sol/ZKsyncOSGkrVerifier.json adapter.json
tests="$l1/test/foundry/l1/unit/concrete/state-transition/verifiers"
cp "$tests/GkrTestConstants.sol" "$tests/ZKsyncOSGkrVerifier.t.sol" test/

cp -R "$l1/../lib/forge-std/src" forge-std
forge test "${flags[@]}" --remappings "forge-std/=forge-std/" -vv
if [[ -n ${GKR_ARTIFACT_DIR:-} ]]; then
  mkdir -- "$GKR_ARTIFACT_DIR"
  cp adapter.json "$GKR_ARTIFACT_DIR/"
fi
