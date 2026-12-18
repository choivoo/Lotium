# 재기(再起)

망한 문파 청운문을 다시 일으키고 원수 혈랑문에게 복수하는 무협 전술 RPG.

- **엔진:** Godot 4.4 (GDScript, GL Compatibility 렌더러: 모바일·웹 겸용)
- **배경:** Blender(bpy) 코드로 만든 3D 전장 → `godot/assets/env/battlefield.glb`
- **캐릭터:** 코드로 찍는 64×64 2D 도트 시트 (대기 2 · 공격 · 피격) → `godot/assets/sprites/`
- **대화 일러스트:** 나노바나나로 생성 → `godot/assets/portraits/` (프롬프트: `docs/nanobanana_prompts.md`)
- **폰트:** Galmuri11 (OFL)

## 폴더
| 경로 | 내용 |
|---|---|
| `godot/` | Godot 프로젝트 (`scripts/main.gd` 전투·UI, `scripts/data.gd` 데이터·대사) |
| `tools/blender/build_battlefield.py` | 3D 전장 생성 스크립트 |
| `tools/sprites/` | 도트 캐릭터 생성기 (`node tools/sprites/build.js`) |
| `index.html`, `img/` | 이전 웹 프로토타입 |

## 빌드 (전부 무료 도구, 클라우드에서 실행)
```bash
# 3D 배경
python3.11 -m venv bpyenv && bpyenv/bin/pip install bpy==4.2.0
bpyenv/bin/python tools/blender/build_battlefield.py godot/assets/env/battlefield.glb
# 도트 캐릭터
node tools/sprites/build.js
# 웹 빌드 (모바일 브라우저 플레이)
godot --headless --path godot --export-release "Web" ../build/web/index.html
# 안드로이드 APK (Android SDK 34 + JDK, ~/.config/godot/editor_settings-4.4.tres 에 경로 설정)
godot --headless --path godot --export-debug "Android" ../build/android/jaegi.apk
```

## 아트 파이프라인 (Codex CLI · ChatGPT 계정)
- `tools/codex/gen.sh` — Codex 이미지 생성 1장 (참조 이미지 첨부 가능)
- `tools/codex/batch_sprites.sh` / `batch_portraits.sh` / `batch_scenes.sh` — 도트 시트·대화 일러스트·컷인/CG/VFX 일괄 생성 → `art/`
- `tools/codex/import_art.py` — 마젠타 키잉, 도트 격자 자동 검출로 진짜 픽셀 해상도 복원, 포즈 분리·정렬 → `godot/assets/px`, `portraits`, `cutins`, `cg`, `vfx`
- `tools/codex/gen_vfx.py` — 픽셀 VFX 8프레임 절차 생성
