# ANIMA: 잃어버린 개척지 (The Lost Frontier) v1.0

한국어 우선 · 오리지널 애니풍 3인칭 오픈월드 크리처 수집 액션 RPG — **수직 슬라이스(1장)**.

- 웹 플레이 / 다운로드: https://anima-lost-frontier.netlify.app (다운로드: `/downloads/`)
- 엔진: **Godot 4.4.1 (GDScript, GL Compatibility 렌더러)** — 실행 환경에 Unreal Engine/Blender가 없어 대체.
- 플랫폼: Web, Windows x64 (.exe), Android ARM64 (.apk, 터치 조작)

## 구성
```
game/            Godot 프로젝트
  scripts/       db(데이터) game(상태·세이브·퀘스트) combat(피해식) unit/player/creature/boss world hud main sfx models
  i18n/          strings.csv (ko / en)
  tests/         run_tests(단위 149개) smoke(1장 통합 24단계) shot(렌더 확인)
  fonts/         Pretendard (SIL OFL 1.1)
  assets/        키아트·아이콘 (Codex 이미지 생성, 오리지널)
art/             원본 아트
scripts/build.sh 테스트 + 3개 플랫폼 내보내기
DEVELOPMENT_STATE.md 개발 상태 (재개용)
```

## 조작 (PC)
WASD 이동 · 마우스 시점 · Space 점프(공중 재입력=활공) · Shift 질주 · Ctrl/C 구르기 · 좌클릭 콤보 · 우클릭 길게=차지 강공격 · F 패링 · T/휠클릭 고정 · E 상호작용 · Q 동료 기술 · R 변신 · 1~3 동료 교체 · Tab 파티·도감 · I 가방·제작 · M 지도 · Esc 메뉴 · F5 빠른 저장 · F3 디버그. 게임패드 지원.

## 테스트
```
cd game
godot --headless res://tests/tests.tscn   # TESTS: 149 passed
godot --headless res://tests/smoke.tscn   # SMOKE: 24 steps, 0 failed
```
