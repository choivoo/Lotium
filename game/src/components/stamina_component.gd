class_name StaminaComponent
extends Node
## Stamina pool. Draining to zero puts the owner in an "exhausted" state that only clears
## once stamina has fully refilled (forces a recovery beat instead of stutter-sprinting).

signal changed(current: float, maximum: float)
signal depleted
signal recovered

@export var max_stamina: float = 100.0
@export var regen_per_second: float = 32.0
@export var exhausted_regen_per_second: float = 22.0
@export var regen_delay: float = 0.6

var current: float = 100.0
var exhausted: bool = false
var infinite: bool = false  # debug

var _since_use: float = 999.0


func _ready() -> void:
	current = max_stamina


func can_use() -> bool:
	return infinite or (not exhausted and current > 0.0)


## Drains `amount`; returns true if stamina remained to pay for it.
func drain(amount: float) -> bool:
	if infinite:
		return true
	if exhausted:
		return false
	_since_use = 0.0
	current = maxf(current - amount, 0.0)
	changed.emit(current, max_stamina)
	if current <= 0.0:
		exhausted = true
		depleted.emit()
		return false
	return true


func tick(delta: float) -> void:
	_since_use += delta
	if current >= max_stamina or _since_use < regen_delay:
		return
	var rate: float = exhausted_regen_per_second if exhausted else regen_per_second
	current = minf(current + rate * delta, max_stamina)
	changed.emit(current, max_stamina)
	if exhausted and current >= max_stamina:
		exhausted = false
		recovered.emit()


func ratio() -> float:
	return current / max_stamina


func save_data() -> Dictionary:
	return {"max": max_stamina, "current": current}


func load_data(d: Dictionary) -> void:
	max_stamina = float(d.get("max", max_stamina))
	current = float(d.get("current", max_stamina))
	exhausted = false
