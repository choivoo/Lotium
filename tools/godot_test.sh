#!/usr/bin/env bash
# Run headless tests. Usage: tools/godot_test.sh [filter]
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
timeout 300 godot --headless --path "$ROOT/game" --audio-driver Dummy --editor --import >/dev/null 2>&1  # refresh class cache
args=()
[[ -n "${1:-}" ]] && args=(-- "--filter=$1")
timeout 600 godot --headless --path "$ROOT/game" --audio-driver Dummy -s res://tests/run_tests.gd "${args[@]}" 2>&1 \
	| grep -vE "wind_|Shader compilation|^\s*[0-9]+ \||mesh_storage.h|Parameter \"m\" is null|^\s*$|Godot Engine"
exit "${PIPESTATUS[0]}"
