#!/usr/bin/env bash
set -euo pipefail

[[ $# == 1 ]] || { echo "Usage: $0 OUTPUT.tar.gz" >&2; exit 2; }
qual=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export GKR_ARTIFACT_DIR="$tmp/isolated"
"$qual/../../../l1-contracts/test/gkr-settlement/verify.sh"
cp "$qual/5757-v33.2.json" "$GKR_ARTIFACT_DIR/"
go run "$qual/config.go" "$qual/check-release.go" "$GKR_ARTIFACT_DIR/5757-v33.2.json" "$GKR_ARTIFACT_DIR/adapter.json"
tar -czf "$1" -C "$GKR_ARTIFACT_DIR" 5757-v33.2.json adapter.json
