@tool
extends AcceptDialog
## Pick a PackedScene → AnimationPlayer → animation, then import as a SequenceClip.

signal import_requested(packed_scene: PackedScene, scene_path: String, ap_path: NodePath, animation_name: StringName, length: float)

var _path_edit: LineEdit
var _browse_btn: Button
var _ap_option: OptionButton
var _anim_option: OptionButton
var _status: Label
var _file_dialog: EditorFileDialog

var _scene_path: String = ""
var _packed: PackedScene
var _temp_root: Node
var _ap_paths: Array[NodePath] = []


func _ready() -> void:
	title = "Import animation clip"
	ok_button_text = "Import clip"
	min_size = Vector2(520, 260)
	confirmed.connect(_on_confirmed)

	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(500, 160)
	add_child(root)

	var path_row := HBoxContainer.new()
	root.add_child(path_row)
	var path_lab := Label.new()
	path_lab.text = "PackedScene"
	path_lab.custom_minimum_size = Vector2(110, 0)
	path_row.add_child(path_lab)
	_path_edit = LineEdit.new()
	_path_edit.placeholder_text = "res://…/*.tscn"
	_path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path_edit.text_submitted.connect(func(t): _load_scene(t.strip_edges()))
	path_row.add_child(_path_edit)
	_browse_btn = Button.new()
	_browse_btn.text = "Browse…"
	_browse_btn.pressed.connect(_open_browse)
	path_row.add_child(_browse_btn)

	var ap_row := HBoxContainer.new()
	root.add_child(ap_row)
	var ap_lab := Label.new()
	ap_lab.text = "AnimationPlayer"
	ap_lab.custom_minimum_size = Vector2(110, 0)
	ap_row.add_child(ap_lab)
	_ap_option = OptionButton.new()
	_ap_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ap_option.item_selected.connect(func(_i): _refresh_animations())
	ap_row.add_child(_ap_option)

	var anim_row := HBoxContainer.new()
	root.add_child(anim_row)
	var anim_lab := Label.new()
	anim_lab.text = "Animation"
	anim_lab.custom_minimum_size = Vector2(110, 0)
	anim_row.add_child(anim_lab)
	_anim_option = OptionButton.new()
	_anim_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	anim_row.add_child(_anim_option)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.text = "Browse a PackedScene, pick an AnimationPlayer and animation, then Import."
	root.add_child(_status)

	_file_dialog = EditorFileDialog.new()
	_file_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	_file_dialog.title = "Select PackedScene"
	_file_dialog.add_filter("*.tscn,*.scn", "Scenes")
	_file_dialog.file_selected.connect(_on_file_selected)
	add_child(_file_dialog)

	get_ok_button().disabled = true


func popup_import(current_path: String = "") -> void:
	if not current_path.is_empty():
		_path_edit.text = current_path
		_load_scene(current_path)
	popup_centered()


func _open_browse() -> void:
	_file_dialog.current_dir = "res://"
	_file_dialog.popup_centered_ratio(0.6)


func _on_file_selected(path: String) -> void:
	_path_edit.text = path
	_load_scene(path)


func _clear_temp() -> void:
	if _temp_root and is_instance_valid(_temp_root):
		_temp_root.free()
	_temp_root = null
	_packed = null
	_ap_paths.clear()
	_ap_option.clear()
	_anim_option.clear()
	get_ok_button().disabled = true


func _load_scene(path: String) -> void:
	_clear_temp()
	_scene_path = path
	if path.is_empty() or not ResourceLoader.exists(path):
		_status.text = "Scene not found: %s" % path
		return
	var res := load(path)
	if not (res is PackedScene):
		_status.text = "Not a PackedScene: %s" % path
		return
	_packed = res as PackedScene
	_temp_root = _packed.instantiate()
	if _temp_root == null:
		_status.text = "Failed to instantiate %s" % path
		_packed = null
		return
	_collect_animation_players(_temp_root)
	if _ap_paths.is_empty():
		_status.text = "No AnimationPlayer nodes in %s" % path
		return
	for p in _ap_paths:
		var label := String(p) if not String(p).is_empty() else "."
		_ap_option.add_item(label)
	_ap_option.select(0)
	_refresh_animations()
	_status.text = "Found %d AnimationPlayer(s)." % _ap_paths.size()


func _collect_animation_players(n: Node) -> void:
	if n is AnimationPlayer:
		_ap_paths.append(_temp_root.get_path_to(n))
	for child in n.get_children():
		_collect_animation_players(child)


func _selected_ap() -> AnimationPlayer:
	var i := _ap_option.selected
	if i < 0 or i >= _ap_paths.size() or _temp_root == null:
		return null
	return _temp_root.get_node_or_null(_ap_paths[i]) as AnimationPlayer


func _refresh_animations() -> void:
	_anim_option.clear()
	get_ok_button().disabled = true
	var ap := _selected_ap()
	if ap == null:
		_status.text = "Select an AnimationPlayer."
		return
	var names := ap.get_animation_list()
	if names.is_empty():
		_status.text = "AnimationPlayer has no animations."
		return
	for anim_name in names:
		_anim_option.add_item(anim_name)
	_anim_option.select(0)
	get_ok_button().disabled = false
	_status.text = "%d animation(s) — Import adds a clip at the playhead." % names.size()


func _on_confirmed() -> void:
	var ap := _selected_ap()
	if ap == null or _packed == null:
		return
	var anim_name := StringName(_anim_option.get_item_text(_anim_option.selected))
	if not ap.has_animation(anim_name):
		return
	var anim := ap.get_animation(anim_name)
	var length := anim.length if anim else 1.0
	var ap_path := _ap_paths[_ap_option.selected] if _ap_option.selected >= 0 else NodePath()
	import_requested.emit(_packed, _scene_path, ap_path, anim_name, length)


func _exit_tree() -> void:
	_clear_temp()
