#!/bin/sh
# Local builds only. No credentials, Git writes, network requests or releases.
set -eu
cd "$(dirname "$0")/.."
out="${1:-$PWD/../build-v59}"
mkdir -p "$out"
out=$(cd "$out" && pwd)
sha256sum -c --quiet project/assets.sha256
case "${2:---windows}" in
    --windows) tools/export.sh "$out" --windows ;;
    --all) tools/export.sh "$out" ;;
    *) echo "Usage: tools/distribute.sh [directory] [--windows|--all]" >&2; exit 2 ;;
esac
python3 tools/package.py --build "$out" --dest "$out/archives"
python3 tools/downloads.py "$out/private" --build "$out" --packages "$out/archives"
python3 tests/distribution.py --build "$out"
