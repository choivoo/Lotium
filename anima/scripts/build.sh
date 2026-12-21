#!/usr/bin/env bash
# ANIMA 빌드: 테스트 → Web / Windows / Android 내보내기. 사용: scripts/build.sh
set -euo pipefail
cd "$(dirname "$0")/../game"
godot --headless --import >/dev/null 2>&1 || true
godot --headless res://tests/tests.tscn | grep TESTS
godot --headless res://tests/smoke.tscn | grep -E "FAIL|SMOKE"
mkdir -p ../build/web ../build/ANIMA-Windows-x64
godot --headless --export-release "Web" ../build/web/index.html
godot --headless --export-release "Windows" ../build/ANIMA-Windows-x64/ANIMA.exe
# Android 릴리스 서명: GODOT_ANDROID_KEYSTORE_RELEASE_PATH/USER/PASSWORD 환경변수 필요
godot --headless --export-release "Android" ../build/ANIMA-Android-arm64.apk
echo "빌드 완료: ../build"
