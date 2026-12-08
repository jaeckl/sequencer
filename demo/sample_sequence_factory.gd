class_name SampleSequenceFactory
extends RefCounted
## Builds the demo SequenceResource in code (also used to write sample_sequence.tres).


static func build() -> SequenceResource:
	var seq := SequenceResource.new()
	seq.title = "Demo Pulse"
	seq.duration = 6.0

	var binding := SequenceBinding.new()
	binding.slot_name = &"actor"
	binding.default_path = NodePath("Actor")
	binding.required = true
	seq.bindings.append(binding)

	var status_binding := SequenceBinding.new()
	status_binding.slot_name = &"hud"
	status_binding.default_path = NodePath("Status")
	status_binding.required = false
	seq.bindings.append(status_binding)

	var prop_track := SequenceTrack.new()
	prop_track.name = "Color"
	prop_track.kind = SequenceTrack.Kind.PROPERTY

	var clip_a := SequenceClip.new()
	clip_a.id = &"pulse_in"
	clip_a.start = 0.0
	clip_a.length = 1.5
	clip_a.rate = 1.0
	clip_a.ease_in = 0.5
	clip_a.ease_out = 0.5
	clip_a.binding_slot = &"actor"
	clip_a.property_path = "modulate"
	clip_a.property_from = Color.WHITE
	clip_a.property_to = Color(1.0, 0.35, 0.2, 1.0)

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

	prop_track.clips.append(clip_a)

	var clip_b := SequenceClip.new()
	clip_b.id = &"pulse_out"
	clip_b.start = 2.5
	clip_b.length = 1.5
	clip_b.binding_slot = &"actor"
	clip_b.property_path = "modulate"
	clip_b.property_from = Color(1.0, 0.35, 0.2, 1.0)
	clip_b.property_to = Color.WHITE
	prop_track.clips.append(clip_b)

	seq.tracks.append(prop_track)

	var signal_track := SequenceTrack.new()
	signal_track.name = "Signals"
	signal_track.kind = SequenceTrack.Kind.SIGNAL
	var sig_clip := SequenceClip.new()
	sig_clip.id = &"beat"
	sig_clip.start = 4.5
	sig_clip.length = 0.2
	sig_clip.binding_slot = &"actor"
	sig_clip.signal_name = &"beat"
	signal_track.clips.append(sig_clip)
	seq.tracks.append(signal_track)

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

	var time_trigger := SequenceTrigger.new()
	time_trigger.fire_when = SequenceTrigger.FireWhen.AT_TIME
	time_trigger.time = 5.0
	time_trigger.action_kind = SequenceTrigger.ActionKind.CALL_METHOD
	time_trigger.target_slot = &"hud"
	time_trigger.method_name = &"set_text"
	time_trigger.argument = "Finale"
	seq.triggers.append(time_trigger)

	return seq
