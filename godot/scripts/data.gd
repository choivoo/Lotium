class_name GameData
## 게임 데이터: 기술 · 적 · 스테이지 · 대사 · 깨달음(업그레이드)

const SKILLS := {
	"slash":  {"n": "청운검격", "c": 0,  "k": "enemy", "r": [1, 1], "d": "인접 적 14 피해 · 기세 +1", "dmg": 14},
	"dash":   {"n": "일섬돌진", "c": 12, "k": "dash",  "r": [2, 4], "d": "직선으로 돌진해 12 피해 · 기세 +1", "dmg": 12},
	"fin":    {"n": "파천일검", "c": 10, "k": "enemy", "r": [1, 1], "mom": true, "d": "18 + 기세×14 피해. 기세 2 이상이면 기절", "dmg": 18},
	"breath": {"n": "운기조식", "c": 0,  "k": "self",  "d": "내력 +25 · 받는 피해 절반 · 반격", "gain": 25},
	"dagger": {"n": "비수",     "c": 0,  "k": "enemy", "r": [1, 4], "d": "원거리 9 피해 · 출혈 3턴", "dmg": 9},
	"acu":    {"n": "점혈수",   "c": 20, "k": "enemy", "r": [1, 2], "d": "기절시켜 공격 예고를 취소"},
	"pill":   {"n": "회춘단",   "c": 20, "k": "ally",  "r": [0, 3], "d": "아군 체력 +35 · 출혈 해제"},
	"rain":   {"n": "만천화우", "c": 18, "k": "area",  "r": [1, 4], "d": "3×3 범위 8 피해 · 출혈", "dmg": 8},
	"palm":   {"n": "철산고",   "c": 0,  "k": "enemy", "r": [1, 1], "d": "인접 12 피해 · 1칸 밀쳐냄 (충돌 +8)", "dmg": 12},
	"iron":   {"n": "호신강기", "c": 0,  "k": "self",  "d": "내력 +15 · 받는 피해 절반 · 반격", "gain": 15},
	"roar":   {"n": "사자후",   "c": 15, "k": "self",  "d": "4칸 안 적들의 공격을 자신에게 돌림"},
}

const HEROES := [
	{"id": "jin", "name": "진무혁", "title": "청운문 마지막 제자 · 검", "hp": 130, "qi": 40, "mqi": 70, "mv": 3, "max_mom": 5, "skills": ["slash", "dash", "fin", "breath"]},
	{"id": "ye", "name": "소예린", "title": "사매 · 암기와 의술", "hp": 92, "qi": 50, "mqi": 70, "mv": 3, "skills": ["dagger", "acu", "pill", "rain"]},
	{"id": "baek", "name": "백진", "title": "대사형 · 철권", "hp": 165, "qi": 30, "mqi": 50, "mv": 2, "skills": ["palm", "iron", "roar"]},
]

const ENEMIES := {
	"blade":  {"name": "칼잡이", "lv": 1, "hp": 50, "dmg": 11, "mv": 3},
	"archer": {"name": "사수", "lv": 1, "hp": 38, "dmg": 10, "mv": 2, "ranged": true},
	"bear":   {"name": "부두목 철곰", "lv": 3, "hp": 140, "dmg": 14, "heavy": 28, "shape": "sweep", "mv": 2, "big": true},
	"wolf":   {"name": "혈랑 살수", "lv": 2, "hp": 60, "dmg": 13, "mv": 4},
	"boss":   {"name": "혈수귀", "lv": 5, "hp": 260, "dmg": 16, "heavy": 32, "shape": "cross", "mv": 3, "big": true, "boss": true},
}

## 대사: [화자 id, 표정, 대사]. 화자 id는 assets/portraits/{id}_{표정}.png 와 연결된다.
const STAGES := [
	{"sub": "청운문 재건 · 제1장", "title": "폐허가 된 산문", "night": false,
	 "heroes": [Vector2i(2, 4), Vector2i(1, 5), Vector2i(2, 2)], "rocks": [Vector2i(4, 1), Vector2i(3, 6), Vector2i(5, 5)],
	 "foes": [["blade", 6, 2], ["blade", 6, 5], ["archer", 7, 3]],
	 "talk": [
		["narr", "", "십 년 전, 혈랑문의 습격으로 청운문은 하룻밤 사이에 무너졌다."],
		["jin", "sad", "…사부님. 결국 돌아왔습니다."],
		["ye", "worried", "사형, 산문 안에서 연기가 나요. 누군가 살고 있어요."],
		["baek", "angry", "흑풍채 놈들이로군. 우리 문파의 터에 산채를 차렸어."],
		["blade", "smirk", "어이, 거지 셋이 길을 잃었나? 여긴 흑풍채 땅이다!"],
		["jin", "determined", "청운문의 이름으로, 이 땅을 되찾겠다."],
	]},
	{"sub": "청운문 재건 · 제2장", "title": "흑풍채 부두목, 철곰", "night": false,
	 "heroes": [Vector2i(1, 3), Vector2i(0, 5), Vector2i(1, 1)], "rocks": [Vector2i(3, 3), Vector2i(4, 6), Vector2i(5, 1), Vector2i(2, 6)],
	 "foes": [["blade", 5, 1], ["bear", 6, 4], ["archer", 7, 6], ["archer", 7, 1]],
	 "talk": [
		["bear", "laugh", "청운문? 그 이름 아직도 기억하는 놈이 있었나! 하하하!"],
		["ye", "shock", "사형… 저 자 허리춤의 패옥, 사부님 것이에요!"],
		["jin", "angry", "그 패옥, 어디서 났느냐."],
		["bear", "smirk", "혈랑문 나리들이 수고비로 주셨지. 궁금하면 도끼에게 물어봐라!"],
		["baek", "determined", "막내야, 저 덩치는 내가 붙잡아 두마."],
	]},
	{"sub": "청운문 재건 · 제3장", "title": "혈랑의 그림자, 혈수귀", "night": true,
	 "heroes": [Vector2i(1, 4), Vector2i(0, 6), Vector2i(1, 2)], "rocks": [Vector2i(3, 1), Vector2i(4, 4), Vector2i(3, 6)],
	 "foes": [["wolf", 5, 1], ["boss", 6, 4], ["wolf", 5, 6], ["archer", 7, 2]],
	 "talk": [
		["boss", "smirk", "흑풍채를 앞세워 산문을 감시하게 한 건 우리다."],
		["jin", "shock", "그 검… 사부님을 벤 검이다."],
		["boss", "laugh", "기억력이 좋구나, 꼬마. 그날 밤 너만 놓쳤지."],
		["ye", "angry", "오늘 밤 놓치는 건 당신 목숨이에요."],
		["jin", "determined", "청운의 검은 꺾이지 않는다. 덤벼라, 혈수귀!"],
	]},
]

const ENDING := [
	["boss", "hurt", "크윽… 혈랑문주께서… 너희를 가만두지 않을 것이다…"],
	["ye", "sad", "사부님의 패옥… 드디어 되찾았어요."],
	["baek", "smile", "현판을 다시 걸자. 오늘부터 청운문은 다시 문을 연다."],
	["jin", "determined", "이건 시작일 뿐이다. 혈랑문주… 반드시 찾아간다."],
	["narr", "", "청운문, 재기(再起). — 전투 프로토타입 끝 —"],
]

const SPEAKER := {"jin": "진무혁", "ye": "소예린", "baek": "백진", "blade": "흑풍채 칼잡이", "bear": "철곰", "boss": "혈수귀", "narr": ""}

const UPGRADES := [
	{"n": "청운심법 2성", "d": "진무혁 최대 내력 +20, 공격력 +15%", "f": "jin_qi"},
	{"n": "경공 · 초상비", "d": "모든 제자 이동력 +1", "f": "move"},
	{"n": "독 묻은 비수", "d": "소예린 공격력 +35%", "f": "ye_atk"},
	{"n": "금강불괴", "d": "모든 제자 최대 체력 +25", "f": "hp"},
	{"n": "기세 극한", "d": "진무혁 기세 상한 +2", "f": "mom"},
	{"n": "대환단", "d": "모든 제자 체력·내력 완전 회복", "f": "heal"},
	{"n": "철포삼", "d": "백진 공격력 +40%, 최대 체력 +30", "f": "baek"},
]
