#!/usr/bin/env bash
# Render a scene with Forward+ and save a PNG.
# Usage: tools/godot_capture.sh <scene> /abs/out.png [frames] [WxH] [px,py,pz:tx,ty,tz]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
scene="$1"; out="$2"; frames="${3:-60}"; res="${4:-1280x720}"; cam="${5:-}"
extra=()
[[ -n "$cam" ]] && extra=(--camera="$cam")
GODOT_RES="$res" timeout 300 "$ROOT/tools/godot_env.sh" --resolution "$res" "$scene" -- --capture="$out" --frames="$frames" "${extra[@]}"
