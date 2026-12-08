@tool
class_name SequenceWait
extends Resource
## Sync wait: pause the sequence until a condition, with fail → goto or abort.

enum WaitKind {
	SIGNAL,
	METHOD,
	NODE_IN_RANGE,
	TIMEOUT,
}

enum FailAction {
	ABORT,
	GOTO,
}

@export var wait_kind: WaitKind = WaitKind.TIMEOUT
@export var timeout_sec: float = 5.0
## Binding slot or absolute NodePath for the emitter / target node.
@export var target_slot: StringName = &""
@export var target_path: NodePath = NodePath()
@export var signal_name: StringName = &""
@export var method_name: StringName = &""
## For NODE_IN_RANGE: other node slot/path and distance.
@export var other_slot: StringName = &""
@export var other_path: NodePath = NodePath()
@export var range_distance: float = 1.0
@export var fail_action: FailAction = FailAction.ABORT
@export var fail_goto_marker_id: StringName = &""
