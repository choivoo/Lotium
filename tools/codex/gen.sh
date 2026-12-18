#!/bin/bash
# 사용: gen.sh <출력.png> "<프롬프트>" [참조이미지...]
# Codex CLI(ChatGPT 계정 로그인)의 이미지 생성 도구로 그림 한 장을 만든다.
OUT="$1"; PROMPT="$2"; shift 2
ARGS=(); for r in "$@"; do ARGS+=(-i "$r"); done
cd "$(dirname "$0")/../../art" || exit 1
mkdir -p "$(dirname "$OUT")"
export SSL_CERT_FILE=/root/.ccr/ca-bundle.crt
for try in 1 2; do
  timeout 900 codex exec --skip-git-repo-check -s workspace-write "${ARGS[@]}" -- \
    "Use your image generation tool to create exactly ONE image. $PROMPT  Save the final PNG to ./$OUT (create folders). Do not write any other files." > "logs/$(basename "$OUT" .png).log" 2>&1
  [ -s "$OUT" ] && { echo "OK $OUT"; exit 0; }
done
echo "FAIL $OUT"
