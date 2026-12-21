---
name: blender-asset-pipeline
description: Lotium 에셋을 Blender Python(bpy)으로 생성할 때의 로우폴리+셀셰이딩 스타일 가이드, 폴리곤 예산, 머티리얼/UV 규칙, .glb 내보내기 설정. 3D 에셋을 만들거나 tools/blender 스크립트를 작성할 때 사용.
---
# Blender Asset Pipeline

## 워크플로
1. 에셋마다 `tools/blender/assets/<category>/<name>.py` 스크립트 1개 (재현 가능, 시드 고정).
2. 공용 유틸은 `tools/blender/lib/` (팔레트, 머티리얼, 내보내기, LOD 생성).
3. 헤드리스 실행: `blender -b --factory-startup -P tools/blender/assets/env/tree_pine.py -- --out game/assets/models/environment/`
4. Blender MCP는 대화형 탐색/미리보기용. 최종 결과물은 항상 스크립트로 고정해 커밋한다.

## 스타일
- 플랫 셰이딩 로우폴리, 실루엣이 먼저 읽히게 큰 형태 위주. 디테일은 형태가 아닌 색 면으로.
- 텍스처 없음: 팔레트 아틀라스(`palette.png`, 16x16 셀) UV 스냅 또는 버텍스 컬러. 셀셰이딩/외곽선은 Godot 셰이더가 담당.
- 팔레트: 따뜻한 채도 중간 톤. 순수 흑/백 금지(외곽선과 충돌). 원소 색 예약: 불 #E8623A, 번개 #F2D45C, 얼음 #7FD3E6, 바람 #B8E6A8.
- 스케일 1 unit = 1 m. 주인공 키 1.7m. 원점은 바닥 중앙. +Y up은 glTF 익스포터가 변환(-Z forward).
- 변환 적용(Apply All Transforms) 후 내보내기. 노멀 바깥쪽 확인.

## 폴리곤 예산 (삼각형, LOD0)
| 분류 | LOD0 | LOD1 | LOD2/임포스터 |
|---|---|---|---|
| 풀 뭉치 | 30 | — | 셰이더 컬링 |
| 바위 소/대 | 80 / 400 | 50% | 15% |
| 나무 | 600 | 250 | 60 |
| 소품 | 300 | 50% | — |
| 적(일반) | 2,500 | 1,200 | 400 |
| 주인공 | 6,000 | 3,000 | — |
| 보스 | 10,000 | 5,000 | — |
| 건물/퍼즐 시설 외관 | 3,000 | 1,200 | 300 |
LOD1/LOD2 수치는 Godot 임포터 자동 LOD(`meshes/generate_lods`)가 목표로 삼는 참고값. Blender에서는 `_LOD0` 만 내보낸다. 원거리 임포스터/HLOD가 필요할 때만 별도 `_far` 메시를 만든다.

## 콜리전
- 메시 이름 접미사 `-col`(트라이메시) / `-colonly`(보이지 않는 충돌) / `-convcolonly` 로 Godot 임포트 힌트 사용.
- 나무는 줄기만 `-convcolonly` 실린더. 등반 가능한 표면은 단순 박스/컨벡스로.

## 머티리얼 이름 → Godot 매핑
`M_Toon_<Name>` → toon, `M_Foliage_<Name>` → 바람 셰이더, `M_Terrain_<Name>` → 지형 셰이더. 그 외 이름 금지.

## 지형
- 하이트맵이 단일 진실 원천. 메시 삼각형 대각선 패턴은 `TerrainWorld._build_faces` 와 반드시 동일 ((i+j) 짝수 → b-c 대각선).
- 지형 메시는 smooth(공유 정점)로 내보낸다. 각진 면은 셰이더가 화면 미분으로 만든다 (파일 크기 1/3).

## .glb 내보내기 설정
```python
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True,
    export_apply=True, export_yup=True, export_normals=True, export_texcoords=True,
    export_colors=True, export_materials='EXPORT', export_animations=has_anim,
    export_cameras=False, export_lights=False)
```
- 파일명 snake_case: `tree_pine.glb`, `enemy_bramblehound.glb`.
- 애니메이션: 액션 이름 `idle, walk, run, attack_01, hit, die`. NLA 트랙으로 정리.

## 체크리스트
- [ ] 삼각형 수 예산 이하 (스크립트가 출력)
- [ ] 원점/스케일/회전 적용
- [ ] 머티리얼 이름 규칙
- [ ] LOD/콜리전 메시 포함
- [ ] 스크립트 재실행 시 동일 결과
