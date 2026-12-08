class_name SampleSequenceFactory
extends RefCounted
## Builds the demo SequenceResource: Actor anim + Wait clip + Independent audio bed.
## v1.1 story: audio bed keeps its own clock while actor/master waits.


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
	anim_track.layer_mode = SequenceTrack.LayerMode.PARALLEL

	var clip_a := SequenceClip.new()
	clip_a.id = &"pulse_in"
	clip_a.clip_kind = &"animation"
	clip_a.start = 0.0
	clip_a.length = 1.5
	clip_a.rate = 1.0
	clip_a.binding_slot = &"anim"
	clip_a.animation_name = &"pulse"
	clip_a.target_path = NodePath("AnimationPlayer")
	clip_a.packed_scene = source

	var enter_trigger := SequenceTrigger.new()
	enter_trigger.fire_when = SequenceTrigger.FireWhen.CLIP_ENTER
	enter_trigger.action_kind = SequenceTrigger.ActionKind.CALL_METHOD
	enter_trigger.target_slot = &"hud"
	enter_trigger.method_name = &"set_text"
	enter_trigger.argument = "Pulse in"
	clip_a.triggers.append(enter_trigger)
	anim_track.clips.append(clip_a)

	# Visible Wait clip (MASTER scope) — Independent audio keeps rolling.
	var wait_clip := SequenceClip.new()
	wait_clip.id = &"gate_wait"
	wait_clip.clip_kind = &"wait"
	wait_clip.start = 1.5
	wait_clip.length = 0.9
	var wait := SequenceWait.new()
	wait.wait_kind = SequenceWait.WaitKind.TIMEOUT
	wait.timeout_sec = 0.75
	wait.scope = SequenceWait.Scope.MASTER
	wait_clip.wait = wait
	var wait_enter := SequenceTrigger.new()
	wait_enter.fire_when = SequenceTrigger.FireWhen.CLIP_ENTER
	wait_enter.action_kind = SequenceTrigger.ActionKind.CALL_METHOD
	wait_enter.target_slot = &"hud"
	wait_enter.method_name = &"set_text"
	wait_enter.argument = "Waiting…"
	wait_clip.triggers.append(wait_enter)
	var wait_exit := SequenceTrigger.new()
	wait_exit.fire_when = SequenceTrigger.FireWhen.CLIP_EXIT
	wait_exit.action_kind = SequenceTrigger.ActionKind.CALL_METHOD
	wait_exit.target_slot = &"hud"
	wait_exit.method_name = &"set_text"
	wait_exit.argument = "Wait done"
	wait_clip.triggers.append(wait_exit)
	anim_track.clips.append(wait_clip)

	var clip_b := SequenceClip.new()
	clip_b.id = &"pulse_out"
	clip_b.clip_kind = &"animation"
	clip_b.start = 2.5
	clip_b.length = 1.5
	clip_b.binding_slot = &"anim"
	clip_b.animation_name = &"pulse_out"
	clip_b.target_path = NodePath("AnimationPlayer")
	clip_b.packed_scene = source
	anim_track.clips.append(clip_b)

	seq.tracks.append(anim_track)

	# Independent audio bed — own clock, does not pause with master Wait.
	var audio_track := SequenceTrack.new()
	audio_track.name = "AudioBed"
	audio_track.kind = SequenceTrack.Kind.AUDIO
	audio_track.layer_mode = SequenceTrack.LayerMode.INDEPENDENT
	var audio_clip := SequenceClip.new()
	audio_clip.id = &"bed"
	audio_clip.clip_kind = &"audio"
	audio_clip.start = 0.0
	audio_clip.length = 6.0
	# No stream in demo — chrome + Independent clock still exercise the lane.
	audio_track.clips.append(audio_clip)
	seq.tracks.append(audio_track)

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
