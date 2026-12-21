# Lotium 개발 가이드

## 도구 (컨테이너/리눅스 기준)
| 도구 | 위치 | 비고 |
|---|---|---|
| Godot 4.3 | `/opt/tools/godot` (`godot`) | 공식 리눅스 빌드 |
| Blender 4.2 | `/opt/tools/bpyenv` (PyPI `bpy==4.2.0`, Python 3.11) | GUI 없는 Blender 모듈 |
| Vulkan | Mesa lavapipe + Xvfb | CPU 렌더링 → 스크린샷 검증용 (FPS 무의미) |

로컬 PC에서는 Blender를 그대로 쓰고 `LOTIUM_BPY_PYTHON` 대신 `blender -b -P <script> -- args`로 실행.

## 명령
```bash
tools/blender/run.sh tools/blender/assets/env/tree_broadleaf.py --seed 3   # 에셋 생성 → game/assets/models/...
tools/blender/run.sh tools/blender/assets/terrain/hushwold.py             # 지형 재생성 (청크 64 + far + height.r32 + terrain.json)
tools/blender/run.sh tools/blender/preview.py --glb <glb> --png <png>      # Blender 미리보기 렌더
tools/godot_import.sh [--clean]                                            # 에셋 임포트 (머티리얼 매핑 포함)
tools/godot_test.sh [filter]                                               # 헤드리스 테스트 (종료코드 = 실패 수)
tools/godot_capture.sh res://levels/test/movement_lab.tscn /abs/out.png    # Forward+ 스크린샷
tools/godot_capture.sh <scene> /abs/out.png 150 1280x720 "px,py,pz:tx,ty,tz"  # 자유 카메라 샷
```

## 에셋 → 게임 흐름
Blender 스크립트(`M_Toon_*`/`M_Foliage_*` 머티리얼) → `.glb` → Godot 임포트 시
`game/tools/import/scene_post_import.gd` 가 셀 셰이더 머티리얼로 교체 (`assets/materials/generated/`), 자동 LOD 생성.

## 조작 (기본 바인딩: `src/autoload/input_bindings.gd`)
| 동작 | 키보드/마우스 | 패드 |
|---|---|---|
| 이동 / 시점 | WASD / 마우스 | 왼쪽 스틱 / 오른쪽 스틱 |
| 점프 · 활공(공중에서) · 등반 점프 | Space | A |
| 질주 · 등반 중 손 놓기 | Shift | B |
| 카메라 리셋 | 휠 클릭 | R3 |
| 디버그 | F1 오버레이, F2 무적, F3 시간배율, F4 텔레포트, F5 노클립 | |

## 지형 (Hushwold)
- 원본: `tools/blender/assets/terrain/hushwold.py` (디자인 = 코드: 고원 반경, 절벽 단(휴식 턱), 종탑봉, 호수, 수도원 패드)
- 산출물: `game/assets/terrain/hushwold/` — `chunk_X_Z.glb`(128 m, 2 m 격자, 스커트), `far.glb`(8 m, 1.5 m 가라앉힘), `height.r32`, `terrain.json`(물, 랜드마크, 소품 배치)
- 런타임: `TerrainWorld` — 시야 반경 2청크(5×5) 비동기 로드, 충돌 반경 1청크 워커 스레드 생성, 소품 프레임당 24개
- 불변식(테스트로 고정): 메시 정점 = 하이트맵 = 충돌 = `height_at()` (동일한 삼각형 대각선 패턴)
- **내보내기 주의**: `.r32`, `.json` 은 리소스가 아니므로 export preset의 "Filters to export non-resource files"에 `*.r32, *.json` 추가

## 렌더링 규칙
- 외곽선은 투명 패스 맨 앞(render_priority -128)의 알파 오버레이. 화면 텍스처(hint_screen_texture)를 쓰는 머티리얼은 투명 패스 끝으로 밀려 뒤의 투명 물체를 지우므로 금지.
- 물처럼 depth 텍스처를 읽는 투명 셰이더는 `depth_draw_always` 금지(자기 깊이를 읽게 됨).
