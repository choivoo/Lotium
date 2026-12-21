---
name: godot-conventions
description: Lotium 프로젝트의 Godot 4 폴더 구조, 네이밍 규칙, GDScript 스타일, 씬 구성 원칙. GDScript/씬/리소스를 만들거나 고칠 때 항상 먼저 읽는다.
---
# Godot Conventions (Lotium)

## 폴더 구조 (game/ 가 Godot 프로젝트 루트)
```
game/
  project.godot
  addons/                 # 서드파티 플러그인만
  assets/                 # 임포트된 원본 (.glb, .png, .ogg) — 코드 없음
    models/<category>/    # environment, characters, props, weapons
    textures/ audio/{sfx,music,ambience}/ fonts/
  shaders/                # toon.gdshader, outline.gdshader, grass_wind.gdshader
  src/
    autoload/             # 전역 싱글턴: GameState, SaveManager, EventBus, TimeOfDay, Weather, DebugTools
    components/           # 재사용 노드 컴포넌트: health, hitbox, hurtbox, element_receiver, interactable, state_machine
    player/               # player.tscn + states/
    abilities/            # ability_base.gd + 능력별 폴더
    enemies/<enemy_name>/ # 씬 + AI 상태
    world/                # chunk_streamer, terrain, lod, weather fx
    puzzles/              # 퍼즐 시설(Vault) 공용 장치 + vaults/<vault_id>/
    items/                # ItemData 리소스 스크립트, inventory, cooking
    ui/                   # hud, menus, inventory_ui
  data/                   # .tres 데이터: items/, recipes/, enemies/, abilities/
  levels/                 # 최상위 씬: main.tscn, test/ (테스트 씬)
  tests/                  # GUT/헤드리스 테스트 스크립트
```

## 네이밍
| 대상 | 규칙 | 예 |
|---|---|---|
| 파일/폴더 | snake_case | `stamina_component.gd`, `player.tscn` |
| class_name | PascalCase | `class_name StaminaComponent` |
| 함수/변수 | snake_case, private은 `_` 접두 | `_apply_drain()` |
| 상수/enum 값 | SCREAMING_SNAKE | `MAX_STAMINA`, `Element.FIRE` |
| 시그널 | 과거형 동사 | `damaged`, `stamina_depleted` |
| 노드 이름 | PascalCase | `HurtBox`, `CameraRig` |
| 입력 액션 | snake_case 동사 | `jump`, `glide`, `ability_primary` |
| 그룹 | snake_case 복수 | `enemies`, `flammables`, `conductors` |

## GDScript 스타일
- 정적 타입 필수: `var speed: float = 6.0`, `func f(x: int) -> void:`. 추론은 `:=` 로만.
- 프로젝트 설정에서 `untyped_declaration` 경고를 Error로.
- 순서: `class_name` → `extends` → 시그널 → enum → const → `@export` → public var → private var → `@onready` → 내장 콜백 → public → private.
- 튜닝 값은 `@export` 또는 Resource(.tres)로 — 매직넘버 금지.
- 노드 참조는 `@onready var x: T = $Path` 또는 `%UniqueName`. `get_node` 문자열 남발 금지.
- 통신: 아래로는 메서드 호출, 위로는 시그널, 멀리는 `EventBus`. 형제끼리 직접 참조 금지.
- 물리 로직은 `_physics_process`, 시각/카메라 보간은 `_process`.
- 들여쓰기 탭, 한 줄 100자.

## 씬 구성 원칙
- 한 씬 = 한 책임. 기능은 컴포넌트 자식 노드로 조합(상속보다 합성).
- 컴포넌트는 부모 타입을 가정하지 않고 `@export` 로 의존성을 주입받는다.
- 상호작용은 `Interactable` 컴포넌트, 원소 반응은 `ElementReceiver` 컴포넌트, 데미지는 `HitBox`→`HurtBox`→`Health`.
- 상태 머신: `StateMachine` 노드 + `State` 자식 노드들(`enter/exit/physics_update/handle_input`).
- 세이브 대상 노드는 `persistent` 그룹 + `save_data() -> Dictionary` / `load_data(d: Dictionary)` 구현, 고유 `persist_id`.
- 모든 시스템은 `DebugTools` 에 토글/커맨드를 등록한다 (텔레포트, 무적, 시간 배율).

## 물리 레이어 (고정)
1 world, 2 player, 3 enemy, 4 hitbox, 5 hurtbox, 6 interactable, 7 climbable, 8 water, 9 projectile, 10 element_field

## 렌더링 함정 (실제로 겪은 것)
- `hint_screen_texture` 를 쓰는 머티리얼은 자동으로 투명 패스 끝에 그려진다 → 전체 화면 패스에 쓰면 물/VFX가 사라짐.
- depth 텍스처를 읽는 투명 셰이더에 `depth_draw_always` 금지.
- `--headless` 는 더미 렌더러: 셰이더 전역 uniform 없음, 메시 데이터 없음. 임포트/스크린샷은 `tools/godot_env.sh`(Vulkan lavapipe) 사용. 메시 데이터 검증은 GLTFDocument → ImporterMesh 로.
- `Vector2.UP` 은 (0, -1) (화면 위). 월드 '위' 의미로 쓰지 말 것.
