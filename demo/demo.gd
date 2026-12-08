extends Node2D
## Tiny demo: PackedScene anim + Wait clip + Independent audio bed (v1.1 clocks).

@onready var _player: SequencePlayer = $SequencePlayer
@onready var _status: Label = $Status
@onready var _actor: ColorRect = $Actor
@onready var _hint: Label = $Hint


func _ready() -> void:
	# Always rebuild sample so factory stays source of truth for demo chrome.
	var seq := SampleSequenceFactory.build()
	var err := ResourceSaver.save(seq, "res://demo/sample_sequence.tres")
	if err != OK:
		push_warning("Could not save sample_sequence.tres: %s" % err)
	_player.sequence = seq
	_player.trigger_fired.connect(_on_trigger)
	_player.wait_started.connect(func(_w): _status.text = "Wait… (audio clock free)")
	_player.wait_finished.connect(func(_w): _status.text = "Wait done")
	_player.finished.connect(func(skipped): _status.text = "Skipped" if skipped else "Finished")
	_player.aborted.connect(func(r): _status.text = "Aborted: %s" % r)
	_actor.beat.connect(func(): _status.text = "Beat signal")
	if _hint:
		_hint.text = "Enter = replay · Esc = stop · Tab = skip · special clips on FX lane"
	_status.text = "Playing demo sequence"
	_player.play()


func _on_trigger(tr: SequenceTrigger) -> void:
	print("trigger: ", tr.method_name, " ", tr.argument)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		_player.stop()
		_player.play(0.0)
	elif event.is_action_pressed("ui_cancel"):
		_player.stop()
	elif event.is_action_pressed("ui_focus_next"):
		_player.request_skip()
