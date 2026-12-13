#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 4 ]]; then
  echo "Usage: $0 SYSGETH GUEST TRUSTED ARTIFACTS (absolute paths)" >&2
  exit 2
fi
qual=$(cd "$(dirname "$0")" && pwd)
pins="$qual/5757-v33.2.json"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
genesis="$tmp/genesis.json"

reject() {
  local reason=$1
  shift
  if "$@" >"$tmp/rejected" 2>&1; then
    echo "Expected rejection for $reason" >&2
    exit 1
  fi
  grep -Fq -- "$reason" "$tmp/rejected" || { cat "$tmp/rejected" >&2; exit 1; }
}

cd "$qual/.."
generate=(cargo run --quiet --locked -- --syscoin-direct-5757)
reject 'requires a new --output-file' "${generate[@]}"
"${generate[@]}" --output-file "$genesis"
reject 'os error 17' "${generate[@]}" --output-file "$genesis"
[[ $(shasum -a 256 "$genesis" | cut -d' ' -f1) == "$(jq -er .genesis_sha256 "$pins")" ]]

go -C "$1" build -o "$tmp/plan" "$qual/plan.go"
plan=("$tmp/plan" -profile "$pins" -genesis "$genesis" -guest "$2" -trusted "$3"
      -artifacts "$4" -deployer 0x0000000000000000000000000000000000005757)
reject 'unrecognized trusted parameters' "${plan[@]}" -nonce 0 -trusted "$pins"
reject 'genesis SHA-256 mismatch' "${plan[@]}" -nonce 0 -genesis "$pins"
reject 'valid adapter CREATE nonce' "${plan[@]}" -nonce 18446744073709551615
jq '.recursion_hash = .verification_key_hash' "$pins" > "$tmp/wrong-profile.json"
reject 'adapter runtime mismatch' "${plan[@]}" -nonce 0 -profile "$tmp/wrong-profile.json"
"${plan[@]}" -nonce 0 >"$tmp/first.json"
"${plan[@]}" -nonce 1 >"$tmp/next.json"
jq -es --slurpfile pins "$pins" '
  .[0].chain_id == $pins[0].settlement_chain_id and .[0].edge_chain_id == $pins[0].edge_chain_id and
  .[0].stored_batch_zero_hash == $pins[0].stored_batch_zero_hash and
  (.[0].creates | map(.role)) == ["adapter"] and
  .[0].creates[0].address != .[1].creates[0].address and
  .[0].creates[0].runtime_keccak256 == $pins[0].adapter_runtime_keccak256 and
  .[0].verification_key_hash == $pins[0].verification_key_hash and
  .[0].verification_key_hash == .[1].verification_key_hash
' "$tmp/first.json" "$tmp/next.json"
