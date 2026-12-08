@tool
class_name SequenceWait
extends Resource
## Sync wait: pause a scoped clock until a condition, with fail → goto / abort / continue.

enum WaitKind {
	SIGNAL,
	METHOD,
	NODE_IN_RANGE,
	TIMEOUT,
}

enum FailAction {
	ABORT,
	GOTO,
	CONTINUE,
}

enum Scope {
	## Pause master clock (and clocks with pause_with_master). Today's default.
	MASTER,
	## Pause only the waiting track's clock; other clocks keep running.
	TRACK,
}

@export var wait_kind: WaitKind = WaitKind.TIMEOUT
@export var scope: Scope = Scope.MASTER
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
