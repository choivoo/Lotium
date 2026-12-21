class_name TestCase
extends Node
## Minimal async test base. Each `test_*` method may `await`. A fresh world is built per test.

var failures: PackedStringArray = []
var world: Node3D


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


func check_near(actual: float, expected: float, tolerance: float, msg: String) -> void:
	if absf(actual - expected) > tolerance:
		failures.append("%s: expected %.3f ± %.3f, got %.3f" % [msg, expected, tolerance, actual])


func physics_frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func seconds(t: float) -> void:
	await physics_frames(int(ceil(t * Engine.physics_ticks_per_second)))


func release_all_actions() -> void:
	for action: StringName in InputMap.get_actions():
		Input.action_release(action)
