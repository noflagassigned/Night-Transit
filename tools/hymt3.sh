#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")/Translator"
exec python3 -B setup_hymt3.py
