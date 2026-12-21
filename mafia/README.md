# 마피아: 밤의 도시 v2.0

온라인 멀티플레이 마피아 게임. https://mafia-night-city.netlify.app

## 구조
- `web/` — 정적 클라이언트 (Netlify). 1.5초 폴링으로 서버와 동기화.
- `server/` — Supabase Edge Function `mafia` (서버 권한형). 방 상태는 `mafia_rooms`(JSON + 낙관적 잠금), 채팅/공지는 `mafia_msgs`.
- 모든 요청 시 서버가 타이머·AI 행동을 진행시키므로 **방장이 나가도 방과 게임이 유지**됩니다.

## 주요 기능
- 직업 20종, 최소 5인(부족하면 AI 자동 충원), 최대 20인
- 끊긴 플레이어는 AI가 대신 플레이, 방장 자동 위임
- 직업 정보는 서버만 보유(치트 불가), 공개 방 목록, 관전, 유언, 종료 후 전체 직업/기록 공개, 빠른 모드, 강퇴
- 밤 행동 → 아침 공지 → 토론 → 투표 → 최후의 변론 → 찬반 투표

## API (POST JSON)
list, create, join, sync, leave, chat, will, start, bots, kick, lobby, settings, act, vote, jury, skip
