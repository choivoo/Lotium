class_name State
extends Node
## Base state. Override what you need; transition with `transition_to(&"Name")`.

var machine: StateMachine
var actor: Node


func enter(_previous: StringName, _msg: Dictionary) -> void:
	pass


func exit(_next: StringName) -> void:
	pass


func physics_update(_delta: float) -> void:
	pass


func update(_delta: float) -> void:
	pass


func handle_input(_event: InputEvent) -> void:
	pass


func transition_to(state_name: StringName, msg: Dictionary = {}) -> void:
	machine.transition_to(state_name, msg)
