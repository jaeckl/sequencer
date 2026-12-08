@tool
class_name SequencePlayer
extends Node
## Plays a SequenceResource: resolve slots, advance time, fire waits/triggers.

signal started
signal finished
signal aborted(reason: String)
signal playhead_changed(time: float)
signal wait_started(wait: SequenceWait)
signal wait_finished(wait: SequenceWait)
signal trigger_fired(trigger: SequenceTrigger)
signal binding_missing(slot: StringName)

@export var sequence: SequenceResource:
	set(value):
		sequence = value
		_rebuild_cache()

## Optional named library (AnimationLibrary analogue). When set with current_sequence, drives `sequence`.
@export var sequence_library: SequenceLibrary:
	set(value):
		sequence_library = value
		_apply_library_current()

@export var current_sequence: StringName = &"":
	set(value):
		current_sequence = value
		_apply_library_current()

## Optional overrides: slot_name (StringName) → NodePath or Node.
@export var binding_overrides: Dictionary = {}

## V1 authority flags (simple booleans; no networked authority).
@export var lock_camera: bool = false
@export var lock_input: bool = false

@export var autoplay: bool = false
@export var process_in_editor: bool = false
## When set (editor preview), NodePaths resolve from this root instead of self.
var binding_root: Node

var _playing: bool = false
var _paused: bool = false
var _playhead: float = 0.0
var _resolved: Dictionary = {} # StringName → Node
var _active_clip_ids: Dictionary = {} # StringName → true
var _fired_time_triggers: Dictionary = {} # int index → true
var _waiting: bool = false
var _active_wait: SequenceWait
var _wait_deadline: float = -1.0
var _wait_signal_connected: bool = false
var _spawned_nodes: Array[Node] = []
var _goto_guard: int = 0

const MAX_GOTO_HOPS := 8


func _ready() -> void:
	_apply_library_current()
	_rebuild_cache()
	if autoplay and not Engine.is_editor_hint():
		play()


func _apply_library_current() -> void:
	if sequence_library == null:
		return
	if String(current_sequence).is_empty():
		var names := sequence_library.list_names()
		if names.is_empty():
			return
		current_sequence = StringName(names[0])
		return
	if sequence_library.has_sequence(current_sequence):
		var next := sequence_library.get_sequence(current_sequence)
		if next != sequence:
			sequence = next


func _process(delta: float) -> void:
	if Engine.is_editor_hint() and not process_in_editor:
		return
	if not _playing or _paused:
		return
	if _waiting:
		_poll_wait(delta)
		return
	seek(_playhead + delta, true)


func is_playing() -> bool:
	return _playing and not _paused


func get_playhead() -> float:
	return _playhead


func get_resolved_bindings() -> Dictionary:
	return _resolved.duplicate()


func play(from_time: float = -1.0) -> void:
	if sequence == null:
		push_warning("SequencePlayer: no sequence assigned")
		return
	_rebuild_cache()
	_clear_runtime_state()
	if from_time >= 0.0:
		_playhead = from_time
	_playing = true
	_paused = false
	started.emit()
	_apply_authority(true)
	seek(_playhead, true)


func pause() -> void:
	_paused = true


func resume() -> void:
	if _playing:
		_paused = false


func stop() -> void:
	_playing = false
	_paused = false
	_clear_wait()
	_apply_authority(false)
	_cleanup_spawned()
	_playhead = 0.0
	playhead_changed.emit(_playhead)


func seek(time: float, fire_events: bool = false) -> void:
	if sequence == null:
		return
	var clamped := clampf(time, 0.0, maxf(sequence.duration, 0.0))
	var prev := _playhead
	_playhead = clamped
	playhead_changed.emit(_playhead)

	if not fire_events or not _playing:
		_sync_clips_visual_only()
		return

	_handle_markers(prev, _playhead)
	if not _playing:
		return
	_fire_time_triggers(prev, _playhead)
	_update_clips(prev, _playhead)

	if _playhead >= sequence.duration and not _waiting:
		_playing = false
		_apply_authority(false)
		finished.emit()


func seek_preview(time: float) -> void:
	## Scrub while stopped: evaluate active clips at `time` without firing waits/triggers.
	if sequence == null:
		return
	_playhead = clampf(time, 0.0, maxf(sequence.duration, 0.0))
	playhead_changed.emit(_playhead)
	_sync_clips_visual_only()


func resolve_path(path: NodePath) -> Node:
	if path.is_empty():
		return null
	if binding_root and is_instance_valid(binding_root):
		return binding_root.get_node_or_null(path)
	return get_node_or_null(path)


func resolve_slot(slot: StringName, fallback: NodePath = NodePath()) -> Node:
	if _resolved.has(slot) and _resolved[slot] != null:
		return _resolved[slot]
	if binding_overrides.has(slot):
		var ov = binding_overrides[slot]
		var n := _node_from_override(ov)
		if n:
			_resolved[slot] = n
			return n
	if sequence:
		var b := sequence.find_binding(slot)
		if b:
			var n2 := resolve_path(b.default_path)
			if n2:
				_resolved[slot] = n2
				return n2
	if not fallback.is_empty():
		return resolve_path(fallback)
	return null


func _rebuild_cache() -> void:
	_resolved.clear()
	if sequence == null:
		return
	sequence.ensure_clip_ids()
	for b in sequence.bindings:
		if b == null or String(b.slot_name).is_empty():
			continue
		var node: Node = null
		if binding_overrides.has(b.slot_name):
			node = _node_from_override(binding_overrides[b.slot_name])
		if node == null and not b.default_path.is_empty():
			node = resolve_path(b.default_path)
		_resolved[b.slot_name] = node
		if node == null and b.required:
			binding_missing.emit(b.slot_name)


func _node_from_override(ov: Variant) -> Node:
	if ov is Node:
		return ov
	if ov is NodePath:
		return resolve_path(ov)
	if ov is String:
		return resolve_path(NodePath(ov))
	return null


func _clear_runtime_state() -> void:
	_active_clip_ids.clear()
	_fired_time_triggers.clear()
	_clear_wait()
	_cleanup_spawned()
	_goto_guard = 0


func _apply_authority(active: bool) -> void:
	if lock_input:
		get_tree().paused = false # keep sequence running; games can read lock_input
	# Camera lock is advisory in v1 — consumers check `lock_camera`.


func _cleanup_spawned() -> void:
	for n in _spawned_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_spawned_nodes.clear()


func _sync_clips_visual_only() -> void:
	if sequence == null:
		return
	for track in sequence.tracks:
		if track == null or track.muted:
			continue
		if _is_track_silenced(track):
			continue
		for clip in track.clips:
			if clip and clip.contains_time(_playhead):
				_apply_clip_at(track, clip, _playhead, false)


func _is_track_silenced(track: SequenceTrack) -> bool:
	var any_solo := false
	for t in sequence.tracks:
		if t and t.solo:
			any_solo = true
			break
	if any_solo and not track.solo:
		return true
	return false


func _handle_markers(prev: float, now: float) -> void:
	if sequence == null:
		return
	var crossed: Array[SequenceMarker] = []
	for m in sequence.markers:
		if m == null:
			continue
		if prev < m.time and now >= m.time:
			crossed.append(m)
	crossed.sort_custom(func(a, b): return a.time < b.time)
	for m in crossed:
		if String(m.goto_target_id).is_empty():
			continue
		_goto_marker(m.goto_target_id)


func _goto_marker(marker_id: StringName) -> void:
	if sequence == null:
		return
	_goto_guard += 1
	if _goto_guard > MAX_GOTO_HOPS:
		_abort("goto loop detected")
		return
	var m := sequence.find_marker(marker_id)
	if m == null:
		_abort("goto target missing: %s" % String(marker_id))
		return
	_playhead = m.time
	playhead_changed.emit(_playhead)


func _fire_time_triggers(prev: float, now: float) -> void:
	if sequence == null:
		return
	for i in sequence.triggers.size():
		var tr: SequenceTrigger = sequence.triggers[i]
		if tr == null or tr.fire_when != SequenceTrigger.FireWhen.AT_TIME:
			continue
		if _fired_time_triggers.has(i):
			continue
		if prev < tr.time and now >= tr.time:
			_fired_time_triggers[i] = true
			_execute_trigger(tr)


func _update_clips(prev: float, now: float) -> void:
	if sequence == null:
		return
	for track in sequence.tracks:
		if track == null or track.muted or _is_track_silenced(track):
			continue
		for clip in track.clips:
			if clip == null:
				continue
			var was_in := _active_clip_ids.has(clip.id)
			var is_in := clip.contains_time(now)
			if is_in and not was_in:
				_active_clip_ids[clip.id] = true
				_on_clip_enter(track, clip)
			elif is_in and was_in:
				_apply_clip_at(track, clip, now, true)
			elif was_in and not is_in:
				_active_clip_ids.erase(clip.id)
				_on_clip_exit(track, clip)


func _on_clip_enter(track: SequenceTrack, clip: SequenceClip) -> void:
	for tr in clip.triggers:
		if tr and tr.fire_when == SequenceTrigger.FireWhen.CLIP_ENTER:
			_execute_trigger(tr)
	_apply_clip_at(track, clip, _playhead, true)
	match track.kind:
		SequenceTrack.Kind.ANIMATION:
			_start_animation(clip)
		SequenceTrack.Kind.SCENE:
			_spawn_scene(clip)
		SequenceTrack.Kind.AUDIO:
			_start_audio(clip)
		SequenceTrack.Kind.CAMERA:
			_activate_camera(clip)
		SequenceTrack.Kind.SIGNAL:
			_emit_clip_signal(clip)
	# Waits pause the playhead after clip enter work (sync point).
	if clip.wait:
		_begin_wait(clip.wait)


func _on_clip_exit(track: SequenceTrack, clip: SequenceClip) -> void:
	for tr in clip.triggers:
		if tr and tr.fire_when == SequenceTrigger.FireWhen.CLIP_EXIT:
			_execute_trigger(tr)


func _apply_clip_at(track: SequenceTrack, clip: SequenceClip, time: float, _live: bool) -> void:
	if track.kind != SequenceTrack.Kind.PROPERTY:
		return
	var target := _resolve_clip_target(clip)
	if target == null or clip.property_path.is_empty():
		return
	var local_t := (time - clip.start) * maxf(clip.rate, 0.0001)
	var dur := maxf(clip.length, 0.0001)
	var alpha := clampf(local_t / dur, 0.0, 1.0)
	if clip.ease_in > 0.0 or clip.ease_out > 0.0:
		alpha = _smooth_alpha(alpha, clip.ease_in, clip.ease_out)
	var from_v = clip.property_from
	var to_v = clip.property_to
	if from_v == null or to_v == null:
		return
	var value = _lerp_variant(from_v, to_v, alpha)
	target.set_indexed(clip.property_path, value)


func _smooth_alpha(a: float, ease_in: float, ease_out: float) -> float:
	# Lightweight smoothstep-ish blend using ease weights as strength.
	var s := a * a * (3.0 - 2.0 * a)
	var w := clampf(ease_in + ease_out, 0.0, 2.0) * 0.5
	return lerpf(a, s, w)


func _lerp_variant(from_v: Variant, to_v: Variant, alpha: float) -> Variant:
	match typeof(from_v):
		TYPE_FLOAT, TYPE_INT:
			return lerpf(float(from_v), float(to_v), alpha)
		TYPE_VECTOR2:
			return (from_v as Vector2).lerp(to_v as Vector2, alpha)
		TYPE_VECTOR3:
			return (from_v as Vector3).lerp(to_v as Vector3, alpha)
		TYPE_COLOR:
			return (from_v as Color).lerp(to_v as Color, alpha)
		TYPE_STRING:
			return to_v if alpha >= 1.0 else from_v
		_:
			return to_v if alpha >= 1.0 else from_v


func _resolve_clip_target(clip: SequenceClip) -> Node:
	if not String(clip.binding_slot).is_empty():
		var n := resolve_slot(clip.binding_slot, clip.target_path)
		if n:
			return n
	if not clip.target_path.is_empty():
		return resolve_path(clip.target_path)
	return null


func _start_animation(clip: SequenceClip) -> void:
	var node := _resolve_clip_target(clip)
	if node == null or String(clip.animation_name).is_empty():
		return
	if node is AnimationPlayer:
		var ap := node as AnimationPlayer
		ap.speed_scale = maxf(clip.rate, 0.0001)
		ap.play(clip.animation_name)
	elif node.has_method("play"):
		node.call("play", clip.animation_name)


func _spawn_scene(clip: SequenceClip) -> void:
	if clip.packed_scene == null:
		return
	var parent := _resolve_clip_target(clip)
	if parent == null:
		parent = self
	var inst := clip.packed_scene.instantiate()
	parent.add_child(inst)
	_spawned_nodes.append(inst)


func _start_audio(clip: SequenceClip) -> void:
	var node := _resolve_clip_target(clip)
	if clip.audio_stream == null:
		return
	if node is AudioStreamPlayer:
		var p := node as AudioStreamPlayer
		p.stream = clip.audio_stream
		p.pitch_scale = maxf(clip.rate, 0.0001)
		p.play()
	elif node is AudioStreamPlayer2D:
		var p2 := node as AudioStreamPlayer2D
		p2.stream = clip.audio_stream
		p2.pitch_scale = maxf(clip.rate, 0.0001)
		p2.play()
	else:
		var tmp := AudioStreamPlayer.new()
		tmp.stream = clip.audio_stream
		add_child(tmp)
		tmp.play()
		_spawned_nodes.append(tmp)


func _activate_camera(clip: SequenceClip) -> void:
	var cam_path := clip.camera_path if not clip.camera_path.is_empty() else clip.target_path
	var cam := resolve_path(cam_path)
	if cam == null and not String(clip.binding_slot).is_empty():
		cam = resolve_slot(clip.binding_slot)
	if cam is Camera2D:
		(cam as Camera2D).make_current()
	elif cam is Camera3D:
		(cam as Camera3D).make_current()


func _emit_clip_signal(clip: SequenceClip) -> void:
	var node := _resolve_clip_target(clip)
	if node and not String(clip.signal_name).is_empty() and node.has_signal(clip.signal_name):
		node.emit_signal(clip.signal_name)


func _execute_trigger(tr: SequenceTrigger) -> void:
	trigger_fired.emit(tr)
	var target: Node = null
	if not String(tr.target_slot).is_empty():
		target = resolve_slot(tr.target_slot, tr.target_path)
	elif not tr.target_path.is_empty():
		target = resolve_path(tr.target_path)
	match tr.action_kind:
		SequenceTrigger.ActionKind.EMIT_SIGNAL:
			if target and not String(tr.signal_name).is_empty() and target.has_signal(tr.signal_name):
				if tr.argument.is_empty():
					target.emit_signal(tr.signal_name)
				else:
					target.emit_signal(tr.signal_name, tr.argument)
		SequenceTrigger.ActionKind.CALL_METHOD:
			if target and not String(tr.method_name).is_empty() and target.has_method(tr.method_name):
				if tr.argument.is_empty():
					target.call(tr.method_name)
				else:
					target.call(tr.method_name, tr.argument)
		SequenceTrigger.ActionKind.BUS_EVENT:
			if not String(tr.bus_event_name).is_empty():
				# Lightweight project-wide bus via SceneTree group meta.
				get_tree().call_group("sequence_bus", "on_sequence_bus", tr.bus_event_name, tr.argument)


func _begin_wait(wait: SequenceWait) -> void:
	_clear_wait()
	_active_wait = wait
	_waiting = true
	wait_started.emit(wait)
	match wait.wait_kind:
		SequenceWait.WaitKind.TIMEOUT:
			_wait_deadline = wait.timeout_sec
		SequenceWait.WaitKind.SIGNAL:
			var n := _wait_target(wait)
			if n and not String(wait.signal_name).is_empty() and n.has_signal(wait.signal_name):
				n.connect(wait.signal_name, _on_wait_signal, CONNECT_ONE_SHOT)
				_wait_signal_connected = true
				_wait_deadline = wait.timeout_sec if wait.timeout_sec > 0.0 else -1.0
			else:
				_fail_wait(wait)
		SequenceWait.WaitKind.METHOD:
			_wait_deadline = wait.timeout_sec if wait.timeout_sec > 0.0 else 5.0
		SequenceWait.WaitKind.NODE_IN_RANGE:
			_wait_deadline = wait.timeout_sec if wait.timeout_sec > 0.0 else 5.0


func _wait_target(wait: SequenceWait) -> Node:
	if not String(wait.target_slot).is_empty():
		return resolve_slot(wait.target_slot, wait.target_path)
	if not wait.target_path.is_empty():
		return resolve_path(wait.target_path)
	return null


func _poll_wait(delta: float) -> void:
	if _active_wait == null:
		_clear_wait()
		return
	var wait := _active_wait
	match wait.wait_kind:
		SequenceWait.WaitKind.TIMEOUT:
			_wait_deadline -= delta
			if _wait_deadline <= 0.0:
				_complete_wait()
		SequenceWait.WaitKind.SIGNAL:
			if _wait_deadline >= 0.0:
				_wait_deadline -= delta
				if _wait_deadline <= 0.0:
					_fail_wait(wait)
		SequenceWait.WaitKind.METHOD:
			var n := _wait_target(wait)
			if n and not String(wait.method_name).is_empty() and n.has_method(wait.method_name):
				var ok = n.call(wait.method_name)
				if ok:
					_complete_wait()
					return
			_wait_deadline -= delta
			if _wait_deadline <= 0.0:
				_fail_wait(wait)
		SequenceWait.WaitKind.NODE_IN_RANGE:
			var a := _wait_target(wait)
			var b: Node = null
			if not String(wait.other_slot).is_empty():
				b = resolve_slot(wait.other_slot, wait.other_path)
			elif not wait.other_path.is_empty():
				b = resolve_path(wait.other_path)
			if a is Node2D and b is Node2D:
				if (a as Node2D).global_position.distance_to((b as Node2D).global_position) <= wait.range_distance:
					_complete_wait()
					return
			elif a is Node3D and b is Node3D:
				if (a as Node3D).global_position.distance_to((b as Node3D).global_position) <= wait.range_distance:
					_complete_wait()
					return
			_wait_deadline -= delta
			if _wait_deadline <= 0.0:
				_fail_wait(wait)


func _on_wait_signal(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
	_complete_wait()


func _complete_wait() -> void:
	var w := _active_wait
	_clear_wait()
	if w:
		wait_finished.emit(w)


func _fail_wait(wait: SequenceWait) -> void:
	_clear_wait()
	match wait.fail_action:
		SequenceWait.FailAction.GOTO:
			if not String(wait.fail_goto_marker_id).is_empty():
				_goto_marker(wait.fail_goto_marker_id)
			else:
				_abort("wait failed with empty goto")
		_:
			_abort("wait failed / timed out")


func _clear_wait() -> void:
	_waiting = false
	_active_wait = null
	_wait_deadline = -1.0
	_wait_signal_connected = false


func _abort(reason: String) -> void:
	_playing = false
	_paused = false
	_clear_wait()
	_apply_authority(false)
	aborted.emit(reason)
