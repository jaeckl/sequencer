extends Node2D
## Tiny demo: PackedScene animation clips + timeout wait + sequence triggers.

@onready var _player: SequencePlayer = $SequencePlayer
@onready var _status: Label = $Status
@onready var _actor: ColorRect = $Actor


func _ready() -> void:
	var seq: SequenceResource = null
	if ResourceLoader.exists("res://demo/sample_sequence.tres"):
		seq = load("res://demo/sample_sequence.tres") as SequenceResource
	if seq == null:
		seq = SampleSequenceFactory.build()
		var err := ResourceSaver.save(seq, "res://demo/sample_sequence.tres")
		if err != OK:
			push_warning("Could not save sample_sequence.tres: %s" % err)
	_player.sequence = seq
	_player.trigger_fired.connect(_on_trigger)
	_player.wait_started.connect(func(_w): _status.text = "Wait…")
	_player.wait_finished.connect(func(_w): _status.text = "Wait done")
	_player.finished.connect(func(): _status.text = "Finished")
	_player.aborted.connect(func(r): _status.text = "Aborted: %s" % r)
	_actor.beat.connect(func(): _status.text = "Beat signal")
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
