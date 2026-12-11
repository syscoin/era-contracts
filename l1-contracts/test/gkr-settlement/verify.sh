#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 && $# -ne 4 ]]; then
  echo "Usage: $0 AIRBENDER_CHECKOUT [CALLDATA_HEX EXPECTED_BATCH_HEX EXPECTED_RECURSION_HEX]" >&2
  exit 2
fi
if [[ $# -eq 4 && ( ! -s "$2" || ! ${3#0x} =~ ^[[:xdigit:]]{64}$ || ! ${4#0x} =~ ^[[:xdigit:]]{64}$ ) ]]; then
  echo "Supply a calldata hex file and two independent 32-byte hexadecimal words" >&2
  exit 2
fi

script_dir=$(cd "$(dirname "$0")" && pwd)
l1=$(cd "$script_dir/../.." && pwd)
pinned_airbender=e4ae847b2aace4595d204a4858e2c2edaeb21c44
if [[ -n ${GKR_RC1_DIR:-} ]]; then
  [[ $# -eq 4 ]] || { echo "RC1 requires proof, statement and recursion inputs" >&2; exit 2; }
  pins="$l1/../tools/zksync-os-genesis-gen/qualification/5757-v33.2.json"
  pinned_airbender=$(jq -er '.split_verifier_source' "$pins")
  (
    cd "$GKR_RC1_DIR"
    jq -er '[.split_setup_sha256 + "  setup.json", .split_verifier_sol_sha256 + "  src/GkrWhirVerifier.sol"][]' "$pins" | shasum -a 256 -c -
  )
fi
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
evm=verifier_evm/generated_contracts/pessimistic_conjecture/merged
data=verifier_evm/debug_data/pessimistic_conjecture
git -C "$1" archive "$pinned_airbender" "$evm" "$data" | tar -x -C "$scratch"

if [[ -n ${GKR_RC1_DIR:-} ]]; then
  cp "$GKR_RC1_DIR/setup.json" "$scratch/$evm/"
  cp "$GKR_RC1_DIR/src/GkrWhirVerifier.sol" "$scratch/$evm/src/"
fi

receipt="$scratch/receipt"
contracts=contracts/state-transition
mkdir -p "$receipt/$contracts/verifiers" "$receipt/$contracts/chain-interfaces"
cp "$l1/$contracts/verifiers/ZKsyncOSGkrVerifier.sol" "$receipt/$contracts/verifiers/"
cp "$l1/$contracts/chain-interfaces/IVerifier.sol" "$receipt/$contracts/chain-interfaces/"
(
  cd "$receipt"
  forge build --root "$receipt" --contracts contracts --use "${ERA_SOLC:-0.8.28}" \
    --evm-version prague --optimize --optimizer-runs 9999999
)
cp "$receipt/out/ZKsyncOSGkrVerifier.sol/ZKsyncOSGkrVerifier.json" "$scratch/$data/era-receipt.json"
cp "$script_dir/GkrSettlement.t.sol" "$scratch/$evm/test/"
if [[ $# -eq 4 ]]; then
  cp "$2" "$scratch/$data/single_tx_calldata.hex"
  printf '%s%s' "${3#0x}" "${4#0x}" > "$scratch/$data/verified_mark.hex"
fi
(
  cd "$scratch/$evm"
  forge test --jobs 1 --use "${WRAP_SOLC:-0.8.38}" --match-contract GkrSettlementTest -vv
)

# SYSCOIN: The offline deployment planner consumes the bytecode built by this exact check.
if [[ -n ${GKR_ARTIFACT_DIR:-} ]]; then
  mkdir -- "$GKR_ARTIFACT_DIR"
  cp "$scratch/$evm/setup.json" "$GKR_ARTIFACT_DIR/setup.json"
  cp "$scratch/$evm/out/GkrWhirVerifier.sol/GkrWhirVerifier.json" "$GKR_ARTIFACT_DIR/wrap.json"
  cp "$scratch/$data/era-receipt.json" "$GKR_ARTIFACT_DIR/adapter.json"
fi
