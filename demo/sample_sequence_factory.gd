class_name SampleSequenceFactory
extends RefCounted
## Demo: special clips + nested Sequence, Branch, Additive badge, sync point.


static func build_nested_beat() -> SequenceResource:
	var child := SequenceResource.new()
	child.title = "Nested Beat"
	child.duration = 1.2
	var track := SequenceTrack.new()
	track.name = "Nested"
	track.kind = SequenceTrack.Kind.ANIMATION
	var m := SequenceClip.new()
	m.id = &"nested_hud"
	m.clip_kind = &"method"
	m.start = 0.0
	m.length = 0.2
	m.binding_slot = &"hud"
	m.method_name = &"set_text"
	m.method_argument = "Nested…"
	track.clips.append(m)
	var m2 := SequenceClip.new()
	m2.id = &"nested_done"
	m2.clip_kind = &"method"
	m2.start = 0.8
	m2.length = 0.2
	m2.binding_slot = &"hud"
	m2.method_name = &"set_text"
	m2.method_argument = "Nested done"
	track.clips.append(m2)
	child.tracks.append(track)
	return child


static func build() -> SequenceResource:
	var seq := SequenceResource.new()
	seq.title = "Demo Pulse"
	seq.duration = 9.0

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
	anim_track.name = "Actor"
	anim_track.kind = SequenceTrack.Kind.ANIMATION
	anim_track.layer_mode = SequenceTrack.LayerMode.PARALLEL

	var clip_a := SequenceClip.new()
	clip_a.id = &"pulse_in"
	clip_a.clip_kind = &"animation"
	clip_a.start = 0.0
	clip_a.length = 1.0
	clip_a.binding_slot = &"anim"
	clip_a.animation_name = &"pulse"
	clip_a.packed_scene = source
	anim_track.clips.append(clip_a)

	var branch := SequenceClip.new()
	branch.id = &"path_branch"
	branch.clip_kind = &"branch"
	branch.start = 1.05
	branch.length = 0.3
	branch.binding_slot = &"actor"
	branch.branch_condition_method = &"take_true_branch"
	branch.branch_true_goto = &"true_arm"
	branch.branch_false_goto = &"false_arm"
	branch.branch_fail_to_false = true
	anim_track.clips.append(branch)

	var nested := SequenceClip.new()
	nested.id = &"nested_call"
	nested.clip_kind = &"sequence"
	nested.start = 1.6
	nested.length = 1.2
	nested.nested_sequence = build_nested_beat()
	nested.nested_time_scale = 1.0
	anim_track.clips.append(nested)

	var wait_clip := SequenceClip.new()
	wait_clip.id = &"gate_wait"
	wait_clip.clip_kind = &"wait"
	wait_clip.start = 3.0
	wait_clip.length = 0.7
	var wait := SequenceWait.new()
	wait.wait_kind = SequenceWait.WaitKind.TIMEOUT
	wait.timeout_sec = 0.5
	wait.scope = SequenceWait.Scope.MASTER
	wait_clip.wait = wait
	anim_track.clips.append(wait_clip)

	var clip_b := SequenceClip.new()
	clip_b.id = &"pulse_out"
	clip_b.clip_kind = &"animation"
	clip_b.start = 4.0
	clip_b.length = 1.5
	clip_b.binding_slot = &"anim"
	clip_b.animation_name = &"pulse_out"
	clip_b.packed_scene = source
	anim_track.clips.append(clip_b)

	seq.tracks.append(anim_track)

	# Additive overlay track (requires AnimationMixer — AnimationPlayer qualifies in Godot 4).
	var add_track := SequenceTrack.new()
	add_track.name = "AddFX"
	add_track.kind = SequenceTrack.Kind.ANIMATION
	add_track.layer_mode = SequenceTrack.LayerMode.ADDITIVE
	var add_clip := SequenceClip.new()
	add_clip.id = &"add_pulse"
	add_clip.clip_kind = &"animation"
	add_clip.start = 4.0
	add_clip.length = 1.0
	add_clip.binding_slot = &"anim"
	add_clip.animation_name = &"pulse"
	add_clip.packed_scene = source
	add_track.clips.append(add_clip)
	seq.tracks.append(add_track)

	var audio_track := SequenceTrack.new()
	audio_track.name = "AudioBed"
	audio_track.kind = SequenceTrack.Kind.AUDIO
	audio_track.layer_mode = SequenceTrack.LayerMode.INDEPENDENT
	var audio_clip := SequenceClip.new()
	audio_clip.id = &"bed"
	audio_clip.clip_kind = &"audio"
	audio_clip.start = 0.0
	audio_clip.length = 9.0
	audio_track.clips.append(audio_clip)
	seq.tracks.append(audio_track)

	# Sync: pause master until Independent AudioBed clock reaches 2.5s.
	var sync := SequenceSyncPoint.new()
	sync.id = &"wait_audio"
	sync.arm_time = 0.5
	sync.waiter_clock_id = &"master"
	sync.mode = SequenceSyncPoint.Mode.WAIT_TRACK_TIME
	sync.target_track_name = "AudioBed"
	sync.target_time = 2.5
	seq.sync_points.append(sync)

	var mark_true := SequenceMarker.new()
	mark_true.id = &"true_arm"
	mark_true.time = 1.5
	mark_true.label = "true"
	seq.markers.append(mark_true)

	var mark_false := SequenceMarker.new()
	mark_false.id = &"false_arm"
	mark_false.time = 6.5
	mark_false.label = "false"
	seq.markers.append(mark_false)

	var mark_end := SequenceMarker.new()
	mark_end.id = &"end_beat"
	mark_end.time = 8.0
	mark_end.label = "end"
	seq.markers.append(mark_end)

	return seq
