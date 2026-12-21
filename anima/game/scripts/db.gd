class_name DBc
extends Node
## 데이터 정의 (크리처·원소·퀘스트·아이템). 런타임 인스턴스와 분리된 정적 데이터.

const SAVE_VERSION := 2
const ELEMENTS := ["flame", "tide", "gale", "stone", "bloom", "astral"]

## 공격 원소 -> 방어 원소 배율. 없는 조합은 1.0
const CHART := {
	"flame": {"bloom": 1.5, "tide": 0.75, "stone": 0.9},
	"tide": {"flame": 1.5, "stone": 1.25, "bloom": 0.75},
	"gale": {"bloom": 1.25, "stone": 0.75, "flame": 1.1},
	"stone": {"flame": 1.25, "gale": 1.25, "tide": 0.8},
	"bloom": {"tide": 1.5, "stone": 1.25, "flame": 0.75},
	"astral": {"astral": 1.25, "tide": 1.2},
}

const ELEMENT_COLOR := {
	"flame": Color(1.0, 0.45, 0.2), "tide": Color(0.3, 0.6, 1.0), "gale": Color(0.6, 1.0, 0.8),
	"stone": Color(0.75, 0.6, 0.4), "bloom": Color(0.55, 0.95, 0.4), "astral": Color(0.8, 0.55, 1.0),
}

## 원소 반응 (먼저 걸린 상태, 들어온 원소) -> 반응
const REACTIONS := {
	"burn+gale": {"name": "R_FIRESTORM", "mult": 1.6},
	"burn+tide": {"name": "R_STEAM", "mult": 1.4},
	"soak+astral": {"name": "R_SURGE", "mult": 1.8},
	"root+flame": {"name": "R_WILDFIRE", "mult": 1.7},
}

## 크리처 종 정의
const CREATURES := {
	"somi": {"name": "CR_SOMI", "desc": "CR_SOMI_D", "element": "bloom", "rarity": "common", "habitat": "H_MEADOW",
		"hp": 70, "atk": 8, "def": 6, "spd": 5.5, "personality": "P_TIMID", "bond": "feed",
		"skill": "heal", "form": {"speed": 7.0, "jump": 11.0, "hp": 90, "atk": 10, "style": "support"},
		"evolve": {"to": "somi_bloom", "level": 4}},
	"somi_bloom": {"name": "CR_SOMIB", "desc": "CR_SOMIB_D", "element": "bloom", "rarity": "uncommon", "habitat": "H_MEADOW",
		"hp": 110, "atk": 12, "def": 9, "spd": 6.0, "personality": "P_TIMID", "bond": "feed",
		"skill": "heal", "form": {"speed": 7.5, "jump": 12.0, "hp": 130, "atk": 14, "style": "support"}},
	"bulkkori": {"name": "CR_BUL", "desc": "CR_BUL_D", "element": "flame", "rarity": "rare", "habitat": "H_FOREST",
		"hp": 120, "atk": 14, "def": 7, "spd": 7.5, "personality": "P_BRAVE", "bond": "duel",
		"skill": "firebite", "form": {"speed": 12.0, "jump": 9.0, "hp": 110, "atk": 20, "style": "melee"}},
	"baramgit": {"name": "CR_BAR", "desc": "CR_BAR_D", "element": "gale", "rarity": "epic", "habitat": "H_CLIFF",
		"hp": 80, "atk": 11, "def": 5, "spd": 9.0, "personality": "P_CURIOUS", "bond": "reach",
		"skill": "gust", "form": {"speed": 10.0, "jump": 8.0, "hp": 80, "atk": 13, "style": "flight"}},
	"thornling": {"name": "EN_THORN", "desc": "EN_THORN_D", "element": "stone", "rarity": "common", "habitat": "H_FOREST",
		"hp": 60, "atk": 9, "def": 6, "spd": 4.5, "personality": "P_CORRUPT", "enemy": "melee"},
	"spitter": {"name": "EN_SPIT", "desc": "EN_SPIT_D", "element": "tide", "rarity": "uncommon", "habitat": "H_RUINS",
		"hp": 50, "atk": 8, "def": 4, "spd": 3.5, "personality": "P_CORRUPT", "enemy": "ranged"},
	"brute": {"name": "EN_BRUTE", "desc": "EN_BRUTE_D", "element": "stone", "rarity": "rare", "habitat": "H_RUINS",
		"hp": 140, "atk": 16, "def": 14, "spd": 3.0, "personality": "P_CORRUPT", "enemy": "heavy"},
	"hollow": {"name": "EN_HOLLOW", "desc": "EN_HOLLOW_D", "element": "astral", "rarity": "legendary", "habitat": "H_RUINS",
		"hp": 900, "atk": 18, "def": 10, "spd": 4.0, "personality": "P_CORRUPT", "enemy": "boss"},
}
const BONDABLE := ["somi", "bulkkori", "baramgit"]

## 상태 이상: 지속(초), 중첩 최대, 틱 피해 비율
const STATUS := {
	"burn": {"dur": 4.0, "stack": 3, "tick": 0.03},
	"soak": {"dur": 5.0, "stack": 1, "tick": 0.0},
	"root": {"dur": 2.5, "stack": 1, "tick": 0.0},
	"slow": {"dur": 3.0, "stack": 1, "tick": 0.0},
	"regen": {"dur": 5.0, "stack": 1, "tick": -0.03},
	"shield": {"dur": 6.0, "stack": 1, "tick": 0.0},
}
const ELEMENT_STATUS := {"flame": "burn", "tide": "soak", "bloom": "root", "gale": "", "stone": "", "astral": ""}

## 퀘스트 (1장 메인 + 사이드). type: talk/reach/bond/defeat/collect/puzzle/boss
const QUESTS := [
	{"id": "m1", "main": true, "type": "talk", "target": "rina", "count": 1},
	{"id": "m2", "main": true, "type": "reach", "target": "meadow", "count": 1},
	{"id": "m3", "main": true, "type": "bond", "target": "somi", "count": 1},
	{"id": "m4", "main": true, "type": "defeat", "target": "thornling", "count": 3},
	{"id": "m5", "main": true, "type": "bond", "target": "bulkkori", "count": 1},
	{"id": "m6", "main": true, "type": "reach", "target": "ruins", "count": 1},
	{"id": "m7", "main": true, "type": "puzzle", "target": "braziers", "count": 2},
	{"id": "m8", "main": true, "type": "boss", "target": "hollow", "count": 1},
	{"id": "m9", "main": true, "type": "talk", "target": "rina", "count": 1},
	{"id": "s1", "main": false, "type": "collect", "target": "berry", "count": 6},
	{"id": "s2", "main": false, "type": "bond", "target": "baramgit", "count": 1},
	{"id": "s3", "main": false, "type": "reach", "target": "lake", "count": 1},
]

const ITEMS := {
	"berry": {"name": "IT_BERRY", "desc": "IT_BERRY_D", "cat": "food", "price": 5},
	"crystal": {"name": "IT_CRYSTAL", "desc": "IT_CRYSTAL_D", "cat": "material", "price": 20},
	"herb": {"name": "IT_HERB", "desc": "IT_HERB_D", "cat": "material", "price": 4},
	"potion": {"name": "IT_POTION", "desc": "IT_POTION_D", "cat": "consumable", "price": 25},
	"charm": {"name": "IT_CHARM", "desc": "IT_CHARM_D", "cat": "equip", "price": 80, "atk": 4},
}
const RECIPES := [
	{"out": "potion", "in": {"herb": 2, "berry": 1}},
	{"out": "charm", "in": {"crystal": 3, "herb": 2}},
]

## 지점 (월드 좌표 x,z)
const PLACES := {
	"havenfall": Vector2(0, 0), "meadow": Vector2(55, 35), "forest": Vector2(-45, 45),
	"ruins": Vector2(-70, -65), "cliff": Vector2(75, -70), "lake": Vector2(40, -25),
}
const FAST_TRAVEL := ["havenfall", "meadow", "ruins"]

static func elem_mult(att: String, dfn: String) -> float:
	return float(CHART.get(att, {}).get(dfn, 1.0))

static func quest(id: String) -> Dictionary:
	for q in QUESTS:
		if q.id == id:
			return q
	return {}
