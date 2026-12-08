class_name SampleSequenceFactory
extends RefCounted
## Demo SequenceResource: animation + Wait + Independent audio + special clip kinds.


static func build() -> SequenceResource:
	var seq := SequenceResource.new()
	seq.title = "Demo Pulse"
	seq.duration = 8.0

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
	clip_a.length = 1.2
	clip_a.binding_slot = &"anim"
	clip_a.animation_name = &"pulse"
	clip_a.target_path = NodePath("AnimationPlayer")
	clip_a.packed_scene = source
	anim_track.clips.append(clip_a)

	var method_clip := SequenceClip.new()
	method_clip.id = &"hud_method"
	method_clip.clip_kind = &"method"
	method_clip.start = 0.1
	method_clip.length = 0.2
	method_clip.binding_slot = &"hud"
	method_clip.method_name = &"set_text"
	method_clip.method_argument = "Method clip"
	anim_track.clips.append(method_clip)

	var wait_clip := SequenceClip.new()
	wait_clip.id = &"gate_wait"
	wait_clip.clip_kind = &"wait"
	wait_clip.start = 1.2
	wait_clip.length = 0.8
	var wait := SequenceWait.new()
	wait.wait_kind = SequenceWait.WaitKind.TIMEOUT
	wait.timeout_sec = 0.6
	wait.scope = SequenceWait.Scope.MASTER
	wait_clip.wait = wait
	anim_track.clips.append(wait_clip)

	var tween_clip := SequenceClip.new()
	tween_clip.id = &"fade_tween"
	tween_clip.clip_kind = &"tween"
	tween_clip.start = 2.1
	tween_clip.length = 1.0
	tween_clip.binding_slot = &"actor"
	tween_clip.property_path = "modulate"
	tween_clip.property_from = Color(1, 1, 1, 1)
	tween_clip.property_to = Color(0.6, 0.85, 1.0, 1)
	tween_clip.tween_from_current = true
	anim_track.clips.append(tween_clip)

	var signal_clip := SequenceClip.new()
	signal_clip.id = &"beat_emit"
	signal_clip.clip_kind = &"signal"
	signal_clip.start = 3.2
	signal_clip.length = 0.25
	signal_clip.binding_slot = &"actor"
	signal_clip.signal_name = &"beat"
	anim_track.clips.append(signal_clip)

	var clip_b := SequenceClip.new()
	clip_b.id = &"pulse_out"
	clip_b.clip_kind = &"animation"
	clip_b.start = 3.6
	clip_b.length = 1.5
	clip_b.binding_slot = &"anim"
	clip_b.animation_name = &"pulse_out"
	clip_b.target_path = NodePath("AnimationPlayer")
	clip_b.packed_scene = source
	anim_track.clips.append(clip_b)

	seq.tracks.append(anim_track)

	# Specials track: Spawn → Method → Respawn (plain PackedScene.instantiate).
	var fx_track := SequenceTrack.new()
	fx_track.name = "FX"
	fx_track.kind = SequenceTrack.Kind.SCENE
	fx_track.layer_mode = SequenceTrack.LayerMode.PARALLEL

	var spawn_clip := SequenceClip.new()
	spawn_clip.id = &"spawn_fx"
	spawn_clip.clip_kind = &"spawn"
	spawn_clip.start = 2.0
	spawn_clip.length = 0.35
	spawn_clip.spawn_id = &"fx_orb"
	spawn_clip.spawn_node_name = "FxOrb"
	spawn_clip.packed_scene = source
	spawn_clip.binding_slot = &"actor"
	spawn_clip.spawn_keep_on_skip = false
	fx_track.clips.append(spawn_clip)

	var respawn_clip := SequenceClip.new()
	respawn_clip.id = &"respawn_fx"
	respawn_clip.clip_kind = &"respawn"
	respawn_clip.start = 4.5
	respawn_clip.length = 0.35
	respawn_clip.spawn_id = &"fx_orb"
	respawn_clip.packed_scene = source
	respawn_clip.binding_slot = &"actor"
	fx_track.clips.append(respawn_clip)

	seq.tracks.append(fx_track)

	var audio_track := SequenceTrack.new()
	audio_track.name = "AudioBed"
	audio_track.kind = SequenceTrack.Kind.AUDIO
	audio_track.layer_mode = SequenceTrack.LayerMode.INDEPENDENT
	var audio_clip := SequenceClip.new()
	audio_clip.id = &"bed"
	audio_clip.clip_kind = &"audio"
	audio_clip.start = 0.0
	audio_clip.length = 8.0
	audio_clip.audio_volume_db = -6.0
	audio_track.clips.append(audio_clip)
	seq.tracks.append(audio_track)

	var mark_mid := SequenceMarker.new()
	mark_mid.id = &"after_wait"
	mark_mid.time = 2.0
	mark_mid.label = "after wait"
	seq.markers.append(mark_mid)

	var mark_end := SequenceMarker.new()
	mark_end.id = &"end_beat"
	mark_end.time = 7.0
	mark_end.label = "end"
	seq.markers.append(mark_end)

	var beat_trigger := SequenceTrigger.new()
	beat_trigger.fire_when = SequenceTrigger.FireWhen.AT_TIME
	beat_trigger.time = 5.5
	beat_trigger.action_kind = SequenceTrigger.ActionKind.CALL_METHOD
	beat_trigger.target_slot = &"hud"
	beat_trigger.method_name = &"set_text"
	beat_trigger.argument = "Finale"
	seq.triggers.append(beat_trigger)

	return seq
