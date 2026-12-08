@tool
class_name SequencePlayer
extends Node
## Plays a SequenceResource with hybrid clocks (master + Independent track clocks).

const _ClipRegistry := preload("res://addons/cutscene_sequencer/runtime/sequence_clip_registry.gd")
const _ClipContext := preload("res://addons/cutscene_sequencer/runtime/sequence_clip_context.gd")

signal started
signal finished(skipped: bool)
signal aborted(reason: String)
signal playhead_changed(time: float)
signal wait_started(wait: SequenceWait)
signal wait_finished(wait: SequenceWait)
signal sync_started(sync: SequenceSyncPoint)
signal sync_finished(sync: SequenceSyncPoint)
signal trigger_fired(trigger: SequenceTrigger)
signal binding_missing(slot: StringName)

const MASTER_CLOCK := &"master"
const MAX_GOTO_HOPS := 8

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
var _spawned_nodes: Array[Node] = []
var _spawned_by_id: Dictionary = {} # StringName → Node
var _spawn_keep: Dictionary = {} # StringName → bool
var _goto_guard: int = 0
var _finish_skipped: bool = false

# Hybrid clocks
var _clock_time: Dictionary = {} # StringName → float
var _clock_paused: Dictionary = {} # StringName → bool
var _clock_pause_with_master: Dictionary = {} # StringName → bool
var _prev_clock_time: Dictionary = {} # StringName → float (for enter edges)

# Active wait
var _waiting: bool = false
var _active_wait: SequenceWait
var _active_wait_track: SequenceTrack
var _wait_deadline: float = -1.0
var _wait_signal_connected: bool = false
var _wait_paused_clock: StringName = &""

# Nested sequences: clip.id → child SequencePlayer
var _nested_players: Dictionary = {}
var _nested_waiter_clock: Dictionary = {} # clip.id → StringName

# Sync points
var _sync_armed: Dictionary = {} # int index → true
var _sync_active: Dictionary = {} # int index → SequenceSyncPoint
var _sync_paused_clock: Dictionary = {} # int index → StringName
var _active_sync_tooltip: String = ""


func _ready() -> void:
	_ClipRegistry.ensure_builtins()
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
	_poll_sync_points(delta)
	_pump_nested(delta)
	_advance_clocks(delta)
	_sync_playhead_from_master()
	_update_all_tracks(true)
	_fire_time_triggers_master()
	_arm_sync_points()
	if not _clock_paused.get(MASTER_CLOCK, false) and _playhead >= sequence.duration and not _waiting and _sync_active.is_empty() and _nested_players.is_empty():
		_finish_playback(false)


func is_playing() -> bool:
	return _playing and not _paused


func get_playhead() -> float:
	return _playhead


func get_clock_time(clock_id: StringName) -> float:
	return float(_clock_time.get(clock_id, 0.0))


func is_clock_paused(clock_id: StringName) -> bool:
	return bool(_clock_paused.get(clock_id, false))


func is_waiting() -> bool:
	return _waiting


func get_active_wait() -> SequenceWait:
	return _active_wait


func get_active_wait_track() -> SequenceTrack:
	return _active_wait_track


func get_active_sync_tooltip() -> String:
	return _active_sync_tooltip


func get_resolved_bindings() -> Dictionary:
	return _resolved.duplicate()


## Public marker seek (Branch clips / markers).
func goto_marker(marker_id: StringName) -> void:
	_goto_marker(marker_id)


func start_nested_sequence(clip: SequenceClip, track: SequenceTrack = null) -> void:
	if clip == null:
		return
	stop_nested_sequence(clip.id)
	var child_seq := _resolve_nested_sequence(clip)
	if child_seq == null:
		push_warning("SequencePlayer: nested sequence missing for clip '%s'" % String(clip.id))
		return
	var child := SequencePlayer.new()
	child.name = "Nested_%s" % String(clip.id)
	child.process_in_editor = true
	child.process_mode = Node.PROCESS_MODE_DISABLED # parent pumps (scaled + headless-safe)
	child.binding_root = binding_root
	child.sequence_library = sequence_library
	# Inherit parent slots by name (locked §9).
	child.binding_overrides = binding_overrides.duplicate()
	for slot in _resolved.keys():
		if not child.binding_overrides.has(slot) and _resolved[slot] != null:
			child.binding_overrides[slot] = _resolved[slot]
	child.lock_camera = lock_camera
	child.lock_input = lock_input
	add_child(child)
	child.sequence = child_seq
	_nested_players[clip.id] = child
	var waiter := track.effective_clock_id() if track else MASTER_CLOCK
	_nested_waiter_clock[clip.id] = waiter
	_clock_paused[waiter] = true
	if waiter == MASTER_CLOCK:
		_pause_followers_of_master(true)
	child.finished.connect(func(_skipped: bool): _on_nested_finished(clip.id), CONNECT_ONE_SHOT)
	var scale := maxf(clip.nested_time_scale, 0.0001)
	child.set_meta("nested_time_scale", scale)
	child.play(0.0)


func stop_nested_sequence(clip_id: StringName) -> void:
	if not _nested_players.has(clip_id):
		return
	var child: SequencePlayer = _nested_players[clip_id]
	_nested_players.erase(clip_id)
	var waiter: StringName = _nested_waiter_clock.get(clip_id, MASTER_CLOCK)
	_nested_waiter_clock.erase(clip_id)
	if child and is_instance_valid(child):
		child.stop()
		child.queue_free()
	_clock_paused[waiter] = false
	if waiter == MASTER_CLOCK:
		_pause_followers_of_master(false)


func skip_nested_sequence(clip_id: StringName) -> void:
	if not _nested_players.has(clip_id):
		# Ensure end-state: start then skip if resource exists on active clips.
		return
	var child: SequencePlayer = _nested_players[clip_id]
	if child and is_instance_valid(child):
		child.request_skip()


func _resolve_nested_sequence(clip: SequenceClip) -> SequenceResource:
	if clip.nested_sequence != null:
		return clip.nested_sequence
	if sequence_library and not String(clip.nested_library_name).is_empty():
		if sequence_library.has_sequence(clip.nested_library_name):
			return sequence_library.get_sequence(clip.nested_library_name)
	return null


func _on_nested_finished(clip_id: StringName) -> void:
	stop_nested_sequence(clip_id)


func _pump_nested(delta: float) -> void:
	for clip_id in _nested_players.keys():
		var child: SequencePlayer = _nested_players[clip_id]
		if child == null or not is_instance_valid(child):
			continue
		if not child.is_playing():
			continue
		var scale := float(child.get_meta("nested_time_scale", 1.0))
		# Manual pump covers SceneTree -s / headless where child idle may lag.
		child._process(delta * scale)


func _arm_sync_points() -> void:
	if sequence == null:
		return
	var prev := float(_prev_clock_time.get(MASTER_CLOCK, _playhead))
	var now := float(_clock_time.get(MASTER_CLOCK, _playhead))
	for i in sequence.sync_points.size():
		if _sync_armed.has(i) or _sync_active.has(i):
			continue
		var sp: SequenceSyncPoint = sequence.sync_points[i]
		if sp == null:
			continue
		if prev < sp.arm_time and now >= sp.arm_time:
			_activate_sync(i, sp)


func _activate_sync(index: int, sp: SequenceSyncPoint) -> void:
	_sync_armed[index] = true
	_sync_active[index] = sp
	var waiter := sp.waiter_clock_id if not String(sp.waiter_clock_id).is_empty() else MASTER_CLOCK
	_sync_paused_clock[index] = waiter
	_clock_paused[waiter] = true
	if waiter == MASTER_CLOCK:
		_pause_followers_of_master(true)
	_active_sync_tooltip = sp.tooltip_text()
	sync_started.emit(sp)
	if sp.mode == SequenceSyncPoint.Mode.WAIT_EVENT and sp.event:
		begin_scoped_wait(sp.event, null)


func _poll_sync_points(_delta: float) -> void:
	if _sync_active.is_empty():
		_active_sync_tooltip = ""
		return
	var done: Array = []
	for index in _sync_active.keys():
		var sp: SequenceSyncPoint = _sync_active[index]
		if sp == null:
			done.append(index)
			continue
		if _sync_condition_met(sp):
			done.append(index)
	for index in done:
		_complete_sync(index)


func _sync_condition_met(sp: SequenceSyncPoint) -> bool:
	match sp.mode:
		SequenceSyncPoint.Mode.WAIT_CLOCK:
			return get_clock_time(sp.target_clock_id) >= sp.target_time
		SequenceSyncPoint.Mode.WAIT_TRACK_TIME:
			var track := _find_track_by_name(sp.target_track_name)
			if track == null:
				push_warning("SequenceSyncPoint: unknown track '%s'" % sp.target_track_name)
				return true
			return get_clock_time(track.effective_clock_id()) >= sp.target_time
		SequenceSyncPoint.Mode.WAIT_EVENT:
			# Completed via wait machinery; treat as done when not waiting that event.
			return not _waiting
	return true


func _complete_sync(index: int) -> void:
	var sp: SequenceSyncPoint = _sync_active.get(index)
	var waiter: StringName = _sync_paused_clock.get(index, MASTER_CLOCK)
	_sync_active.erase(index)
	_sync_paused_clock.erase(index)
	_clock_paused[waiter] = false
	if waiter == MASTER_CLOCK:
		_pause_followers_of_master(false)
	if sp:
		sync_finished.emit(sp)
	if _sync_active.is_empty():
		_active_sync_tooltip = ""
	else:
		var first: SequenceSyncPoint = _sync_active.values()[0]
		_active_sync_tooltip = first.tooltip_text() if first else ""


func _find_track_by_name(track_name: String) -> SequenceTrack:
	if sequence == null or track_name.is_empty():
		return null
	for t in sequence.tracks:
		if t and t.name == track_name:
			return t
	return null


func find_track_index(track: SequenceTrack) -> int:
	if sequence == null or track == null:
		return -1
	return sequence.tracks.find(track)


func play(from_time: float = -1.0) -> void:
	if sequence == null:
		push_warning("SequencePlayer: no sequence assigned")
		return
	_ClipRegistry.ensure_builtins()
	_rebuild_cache()
	_clear_runtime_state()
	_init_clocks()
	if from_time >= 0.0:
		_set_all_clocks(from_time)
	_playing = true
	_paused = false
	_finish_skipped = false
	started.emit()
	_apply_authority(true)
	_update_all_tracks(true)


func pause() -> void:
	_paused = true


func resume() -> void:
	if _playing:
		_paused = false


func stop() -> void:
	_playing = false
	_paused = false
	clear_active_wait()
	_clear_all_nested()
	_clear_sync_state()
	_apply_authority(false)
	_cleanup_spawned()
	_set_all_clocks(0.0)
	_sync_playhead_from_master()
	playhead_changed.emit(_playhead)


## Skip to EndStatePlan for Animation / Wait / Audio (v1.1), then finish.
func request_skip() -> void:
	if sequence == null:
		return
	if not _playing:
		play(0.0)
	# Nested first (recursive skip).
	for clip_id in _nested_players.keys():
		skip_nested_sequence(clip_id)
	_apply_end_state_plan()
	clear_active_wait()
	_clear_sync_state()
	_set_all_clocks(sequence.duration)
	_sync_playhead_from_master()
	_finish_playback(true)


func begin_scoped_wait(wait: SequenceWait, track: SequenceTrack = null) -> void:
	_clear_wait_internal(false)
	_active_wait = wait
	_active_wait_track = track
	_waiting = true
	var scope := wait.scope if wait else SequenceWait.Scope.MASTER
	if scope == SequenceWait.Scope.TRACK and track != null:
		_wait_paused_clock = track.effective_clock_id()
	else:
		_wait_paused_clock = MASTER_CLOCK
	_clock_paused[_wait_paused_clock] = true
	if _wait_paused_clock == MASTER_CLOCK:
		_pause_followers_of_master(true)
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


func clear_active_wait() -> void:
	_clear_wait_internal(true)


func register_spawned(node: Node, spawn_id: StringName = &"", keep_on_skip: bool = false) -> void:
	if node == null:
		return
	_spawned_nodes.append(node)
	var sid := spawn_id
	if String(sid).is_empty():
		sid = StringName(node.name)
	_spawned_by_id[sid] = node
	_spawn_keep[sid] = keep_on_skip


func get_spawned(spawn_id: StringName) -> Node:
	if not _spawned_by_id.has(spawn_id):
		return null
	var n: Node = _spawned_by_id[spawn_id]
	if n == null or not is_instance_valid(n):
		_spawned_by_id.erase(spawn_id)
		return null
	return n


func list_spawn_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for k in _spawned_by_id.keys():
		var n: Node = _spawned_by_id[k]
		if n != null and is_instance_valid(n):
			out.append(String(k))
	return out


func seek(time: float, fire_events: bool = false) -> void:
	if sequence == null:
		return
	var clamped := clampf(time, 0.0, maxf(sequence.duration, 0.0))
	_set_all_clocks(clamped)
	_sync_playhead_from_master()
	playhead_changed.emit(_playhead)
	if not fire_events or not _playing:
		_sync_clips_visual_only()
		return
	_handle_markers_between(_prev_clock_time.get(MASTER_CLOCK, clamped), clamped)
	if not _playing:
		return
	_update_all_tracks(true)
	if _playhead >= sequence.duration and not _waiting:
		_finish_playback(false)


func seek_preview(time: float) -> void:
	## Scrub while stopped: evaluate active clips at `time` without firing waits/triggers.
	if sequence == null:
		return
	_set_all_clocks(clampf(time, 0.0, maxf(sequence.duration, 0.0)))
	_sync_playhead_from_master()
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
	clear_active_wait()
	_clear_all_nested()
	_clear_sync_state()
	_cleanup_spawned()
	_goto_guard = 0
	_finish_skipped = false


func _clear_all_nested() -> void:
	var ids: Array = _nested_players.keys()
	for clip_id in ids:
		stop_nested_sequence(clip_id)
	_nested_players.clear()
	_nested_waiter_clock.clear()


func _clear_sync_state() -> void:
	for index in _sync_paused_clock.keys():
		var waiter: StringName = _sync_paused_clock[index]
		_clock_paused[waiter] = false
		if waiter == MASTER_CLOCK:
			_pause_followers_of_master(false)
	_sync_armed.clear()
	_sync_active.clear()
	_sync_paused_clock.clear()
	_active_sync_tooltip = ""


func _init_clocks() -> void:
	_clock_time.clear()
	_clock_paused.clear()
	_clock_pause_with_master.clear()
	_prev_clock_time.clear()
	_clock_time[MASTER_CLOCK] = 0.0
	_clock_paused[MASTER_CLOCK] = false
	_clock_pause_with_master[MASTER_CLOCK] = true
	_prev_clock_time[MASTER_CLOCK] = 0.0
	if sequence == null:
		return
	for track in sequence.tracks:
		if track == null:
			continue
		var cid := track.effective_clock_id()
		if not _clock_time.has(cid):
			_clock_time[cid] = 0.0
			_prev_clock_time[cid] = 0.0
			_clock_paused[cid] = false
			# Independent clocks keep running while master waits.
			_clock_pause_with_master[cid] = not track.is_independent()


func _set_all_clocks(t: float) -> void:
	if _clock_time.is_empty():
		_init_clocks()
	for id in _clock_time.keys():
		_prev_clock_time[id] = _clock_time[id]
		_clock_time[id] = t


func _advance_clocks(delta: float) -> void:
	for id in _clock_time.keys():
		_prev_clock_time[id] = _clock_time[id]
		if _clock_paused.get(id, false):
			continue
		_clock_time[id] = float(_clock_time[id]) + delta


func _pause_followers_of_master(paused: bool) -> void:
	for id in _clock_pause_with_master.keys():
		if id == MASTER_CLOCK:
			continue
		if _clock_pause_with_master[id]:
			_clock_paused[id] = paused


func _sync_playhead_from_master() -> void:
	_playhead = float(_clock_time.get(MASTER_CLOCK, 0.0))
	if sequence:
		_playhead = clampf(_playhead, 0.0, maxf(sequence.duration, 0.0))


func _apply_authority(_active: bool) -> void:
	if lock_input:
		get_tree().paused = false # keep sequence running; games can read lock_input
	# Camera lock is advisory in v1 — consumers check `lock_camera`.


func _cleanup_spawned() -> void:
	var kept_nodes: Array[Node] = []
	var kept_ids: Dictionary = {}
	var kept_flags: Dictionary = {}
	for sid in _spawned_by_id.keys():
		var n: Node = _spawned_by_id[sid]
		if n != null and is_instance_valid(n) and bool(_spawn_keep.get(sid, false)):
			kept_nodes.append(n)
			kept_ids[sid] = n
			kept_flags[sid] = true
		elif n != null and is_instance_valid(n):
			n.queue_free()
	for n in _spawned_nodes:
		if n != null and is_instance_valid(n) and not kept_nodes.has(n):
			n.queue_free()
	_spawned_nodes = kept_nodes
	_spawned_by_id = kept_ids
	_spawn_keep = kept_flags


func _finish_playback(skipped: bool) -> void:
	_playing = false
	_paused = false
	_finish_skipped = skipped
	clear_active_wait()
	_clear_all_nested()
	_clear_sync_state()
	_apply_authority(false)
	finished.emit(skipped)


func _apply_end_state_plan() -> void:
	if sequence == null:
		return
	for track in sequence.tracks:
		if track == null or track.muted or _is_track_silenced(track):
			continue
		for clip in track.clips:
			if clip == null:
				continue
			var kind := clip.effective_kind(track)
			# EndStatePlan: animation/wait/audio/spawn/respawn/tween (+ method/signal if run_on_skip).
			match kind:
				&"animation", &"wait", &"audio", &"spawn", &"respawn", &"tween", &"property", &"scene", &"sequence":
					pass
				&"method", &"signal":
					if clip.run_on_skip:
						pass
					else:
						continue
				&"branch":
					continue
				_:
					continue
			var ctx = _make_context(track, clip, false)
			var handler = _ClipRegistry.get_handler(kind)
			if handler:
				handler.apply_skip(ctx)


func _sync_clips_visual_only() -> void:
	if sequence == null:
		return
	for track in sequence.tracks:
		if track == null or track.muted:
			continue
		if _is_track_silenced(track):
			continue
		var t := float(_clock_time.get(track.effective_clock_id(), _playhead))
		for clip in track.clips:
			if clip and clip.contains_time(t):
				_tick_clip(track, clip, t, false)


func _is_track_silenced(track: SequenceTrack) -> bool:
	var any_solo := false
	for t in sequence.tracks:
		if t and t.solo:
			any_solo = true
			break
	if any_solo and not track.solo:
		return true
	return false


func _handle_markers_between(prev: float, now: float) -> void:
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
	_set_all_clocks(m.time)
	_sync_playhead_from_master()
	playhead_changed.emit(_playhead)


func _fire_time_triggers_master() -> void:
	if sequence == null or _clock_paused.get(MASTER_CLOCK, false):
		return
	var prev := float(_prev_clock_time.get(MASTER_CLOCK, _playhead))
	var now := float(_clock_time.get(MASTER_CLOCK, _playhead))
	for i in sequence.triggers.size():
		var tr: SequenceTrigger = sequence.triggers[i]
		if tr == null or tr.fire_when != SequenceTrigger.FireWhen.AT_TIME:
			continue
		if _fired_time_triggers.has(i):
			continue
		if prev < tr.time and now >= tr.time:
			_fired_time_triggers[i] = true
			_execute_trigger(tr)
	_handle_markers_between(prev, now)


func _update_all_tracks(live: bool) -> void:
	if sequence == null:
		return
	for track in sequence.tracks:
		if track == null or track.muted or _is_track_silenced(track):
			continue
		var cid := track.effective_clock_id()
		# TRACK-scoped wait: this track's clock is paused — skip enter/tick.
		if _clock_paused.get(cid, false):
			continue
		var prev := float(_prev_clock_time.get(cid, 0.0))
		var now := float(_clock_time.get(cid, 0.0))
		for clip in track.clips:
			if clip == null:
				continue
			var was_in := _active_clip_ids.has(clip.id)
			var is_in := clip.contains_time(now)
			# Also treat edge from prev→now for clipped steps.
			if not was_in and not is_in and prev < clip.end_time() and now >= clip.start and prev < now:
				# Stepped over entire clip window — enter then exit.
				_active_clip_ids[clip.id] = true
				_on_clip_enter(track, clip)
				_active_clip_ids.erase(clip.id)
				_on_clip_exit(track, clip)
				continue
			if is_in and not was_in:
				_active_clip_ids[clip.id] = true
				_on_clip_enter(track, clip)
			elif is_in and was_in:
				_tick_clip(track, clip, now, live)
			elif was_in and not is_in:
				_active_clip_ids.erase(clip.id)
				_on_clip_exit(track, clip)
	playhead_changed.emit(_playhead)


func _make_context(track: SequenceTrack, clip: SequenceClip, preview: bool):
	var ctx = _ClipContext.new()
	ctx.player = self
	ctx.sequence = sequence
	ctx.track = track
	ctx.clip = clip
	ctx.target = _resolve_clip_target(clip)
	ctx.clock_id = track.effective_clock_id() if track else MASTER_CLOCK
	ctx.preview_scrub = preview
	return ctx


func _on_clip_enter(track: SequenceTrack, clip: SequenceClip) -> void:
	for tr in clip.triggers:
		if tr and tr.fire_when == SequenceTrigger.FireWhen.CLIP_ENTER:
			_execute_trigger(tr)
	var kind := clip.effective_kind(track)
	var ctx = _make_context(track, clip, false)
	var handler = _ClipRegistry.get_handler(kind)
	if handler:
		handler.on_enter(ctx)
	else:
		push_warning("SequencePlayer: unknown clip kind '%s'" % String(kind))
	# Legacy attached wait on non-Wait clips still pauses (scope from SequenceWait).
	if kind != &"wait" and clip.wait:
		begin_scoped_wait(clip.wait, track)


func _on_clip_exit(track: SequenceTrack, clip: SequenceClip) -> void:
	for tr in clip.triggers:
		if tr and tr.fire_when == SequenceTrigger.FireWhen.CLIP_EXIT:
			_execute_trigger(tr)
	var kind := clip.effective_kind(track)
	var ctx = _make_context(track, clip, false)
	var handler = _ClipRegistry.get_handler(kind)
	if handler:
		handler.on_exit(ctx)


func _tick_clip(track: SequenceTrack, clip: SequenceClip, time: float, live: bool) -> void:
	var kind := clip.effective_kind(track)
	var ctx = _make_context(track, clip, not live)
	var local_t := (time - clip.start) * maxf(clip.rate, 0.0001)
	var handler = _ClipRegistry.get_handler(kind)
	if handler:
		handler.on_tick(ctx, local_t)


func _resolve_clip_target(clip: SequenceClip) -> Node:
	if not String(clip.binding_slot).is_empty():
		var n := resolve_slot(clip.binding_slot, clip.target_path)
		if n:
			return n
	if not clip.target_path.is_empty():
		return resolve_path(clip.target_path)
	return null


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
				get_tree().call_group("sequence_bus", "on_sequence_bus", tr.bus_event_name, tr.argument)


func _wait_target(wait: SequenceWait) -> Node:
	if not String(wait.target_slot).is_empty():
		return resolve_slot(wait.target_slot, wait.target_path)
	if not wait.target_path.is_empty():
		return resolve_path(wait.target_path)
	return null


func _poll_wait(delta: float) -> void:
	if _active_wait == null:
		clear_active_wait()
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
	_clear_wait_internal(true)
	if w:
		wait_finished.emit(w)


func _fail_wait(wait: SequenceWait) -> void:
	_clear_wait_internal(true)
	match wait.fail_action:
		SequenceWait.FailAction.GOTO:
			if not String(wait.fail_goto_marker_id).is_empty():
				_goto_marker(wait.fail_goto_marker_id)
			else:
				_abort("wait failed with empty goto")
		SequenceWait.FailAction.CONTINUE:
			pass
		_:
			_abort("wait failed / timed out")


func _clear_wait_internal(unpause: bool) -> void:
	var paused_clock := _wait_paused_clock
	_waiting = false
	_active_wait = null
	_active_wait_track = null
	_wait_deadline = -1.0
	_wait_signal_connected = false
	_wait_paused_clock = &""
	if unpause and not String(paused_clock).is_empty():
		_clock_paused[paused_clock] = false
		if paused_clock == MASTER_CLOCK:
			_pause_followers_of_master(false)


func _abort(reason: String) -> void:
	_playing = false
	_paused = false
	clear_active_wait()
	_apply_authority(false)
	aborted.emit(reason)
