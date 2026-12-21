#!/usr/bin/env bash
# Shared: run Godot with the real Forward+ renderer (Vulkan lavapipe) under a virtual X display.
# Usage: tools/godot_env.sh <godot args...>
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export VK_ICD_FILENAMES="${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}"
RES="${GODOT_RES:-1280x720}"
exec xvfb-run -a -s "-screen 0 ${RES}x24" godot --path "$ROOT/game" --audio-driver Dummy --rendering-driver vulkan "$@"
