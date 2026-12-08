class_name SampleSequenceFactory
extends RefCounted
## Builds the demo SequenceResource: one PackedScene animation track + waits/triggers.
## V1 UX: tracks are scene-root rows (header = root icon + name), not Signals/legacy kinds.


static func build() -> SequenceResource:
	var seq := SequenceResource.new()
	seq.title = "Demo Pulse"
	seq.duration = 6.0

	var anim_binding := SequenceBinding.new()
	anim_binding.slot_name = &"anim"
	anim_binding.default_path = NodePath("Actor/AnimationPlayer")
	anim_binding.required = true
	seq.bindings.append(anim_binding)

	var actor_binding := SequenceBinding.new()
	actor_binding.slot_name = &"actor"
	actor_binding.default_path = NodePath("Actor")
	actor_binding.required = false
	seq.bindings.append(actor_binding)

	var status_binding := SequenceBinding.new()
	status_binding.slot_name = &"hud"
	status_binding.default_path = NodePath("Status")
	status_binding.required = false
	seq.bindings.append(status_binding)

	var source: PackedScene = null
	if ResourceLoader.exists("res://demo/anim_source.tscn"):
		source = load("res://demo/anim_source.tscn") as PackedScene

	var anim_track := SequenceTrack.new()
	# Header chrome derives from PackedScene root; keep name in sync.
	anim_track.name = "Actor"
	anim_track.kind = SequenceTrack.Kind.ANIMATION

	var clip_a := SequenceClip.new()
	clip_a.id = &"pulse_in"
	clip_a.start = 0.0
	clip_a.length = 1.5
	clip_a.rate = 1.0
	clip_a.binding_slot = &"anim"
	clip_a.animation_name = &"pulse"
	clip_a.target_path = NodePath("AnimationPlayer")
	clip_a.packed_scene = source

	var wait := SequenceWait.new()
	wait.wait_kind = SequenceWait.WaitKind.TIMEOUT
	wait.timeout_sec = 0.75
	clip_a.wait = wait

	var enter_trigger := SequenceTrigger.new()
	enter_trigger.fire_when = SequenceTrigger.FireWhen.CLIP_ENTER
	enter_trigger.action_kind = SequenceTrigger.ActionKind.CALL_METHOD
	enter_trigger.target_slot = &"hud"
	enter_trigger.method_name = &"set_text"
	enter_trigger.argument = "Waiting…"
	clip_a.triggers.append(enter_trigger)

	var exit_trigger := SequenceTrigger.new()
	exit_trigger.fire_when = SequenceTrigger.FireWhen.CLIP_EXIT
	exit_trigger.action_kind = SequenceTrigger.ActionKind.CALL_METHOD
	exit_trigger.target_slot = &"hud"
	exit_trigger.method_name = &"set_text"
	exit_trigger.argument = "Pulse out"
	clip_a.triggers.append(exit_trigger)

	anim_track.clips.append(clip_a)

	var clip_b := SequenceClip.new()
	clip_b.id = &"pulse_out"
	clip_b.start = 2.5
	clip_b.length = 1.5
	clip_b.binding_slot = &"anim"
	clip_b.animation_name = &"pulse_out"
	clip_b.target_path = NodePath("AnimationPlayer")
	clip_b.packed_scene = source
	anim_track.clips.append(clip_b)

	seq.tracks.append(anim_track)

	var mark_mid := SequenceMarker.new()
	mark_mid.id = &"after_wait"
	mark_mid.time = 2.4
	mark_mid.label = "after wait"
	seq.markers.append(mark_mid)

	var mark_end := SequenceMarker.new()
	mark_end.id = &"end_beat"
	mark_end.time = 5.5
	mark_end.label = "end"
	seq.markers.append(mark_end)

	# Beat lives as a sequence-level trigger (not a legacy Signals track).
	var beat_trigger := SequenceTrigger.new()
	beat_trigger.fire_when = SequenceTrigger.FireWhen.AT_TIME
	beat_trigger.time = 4.5
	beat_trigger.action_kind = SequenceTrigger.ActionKind.EMIT_SIGNAL
	beat_trigger.target_slot = &"actor"
	beat_trigger.signal_name = &"beat"
	seq.triggers.append(beat_trigger)

	var time_trigger := SequenceTrigger.new()
	time_trigger.fire_when = SequenceTrigger.FireWhen.AT_TIME
	time_trigger.time = 5.0
	time_trigger.action_kind = SequenceTrigger.ActionKind.CALL_METHOD
	time_trigger.target_slot = &"hud"
	time_trigger.method_name = &"set_text"
	time_trigger.argument = "Finale"
	seq.triggers.append(time_trigger)

	return seq
