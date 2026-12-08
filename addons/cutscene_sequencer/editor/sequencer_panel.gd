@tool
extends VBoxContainer
## Bottom-dock Sequencer: multi-track timeline, scrub, play, markers, bindings.

const IMPORT_DIALOG_SCRIPT := preload("res://addons/cutscene_sequencer/editor/animation_import_dialog.gd")
const _ClipRegistry := preload("res://addons/cutscene_sequencer/runtime/sequence_clip_registry.gd")

# Compact Animation-track-like lanes (clips have no tall “content” area).
const LANE_H_MIN := 28.0
const LANE_H_MAX := 36.0
const LANE_PAD_BOTTOM := 8.0
const HEADER_W := 200
const INSPECTOR_MIN_W := 200
const INSPECTOR_MAX_W := 280
const RULER_H := 24
const MARKER_ROW_H := 18.0
const PX_PER_SEC_DEFAULT := 56.0
const HANDLE_W := 6.0
const CLIP_INSET := 3.0
const CLIP_RADIUS := 4
const HEADER_ICON := 16.0
const HEADER_BTN_W := 18.0
const HEADER_BTN_GAP := 2.0
const SNAP_STEPS := [0.05, 0.1, 0.25, 0.5, 1.0]
const DEFAULT_LIBRARY_PATH := "res://demo/sample_sequence_library.tres"

# Toolbar PopupMenu ids (AnimationPlayerEditor / AnimationTrackEditor style).
const MENU_SEQ_NEW := 1
const MENU_SEQ_DUPLICATE := 2
const MENU_SEQ_RENAME := 3
const MENU_SEQ_REMOVE := 4
const MENU_SEQ_LOAD_LIBRARY := 5
const MENU_SEQ_SAVE_LIBRARY := 6
const MENU_SEQ_ADD_FROM_FILE := 7
const MENU_ADD_TRACK := 10
const MENU_ADD_MARKER := 11
const MENU_ADD_SLOT := 12
const MENU_ADD_IMPORT := 13
const MENU_ADD_CLIP_BASE := 200
const MENU_SNAP_STEP_BASE := 100

# Name dialog ops (AnimationPlayerEditor name_dialog_op pattern).
const NAME_OP_NEW := 0
const NAME_OP_RENAME := 1
const NAME_OP_DUPLICATE := 2

signal sequence_changed

var _plugin: EditorPlugin
var _sequence: SequenceResource
var _player: SequencePlayer

var _px_per_sec: float = PX_PER_SEC_DEFAULT
var _lane_h: float = LANE_H_MIN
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

# Freeform timeline assists (not Machine-style fixed sections).
var _show_grid: bool = true
var _snap_enabled: bool = true
var _snap_step: float = 0.1

var _library: SequenceLibrary
var _library_path: String = DEFAULT_LIBRARY_PATH
var _current_seq_name: StringName = &""
var _seq_picker: OptionButton
var _playhead_label: Label
var _binding_label: Label
var _btn_play: Button
var _btn_pause: Button
var _btn_stop: Button
var _btn_import: Button
var _grid_toggle: Button
var _snap_toggle: Button
var _menu_sequence: MenuButton
var _menu_add: MenuButton
var _menu_snap: MenuButton
var _library_file_dialog: EditorFileDialog
var _name_dialog: ConfirmationDialog
var _name_title: Label
var _name_edit: LineEdit
var _name_dialog_op: int = NAME_OP_NEW
var _remove_dialog: ConfirmationDialog
var _timeline: Control
var _timeline_scroll: ScrollContainer
var _main_split: HSplitContainer
var _inspector_title: Label
var _inspector_body: VBoxContainer
var _clip_style: StyleBoxFlat
var _clip_handle_style: StyleBoxFlat
var _import_dialog: ConfirmationDialog
var _suppress_picker_signal: bool = false


func setup(plugin: EditorPlugin) -> void:
	_plugin = plugin


func _ready() -> void:
	_ClipRegistry.ensure_builtins()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(640, 420)
	_clip_style = StyleBoxFlat.new()
	_clip_style.set_corner_radius_all(CLIP_RADIUS)
	_clip_style.content_margin_left = 2
	_clip_style.content_margin_right = 2
	_clip_handle_style = StyleBoxFlat.new()
	_clip_handle_style.set_corner_radius_all(2)
	_build_ui()
	set_process(true)
	resized.connect(_on_panel_resized)
	_refresh_inspector()
	_update_binding_status()
	call_deferred("_on_panel_resized")
	call_deferred("_try_load_default_demo")


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_refresh_toolbar_icons()


func _build_ui() -> void:
	# This panel IS the VBox — avoid an anchored child that can end up 0×0 in the bottom dock.
	var toolbar := HBoxContainer.new()
	toolbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_theme_constant_override(&"separation", 2)
	add_child(toolbar)

	# Transport — AnimationPlayerEditor FlatButton icons.
	_btn_play = _add_tb_icon_btn(toolbar, &"Play", "Play from playhead", play_from_cursor)
	_btn_pause = _add_tb_icon_btn(toolbar, &"Pause", "Pause / resume", toggle_pause)
	_btn_stop = _add_tb_icon_btn(toolbar, &"Stop", "Stop playback", stop_playback)
	toolbar.add_child(VSeparator.new())

	# Sequence tools + named picker — AnimationPlayerEditor "Animation" MenuButton + OptionButton.
	_menu_sequence = MenuButton.new()
	_menu_sequence.text = "Sequence"
	_menu_sequence.flat = false
	_menu_sequence.tooltip_text = "Sequence tools"
	var seq_popup := _menu_sequence.get_popup()
	seq_popup.add_icon_item(_editor_icon(&"New"), "New…", MENU_SEQ_NEW)
	seq_popup.add_separator()
	seq_popup.add_icon_item(_editor_icon(&"Duplicate"), "Duplicate…", MENU_SEQ_DUPLICATE)
	seq_popup.add_separator()
	seq_popup.add_icon_item(_editor_icon(&"Rename"), "Rename…", MENU_SEQ_RENAME)
	seq_popup.add_icon_item(_editor_icon(&"Remove"), "Remove", MENU_SEQ_REMOVE)
	seq_popup.add_separator()
	seq_popup.add_icon_item(_editor_icon(&"Load"), "Open Library…", MENU_SEQ_LOAD_LIBRARY)
	seq_popup.add_icon_item(_editor_icon(&"Save"), "Save Library", MENU_SEQ_SAVE_LIBRARY)
	seq_popup.add_icon_item(_editor_icon(&"Add"), "Add Sequence from File…", MENU_SEQ_ADD_FROM_FILE)
	seq_popup.id_pressed.connect(_on_sequence_menu)
	seq_popup.about_to_popup.connect(_update_sequence_menu_disabled)
	toolbar.add_child(_menu_sequence)

	_seq_picker = OptionButton.new()
	_seq_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seq_picker.custom_minimum_size = Vector2(160, 0)
	_seq_picker.clip_text = true
	_seq_picker.fit_to_longest_item = false
	_seq_picker.tooltip_text = "Sequences in the active SequenceLibrary"
	_seq_picker.item_selected.connect(_on_sequence_picked)
	toolbar.add_child(_seq_picker)
	toolbar.add_child(VSeparator.new())

	# Add / import — AnimationTimelineEdit "Add Track" MenuButton + icon import.
	_menu_add = MenuButton.new()
	_menu_add.flat = true
	_menu_add.tooltip_text = "Add track, marker, or binding slot"
	var add_popup := _menu_add.get_popup()
	add_popup.add_icon_item(_editor_icon(&"Add"), "Add Track", MENU_ADD_TRACK)
	add_popup.add_icon_item(_editor_icon(&"Key"), "Add Marker", MENU_ADD_MARKER)
	add_popup.add_icon_item(_editor_icon(&"Groups"), "Add Binding Slot", MENU_ADD_SLOT)
	add_popup.add_separator()
	add_popup.add_icon_item(_editor_icon(&"Animation"), "Import Animation…", MENU_ADD_IMPORT)
	add_popup.add_separator()
	_ClipRegistry.ensure_builtins()
	var clip_kinds: PackedStringArray = _ClipRegistry.list_authoring_ids()
	for i in clip_kinds.size():
		var kid := clip_kinds[i]
		var info: Dictionary = _ClipRegistry.get_info(StringName(kid))
		var icon_name: StringName = info.get("icon", &"Node") as StringName
		add_popup.add_icon_item(_editor_icon(icon_name), "Add %s Clip" % String(info.get("label", kid)), MENU_ADD_CLIP_BASE + i)
		add_popup.set_item_metadata(add_popup.get_item_index(MENU_ADD_CLIP_BASE + i), kid)
	add_popup.id_pressed.connect(_on_add_menu)
	toolbar.add_child(_menu_add)

	_btn_import = _add_tb_icon_btn(toolbar, &"Animation", "Import animation clip from PackedScene", open_animation_import)
	toolbar.add_child(VSeparator.new())

	# Grid / Snap — AnimationTrackEditor snap toggle + options menu (onion-style).
	_grid_toggle = _add_tb_icon_btn(toolbar, &"Grid", "Show vertical grid lines", Callable())
	_grid_toggle.toggle_mode = true
	_grid_toggle.button_pressed = _show_grid
	_grid_toggle.toggled.connect(_on_grid_toggled)

	_snap_toggle = _add_tb_icon_btn(toolbar, &"Snap", "Snap clip / marker / scrub times", Callable())
	_snap_toggle.toggle_mode = true
	_snap_toggle.button_pressed = _snap_enabled
	_snap_toggle.toggled.connect(_on_snap_toggled)

	_menu_snap = MenuButton.new()
	_menu_snap.flat = false
	_menu_snap.theme_type_variation = &"FlatMenuButton"
	_menu_snap.tooltip_text = "Snap step"
	_rebuild_snap_menu()
	_menu_snap.get_popup().id_pressed.connect(_on_snap_menu)
	toolbar.add_child(_menu_snap)

	_playhead_label = Label.new()
	_playhead_label.text = "t=0.00"
	_playhead_label.tooltip_text = "Playhead time (seconds)"
	toolbar.add_child(_playhead_label)
	_binding_label = Label.new()
	_binding_label.text = "bindings: —"
	toolbar.add_child(_binding_label)

	call_deferred("_refresh_toolbar_icons")

	_import_dialog = IMPORT_DIALOG_SCRIPT.new()
	if _plugin:
		_import_dialog.setup_editor(_plugin.get_editor_interface())
	_import_dialog.import_requested.connect(_on_animation_import)
	add_child(_import_dialog)

	# AnimationPlayerEditor-style name dialog for New / Rename / Duplicate.
	_name_dialog = ConfirmationDialog.new()
	_name_dialog.title = "Create New Sequence"
	_name_dialog.ok_button_text = "OK"
	_name_dialog.dialog_hide_on_ok = false
	var name_vb := VBoxContainer.new()
	_name_dialog.add_child(name_vb)
	_name_title = Label.new()
	_name_title.text = "Sequence Name:"
	name_vb.add_child(_name_title)
	_name_edit = LineEdit.new()
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_vb.add_child(_name_edit)
	_name_dialog.register_text_enter(_name_edit)
	_name_dialog.confirmed.connect(_on_name_dialog_confirmed)
	add_child(_name_dialog)

	_remove_dialog = ConfirmationDialog.new()
	_remove_dialog.title = "Remove Sequence"
	_remove_dialog.dialog_text = "Remove the selected sequence from the library?"
	_remove_dialog.ok_button_text = "Remove"
	_remove_dialog.confirmed.connect(_on_remove_sequence_confirmed)
	add_child(_remove_dialog)

	_main_split = HSplitContainer.new()
	_main_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Timeline expands; inspector stays near INSPECTOR_MIN_W (clamped on drag).
	_main_split.split_offset = 0
	_main_split.dragged.connect(_on_main_split_dragged)
	add_child(_main_split)
	call_deferred("_pin_inspector_width")

	_timeline_scroll = ScrollContainer.new()
	_timeline_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timeline_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_timeline_scroll.size_flags_stretch_ratio = 4.0
	_timeline_scroll.custom_minimum_size = Vector2(320, RULER_H + MARKER_ROW_H + LANE_H_MIN * 2.0)
	_timeline_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_timeline_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var scroll_sb := StyleBoxFlat.new()
	scroll_sb.bg_color = _theme_color(&"dark_color_1", &"Editor", Color(0.12, 0.13, 0.15))
	scroll_sb.set_content_margin_all(0)
	_timeline_scroll.add_theme_stylebox_override(&"panel", scroll_sb)
	_main_split.add_child(_timeline_scroll)

	_timeline = Control.new()
	_timeline.mouse_filter = Control.MOUSE_FILTER_STOP
	# Fill the tracks view: canvas expands to dock height; lanes stay compact.
	_timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timeline.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_timeline.draw.connect(_on_timeline_draw)
	_timeline.gui_input.connect(_on_timeline_gui_input)
	_timeline_scroll.add_child(_timeline)
	_timeline_scroll.resized.connect(_on_panel_resized)

	var inspector := VBoxContainer.new()
	inspector.custom_minimum_size = Vector2(INSPECTOR_MIN_W, 0)
	inspector.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector.size_flags_horizontal = Control.SIZE_FILL
	_main_split.add_child(inspector)
	_inspector_title = Label.new()
	_inspector_title.text = "Inspector"
	inspector.add_child(_inspector_title)
	var insp_scroll := ScrollContainer.new()
	insp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	insp_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector.add_child(insp_scroll)
	_inspector_body = VBoxContainer.new()
	_inspector_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_scroll.add_child(_inspector_body)

	_resize_timeline()


func _add_tb_icon_btn(parent: Control, icon_name: StringName, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.flat = true
	b.theme_type_variation = &"FlatButton"
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	var tex := _editor_icon(icon_name)
	if tex:
		b.icon = tex
	else:
		b.text = String(icon_name)
	if cb.is_valid():
		b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _refresh_toolbar_icons() -> void:
	_set_btn_icon(_btn_play, &"Play")
	_set_btn_icon(_btn_pause, &"Pause")
	_set_btn_icon(_btn_stop, &"Stop")
	_set_btn_icon(_btn_import, &"Animation")
	_set_btn_icon(_grid_toggle, &"Grid", [&"EditorGrid", &"TileSet"])
	_set_btn_icon(_snap_toggle, &"Snap")
	if _menu_add:
		_set_menu_button_icon(_menu_add, &"Add")
	if _menu_snap:
		_set_menu_button_icon(_menu_snap, &"GuiTabMenuHl", [&"GuiTabMenu", &"ArrowDown"])
	if _menu_sequence:
		var sp := _menu_sequence.get_popup()
		_set_popup_icon(sp, MENU_SEQ_NEW, &"New", [&"Document"])
		_set_popup_icon(sp, MENU_SEQ_DUPLICATE, &"Duplicate", [&"ActionCopy"])
		_set_popup_icon(sp, MENU_SEQ_RENAME, &"Rename", [&"Edit"])
		_set_popup_icon(sp, MENU_SEQ_REMOVE, &"Remove")
		_set_popup_icon(sp, MENU_SEQ_LOAD_LIBRARY, &"Load")
		_set_popup_icon(sp, MENU_SEQ_SAVE_LIBRARY, &"Save")
		_set_popup_icon(sp, MENU_SEQ_ADD_FROM_FILE, &"Add")
	if _menu_add:
		var ap := _menu_add.get_popup()
		_set_popup_icon(ap, MENU_ADD_TRACK, &"Add")
		_set_popup_icon(ap, MENU_ADD_MARKER, &"Key", [&"Keyframe", &"Marker"])
		_set_popup_icon(ap, MENU_ADD_SLOT, &"Groups", [&"Slot", &"Node"])
		_set_popup_icon(ap, MENU_ADD_IMPORT, &"Animation")
	_rebuild_snap_menu()


func _set_btn_icon(b: Button, primary: StringName, fallbacks: Array = []) -> void:
	if b == null:
		return
	var tex := _editor_icon(primary)
	if tex == null:
		for fb in fallbacks:
			tex = _editor_icon(fb)
			if tex:
				break
	if tex:
		b.icon = tex
		b.text = ""


func _set_menu_button_icon(mb: MenuButton, primary: StringName, fallbacks: Array = []) -> void:
	if mb == null:
		return
	var tex := _editor_icon(primary)
	if tex == null:
		for fb in fallbacks:
			tex = _editor_icon(fb)
			if tex:
				break
	if tex:
		mb.icon = tex


func _set_popup_icon(popup: PopupMenu, id: int, primary: StringName, fallbacks: Array = []) -> void:
	if popup == null:
		return
	var idx := popup.get_item_index(id)
	if idx < 0:
		return
	var tex := _editor_icon(primary)
	if tex == null:
		for fb in fallbacks:
			tex = _editor_icon(fb)
			if tex:
				break
	if tex:
		popup.set_item_icon(idx, tex)


func _rebuild_snap_menu() -> void:
	if _menu_snap == null:
		return
	var popup := _menu_snap.get_popup()
	popup.clear()
	popup.add_separator("Snap step")
	for i in SNAP_STEPS.size():
		var step := float(SNAP_STEPS[i])
		var id := MENU_SNAP_STEP_BASE + i
		popup.add_radio_check_item("%.2f s" % step, id)
		popup.set_item_metadata(popup.get_item_index(id), step)
		if is_equal_approx(step, _snap_step):
			popup.set_item_checked(popup.get_item_index(id), true)
	_menu_snap.disabled = not _snap_enabled


func _on_sequence_menu(id: int) -> void:
	match id:
		MENU_SEQ_NEW:
			_popup_name_dialog(NAME_OP_NEW)
		MENU_SEQ_DUPLICATE:
			_popup_name_dialog(NAME_OP_DUPLICATE)
		MENU_SEQ_RENAME:
			_popup_name_dialog(NAME_OP_RENAME)
		MENU_SEQ_REMOVE:
			_popup_remove_sequence()
		MENU_SEQ_LOAD_LIBRARY:
			_popup_library_file_dialog(false)
		MENU_SEQ_SAVE_LIBRARY:
			save_library()
		MENU_SEQ_ADD_FROM_FILE:
			_popup_library_file_dialog(true)


func _update_sequence_menu_disabled() -> void:
	if _menu_sequence == null:
		return
	var popup := _menu_sequence.get_popup()
	var has_sel := not String(_current_seq_name).is_empty() and _library != null and _library.has_sequence(_current_seq_name)
	var has_lib := _library != null
	_set_menu_item_disabled(popup, MENU_SEQ_NEW, false)
	_set_menu_item_disabled(popup, MENU_SEQ_DUPLICATE, not has_sel)
	_set_menu_item_disabled(popup, MENU_SEQ_RENAME, not has_sel)
	_set_menu_item_disabled(popup, MENU_SEQ_REMOVE, not has_sel)
	_set_menu_item_disabled(popup, MENU_SEQ_SAVE_LIBRARY, not has_lib)


func _set_menu_item_disabled(popup: PopupMenu, id: int, disabled: bool) -> void:
	var idx := popup.get_item_index(id)
	if idx >= 0:
		popup.set_item_disabled(idx, disabled)


func _popup_name_dialog(op: int) -> void:
	_ensure_library()
	_name_dialog_op = op
	match op:
		NAME_OP_NEW:
			_name_dialog.title = "Create New Sequence"
			_name_title.text = "Sequence Name:"
			_name_edit.text = _unique_library_name("New Sequence")
		NAME_OP_RENAME:
			if String(_current_seq_name).is_empty():
				return
			_name_dialog.title = "Rename Sequence"
			_name_title.text = "New Sequence Name:"
			_name_edit.text = String(_current_seq_name)
		NAME_OP_DUPLICATE:
			if String(_current_seq_name).is_empty():
				return
			_name_dialog.title = "Duplicate Sequence"
			_name_title.text = "Duplicated Sequence Name:"
			_name_edit.text = _unique_library_name(String(_current_seq_name))
	_name_dialog.popup_centered(Vector2i(360, 120))
	_name_edit.grab_focus()
	_name_edit.select_all()


func _on_name_dialog_confirmed() -> void:
	var raw := _name_edit.text.strip_edges()
	if raw.is_empty():
		push_warning("Sequencer: sequence name cannot be empty")
		return
	_ensure_library()
	match _name_dialog_op:
		NAME_OP_NEW:
			if _library.has_sequence(StringName(raw)):
				push_warning("Sequencer: sequence '%s' already exists" % raw)
				return
			_create_sequence_named(raw)
			_name_dialog.hide()
			save_library()
		NAME_OP_RENAME:
			if raw == String(_current_seq_name):
				_name_dialog.hide()
				return
			if _library.has_sequence(StringName(raw)):
				push_warning("Sequencer: sequence '%s' already exists" % raw)
				return
			if _library.rename_sequence(_current_seq_name, StringName(raw)):
				if _sequence:
					_sequence.title = raw
				_current_seq_name = StringName(raw)
				_refresh_sequence_picker(_current_seq_name)
				_select_library_sequence(_current_seq_name)
				_name_dialog.hide()
				save_library()
		NAME_OP_DUPLICATE:
			if _library.has_sequence(StringName(raw)):
				push_warning("Sequencer: sequence '%s' already exists" % raw)
				return
			_duplicate_current_sequence(raw)
			_name_dialog.hide()
			save_library()


func _popup_remove_sequence() -> void:
	if String(_current_seq_name).is_empty():
		return
	_remove_dialog.dialog_text = "Remove sequence '%s' from the library?" % String(_current_seq_name)
	_remove_dialog.popup_centered()


func _on_remove_sequence_confirmed() -> void:
	if _library == null or String(_current_seq_name).is_empty():
		return
	var removed := _current_seq_name
	_library.remove_sequence(removed)
	var names := _library.list_names()
	_current_seq_name = &""
	_sequence = null
	if names.is_empty():
		_refresh_sequence_picker()
		set_sequence(null)
	else:
		var pick := StringName(names[0])
		_refresh_sequence_picker(pick)
		_select_library_sequence(pick)
	save_library()


func _create_sequence_named(seq_name: String) -> void:
	var seq := SequenceResource.new()
	seq.title = seq_name
	seq.duration = 5.0
	var track := SequenceTrack.new()
	track.name = "Animation"
	track.kind = SequenceTrack.Kind.ANIMATION
	seq.tracks.append(track)
	_library.add_sequence(StringName(seq_name), seq)
	_refresh_sequence_picker(StringName(seq_name))
	_select_library_sequence(StringName(seq_name))


func _duplicate_current_sequence(new_name: String) -> void:
	if _sequence == null:
		return
	var copy := _sequence.duplicate(true) as SequenceResource
	if copy == null:
		push_warning("Sequencer: duplicate failed")
		return
	copy.title = new_name
	_library.add_sequence(StringName(new_name), copy)
	_refresh_sequence_picker(StringName(new_name))
	_select_library_sequence(StringName(new_name))


func _on_add_menu(id: int) -> void:
	match id:
		MENU_ADD_TRACK:
			add_track()
		MENU_ADD_MARKER:
			add_marker_at_playhead()
		MENU_ADD_SLOT:
			add_binding_slot()
		MENU_ADD_IMPORT:
			open_animation_import()
		_:
			if id >= MENU_ADD_CLIP_BASE:
				var popup := _menu_add.get_popup()
				var idx := popup.get_item_index(id)
				if idx >= 0:
					var kid = popup.get_item_metadata(idx)
					if kid != null:
						add_clip_of_kind(StringName(str(kid)))


func _on_snap_menu(id: int) -> void:
	if id < MENU_SNAP_STEP_BASE:
		return
	var popup := _menu_snap.get_popup()
	var idx := popup.get_item_index(id)
	if idx < 0:
		return
	var meta = popup.get_item_metadata(idx)
	if meta == null:
		return
	_snap_step = maxf(float(meta), 0.01)
	for i in popup.item_count:
		if popup.is_item_radio_checkable(i):
			popup.set_item_checked(i, popup.get_item_id(i) == id)
	if _timeline:
		_timeline.queue_redraw()


func _on_sequence_picked(idx: int) -> void:
	if _suppress_picker_signal or _library == null or _seq_picker == null:
		return
	if idx < 0 or idx >= _seq_picker.item_count:
		return
	var seq_name := StringName(_seq_picker.get_item_text(idx))
	_select_library_sequence(seq_name)


func _popup_library_file_dialog(add_sequence_only: bool) -> void:
	_ensure_library_file_dialog()
	_library_file_dialog.set_meta(&"add_sequence_only", add_sequence_only)
	if add_sequence_only:
		_library_file_dialog.title = "Add Sequence Resource"
		_library_file_dialog.clear_filters()
		_library_file_dialog.add_filter("*.tres,*.res", "Sequence Resource")
	else:
		_library_file_dialog.title = "Open Sequence Library"
		_library_file_dialog.clear_filters()
		_library_file_dialog.add_filter("*.tres,*.res", "Sequence Library / Sequence")
	_library_file_dialog.popup_centered_ratio(0.5)


func _ensure_library_file_dialog() -> void:
	if _library_file_dialog and is_instance_valid(_library_file_dialog):
		return
	_library_file_dialog = EditorFileDialog.new()
	_library_file_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	_library_file_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	_library_file_dialog.file_selected.connect(_on_library_file_selected)
	add_child(_library_file_dialog)


func _on_library_file_selected(path: String) -> void:
	var add_only := bool(_library_file_dialog.get_meta(&"add_sequence_only", false)) if _library_file_dialog else false
	if add_only:
		_add_sequence_resource_path(path)
	else:
		load_library_path(path)


func _process(_delta: float) -> void:
	if _player and _player.is_playing():
		_playhead_label.text = "t=%.2f" % _player.get_playhead()
		_timeline.queue_redraw()


func _on_panel_resized() -> void:
	_pin_inspector_width()
	_resize_timeline()
	if _timeline:
		_timeline.queue_redraw()


func _on_main_split_dragged(offset: int) -> void:
	_clamp_inspector_split(offset)


func _pin_inspector_width() -> void:
	if _main_split == null:
		return
	# Push the separator so the left (timeline) keeps almost all width.
	var total := _main_split.size.x
	if total <= 1.0:
		call_deferred("_pin_inspector_width")
		return
	_main_split.split_offset = int(total - INSPECTOR_MIN_W - _main_split.get_theme_constant(&"separation", &"HSplitContainer"))


func _clamp_inspector_split(offset: int) -> void:
	if _main_split == null:
		return
	var total := int(_main_split.size.x)
	if total <= 0:
		return
	var sep := _main_split.get_theme_constant(&"separation", &"HSplitContainer")
	var min_left := 320
	var max_offset := total - INSPECTOR_MIN_W - sep
	var min_offset := mini(max_offset, total - INSPECTOR_MAX_W - sep)
	min_offset = maxi(min_left, min_offset)
	_main_split.split_offset = clampi(offset, min_offset, max_offset)


func _try_load_default_demo() -> void:
	if _sequence != null:
		return
	# Prefer SequencePlayer.library from the edited scene; else demo library.
	if not _try_bind_scene_library():
		if ResourceLoader.exists(DEFAULT_LIBRARY_PATH):
			load_library_path(DEFAULT_LIBRARY_PATH)
		elif ResourceLoader.exists("res://demo/sample_sequence.tres"):
			_ensure_library()
			_add_sequence_resource_path("res://demo/sample_sequence.tres")
	# Optional one-shot for automated screenshots (flag file contents: scenes|nodes|anims).
	if FileAccess.file_exists("/tmp/sequencer_open_import"):
		var step := FileAccess.get_file_as_string("/tmp/sequencer_open_import").strip_edges()
		DirAccess.remove_absolute("/tmp/sequencer_open_import")
		if step.is_empty():
			step = "scenes"
		call_deferred("_demo_open_import", step)
	# Optional: select first clip / marker for polish screenshots.
	if FileAccess.file_exists("/tmp/sequencer_select_clip"):
		DirAccess.remove_absolute("/tmp/sequencer_select_clip")
		call_deferred("_demo_select_first_clip")
	if FileAccess.file_exists("/tmp/sequencer_select_marker"):
		DirAccess.remove_absolute("/tmp/sequencer_select_marker")
		call_deferred("_demo_select_first_marker")


func _demo_open_import(step: String) -> void:
	if _sequence == null:
		new_sequence()
	if _import_dialog and _import_dialog.has_method("popup_import_demo"):
		_import_dialog.popup_import_demo(step)
	else:
		open_animation_import()


func _demo_select_first_clip() -> void:
	if _sequence == null:
		return
	for t in _sequence.tracks:
		if t == null:
			continue
		for clip in t.clips:
			if clip:
				_selected_clip = clip
				_selected_track = t
				_selected_marker = null
				_timeline.queue_redraw()
				_refresh_inspector()
				return


func _demo_select_first_marker() -> void:
	if _sequence == null or _sequence.markers.is_empty():
		return
	_selected_marker = _sequence.markers[0]
	_selected_clip = null
	_timeline.queue_redraw()
	_refresh_inspector()


func set_sequence(seq: SequenceResource) -> void:
	_sequence = seq
	_selected_clip = null
	_selected_marker = null
	_selected_track = null
	if seq == null:
		_current_seq_name = &""
	_ensure_player()
	if _player:
		_player.sequence = _sequence
		if _library:
			_player.sequence_library = _library
			_player.current_sequence = _current_seq_name
	if _timeline:
		_resize_timeline()
		_timeline.queue_redraw()
	_refresh_inspector()
	_update_binding_status()
	call_deferred("_update_binding_status")
	sequence_changed.emit()


func get_sequence() -> SequenceResource:
	return _sequence


func _ensure_library() -> void:
	if _library == null:
		_library = SequenceLibrary.new()


func _unique_library_name(base: String) -> String:
	_ensure_library()
	var key := base if not base.is_empty() else "Sequence"
	if not _library.has_sequence(StringName(key)):
		return key
	var i := 2
	while _library.has_sequence(StringName("%s %d" % [base, i])):
		i += 1
	return "%s %d" % [base, i]


func _try_bind_scene_library() -> bool:
	var root := _edited_scene_root()
	if root == null:
		return false
	var player := _find_sequence_player(root)
	if player == null or player.sequence_library == null:
		return false
	_library = player.sequence_library
	_library_path = player.sequence_library.resource_path if not player.sequence_library.resource_path.is_empty() else _library_path
	var pick := player.current_sequence
	if String(pick).is_empty():
		var names := _library.list_names()
		pick = StringName(names[0]) if not names.is_empty() else &""
	_refresh_sequence_picker(pick)
	if not String(pick).is_empty():
		_select_library_sequence(pick)
	return _sequence != null


func _find_sequence_player(n: Node) -> SequencePlayer:
	if n is SequencePlayer:
		return n
	for c in n.get_children():
		var found := _find_sequence_player(c)
		if found:
			return found
	return null


func _add_sequence_resource_path(path: String) -> void:
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("Sequencer: path not found: %s" % path)
		return
	var res := load(path)
	if not (res is SequenceResource):
		push_warning("Sequencer: not a SequenceResource: %s" % path)
		return
	var seq := res as SequenceResource
	_ensure_library()
	var key: String = seq.title if not seq.title.is_empty() else path.get_file().get_basename()
	if _library.has_sequence(StringName(key)) and _library.get_sequence(StringName(key)) != seq:
		key = _unique_library_name(key)
	_library.add_sequence(StringName(key), seq)
	_refresh_sequence_picker(StringName(key))
	_select_library_sequence(StringName(key))


func _refresh_sequence_picker(select_name: StringName = &"") -> void:
	if _seq_picker == null:
		return
	_suppress_picker_signal = true
	_seq_picker.clear()
	if _library == null:
		_suppress_picker_signal = false
		return
	var names := _library.list_names()
	var select_idx := 0
	for i in names.size():
		_seq_picker.add_item(names[i])
		if String(select_name) == names[i] or (String(select_name).is_empty() and String(_current_seq_name) == names[i]):
			select_idx = i
	if _seq_picker.item_count > 0:
		_seq_picker.select(select_idx)
	_suppress_picker_signal = false


func _select_library_sequence(seq_name: StringName) -> void:
	_ensure_library()
	if not _library.has_sequence(seq_name):
		return
	_current_seq_name = seq_name
	var seq := _library.get_sequence(seq_name)
	set_sequence(seq)
	_refresh_sequence_picker(seq_name)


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


func _editor_theme() -> Theme:
	if _plugin:
		var ei := _plugin.get_editor_interface()
		if ei:
			var th: Theme = ei.get_editor_theme()
			if th:
				return th
	return ThemeDB.get_default_theme()


func _theme_color(name: StringName, type: StringName = &"Editor", fallback: Color = Color.WHITE) -> Color:
	var th := _editor_theme()
	if th and th.has_color(name, type):
		return th.get_color(name, type)
	if th and type != &"Editor" and th.has_color(name, &"Editor"):
		return th.get_color(name, &"Editor")
	return fallback


func _theme_font() -> Font:
	var th := _editor_theme()
	if th and th.has_font(&"main", &"EditorFonts"):
		return th.get_font(&"main", &"EditorFonts")
	if th and th.has_font(&"font", &"Label"):
		return th.get_font(&"font", &"Label")
	return ThemeDB.fallback_font


func _theme_font_size(name: StringName = &"main_size", type: StringName = &"EditorFonts", fallback: int = 13) -> int:
	var th := _editor_theme()
	if th and th.has_font_size(name, type):
		return th.get_font_size(name, type)
	return fallback


## Prefer AnimationTimelineEdit theme keys (Godot 4.3+), else Editor fallbacks.
func _anim_timeline_color(name: StringName, fallback: Color) -> Color:
	var th := _editor_theme()
	if th and th.has_color(name, &"AnimationTimelineEdit"):
		return th.get_color(name, &"AnimationTimelineEdit")
	return fallback


func _anim_timeline_constant(name: StringName, fallback: int) -> int:
	var th := _editor_theme()
	if th and th.has_constant(name, &"AnimationTimelineEdit"):
		return th.get_constant(name, &"AnimationTimelineEdit")
	return fallback


func _anim_timeline_stylebox(name: StringName) -> StyleBox:
	var th := _editor_theme()
	if th and th.has_stylebox(name, &"AnimationTimelineEdit"):
		return th.get_stylebox(name, &"AnimationTimelineEdit")
	return null


func _editor_icon(icon_name: StringName) -> Texture2D:
	if _plugin == null:
		return null
	var ei := _plugin.get_editor_interface()
	if ei == null:
		return null
	var base := ei.get_base_control()
	if base and base.has_theme_icon(icon_name, &"EditorIcons"):
		return base.get_theme_icon(icon_name, &"EditorIcons")
	return null


func _class_icon(type_name: String) -> Texture2D:
	var tex := _editor_icon(StringName(type_name))
	if tex:
		return tex
	return _editor_icon(&"Node")


func _track_packed_scene(track: SequenceTrack) -> PackedScene:
	if track == null:
		return null
	for clip in track.clips:
		if clip and clip.packed_scene:
			return clip.packed_scene
	return null


## Root display name + class for a PackedScene (via SceneState — no instantiate).
func _packed_root_info(ps: PackedScene) -> Dictionary:
	if ps == null:
		return {"name": "", "type": "Node"}
	var state := ps.get_state()
	if state == null or state.get_node_count() <= 0:
		var fallback := ps.resource_path.get_file().get_basename()
		if fallback.is_empty():
			fallback = "Scene"
		return {"name": fallback, "type": "Node"}
	return {
		"name": String(state.get_node_name(0)),
		"type": String(state.get_node_type(0)),
	}


func _header_solo_rect(y: float, lane_h: float) -> Rect2:
	var x := HEADER_W - HEADER_BTN_W * 2.0 - HEADER_BTN_GAP - 6.0
	return Rect2(x, y + (lane_h - HEADER_BTN_W) * 0.5, HEADER_BTN_W, HEADER_BTN_W)


func _header_mute_rect(y: float, lane_h: float) -> Rect2:
	var x := HEADER_W - HEADER_BTN_W - 6.0
	return Rect2(x, y + (lane_h - HEADER_BTN_W) * 0.5, HEADER_BTN_W, HEADER_BTN_W)


func _tracks_top() -> float:
	return float(RULER_H) + MARKER_ROW_H


func _on_grid_toggled(pressed: bool) -> void:
	_show_grid = pressed
	if _timeline:
		_timeline.queue_redraw()


func _on_snap_toggled(pressed: bool) -> void:
	_snap_enabled = pressed
	if _menu_snap:
		_menu_snap.disabled = not pressed
	if _timeline:
		_timeline.queue_redraw()


func _snap_time(t: float) -> float:
	if not _snap_enabled or _snap_step <= 0.0:
		return maxf(0.0, t)
	return maxf(0.0, roundf(t / _snap_step) * _snap_step)


func _resize_timeline() -> void:
	if _timeline == null:
		return
	var dur := 5.0
	var tracks := 1
	if _sequence:
		dur = maxf(_sequence.duration, 1.0)
		tracks = maxi(_sequence.tracks.size(), 1)
	var content_w := HEADER_W + dur * _px_per_sec + 160.0
	var avail := Vector2.ZERO
	if _timeline_scroll:
		avail = _timeline_scroll.size
		var panel_sb := _timeline_scroll.get_theme_stylebox(&"panel")
		if panel_sb:
			avail -= panel_sb.get_minimum_size()
	_lane_h = LANE_H_MIN
	var content_h := _tracks_top() + tracks * _lane_h + LANE_PAD_BOTTOM
	if avail.x <= 1.0 or avail.y <= 1.0:
		_timeline.custom_minimum_size = Vector2(content_w, content_h)
		return

	# Tracks view fills dock height; lane rows stay compact (empty canvas below lanes).
	var fill_h := maxf(content_h, avail.y)
	var new_min := Vector2(maxf(content_w, avail.x), fill_h)
	if new_min != _timeline.custom_minimum_size:
		_timeline.custom_minimum_size = new_min
		_timeline_scroll.get_combined_minimum_size()
		_timeline_scroll.queue_sort()
	# Keep canvas at least viewport-tall even if min size already matched.
	if _timeline.size.y < fill_h - 0.5:
		_timeline.custom_minimum_size = Vector2(new_min.x, fill_h)


func new_sequence() -> void:
	# Programmatic path (import / empty dock); menu uses name dialog.
	_ensure_library()
	_create_sequence_named(_unique_library_name("New Sequence"))
	save_library()


func load_library_path(path: String) -> void:
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("Sequencer: path not found: %s" % path)
		return
	var res := load(path)
	if res is SequenceLibrary:
		_library = res
		_library_path = path
		var names := _library.list_names()
		var pick := StringName(names[0]) if not names.is_empty() else &""
		_refresh_sequence_picker(pick)
		if not String(pick).is_empty():
			_select_library_sequence(pick)
		return
	if res is SequenceResource:
		# Opening a lone sequence: seed / join the active library (Animation-style name list).
		var seq := res as SequenceResource
		_ensure_library()
		var key: String = seq.title if not seq.title.is_empty() else path.get_file().get_basename()
		_library.add_sequence(StringName(key), seq)
		_refresh_sequence_picker(StringName(key))
		_select_library_sequence(StringName(key))
		return
	push_warning("Sequencer: not a SequenceLibrary or SequenceResource: %s" % path)


func save_library(path: String = "") -> void:
	_ensure_library()
	if _sequence:
		_sequence.ensure_clip_ids()
		if not String(_current_seq_name).is_empty():
			_library.add_sequence(_current_seq_name, _sequence)
	if path.is_empty():
		path = _library_path
	if path.is_empty():
		path = DEFAULT_LIBRARY_PATH
	var err := ResourceSaver.save(_library, path)
	if err != OK:
		push_warning("Sequencer: library save failed (%s)" % err)
	else:
		_library_path = path


## Legacy helper: load a SequenceResource path into the library and select it.
func load_sequence_path(path: String) -> void:
	_add_sequence_resource_path(path)


func save_sequence_path(path: String) -> void:
	# Keep API: save current sequence into library file (path ignored unless library empty).
	if not path.is_empty():
		_library_path = path
	save_library(_library_path)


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
	t.name = "Animation %d" % (_sequence.tracks.size() + 1)
	t.kind = SequenceTrack.Kind.ANIMATION
	_sequence.tracks.append(t)
	_resize_timeline()
	_timeline.queue_redraw()
	_mark_dirty()


func add_clip_of_kind(kind: StringName) -> void:
	if _sequence == null:
		new_sequence()
	var track := _selected_track
	if track == null:
		if _sequence.tracks.is_empty():
			add_track()
		track = _sequence.tracks[0] if not _sequence.tracks.is_empty() else null
	if track == null:
		return
	_selected_track = track
	var clip := SequenceClip.new()
	clip.clip_kind = kind
	clip.id = StringName("%s_%d" % [String(kind), Time.get_ticks_msec()])
	clip.start = _snap_time(_player.get_playhead() if _player else 0.0)
	match kind:
		&"wait":
			clip.length = 0.8
			var w := SequenceWait.new()
			w.wait_kind = SequenceWait.WaitKind.TIMEOUT
			w.timeout_sec = 0.75
			w.scope = SequenceWait.Scope.MASTER
			clip.wait = w
		&"method", &"signal":
			clip.length = 0.2
		&"spawn", &"respawn":
			clip.length = 0.4
		&"tween":
			clip.length = 1.0
			clip.property_path = "modulate"
			clip.property_from = Color(1, 1, 1, 1)
			clip.property_to = Color(1, 1, 1, 0.2)
			clip.tween_from_current = true
		&"audio":
			clip.length = 2.0
		&"sequence":
			clip.length = 2.0
		&"branch":
			clip.length = 0.35
			clip.branch_fail_to_false = true
		_:
			clip.length = 1.0
	track.clips.append(clip)
	_selected_clip = clip
	_selected_marker = null
	_sequence.duration = maxf(_sequence.duration, clip.end_time() + 0.5)
	_resize_timeline()
	_timeline.queue_redraw()
	_refresh_inspector()
	_mark_dirty()


func open_animation_import() -> void:
	if _sequence == null:
		new_sequence()
	var start_path := "res://demo/anim_source.tscn"
	if not ResourceLoader.exists(start_path):
		start_path = "res://"
	_import_dialog.popup_import(start_path if ResourceLoader.exists(start_path) else "")


func _on_animation_import(packed_scene: PackedScene, scene_path: String, ap_path: NodePath, animation_name: StringName, length: float) -> void:
	if _sequence == null:
		new_sequence()
	var track := _selected_track
	if track == null or track.kind != SequenceTrack.Kind.ANIMATION:
		track = null
		for t in _sequence.tracks:
			if t and t.kind == SequenceTrack.Kind.ANIMATION:
				track = t
				break
	if track == null:
		track = SequenceTrack.new()
		track.kind = SequenceTrack.Kind.ANIMATION
		_sequence.tracks.append(track)
	_selected_track = track
	# Header chrome uses PackedScene root name; keep track.name in sync.
	var root_info := _packed_root_info(packed_scene)
	var root_name := String(root_info.get("name", ""))
	if not root_name.is_empty():
		track.name = root_name

	var clip := SequenceClip.new()
	clip.id = StringName("anim_%s_%d" % [String(animation_name), Time.get_ticks_msec()])
	clip.start = _snap_time(_player.get_playhead() if _player else 0.0)
	clip.length = maxf(length, 0.05)
	clip.packed_scene = packed_scene
	clip.animation_name = animation_name
	clip.target_path = ap_path

	var slot_name := &"anim"
	var has_slot := false
	for b in _sequence.bindings:
		if b and b.slot_name == slot_name:
			has_slot = true
			break
	if not has_slot:
		var binding := SequenceBinding.new()
		binding.slot_name = slot_name
		binding.default_path = NodePath("Actor/AnimationPlayer")
		binding.required = true
		_sequence.bindings.append(binding)
	clip.binding_slot = slot_name

	track.clips.append(clip)
	_selected_clip = clip
	_selected_marker = null
	_sequence.duration = maxf(_sequence.duration, clip.end_time() + 0.5)
	_resize_timeline()
	_timeline.queue_redraw()
	_refresh_inspector()
	_update_binding_status()
	_mark_dirty()
	push_warning("Sequencer: imported '%s' from %s (AP %s) — bind slot 'anim' to an AnimationPlayer that has this animation." % [String(animation_name), scene_path, String(ap_path)])


func add_marker_at_playhead() -> void:
	if _sequence == null:
		return
	var m := SequenceMarker.new()
	m.id = StringName("m_%d" % Time.get_ticks_msec())
	m.time = _snap_time(_player.get_playhead() if _player else 0.0)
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


func _kind_accent(kind: SequenceTrack.Kind) -> Color:
	# Mute NLE blocks from editor dark + accent hint (Resolve/Reaper density, not toy blue).
	var accent := _theme_color(&"accent_color", &"Editor", Color(0.27, 0.55, 0.95))
	var panel := _theme_color(&"dark_color_3", &"Editor", Color(0.2, 0.21, 0.23))
	var base := panel.lightened(0.12).lerp(accent, 0.28)
	match kind:
		SequenceTrack.Kind.ANIMATION:
			return base
		SequenceTrack.Kind.SCENE:
			return panel.lightened(0.1).lerp(_theme_color(&"success_color", &"Editor", Color(0.35, 0.75, 0.45)), 0.35)
		SequenceTrack.Kind.AUDIO:
			return panel.lightened(0.1).lerp(_theme_color(&"warning_color", &"Editor", Color(0.95, 0.72, 0.25)), 0.35)
		SequenceTrack.Kind.CAMERA:
			return base.lerp(accent, 0.15)
		SequenceTrack.Kind.SIGNAL:
			return panel.lightened(0.18)
		SequenceTrack.Kind.PROPERTY:
			return base.darkened(0.05)
	return base


func _on_timeline_draw() -> void:
	var c := _timeline
	var font := _theme_font()
	var font_size := _theme_font_size(&"main_size", &"EditorFonts", 13)
	var small_size := maxi(font_size - 3, 10)
	var bg := _theme_color(&"dark_color_2", &"Editor", Color(0.15, 0.16, 0.18))
	var bg2 := _theme_color(&"dark_color_1", &"Editor", Color(0.12, 0.13, 0.15))
	var bg3 := _theme_color(&"dark_color_3", &"Editor", Color(0.18, 0.19, 0.21))
	var font_col := _theme_color(&"font_color", &"Editor", Color(0.875, 0.875, 0.882))
	var font_dim := _theme_color(&"font_disabled_color", &"Editor", Color(0.55, 0.55, 0.58))
	var grid := _theme_color(&"contrast_color_1", &"Editor", Color(0.3, 0.3, 0.33)).lerp(bg, 0.55)
	var accent := _theme_color(&"accent_color", &"Editor", Color(0.27, 0.55, 0.95))
	var axis := _theme_color(&"accent_color", &"Editor", Color(0.27, 0.55, 0.95))
	# AnimationTimelineEdit chrome (Godot 4.3 AnimationTrackEditor).
	var v_pri := _anim_timeline_color(&"v_line_primary_color", font_dim)
	var v_sec := _anim_timeline_color(&"v_line_secondary_color", grid)
	var f_pri := _anim_timeline_color(&"font_primary_color", font_col)
	var f_sec := _anim_timeline_color(&"font_secondary_color", font_dim)
	var h_line := _anim_timeline_color(&"h_line_color", grid)
	var v_pri_m := _anim_timeline_constant(&"v_line_primary_margin", 3)
	var v_sec_m := _anim_timeline_constant(&"v_line_secondary_margin", 6)
	var v_pri_w := maxi(_anim_timeline_constant(&"v_line_primary_width", 1), 1)
	var v_sec_w := maxi(_anim_timeline_constant(&"v_line_secondary_width", 1), 1)
	var text_m := _anim_timeline_constant(&"text_primary_margin", 3)

	c.draw_rect(Rect2(Vector2.ZERO, c.size), bg)

	# Ruler band + available/unavailable time (AnimationTimelineEdit styleboxes).
	var sb_unavail := _anim_timeline_stylebox(&"time_unavailable")
	var sb_avail := _anim_timeline_stylebox(&"time_available")
	var ruler_rect := Rect2(HEADER_W, 0, maxf(c.size.x - HEADER_W, 0), RULER_H)
	if sb_unavail:
		c.draw_style_box(sb_unavail, ruler_rect)
	else:
		c.draw_rect(ruler_rect, bg3.lerp(bg, 0.2))
	var dur := _sequence.duration if _sequence else 5.0
	var avail_w := dur * _px_per_sec
	var avail_rect := Rect2(HEADER_W, 0, avail_w, RULER_H)
	if sb_avail:
		c.draw_style_box(sb_avail, avail_rect)
	else:
		c.draw_rect(avail_rect, bg3)

	# Adaptive major/minor step like AnimationTimelineEdit (1-2-5 × 10^n).
	var major_step := 1.0
	var minor_div := 4
	var label_w := font.get_string_size("0.00", HORIZONTAL_ALIGNMENT_LEFT, -1, small_size).x + float(text_m) * 2.0
	while major_step * _px_per_sec < label_w + 8.0:
		if is_equal_approx(major_step, 1.0):
			major_step = 2.0
		elif is_equal_approx(major_step, 2.0):
			major_step = 5.0
		else:
			major_step *= 2.0
	var minor_step := major_step / float(minor_div)
	var t_end := maxf(dur, (c.size.x - HEADER_W) / _px_per_sec) + major_step
	var t := 0.0
	while t <= t_end + 0.0001:
		var x := HEADER_W + t * _px_per_sec
		if x > c.size.x:
			break
		var is_major := fposmod(t + 0.0001, major_step) < minor_step * 0.51
		var margin := float(v_pri_m if is_major else v_sec_m)
		var lw := float(v_pri_w if is_major else v_sec_w)
		var lc := v_pri if is_major else v_sec
		c.draw_line(Vector2(x, margin), Vector2(x, RULER_H - margin), lc, lw)
		if is_major:
			var label := "%.1f" % t if major_step < 1.0 else ("%.0f" % t if major_step >= 1.0 and fposmod(t, 1.0) < 0.001 else "%.1f" % t)
			if major_step >= 1.0 and absf(t - roundf(t)) < 0.001:
				label = "%d" % int(roundf(t))
			var ty := (RULER_H - font.get_height(small_size)) * 0.5 + font.get_ascent(small_size)
			c.draw_string(font, Vector2(x + float(text_m), ty), label, HORIZONTAL_ALIGNMENT_LEFT, -1, small_size, f_pri if is_major else f_sec)
		t += minor_step

	if h_line.a > 0.01:
		c.draw_line(Vector2(0, RULER_H), Vector2(c.size.x, RULER_H), h_line, 1.0)
	else:
		c.draw_line(Vector2(0, RULER_H), Vector2(c.size.x, RULER_H), grid, 1.0)

	c.draw_rect(Rect2(0, 0, HEADER_W, RULER_H), bg2)
	var tracks_ty := (RULER_H - font.get_height(small_size)) * 0.5 + font.get_ascent(small_size)
	c.draw_string(font, Vector2(10, tracks_ty), "Tracks", HORIZONTAL_ALIGNMENT_LEFT, HEADER_W - 16, small_size, f_sec)
	c.draw_line(Vector2(HEADER_W, 0), Vector2(HEADER_W, c.size.y), grid, 1.0)

	# Marker / section name row under the time ruler (labels live here, not on the ruler).
	var marker_top := float(RULER_H)
	var tracks_top := _tracks_top()
	c.draw_rect(Rect2(0, marker_top, c.size.x, MARKER_ROW_H), bg2.lerp(bg3, 0.35))
	c.draw_rect(Rect2(0, marker_top, HEADER_W, MARKER_ROW_H), bg2)
	var marker_lbl_ty := marker_top + (MARKER_ROW_H - font.get_height(small_size)) * 0.5 + font.get_ascent(small_size)
	c.draw_string(font, Vector2(10, marker_lbl_ty), "Markers", HORIZONTAL_ALIGNMENT_LEFT, HEADER_W - 16, small_size, f_sec)
	c.draw_line(Vector2(0, tracks_top), Vector2(c.size.x, tracks_top), h_line if h_line.a > 0.01 else grid, 1.0)

	if _sequence == null:
		c.draw_string(font, Vector2(HEADER_W + 12, tracks_top + 28), "New Sequence to begin", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, font_dim)
		return

	var lane_h := _lane_h
	var lane_count := maxi(_sequence.tracks.size(), 1)
	for i in lane_count:
		var y := tracks_top + i * lane_h
		var lane_bg := bg2 if i % 2 == 0 else bg
		var track: SequenceTrack = _sequence.tracks[i] if i < _sequence.tracks.size() else null
		if track and track.muted:
			lane_bg = lane_bg.darkened(0.18)
		c.draw_rect(Rect2(0, y, c.size.x, lane_h), lane_bg)
		c.draw_line(Vector2(0, y + lane_h), Vector2(c.size.x, y + lane_h), grid, 1.0)

		var header_bg := bg3
		if track and track == _selected_track:
			header_bg = header_bg.lerp(accent, 0.14)
		c.draw_rect(Rect2(0, y, HEADER_W, lane_h), header_bg)
		c.draw_line(Vector2(HEADER_W, y), Vector2(HEADER_W, y + lane_h), grid, 1.0)

		if track == null:
			continue

		_draw_track_header(c, track, y, lane_h, font, small_size, font_col, font_dim, accent, bg2)

		for clip in track.clips:
			if clip:
				_draw_clip(c, clip, track, y, font, small_size)

	var content_bottom := tracks_top + lane_count * lane_h
	if content_bottom < c.size.y:
		c.draw_rect(Rect2(0, content_bottom, c.size.x, c.size.y - content_bottom), bg.darkened(0.06))
		c.draw_line(Vector2(HEADER_W, content_bottom), Vector2(HEADER_W, c.size.y), grid, 1.0)

	# Vertical grid across the full tracks canvas (toggleable).
	if _show_grid:
		var grid_step := _snap_step if _snap_enabled else minor_step
		grid_step = maxf(grid_step, 0.01)
		# Thin out when zoomed out so lines stay readable.
		while grid_step * _px_per_sec < 6.0:
			grid_step *= 2.0
		var gt := 0.0
		var grid_end := maxf(dur, (c.size.x - HEADER_W) / _px_per_sec) + grid_step
		var gcol := v_sec
		gcol.a = minf(gcol.a, 0.45)
		while gt <= grid_end + 0.0001:
			var gx := HEADER_W + gt * _px_per_sec
			if gx > c.size.x:
				break
			c.draw_line(Vector2(gx, tracks_top), Vector2(gx, c.size.y), gcol, 1.0)
			gt += grid_step

	# Markers: soft track line + flag on ruler + name in marker row.
	for m in _sequence.markers:
		if m == null:
			continue
		_draw_marker(c, m, font, small_size, accent, font_col, bg2)

	# Sync point hatch markers on armed layout times.
	_draw_sync_points(c, font, small_size, tracks_top, lane_h)

	# Ghost playheads for non-master clocks (Independent / custom).
	if _player and _player.is_playing():
		for i in _sequence.tracks.size():
			var tr: SequenceTrack = _sequence.tracks[i]
			if tr == null:
				continue
			var cid := tr.effective_clock_id()
			if cid == &"master":
				continue
			var gt := _player.get_clock_time(cid)
			var gx := HEADER_W + gt * _px_per_sec
			var gy0 := tracks_top + i * lane_h
			var ghost := axis
			ghost.a = 0.45
			c.draw_line(Vector2(gx, gy0), Vector2(gx, gy0 + lane_h), ghost, 1.0)

	var ph := _player.get_playhead() if _player else 0.0
	var px := HEADER_W + ph * _px_per_sec
	c.draw_line(Vector2(px, 0), Vector2(px, c.size.y), axis, 2.0)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(px - 5, 0),
		Vector2(px + 5, 0),
		Vector2(px, 8),
	]), axis)
	# Pause pip when master waiting / sync active.
	if _player and (_player.is_waiting() or not _player.get_active_sync_tooltip().is_empty()):
		var pip := _theme_color(&"warning_color", &"Editor", Color(0.95, 0.72, 0.25))
		c.draw_circle(Vector2(px, RULER_H * 0.5), 3.5, pip)


func _draw_track_header(
	c: Control,
	track: SequenceTrack,
	y: float,
	lane_h: float,
	font: Font,
	font_size: int,
	font_col: Color,
	font_dim: Color,
	accent: Color,
	btn_bg: Color
) -> void:
	# Chrome: [root icon] [root/track name] …… [S] [M]
	var ps := _track_packed_scene(track)
	var label := track.name
	var icon: Texture2D = null
	if ps:
		var info := _packed_root_info(ps)
		label = String(info.get("name", track.name))
		if label.is_empty():
			label = track.name
		icon = _class_icon(String(info.get("type", "Node")))
	else:
		icon = _editor_icon(StringName(track.kind_name().capitalize()))
		if icon == null:
			match track.kind:
				SequenceTrack.Kind.ANIMATION:
					icon = _editor_icon(&"Animation")
				SequenceTrack.Kind.SIGNAL:
					icon = _editor_icon(&"Signal")
				_:
					icon = _editor_icon(&"Node")

	var text_x := 8.0
	if icon:
		var iy := y + (lane_h - HEADER_ICON) * 0.5
		c.draw_texture_rect(icon, Rect2(6.0, iy, HEADER_ICON, HEADER_ICON), false)
		text_x = 6.0 + HEADER_ICON + 6.0

	var solo_r := _header_solo_rect(y, lane_h)
	var mute_r := _header_mute_rect(y, lane_h)
	var badge_w := 0.0
	var badge := ""
	if track.is_independent():
		badge = "Indep."
	elif track.is_additive():
		badge = "Add"
	if not badge.is_empty():
		var badge_fs := maxi(font_size - 2, 10)
		badge_w = font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, badge_fs).x + 8.0
		var badge_x := solo_r.position.x - badge_w - 4.0
		var badge_col := _theme_color(&"font_color", &"Editor", Color(0.75, 0.78, 0.85))
		badge_col.a = 0.85
		var bx := _centered_baseline(font, badge_fs, y, lane_h)
		c.draw_string(font, Vector2(badge_x, bx), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, badge_fs, badge_col)
	var label_max := maxf(solo_r.position.x - text_x - 6.0 - badge_w, 24.0)
	var baseline := _centered_baseline(font, font_size, y, lane_h)
	c.draw_string(font, Vector2(text_x, baseline), label, HORIZONTAL_ALIGNMENT_LEFT, label_max, font_size, font_col)

	_draw_header_btn(c, solo_r, "S", track.solo, _theme_color(&"warning_color", &"Editor", Color(0.95, 0.72, 0.25)), font_dim, btn_bg, font, font_size)
	_draw_header_btn(c, mute_r, "M", track.muted, accent, font_dim, btn_bg, font, font_size)


func _draw_header_btn(
	c: Control,
	rect: Rect2,
	glyph: String,
	active: bool,
	active_col: Color,
	idle_col: Color,
	bg: Color,
	font: Font,
	font_size: int
) -> void:
	var fill := bg.lightened(0.08) if active else bg.darkened(0.05)
	var border := active_col if active else idle_col
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_border_width_all(1)
	sb.border_color = border
	sb.set_corner_radius_all(3)
	c.draw_style_box(sb, rect)
	var col := active_col if active else idle_col
	var bx := _centered_baseline(font, font_size, rect.position.y, rect.size.y)
	var tw := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	c.draw_string(font, Vector2(rect.position.x + (rect.size.x - tw) * 0.5, bx), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)


func _draw_marker(c: Control, m: SequenceMarker, font: Font, font_size: int, accent: Color, font_col: Color, bg: Color) -> void:
	var mx := HEADER_W + m.time * _px_per_sec
	var selected_m := m == _selected_marker
	var tracks_top := _tracks_top()
	# Soft track overlay (Godot Animation marker_color.a ≈ 0.2).
	var line_col := accent if selected_m else _theme_color(&"font_color", &"Editor", Color(0.75, 0.75, 0.78))
	line_col.a = 0.35 if selected_m else 0.18
	c.draw_line(Vector2(mx, tracks_top), Vector2(mx, c.size.y), line_col, 1.0)
	# Ruler flag only (names live in the marker row below).
	var flag := accent if selected_m else _theme_color(&"font_color", &"Editor", Color(0.8, 0.8, 0.82))
	flag.a = 1.0 if selected_m else 0.85
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(mx - 4, 1),
		Vector2(mx + 4, 1),
		Vector2(mx, 8),
	]), flag)
	c.draw_line(Vector2(mx, 8), Vector2(mx, RULER_H - 1), flag, 1.0)
	# Name in dedicated marker row.
	var mlabel := m.label if not m.label.is_empty() else String(m.id)
	var ty := float(RULER_H) + (MARKER_ROW_H - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)
	var outline := bg
	outline.a = 0.9
	for ox in [-1, 0, 1]:
		for oy in [-1, 0, 1]:
			if ox == 0 and oy == 0:
				continue
			c.draw_string(font, Vector2(mx + 4 + ox, ty + oy), mlabel, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline)
	c.draw_string(font, Vector2(mx + 4, ty), mlabel, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, font_col if selected_m else flag)
	# Tick from ruler into marker row.
	c.draw_line(Vector2(mx, RULER_H), Vector2(mx, tracks_top), flag, 1.0)


func _draw_clip(c: Control, clip: SequenceClip, track: SequenceTrack, y: float, font: Font, font_size: int) -> void:
	# NLE/DAW-style block: soft bevel + shadow + edge grips (Premiere/Resolve/Reaper vibe, editor theme).
	var x := HEADER_W + clip.start * _px_per_sec
	var w := maxf(clip.length * _px_per_sec, HANDLE_W * 2.0 + 18.0)
	var h := _lane_h - CLIP_INSET * 2.0
	var rect := Rect2(x, y + CLIP_INSET, w, h)
	var selected := clip == _selected_clip
	var kind := clip.effective_kind(track)
	var base := _clip_kind_accent(kind, track.kind)
	var fill := base.lightened(0.06) if selected else base
	fill.a = 0.95 if selected else 0.88
	if track.muted:
		fill = fill.darkened(0.32)
		fill.a = 0.5

	_clip_style.bg_color = fill
	var border := _theme_color(&"accent_color", &"Editor", base)
	if selected:
		_clip_style.border_color = border.lightened(0.25)
		_clip_style.set_border_width_all(1)
		_clip_style.shadow_size = 3
		_clip_style.shadow_color = Color(0, 0, 0, 0.45)
		_clip_style.shadow_offset = Vector2(0, 1)
	else:
		_clip_style.border_color = fill.darkened(0.35)
		_clip_style.set_border_width_all(1)
		_clip_style.shadow_size = 1
		_clip_style.shadow_color = Color(0, 0, 0, 0.28)
		_clip_style.shadow_offset = Vector2(0, 1)
	c.draw_style_box(_clip_style, rect)

	# Soft bevel: top highlight / bottom shade (not twin toy handle bars).
	var hi := Color(1, 1, 1, 0.18 if selected else 0.10)
	var lo := Color(0, 0, 0, 0.28 if selected else 0.18)
	if track.muted:
		hi.a *= 0.4
		lo.a *= 0.4
	c.draw_line(Vector2(rect.position.x + 1, rect.position.y + 1), Vector2(rect.end.x - 1, rect.position.y + 1), hi, 1.0)
	c.draw_line(Vector2(rect.position.x + 1, rect.end.y - 1), Vector2(rect.end.x - 1, rect.end.y - 1), lo, 1.0)

	# Wait / sync hatch (visible intent on the lane).
	var show_hatch := kind == &"wait" or clip.wait != null
	if show_hatch:
		_draw_wait_hatch(c, rect, track.muted)

	# Edge grips only when selected (avoid twin “toy” bars when idle).
	if selected and not track.muted:
		var grip := _theme_color(&"font_color", &"Editor", Color(0.9, 0.9, 0.92))
		grip.a = 0.28
		var gy0 := rect.position.y + 4.0
		var gy1 := rect.end.y - 4.0
		c.draw_line(Vector2(rect.position.x + 3.0, gy0), Vector2(rect.position.x + 3.0, gy1), grip, 1.0)
		c.draw_line(Vector2(rect.end.x - 3.0, gy0), Vector2(rect.end.x - 3.0, gy1), grip, 1.0)

	var text := _clip_block_label(clip, kind)

	var text_col := _theme_color(&"font_color", &"Editor", Color.WHITE)
	if track.muted:
		text_col = _theme_color(&"font_disabled_color", &"Editor", text_col.darkened(0.3))
	var text_w := maxf(rect.size.x - HANDLE_W * 2.0 - 6.0, 8.0)
	c.draw_string(font, Vector2(rect.position.x + HANDLE_W + 2.0, _centered_baseline(font, font_size, rect.position.y, rect.size.y)), text, HORIZONTAL_ALIGNMENT_LEFT, text_w, font_size, text_col)

	var handler = _ClipRegistry.get_handler(kind)
	if handler:
		handler.draw_clip_chrome(clip, rect, c)


func _clip_block_label(clip: SequenceClip, kind: StringName) -> String:
	match kind:
		&"wait":
			if clip.wait:
				match clip.wait.wait_kind:
					SequenceWait.WaitKind.TIMEOUT:
						return "Wait %.1fs" % clip.wait.timeout_sec
					SequenceWait.WaitKind.SIGNAL:
						return "Wait sig"
					SequenceWait.WaitKind.METHOD:
						return "Wait fn"
					SequenceWait.WaitKind.NODE_IN_RANGE:
						return "Wait rng"
			return "Wait"
		&"spawn":
			return "Spawn" if String(clip.spawn_id).is_empty() else "Spawn %s" % String(clip.spawn_id)
		&"respawn":
			return "Respawn" if String(clip.spawn_id).is_empty() else "Respawn %s" % String(clip.spawn_id)
		&"method":
			return "Method" if String(clip.method_name).is_empty() else String(clip.method_name)
		&"signal":
			return "Signal" if String(clip.signal_name).is_empty() else String(clip.signal_name)
		&"tween":
			return "Tween" if clip.property_path.is_empty() else clip.property_path
		&"audio":
			if clip.audio_stream and not clip.audio_stream.resource_name.is_empty():
				return clip.audio_stream.resource_name
			return "Audio"
		&"sequence":
			if clip.nested_sequence:
				return "Seq %s" % clip.nested_sequence.title
			if not String(clip.nested_library_name).is_empty():
				return "Seq %s" % String(clip.nested_library_name)
			return "Sequence"
		&"branch":
			var tarm := String(clip.branch_true_goto)
			var farm := String(clip.branch_false_goto)
			if not tarm.is_empty() or not farm.is_empty():
				return "Branch →%s/→%s" % [tarm, farm]
			return "Branch"
		&"animation":
			if not String(clip.animation_name).is_empty():
				return String(clip.animation_name)
	if not String(clip.animation_name).is_empty():
		return String(clip.animation_name)
	return String(clip.id)


func _clip_kind_accent(kind: StringName, track_kind: SequenceTrack.Kind) -> Color:
	var panel := _theme_color(&"dark_color_3", &"Editor", Color(0.2, 0.21, 0.23))
	var accent := _theme_color(&"accent_color", &"Editor", Color(0.27, 0.55, 0.95))
	match kind:
		&"wait":
			return panel.lightened(0.16).lerp(_theme_color(&"font_color", &"Editor", Color(0.7, 0.72, 0.78)), 0.25)
		&"audio":
			return _kind_accent(SequenceTrack.Kind.AUDIO)
		&"spawn", &"respawn":
			return panel.lightened(0.1).lerp(_theme_color(&"success_color", &"Editor", Color(0.35, 0.75, 0.45)), 0.4)
		&"method":
			return panel.lightened(0.12).lerp(_theme_color(&"warning_color", &"Editor", Color(0.9, 0.75, 0.35)), 0.28)
		&"signal":
			return panel.lightened(0.18)
		&"tween":
			return panel.lightened(0.1).lerp(accent, 0.35)
		&"sequence":
			return panel.lightened(0.08).lerp(accent, 0.45)
		&"branch":
			return panel.lightened(0.12).lerp(_theme_color(&"warning_color", &"Editor", Color(0.9, 0.8, 0.4)), 0.4)
	return _kind_accent(track_kind)


func _draw_sync_points(c: Control, font: Font, font_size: int, tracks_top: float, lane_h: float) -> void:
	if _sequence == null:
		return
	for sp in _sequence.sync_points:
		if sp == null:
			continue
		var x := HEADER_W + sp.arm_time * _px_per_sec
		var hatch_col := _theme_color(&"font_color", &"Editor", Color(0.8, 0.82, 0.88))
		hatch_col.a = 0.2
		# Soft vertical band at arm time.
		c.draw_line(Vector2(x, tracks_top), Vector2(x, c.size.y), hatch_col, 1.0)
		var tip := sp.tooltip_text()
		var tip_col := hatch_col
		tip_col.a = 0.75
		c.draw_string(font, Vector2(x + 3.0, tracks_top + font.get_ascent(font_size)), tip, HORIZONTAL_ALIGNMENT_LEFT, 180.0, maxi(font_size - 2, 10), tip_col)
		# Hatch on waiter lane if we can resolve it.
		for i in _sequence.tracks.size():
			var tr: SequenceTrack = _sequence.tracks[i]
			if tr == null:
				continue
			if tr.effective_clock_id() != sp.waiter_clock_id and not (sp.waiter_clock_id == &"master" and not tr.is_independent()):
				continue
			var rect := Rect2(x, tracks_top + i * lane_h + CLIP_INSET, maxf(18.0, 0.35 * _px_per_sec), lane_h - CLIP_INSET * 2.0)
			_draw_wait_hatch(c, rect, tr.muted)
			break
	if _player:
		var live := _player.get_active_sync_tooltip()
		if not live.is_empty():
			var live_col := _theme_color(&"warning_color", &"Editor", Color(0.95, 0.72, 0.25))
			live_col.a = 0.9
			c.draw_string(font, Vector2(HEADER_W + 8.0, c.size.y - 6.0), live, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(font_size - 1, 10), live_col)


func _draw_wait_hatch(c: Control, rect: Rect2, muted: bool) -> void:
	var hatch := _theme_color(&"font_color", &"Editor", Color(0.85, 0.85, 0.88))
	hatch.a = 0.14 if muted else 0.34
	var step := 5.0
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	var start := x0 - (y1 - y0)
	while start < x1:
		var ax := start
		var ay := y0
		var bx := start + (y1 - y0)
		var by := y1
		# Clip line segment roughly to rect.
		if ax < x0:
			var t := (x0 - ax) / maxf(bx - ax, 0.001)
			ax = x0
			ay = lerpf(ay, by, t)
		if bx > x1:
			var t2 := (x1 - start) / maxf((start + (y1 - y0)) - start, 0.001)
			bx = x1
			by = lerpf(y0, y1, t2)
		if ax <= x1 and bx >= x0:
			c.draw_line(Vector2(ax, ay), Vector2(bx, by), hatch, 1.0)
		start += step


func _centered_baseline(font: Font, font_size: int, top: float, height: float) -> float:
	return top + (height - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)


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
	var tracks_top := _tracks_top()
	if pos.x < HEADER_W and pos.y >= tracks_top:
		var ti := int((pos.y - tracks_top) / _lane_h)
		if ti >= 0 and ti < _sequence.tracks.size():
			_selected_track = _sequence.tracks[ti]
			var solo_r := _header_solo_rect(tracks_top + ti * _lane_h, _lane_h)
			var mute_r := _header_mute_rect(tracks_top + ti * _lane_h, _lane_h)
			if mute_r.has_point(pos):
				_selected_track.muted = not _selected_track.muted
			elif solo_r.has_point(pos):
				_selected_track.solo = not _selected_track.solo
			_timeline.queue_redraw()
			_refresh_inspector()
			return

	for m in _sequence.markers:
		if m == null:
			continue
		var mx := HEADER_W + m.time * _px_per_sec
		# Hit ruler flag, marker-row label band, or soft track line.
		var in_marker_band := pos.y >= 0.0 and pos.y <= tracks_top + 2.0
		if absf(pos.x - mx) <= 6.0 and (in_marker_band or pos.y >= tracks_top):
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
		var y := tracks_top + i * _lane_h
		if pos.y < y or pos.y > y + _lane_h:
			continue
		_selected_track = track
		if track == null:
			continue
		for clip in track.clips:
			if clip == null:
				continue
			var x := HEADER_W + clip.start * _px_per_sec
			var w := maxf(clip.length * _px_per_sec, HANDLE_W * 2.0 + 12.0)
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
				_drag_clip.start = _snap_time(maxf(0.0, _drag_origin_start + dt))
				_timeline.queue_redraw()
				_refresh_inspector()
				_mark_dirty()
		"clip_left":
			if _drag_clip:
				var dt := (pos.x - _drag_origin_x) / _px_per_sec
				var new_start := _snap_time(maxf(0.0, _drag_origin_start + dt))
				var end_t := _drag_origin_start + _drag_origin_length
				_drag_clip.start = minf(new_start, end_t - 0.05)
				_drag_clip.length = end_t - _drag_clip.start
				_timeline.queue_redraw()
				_refresh_inspector()
				_mark_dirty()
		"clip_right":
			if _drag_clip:
				var dt := (pos.x - _drag_origin_x) / _px_per_sec
				var end_t := _snap_time(maxf(0.05, _drag_origin_start + _drag_origin_length + dt))
				_drag_clip.length = maxf(0.05, end_t - _drag_clip.start)
				_timeline.queue_redraw()
				_refresh_inspector()
				_mark_dirty()
		"marker":
			if _drag_marker:
				var dt := (pos.x - _drag_origin_x) / _px_per_sec
				_drag_marker.time = _snap_time(maxf(0.0, _drag_origin_time + dt))
				_timeline.queue_redraw()
				_refresh_inspector()
				_mark_dirty()


func _scrub_to(x: float) -> void:
	_ensure_player()
	var t := _snap_time(maxf(0.0, (x - HEADER_W) / _px_per_sec))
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
		_add_insp_clip_kind(_selected_clip)
		_add_insp_float("start", _selected_clip.start, func(v): _selected_clip.start = v)
		_add_insp_float("length", _selected_clip.length, func(v): _selected_clip.length = v)
		_add_insp_float("rate", _selected_clip.rate, func(v): _selected_clip.rate = v)
		_add_insp_line("binding_slot", String(_selected_clip.binding_slot), func(v): _selected_clip.binding_slot = StringName(v))
		_add_insp_line("target_path", String(_selected_clip.target_path), func(v): _selected_clip.target_path = NodePath(v))
		var kind := _selected_clip.effective_kind(_selected_track)
		_add_insp_kind_fields(_selected_clip, kind)
		_add_wait_button(_selected_clip)
		if kind == &"animation":
			var reimport := Button.new()
			reimport.text = "Import anim…"
			reimport.pressed.connect(open_animation_import)
			_inspector_body.add_child(reimport)
		var handler = _ClipRegistry.get_handler(kind)
		if handler:
			handler.build_inspector(_selected_clip, _inspector_body)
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
		_add_insp_layer_mode(_selected_track)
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
	spin.min_value = -80.0
	spin.max_value = 9999.0
	spin.step = 0.01
	spin.value = value
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.allow_lesser = true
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
	# V1 authoring kinds first; property kept as legacy stub only.
	var kinds: Array = [
		["animation", SequenceTrack.Kind.ANIMATION],
		["scene", SequenceTrack.Kind.SCENE],
		["audio", SequenceTrack.Kind.AUDIO],
		["camera", SequenceTrack.Kind.CAMERA],
		["signal", SequenceTrack.Kind.SIGNAL],
		["property (legacy)", SequenceTrack.Kind.PROPERTY],
	]
	var select_i := 0
	for i in kinds.size():
		opt.add_item(kinds[i][0])
		opt.set_item_metadata(i, kinds[i][1])
		if kinds[i][1] == track.kind:
			select_i = i
	opt.select(select_i)
	opt.item_selected.connect(func(i):
		track.kind = opt.get_item_metadata(i) as SequenceTrack.Kind
		_mark_dirty()
		_timeline.queue_redraw()
	)
	row.add_child(lab)
	row.add_child(opt)
	_inspector_body.add_child(row)


func _add_insp_layer_mode(track: SequenceTrack) -> void:
	var row := HBoxContainer.new()
	var lab := Label.new()
	lab.text = "layer_mode"
	lab.custom_minimum_size = Vector2(100, 0)
	var opt := OptionButton.new()
	var modes: Array = [
		["parallel", SequenceTrack.LayerMode.PARALLEL],
		["additive", SequenceTrack.LayerMode.ADDITIVE],
		["independent", SequenceTrack.LayerMode.INDEPENDENT],
	]
	var select_i := 0
	for i in modes.size():
		opt.add_item(modes[i][0])
		opt.set_item_metadata(i, modes[i][1])
		if modes[i][1] == track.layer_mode:
			select_i = i
	opt.select(select_i)
	opt.item_selected.connect(func(i):
		track.layer_mode = opt.get_item_metadata(i) as SequenceTrack.LayerMode
		_mark_dirty()
		_timeline.queue_redraw()
	)
	row.add_child(lab)
	row.add_child(opt)
	_inspector_body.add_child(row)


func _add_insp_clip_kind(clip: SequenceClip) -> void:
	_ClipRegistry.ensure_builtins()
	var row := HBoxContainer.new()
	var lab := Label.new()
	lab.text = "clip_kind"
	lab.custom_minimum_size = Vector2(100, 0)
	var opt := OptionButton.new()
	var ids: PackedStringArray = _ClipRegistry.list_authoring_ids()
	var current := String(clip.clip_kind)
	if current.is_empty() and _selected_track:
		current = String(clip.effective_kind(_selected_track))
	# Keep legacy kind visible if already set.
	if not current.is_empty() and not ids.has(current):
		ids.append(current)
	var select_i := 0
	for i in ids.size():
		var id_str := ids[i]
		var info: Dictionary = _ClipRegistry.get_info(StringName(id_str))
		var label := String(info.get("label", id_str))
		opt.add_item(label)
		opt.set_item_metadata(i, id_str)
		if id_str == current:
			select_i = i
	opt.select(select_i)
	opt.item_selected.connect(func(i):
		clip.clip_kind = StringName(opt.get_item_metadata(i))
		_mark_dirty()
		_timeline.queue_redraw()
		_refresh_inspector()
	)
	row.add_child(lab)
	row.add_child(opt)
	_inspector_body.add_child(row)


func _add_insp_kind_fields(clip: SequenceClip, kind: StringName) -> void:
	match kind:
		&"animation":
			_add_insp_line("animation_name", String(clip.animation_name), func(v): clip.animation_name = StringName(v))
			_add_insp_packed_scene_row(clip)
		&"spawn", &"respawn":
			_add_insp_line("spawn_id", String(clip.spawn_id), func(v): clip.spawn_id = StringName(v))
			_add_insp_line("spawn_node_name", clip.spawn_node_name, func(v): clip.spawn_node_name = v)
			_add_insp_packed_scene_row(clip)
			_add_insp_bool("spawn_keep_on_skip", clip.spawn_keep_on_skip, func(v): clip.spawn_keep_on_skip = v)
		&"method":
			_add_insp_line("method_name", String(clip.method_name), func(v): clip.method_name = StringName(v))
			_add_insp_line("method_argument", clip.method_argument, func(v): clip.method_argument = v)
			_add_insp_bool("method_on_exit", clip.method_on_exit, func(v): clip.method_on_exit = v)
			_add_insp_bool("run_on_skip", clip.run_on_skip, func(v): clip.run_on_skip = v)
		&"signal":
			_add_insp_line("signal_name", String(clip.signal_name), func(v): clip.signal_name = StringName(v))
			_add_insp_line("argument", clip.method_argument, func(v): clip.method_argument = v)
			_add_insp_bool("run_on_skip", clip.run_on_skip, func(v): clip.run_on_skip = v)
		&"tween":
			_add_insp_line("property_path", clip.property_path, func(v): clip.property_path = v)
			_add_insp_line("property_from", str(clip.property_from), func(v): clip.property_from = _parse_variant_guess(v, clip.property_from))
			_add_insp_line("property_to", str(clip.property_to), func(v): clip.property_to = _parse_variant_guess(v, clip.property_to))
			_add_insp_bool("tween_from_current", clip.tween_from_current, func(v): clip.tween_from_current = v)
		&"audio":
			_add_insp_line("audio_bus", String(clip.audio_bus), func(v): clip.audio_bus = StringName(v))
			_add_insp_float("audio_volume_db", clip.audio_volume_db, func(v): clip.audio_volume_db = v)
			_add_insp_float("audio_fade_in", clip.audio_fade_in, func(v): clip.audio_fade_in = v)
			_add_insp_float("audio_fade_out", clip.audio_fade_out, func(v): clip.audio_fade_out = v)
		&"sequence":
			_add_insp_line("nested_library_name", String(clip.nested_library_name), func(v): clip.nested_library_name = StringName(v))
			_add_insp_float("nested_time_scale", clip.nested_time_scale, func(v): clip.nested_time_scale = maxf(v, 0.01))
			var nest_path := clip.nested_sequence.resource_path if clip.nested_sequence else "(inline / unset)"
			_add_insp_line("nested_sequence", nest_path, func(v):
				if ResourceLoader.exists(v):
					var res := load(v)
					if res is SequenceResource:
						clip.nested_sequence = res
			)
		&"branch":
			_add_insp_line("branch_condition_method", String(clip.branch_condition_method), func(v): clip.branch_condition_method = StringName(v))
			_add_insp_line("branch_true_goto", String(clip.branch_true_goto), func(v): clip.branch_true_goto = StringName(v))
			_add_insp_line("branch_false_goto", String(clip.branch_false_goto), func(v): clip.branch_false_goto = StringName(v))
			_add_insp_bool("branch_fail_to_false", clip.branch_fail_to_false, func(v): clip.branch_fail_to_false = v)
		&"wait":
			pass
		_:
			_add_insp_line("signal_name", String(clip.signal_name), func(v): clip.signal_name = StringName(v))


func _add_insp_bool(label: String, value: bool, setter: Callable) -> void:
	var row := HBoxContainer.new()
	var lab := Label.new()
	lab.text = label
	lab.custom_minimum_size = Vector2(100, 0)
	var box := CheckBox.new()
	box.button_pressed = value
	box.toggled.connect(func(v):
		setter.call(v)
		_mark_dirty()
		_timeline.queue_redraw()
	)
	row.add_child(lab)
	row.add_child(box)
	_inspector_body.add_child(row)


func _add_insp_packed_scene_row(clip: SequenceClip) -> void:
	var row := HBoxContainer.new()
	var lab := Label.new()
	lab.text = "packed_scene"
	lab.custom_minimum_size = Vector2(100, 0)
	var path_lab := Label.new()
	path_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_lab.clip_text = true
	path_lab.text = clip.packed_scene.resource_path if clip.packed_scene else "(none)"
	var btn := Button.new()
	btn.text = "Pick…"
	btn.tooltip_text = "Pick PackedScene via FileSystem dialog"
	btn.pressed.connect(func(): _pick_packed_scene_for_clip(clip))
	row.add_child(lab)
	row.add_child(path_lab)
	row.add_child(btn)
	_inspector_body.add_child(row)


func _pick_packed_scene_for_clip(clip: SequenceClip) -> void:
	var dlg := EditorFileDialog.new()
	dlg.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	dlg.access = EditorFileDialog.ACCESS_RESOURCES
	dlg.add_filter("*.tscn,*.scn", "Scenes")
	dlg.title = "Pick Spawn Scene"
	add_child(dlg)
	dlg.file_selected.connect(func(path: String):
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is PackedScene:
				clip.packed_scene = res
				_mark_dirty()
				_timeline.queue_redraw()
				_refresh_inspector()
		dlg.queue_free()
	)
	dlg.canceled.connect(func(): dlg.queue_free())
	dlg.popup_file_dialog()


func _parse_variant_guess(text: String, previous: Variant) -> Variant:
	var t := text.strip_edges()
	if t.is_valid_float():
		return t.to_float()
	if previous is Color:
		var c := Color.from_string(t, previous as Color)
		return c
	if previous is Vector2 and t.begins_with("("):
		var parts := t.trim_prefix("(").trim_suffix(")").split(",")
		if parts.size() >= 2:
			return Vector2(parts[0].to_float(), parts[1].to_float())
	return t


func _add_wait_button(clip: SequenceClip) -> void:
	var btn := Button.new()
	btn.text = "Add timeout wait (1s)" if clip.wait == null else "Wait: TIMEOUT"
	btn.pressed.connect(func():
		if clip.wait == null:
			var w := SequenceWait.new()
			w.wait_kind = SequenceWait.WaitKind.TIMEOUT
			w.timeout_sec = 1.0
			w.scope = SequenceWait.Scope.MASTER
			clip.wait = w
		_refresh_inspector()
		_mark_dirty()
		_timeline.queue_redraw()
	)
	_inspector_body.add_child(btn)
	if clip.wait:
		_add_insp_float("wait_timeout", clip.wait.timeout_sec, func(v): clip.wait.timeout_sec = v)
		_add_insp_wait_scope(clip.wait)


func _add_insp_wait_scope(wait: SequenceWait) -> void:
	var row := HBoxContainer.new()
	var lab := Label.new()
	lab.text = "wait_scope"
	lab.custom_minimum_size = Vector2(100, 0)
	var opt := OptionButton.new()
	opt.add_item("master")
	opt.set_item_metadata(0, SequenceWait.Scope.MASTER)
	opt.add_item("track")
	opt.set_item_metadata(1, SequenceWait.Scope.TRACK)
	opt.select(1 if wait.scope == SequenceWait.Scope.TRACK else 0)
	opt.item_selected.connect(func(i):
		wait.scope = opt.get_item_metadata(i) as SequenceWait.Scope
		_mark_dirty()
		_timeline.queue_redraw()
	)
	row.add_child(lab)
	row.add_child(opt)
	_inspector_body.add_child(row)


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
		_binding_label.remove_theme_color_override(&"font_color")
		return
	var root := _edited_scene_root()
	if root == null:
		_binding_label.text = "bindings: (open a scene)"
		_binding_label.add_theme_color_override(&"font_color", _theme_color(&"font_disabled_color", &"Editor", Color(0.6, 0.6, 0.65)))
		return
	var missing := PackedStringArray()
	for b in _sequence.bindings:
		if b == null or not b.required:
			continue
		var ok := false
		if not b.default_path.is_empty():
			ok = root.get_node_or_null(b.default_path) != null
		if not ok:
			missing.append(String(b.slot_name))
	if missing.is_empty():
		_binding_label.text = "bindings: ok (%d)" % _sequence.bindings.size()
		_binding_label.add_theme_color_override(&"font_color", _theme_color(&"success_color", &"Editor", Color(0.45, 0.85, 0.5)))
	else:
		_binding_label.text = "missing: %s" % ", ".join(missing)
		_binding_label.add_theme_color_override(&"font_color", _theme_color(&"error_color", &"Editor", Color(0.95, 0.4, 0.35)))
