#!/usr/bin/env bash
# Local checks for the public source. No installed models, private data or network service needed.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export NIGHT_TEST_BOOKS="$work/books" NIGHT_CAPTURES=""
mkdir -p "$NIGHT_TEST_BOOKS"
cp project/sample/*.epub "$NIGHT_TEST_BOOKS/"
sha256sum --quiet -c project/assets.sha256
godot --headless --path game --import > "$work/import.log" 2>&1 || { tail -60 "$work/import.log"; exit 1; }
if grep -E 'ERROR:|SCRIPT ERROR' "$work/import.log"; then exit 1; fi
for suite in menu_events shuffle after_rain phone_parallel; do
    godot --headless --path game --script "$PWD/tests/$suite.gd" 2>&1 | tee "$work/$suite.log"
    grep -q '^PASS ' "$work/$suite.log"
    if grep -E 'FAIL |ERROR:|SCRIPT ERROR' "$work/$suite.log"; then exit 1; fi
done
python3 tests/books.py
python3 tools/test_hymt3.py
python3 tools/test_pairing_qr.py
node tests/phone_preferences.cjs
echo "Source checks passed."
