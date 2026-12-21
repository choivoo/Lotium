class_name HealthComponent
extends Node
## Hit points in quarter-hearts. Short invulnerability after a hit prevents multi-hit spam.

signal changed(hp: int, max_hp: int)
signal damaged(info: DamageInfo, hp: int)
signal healed(amount: int, hp: int)
signal died(info: DamageInfo)

@export var max_hp: int = 12
@export var invulnerability_time: float = 0.6

var hp: int = 12
var invulnerable: bool = false  # debug god mode / cutscenes

var _invuln_timer: float = 0.0


func _ready() -> void:
	hp = max_hp


func _physics_process(delta: float) -> void:
	_invuln_timer = maxf(_invuln_timer - delta, 0.0)


func is_dead() -> bool:
	return hp <= 0


## Returns true if the hit landed.
func apply_damage(info: DamageInfo) -> bool:
	if is_dead() or invulnerable or info.amount <= 0:
		return false
	if _invuln_timer > 0.0 and info.kind != DamageInfo.Kind.DROWN:
		return false
	hp = maxi(hp - info.amount, 0)
	_invuln_timer = invulnerability_time
	damaged.emit(info, hp)
	changed.emit(hp, max_hp)
	if hp == 0:
		died.emit(info)
	return true


func heal(amount: int) -> void:
	if amount <= 0 or is_dead():
		return
	var before: int = hp
	hp = mini(hp + amount, max_hp)
	if hp != before:
		healed.emit(hp - before, hp)
		changed.emit(hp, max_hp)


func revive_full() -> void:
	hp = max_hp
	_invuln_timer = invulnerability_time
	changed.emit(hp, max_hp)


func save_data() -> Dictionary:
	return {"max": max_hp, "hp": hp}


func load_data(d: Dictionary) -> void:
	max_hp = int(d.get("max", max_hp))
	hp = clampi(int(d.get("hp", max_hp)), 1, max_hp)
	changed.emit(hp, max_hp)
