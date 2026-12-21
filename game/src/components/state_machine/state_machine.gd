class_name StateMachine
extends Node
## Generic finite state machine. Child `State` nodes are the states (node name = state id).
## The owning actor calls `start(actor)` in its _ready and drives `physics_update` itself,
## so update order relative to the actor's own logic stays explicit.

signal state_changed(from: StringName, to: StringName)

@export var initial_state: State

var current: State
var previous_name: StringName = &""
var time_in_state: float = 0.0

var _states: Dictionary = {}


func start(actor: Node) -> void:
	for child: Node in get_children():
		if child is State:
			var s: State = child as State
			s.machine = self
			s.actor = actor
			_states[StringName(s.name)] = s
	assert(initial_state != null, "StateMachine '%s' has no initial_state" % get_path())
	current = initial_state
	current.enter(&"", {})


func transition_to(state_name: StringName, msg: Dictionary = {}) -> void:
	var next: State = _states.get(state_name) as State
	if next == null:
		push_error("StateMachine: unknown state '%s'" % state_name)
		return
	var from: StringName = StringName(current.name)
	current.exit(state_name)
	previous_name = from
	current = next
	time_in_state = 0.0
	current.enter(from, msg)
	state_changed.emit(from, state_name)


func physics_update(delta: float) -> void:
	time_in_state += delta
	current.physics_update(delta)


func update(delta: float) -> void:
	current.update(delta)


func handle_input(event: InputEvent) -> void:
	current.handle_input(event)


func current_name() -> StringName:
	return StringName(current.name) if current else &""
