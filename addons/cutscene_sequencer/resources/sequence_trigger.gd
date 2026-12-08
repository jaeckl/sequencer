@tool
class_name SequenceTrigger
extends Resource
## Fire a named signal, method call, or bus event at a time or clip edge.

enum FireWhen {
	AT_TIME,
	CLIP_ENTER,
	CLIP_EXIT,
}

enum ActionKind {
	EMIT_SIGNAL,
	CALL_METHOD,
	BUS_EVENT,
}

@export var fire_when: FireWhen = FireWhen.AT_TIME
@export var time: float = 0.0
## Optional clip id this trigger is bound to (CLIP_ENTER / CLIP_EXIT).
@export var clip_id: StringName = &""
@export var action_kind: ActionKind = ActionKind.EMIT_SIGNAL
@export var target_slot: StringName = &""
@export var target_path: NodePath = NodePath()
@export var signal_name: StringName = &""
@export var method_name: StringName = &""
@export var bus_event_name: StringName = &""
@export var argument: String = ""
