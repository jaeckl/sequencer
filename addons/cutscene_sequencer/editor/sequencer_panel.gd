@tool
extends Control
## Bottom-dock Sequencer: multi-track timeline, scrub, play, markers, bindings.

const TRACK_H := 36
const HEADER_W := 140
const PX_PER_SEC_DEFAULT := 80.0
const HANDLE_W := 6.0

signal sequence_changed

var _plugin: EditorPlugin
var _sequence: SequenceResource
var _player: SequencePlayer

var _px_per_sec: float = PX_PER_SEC_DEFAULT
var _selected_clip: SequenceClip
var _selected_marker: SequenceMarker
var _selected_track: SequenceTrack
var _drag_mode: String = ""
var _drag_clip: SequenceClip
var _drag_marker: SequenceMarker
var _drag_origin_x: float = 0.0
var _drag_origin_start: float = 0.0
var _drag_origin_length: float = 0.0
var _drag_origin_time: float = 0.0

var _seq_path_edit: LineEdit
var _playhead_label: Label
var _binding_label: Label
var _timeline: Control
var _inspector_title: Label
var _inspector_body: VBoxContainer


func setup(plugin: EditorPlugin) -> void:
	_plugin = plugin


func _ready() -> void:
	custom_minimum_size = Vector2(0, 280)
	_build_ui()
	set_process(true)
	_refresh_inspector()
	_update_binding_status()


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(root)

	var toolbar := HBoxContainer.new()
	root.add_child(toolbar)

	_add_tb_btn(toolbar, "New", new_sequence)
	_add_tb_btn(toolbar, "Load", _on_load_pressed)
	_add_tb_btn(toolbar, "Save", _on_save_pressed)
	_seq_path_edit = LineEdit.new()
	_seq_path_edit.placeholder_text = "res://demo/sample_sequence.tres"
	_seq_path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seq_path_edit.custom_minimum_size = Vector2(180, 0)
	toolbar.add_child(_seq_path_edit)
	toolbar.add_child(VSeparator.new())
	_add_tb_btn(toolbar, "Play", play_from_cursor)
	_add_tb_btn(toolbar, "Pause", toggle_pause)
	_add_tb_btn(toolbar, "Stop", stop_playback)
	toolbar.add_child(VSeparator.new())
	_add_tb_btn(toolbar, "+Track", add_track)
	_add_tb_btn(toolbar, "+Clip", add_clip_to_selected)
	_add_tb_btn(toolbar, "+Marker", add_marker_at_playhead)
	_add_tb_btn(toolbar, "+Slot", add_binding_slot)
	_add_tb_btn(toolbar, "Bake stub", bake_selection_stub)
	_playhead_label = Label.new()
	_playhead_label.text = "t=0.00"
	toolbar.add_child(_playhead_label)
	_binding_label = Label.new()
	_binding_label.text = "bindings: —"
	toolbar.add_child(_binding_label)

	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(split)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(scroll)

	_timeline = Control.new()
	_timeline.mouse_filter = Control.MOUSE_FILTER_STOP
	_timeline.draw.connect(_on_timeline_draw)
	_timeline.gui_input.connect(_on_timeline_gui_input)
	scroll.add_child(_timeline)

	var inspector := VBoxContainer.new()
	inspector.custom_minimum_size = Vector2(260, 0)
	split.add_child(inspector)
	_inspector_title = Label.new()
	_inspector_title.text = "Inspector"
	inspector.add_child(_inspector_title)
	var insp_scroll := ScrollContainer.new()
	insp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector.add_child(insp_scroll)
	_inspector_body = VBoxContainer.new()
	_inspector_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_scroll.add_child(_inspector_body)

	_resize_timeline()


func _add_tb_btn(parent: Control, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)


func _on_load_pressed() -> void:
	load_sequence_path(_seq_path_edit.text.strip_edges())


func _on_save_pressed() -> void:
	save_sequence_path(_seq_path_edit.text.strip_edges())


func _process(_delta: float) -> void:
	if _player and _player.is_playing():
		_playhead_label.text = "t=%.2f" % _player.get_playhead()
		_timeline.queue_redraw()


func set_sequence(seq: SequenceResource) -> void:
	_sequence = seq
	_selected_clip = null
	_selected_marker = null
	_ensure_player()
	if _player:
		_player.sequence = _sequence
	_resize_timeline()
	_timeline.queue_redraw()
	_refresh_inspector()
	_update_binding_status()
	sequence_changed.emit()


func get_sequence() -> SequenceResource:
	return _sequence


func _ensure_player() -> void:
	if _player and is_instance_valid(_player):
		return
	_player = SequencePlayer.new()
	_player.name = "SequencerPreviewPlayer"
	_player.process_in_editor = true
	add_child(_player)
	_player.playhead_changed.connect(func(_t): _timeline.queue_redraw())
	_player.binding_missing.connect(func(_s): _update_binding_status())
	_player.finished.connect(func(): _timeline.queue_redraw())


func _edited_scene_root() -> Node:
	if _plugin == null:
		return null
	var ei := _plugin.get_editor_interface()
	if ei == null:
		return null
	return ei.get_edited_scene_root()


func _resize_timeline() -> void:
	if _timeline == null:
		return
	var dur := 5.0
	var tracks := 1
	if _sequence:
		dur = maxf(_sequence.duration, 1.0)
		tracks = maxi(_sequence.tracks.size(), 1)
	_timeline.custom_minimum_size = Vector2(HEADER_W + dur * _px_per_sec + 120.0, 24 + tracks * TRACK_H + 40)


func new_sequence() -> void:
	var seq := SequenceResource.new()
	seq.title = "New Sequence"
	seq.duration = 5.0
	var track := SequenceTrack.new()
	track.name = "Property"
	track.kind = SequenceTrack.Kind.PROPERTY
	seq.tracks.append(track)
	set_sequence(seq)
	_seq_path_edit.text = ""


func load_sequence_path(path: String) -> void:
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("Sequencer: path not found: %s" % path)
		return
	var res := load(path)
	if res is SequenceResource:
		set_sequence(res.duplicate(true) if false else res)
		_seq_path_edit.text = path
	else:
		push_warning("Sequencer: not a SequenceResource: %s" % path)


func save_sequence_path(path: String) -> void:
	if _sequence == null:
		return
	if path.is_empty():
		path = _seq_path_edit.text
	if path.is_empty():
		push_warning("Sequencer: set a .tres path to save")
		return
	_sequence.ensure_clip_ids()
	var err := ResourceSaver.save(_sequence, path)
	if err != OK:
		push_warning("Sequencer: save failed (%s)" % err)
	else:
		_seq_path_edit.text = path


func play_from_cursor() -> void:
	_ensure_player()
	_reattach_player_to_scene()
	if _player == null or _sequence == null:
		return
	_player.sequence = _sequence
	_player.play(_player.get_playhead())


func toggle_pause() -> void:
	if _player == null:
		return
	if _player.is_playing():
		_player.pause()
	else:
		_player.resume()


func stop_playback() -> void:
	if _player:
		_player.stop()
		_timeline.queue_redraw()


func add_track() -> void:
	if _sequence == null:
		new_sequence()
	var t := SequenceTrack.new()
	t.name = "Track %d" % (_sequence.tracks.size() + 1)
	t.kind = SequenceTrack.Kind.PROPERTY
	_sequence.tracks.append(t)
	_resize_timeline()
	_timeline.queue_redraw()
	_mark_dirty()


func add_clip_to_selected() -> void:
	if _sequence == null:
		return
	var track := _selected_track
	if track == null and _sequence.tracks.size() > 0:
		track = _sequence.tracks[0]
	if track == null:
		return
	var clip := SequenceClip.new()
	clip.id = StringName("clip_%d" % Time.get_ticks_msec())
	clip.start = _player.get_playhead() if _player else 0.0
	clip.length = 1.0
	clip.property_path = "modulate"
	clip.property_from = Color.WHITE
	clip.property_to = Color(1, 0.4, 0.2, 1)
	if _sequence.bindings.size() > 0:
		clip.binding_slot = _sequence.bindings[0].slot_name
	track.clips.append(clip)
	_selected_clip = clip
	_selected_marker = null
	_timeline.queue_redraw()
	_refresh_inspector()
	_mark_dirty()


func add_marker_at_playhead() -> void:
	if _sequence == null:
		return
	var m := SequenceMarker.new()
	m.id = StringName("m_%d" % Time.get_ticks_msec())
	m.time = _player.get_playhead() if _player else 0.0
	m.label = String(m.id)
	_sequence.markers.append(m)
	_selected_marker = m
	_selected_clip = null
	_timeline.queue_redraw()
	_refresh_inspector()
	_mark_dirty()


func add_binding_slot() -> void:
	if _sequence == null:
		new_sequence()
	var b := SequenceBinding.new()
	b.slot_name = StringName("slot_%d" % _sequence.bindings.size())
	_sequence.bindings.append(b)
	_refresh_inspector()
	_update_binding_status()
	_mark_dirty()


func bake_selection_stub() -> void:
	if _sequence == null:
		return
	var root := _edited_scene_root()
	var ap: AnimationPlayer = null
	if root:
		ap = _find_first_animation_player(root)
	if ap == null:
		push_warning("Sequencer bake: no AnimationPlayer — creating stub clip only")
	var track := _selected_track
	if track == null:
		if _sequence.tracks.is_empty():
			add_track()
		track = _sequence.tracks[0]
	var clip := SequenceClip.new()
	clip.id = StringName("baked_%d" % Time.get_ticks_msec())
	clip.start = _player.get_playhead() if _player else 0.0
	clip.length = 1.0
	clip.animation_name = &"(bake stub)"
	if ap and root:
		clip.target_path = root.get_path_to(ap)
		track.kind = SequenceTrack.Kind.ANIMATION
	track.clips.append(clip)
	_selected_clip = clip
	_timeline.queue_redraw()
	_refresh_inspector()
	_mark_dirty()


func _find_first_animation_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var found := _find_first_animation_player(c)
		if found:
			return found
	return null


func _reattach_player_to_scene() -> void:
	var root := _edited_scene_root()
	if _player == null:
		return
	_player.binding_root = root
	_player.binding_overrides.clear()
	if _sequence == null or root == null:
		return
	for b in _sequence.bindings:
		if b == null:
			continue
		var node := root.get_node_or_null(b.default_path)
		if node:
			_player.binding_overrides[b.slot_name] = node


func _mark_dirty() -> void:
	if _sequence:
		_sequence.emit_changed()
	sequence_changed.emit()


func _on_timeline_draw() -> void:
	var c := _timeline
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.12, 0.13, 0.15))
	var dur := _sequence.duration if _sequence else 5.0
	c.draw_rect(Rect2(HEADER_W, 0, c.size.x - HEADER_W, 22), Color(0.16, 0.17, 0.2))
	var t := 0.0
	while t <= dur + 0.001:
		var x := HEADER_W + t * _px_per_sec
		c.draw_line(Vector2(x, 0), Vector2(x, 22), Color(0.35, 0.35, 0.4))
		c.draw_string(ThemeDB.fallback_font, Vector2(x + 2, 16), "%.1f" % t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.75, 0.75, 0.8))
		t += 0.5

	if _sequence == null:
		c.draw_string(ThemeDB.fallback_font, Vector2(HEADER_W + 8, 48), "New Sequence to begin", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.7, 0.7, 0.75))
		return

	for i in _sequence.tracks.size():
		var track: SequenceTrack = _sequence.tracks[i]
		var y := 24.0 + i * TRACK_H
		var bg := Color(0.18, 0.19, 0.22) if i % 2 == 0 else Color(0.15, 0.16, 0.19)
		if track and track.muted:
			bg = bg.darkened(0.25)
		c.draw_rect(Rect2(0, y, c.size.x, TRACK_H - 2), bg)
		c.draw_rect(Rect2(0, y, HEADER_W, TRACK_H - 2), Color(0.22, 0.23, 0.27))
		var label := track.name if track else "?"
		if track:
			label += " [%s]" % track.kind_name()
			if track.solo:
				label += " S"
			if track.muted:
				label += " M"
		c.draw_string(ThemeDB.fallback_font, Vector2(6, y + 22), label, HORIZONTAL_ALIGNMENT_LEFT, HEADER_W - 10, 12, Color(0.9, 0.9, 0.92))
		if track == null:
			continue
		for clip in track.clips:
			if clip:
				_draw_clip(c, clip, y)

	for m in _sequence.markers:
		if m == null:
			continue
		var mx := HEADER_W + m.time * _px_per_sec
		var col := Color(1.0, 0.85, 0.2) if m != _selected_marker else Color(1.0, 0.5, 0.1)
		c.draw_line(Vector2(mx, 0), Vector2(mx, c.size.y), col, 2.0)
		c.draw_string(ThemeDB.fallback_font, Vector2(mx + 3, 36), String(m.id), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)

	var ph := _player.get_playhead() if _player else 0.0
	var px := HEADER_W + ph * _px_per_sec
	c.draw_line(Vector2(px, 0), Vector2(px, c.size.y), Color(0.95, 0.35, 0.35), 2.0)


func _draw_clip(c: Control, clip: SequenceClip, y: float) -> void:
	var x := HEADER_W + clip.start * _px_per_sec
	var w := maxf(clip.length * _px_per_sec, 8.0)
	var selected := clip == _selected_clip
	var col := Color(0.25, 0.55, 0.85, 0.9) if selected else Color(0.2, 0.45, 0.7, 0.85)
	c.draw_rect(Rect2(x, y + 4, w, TRACK_H - 10), col)
	c.draw_rect(Rect2(x, y + 4, HANDLE_W, TRACK_H - 10), Color(0.9, 0.9, 1.0, 0.8))
	c.draw_rect(Rect2(x + w - HANDLE_W, y + 4, HANDLE_W, TRACK_H - 10), Color(0.9, 0.9, 1.0, 0.8))
	var text := String(clip.id)
	if not clip.property_path.is_empty():
		text = clip.property_path
	elif not String(clip.animation_name).is_empty():
		text = String(clip.animation_name)
	c.draw_string(ThemeDB.fallback_font, Vector2(x + HANDLE_W + 2, y + 22), text, HORIZONTAL_ALIGNMENT_LEFT, w - HANDLE_W * 2 - 4, 11, Color.WHITE)


func _on_timeline_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_on_press(mb.position)
			else:
				_drag_mode = ""
				_drag_clip = null
				_drag_marker = null
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_px_per_sec = clampf(_px_per_sec * 1.1, 20.0, 400.0)
			_resize_timeline()
			_timeline.queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_px_per_sec = clampf(_px_per_sec / 1.1, 20.0, 400.0)
			_resize_timeline()
			_timeline.queue_redraw()
	elif event is InputEventMouseMotion:
		if _drag_mode != "":
			_on_drag((event as InputEventMouseMotion).position)


func _on_press(pos: Vector2) -> void:
	if _sequence == null:
		return
	if pos.x < HEADER_W and pos.y >= 24.0:
		var ti := int((pos.y - 24.0) / TRACK_H)
		if ti >= 0 and ti < _sequence.tracks.size():
			_selected_track = _sequence.tracks[ti]
			if pos.x < 40:
				_selected_track.muted = not _selected_track.muted
			elif pos.x < 80:
				_selected_track.solo = not _selected_track.solo
			_timeline.queue_redraw()
			_refresh_inspector()
			return

	for m in _sequence.markers:
		if m == null:
			continue
		var mx := HEADER_W + m.time * _px_per_sec
		if absf(pos.x - mx) <= 6.0:
			_selected_marker = m
			_selected_clip = null
			_drag_mode = "marker"
			_drag_marker = m
			_drag_origin_x = pos.x
			_drag_origin_time = m.time
			_refresh_inspector()
			_timeline.queue_redraw()
			return

	for i in _sequence.tracks.size():
		var track: SequenceTrack = _sequence.tracks[i]
		var y := 24.0 + i * TRACK_H
		if pos.y < y or pos.y > y + TRACK_H:
			continue
		_selected_track = track
		if track == null:
			continue
		for clip in track.clips:
			if clip == null:
				continue
			var x := HEADER_W + clip.start * _px_per_sec
			var w := maxf(clip.length * _px_per_sec, 8.0)
			if pos.x < x or pos.x > x + w:
				continue
			_selected_clip = clip
			_selected_marker = null
			_drag_clip = clip
			_drag_origin_x = pos.x
			_drag_origin_start = clip.start
			_drag_origin_length = clip.length
			if pos.x <= x + HANDLE_W:
				_drag_mode = "clip_left"
			elif pos.x >= x + w - HANDLE_W:
				_drag_mode = "clip_right"
			else:
				_drag_mode = "clip_move"
			_refresh_inspector()
			_timeline.queue_redraw()
			return

	if pos.x >= HEADER_W:
		_drag_mode = "scrub"
		_scrub_to(pos.x)
		_selected_clip = null
		_selected_marker = null
		_refresh_inspector()


func _on_drag(pos: Vector2) -> void:
	match _drag_mode:
		"scrub":
			_scrub_to(pos.x)
		"clip_move":
			if _drag_clip:
				var dt := (pos.x - _drag_origin_x) / _px_per_sec
				_drag_clip.start = maxf(0.0, _drag_origin_start + dt)
				_timeline.queue_redraw()
				_refresh_inspector()
				_mark_dirty()
		"clip_left":
			if _drag_clip:
				var dt := (pos.x - _drag_origin_x) / _px_per_sec
				var new_start := maxf(0.0, _drag_origin_start + dt)
				var end_t := _drag_origin_start + _drag_origin_length
				_drag_clip.start = minf(new_start, end_t - 0.05)
				_drag_clip.length = end_t - _drag_clip.start
				_timeline.queue_redraw()
				_refresh_inspector()
				_mark_dirty()
		"clip_right":
			if _drag_clip:
				var dt := (pos.x - _drag_origin_x) / _px_per_sec
				_drag_clip.length = maxf(0.05, _drag_origin_length + dt)
				_timeline.queue_redraw()
				_refresh_inspector()
				_mark_dirty()
		"marker":
			if _drag_marker:
				var dt := (pos.x - _drag_origin_x) / _px_per_sec
				_drag_marker.time = maxf(0.0, _drag_origin_time + dt)
				_timeline.queue_redraw()
				_refresh_inspector()
				_mark_dirty()


func _scrub_to(x: float) -> void:
	_ensure_player()
	var t := maxf(0.0, (x - HEADER_W) / _px_per_sec)
	if _sequence:
		t = minf(t, _sequence.duration)
	_reattach_player_to_scene()
	_player.sequence = _sequence
	if _player.is_playing():
		_player.seek(t, true)
	else:
		_player.seek_preview(t)
	_playhead_label.text = "t=%.2f" % t
	_timeline.queue_redraw()


func _refresh_inspector() -> void:
	if _inspector_body == null:
		return
	for child in _inspector_body.get_children():
		child.queue_free()
	if _selected_clip:
		_inspector_title.text = "Clip"
		_add_insp_line("id", String(_selected_clip.id), func(v): _selected_clip.id = StringName(v))
		_add_insp_float("start", _selected_clip.start, func(v): _selected_clip.start = v)
		_add_insp_float("length", _selected_clip.length, func(v): _selected_clip.length = v)
		_add_insp_float("rate", _selected_clip.rate, func(v): _selected_clip.rate = v)
		_add_insp_line("binding_slot", String(_selected_clip.binding_slot), func(v): _selected_clip.binding_slot = StringName(v))
		_add_insp_line("target_path", String(_selected_clip.target_path), func(v): _selected_clip.target_path = NodePath(v))
		_add_insp_line("property_path", _selected_clip.property_path, func(v): _selected_clip.property_path = v)
		_add_insp_line("animation_name", String(_selected_clip.animation_name), func(v): _selected_clip.animation_name = StringName(v))
		_add_insp_line("signal_name", String(_selected_clip.signal_name), func(v): _selected_clip.signal_name = StringName(v))
		_add_wait_button(_selected_clip)
	elif _selected_marker:
		_inspector_title.text = "Marker"
		_add_insp_line("id", String(_selected_marker.id), func(v): _selected_marker.id = StringName(v))
		_add_insp_float("time", _selected_marker.time, func(v): _selected_marker.time = v)
		_add_insp_line("goto_target_id", String(_selected_marker.goto_target_id), func(v): _selected_marker.goto_target_id = StringName(v))
		_add_insp_line("label", _selected_marker.label, func(v): _selected_marker.label = v)
	elif _selected_track:
		_inspector_title.text = "Track"
		_add_insp_line("name", _selected_track.name, func(v): _selected_track.name = v)
		_add_insp_track_kind(_selected_track)
	elif _sequence:
		_inspector_title.text = "Sequence"
		_add_insp_line("title", _sequence.title, func(v): _sequence.title = v)
		_add_insp_float("duration", _sequence.duration, func(v):
			_sequence.duration = v
			_resize_timeline()
		)
		_add_bindings_list()
	else:
		_inspector_title.text = "Inspector"
		var l := Label.new()
		l.text = "No sequence"
		_inspector_body.add_child(l)


func _add_insp_line(label: String, value: String, setter: Callable) -> void:
	var row := HBoxContainer.new()
	var lab := Label.new()
	lab.text = label
	lab.custom_minimum_size = Vector2(100, 0)
	var edit := LineEdit.new()
	edit.text = value
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.text_submitted.connect(func(t):
		setter.call(t)
		_mark_dirty()
		_timeline.queue_redraw()
		_update_binding_status()
	)
	edit.focus_exited.connect(func():
		setter.call(edit.text)
		_mark_dirty()
		_timeline.queue_redraw()
		_update_binding_status()
	)
	row.add_child(lab)
	row.add_child(edit)
	_inspector_body.add_child(row)


func _add_insp_float(label: String, value: float, setter: Callable) -> void:
	var row := HBoxContainer.new()
	var lab := Label.new()
	lab.text = label
	lab.custom_minimum_size = Vector2(100, 0)
	var spin := SpinBox.new()
	spin.min_value = 0.0
	spin.max_value = 9999.0
	spin.step = 0.01
	spin.value = value
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.value_changed.connect(func(v):
		setter.call(v)
		_mark_dirty()
		_timeline.queue_redraw()
	)
	row.add_child(lab)
	row.add_child(spin)
	_inspector_body.add_child(row)


func _add_insp_track_kind(track: SequenceTrack) -> void:
	var row := HBoxContainer.new()
	var lab := Label.new()
	lab.text = "kind"
	lab.custom_minimum_size = Vector2(100, 0)
	var opt := OptionButton.new()
	for k in ["animation", "scene", "audio", "camera", "signal", "property"]:
		opt.add_item(k)
	opt.select(int(track.kind))
	opt.item_selected.connect(func(i):
		track.kind = i as SequenceTrack.Kind
		_mark_dirty()
		_timeline.queue_redraw()
	)
	row.add_child(lab)
	row.add_child(opt)
	_inspector_body.add_child(row)


func _add_wait_button(clip: SequenceClip) -> void:
	var btn := Button.new()
	btn.text = "Add timeout wait (1s)" if clip.wait == null else "Wait: TIMEOUT"
	btn.pressed.connect(func():
		if clip.wait == null:
			var w := SequenceWait.new()
			w.wait_kind = SequenceWait.WaitKind.TIMEOUT
			w.timeout_sec = 1.0
			clip.wait = w
		_refresh_inspector()
		_mark_dirty()
	)
	_inspector_body.add_child(btn)
	if clip.wait:
		_add_insp_float("wait_timeout", clip.wait.timeout_sec, func(v): clip.wait.timeout_sec = v)


func _add_bindings_list() -> void:
	var title := Label.new()
	title.text = "Bindings"
	_inspector_body.add_child(title)
	if _sequence == null:
		return
	for b in _sequence.bindings:
		if b == null:
			continue
		var row := HBoxContainer.new()
		var name_e := LineEdit.new()
		name_e.text = String(b.slot_name)
		name_e.placeholder_text = "slot"
		name_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_e.focus_exited.connect(func():
			b.slot_name = StringName(name_e.text)
			_mark_dirty()
			_update_binding_status()
		)
		var path_e := LineEdit.new()
		path_e.text = String(b.default_path)
		path_e.placeholder_text = "NodePath"
		path_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		path_e.focus_exited.connect(func():
			b.default_path = NodePath(path_e.text)
			_mark_dirty()
			_update_binding_status()
		)
		row.add_child(name_e)
		row.add_child(path_e)
		_inspector_body.add_child(row)


func _update_binding_status() -> void:
	if _binding_label == null:
		return
	if _sequence == null:
		_binding_label.text = "bindings: —"
		_binding_label.modulate = Color.WHITE
		return
	var missing := PackedStringArray()
	var root := _edited_scene_root()
	for b in _sequence.bindings:
		if b == null or not b.required:
			continue
		var ok := false
		if root and not b.default_path.is_empty():
			ok = root.get_node_or_null(b.default_path) != null
		if not ok:
			missing.append(String(b.slot_name))
	if missing.is_empty():
		_binding_label.text = "bindings: ok (%d)" % _sequence.bindings.size()
		_binding_label.modulate = Color(0.5, 0.9, 0.5)
	else:
		_binding_label.text = "missing: %s" % ", ".join(missing)
		_binding_label.modulate = Color(1.0, 0.45, 0.35)
