@tool
class_name SequenceSyncPoint
extends Resource
## Explicit sync barrier: pause a waiter clock until another clock/track reaches a time.

enum Mode {
	WAIT_CLOCK,
	WAIT_TRACK_TIME,
	WAIT_EVENT,
}

@export var id: StringName = &""
## Master-time when this sync arms (layout domain).
@export var arm_time: float = 0.0
## Clock that pauses while waiting.
@export var waiter_clock_id: StringName = &"master"
@export var mode: Mode = Mode.WAIT_TRACK_TIME
## WAIT_CLOCK: wait until this clock's time ≥ target_time.
@export var target_clock_id: StringName = &"master"
## WAIT_TRACK_TIME: wait until this track's effective clock ≥ target_time.
@export var target_track_name: String = ""
@export var target_time: float = 0.0
## WAIT_EVENT: reuse SequenceWait condition.
@export var event: SequenceWait


func mode_name() -> String:
	match mode:
		Mode.WAIT_CLOCK:
			return "wait_clock"
		Mode.WAIT_TRACK_TIME:
			return "wait_track_time"
		Mode.WAIT_EVENT:
			return "wait_event"
	return "wait_track_time"


func tooltip_text() -> String:
	match mode:
		Mode.WAIT_CLOCK:
			return "Waiting: clock %s ≥ %.2fs" % [String(target_clock_id), target_time]
		Mode.WAIT_TRACK_TIME:
			return "Waiting: track %s ≥ %.2fs" % [target_track_name, target_time]
		Mode.WAIT_EVENT:
			return "Waiting: event"
	return "Waiting"
