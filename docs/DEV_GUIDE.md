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
tools/blender/run.sh tools/blender/preview.py --glb <glb> --png <png>      # Blender 미리보기 렌더
tools/godot_import.sh [--clean]                                            # 에셋 임포트 (머티리얼 매핑 포함)
tools/godot_test.sh [filter]                                               # 헤드리스 테스트 (종료코드 = 실패 수)
tools/godot_capture.sh res://levels/test/movement_lab.tscn /abs/out.png    # Forward+ 스크린샷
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
