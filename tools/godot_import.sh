#!/usr/bin/env bash
# (Re)import all Godot assets with the real renderer (shader globals need it). --clean drops the cache.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [[ "${1:-}" == "--clean" ]]; then rm -rf "$ROOT/game/.godot"; find "$ROOT/game/assets" -name "*.glb.import" -delete; fi
timeout 300 "$ROOT/tools/godot_env.sh" --editor --import 2>&1 | grep -vE "^ALSA|^\s*$" || true
