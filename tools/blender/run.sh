#!/usr/bin/env bash
# Run a Lotium asset script headlessly with the bpy module.
# Usage: tools/blender/run.sh tools/blender/assets/env/tree_broadleaf.py [--out DIR] [--seed N]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PY="${LOTIUM_BPY_PYTHON:-/opt/tools/bpyenv/bin/python}"
script="$1"; shift
cd "$ROOT"
exec "$PY" "$script" "$@"
