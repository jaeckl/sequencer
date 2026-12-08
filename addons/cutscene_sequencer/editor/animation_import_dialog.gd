@tool
extends ConfirmationDialog
## Multi-step Import chrome: PackedScenes → node tree (icons) → animations.
## Modeled after the Animation timeline property picker (Tree + EditorIcons), not OptionButtons.

signal import_requested(packed_scene: PackedScene, scene_path: String, ap_path: NodePath, animation_name: StringName, length: float)

enum Step { SCENES, NODES }

const META_KIND := &"kind"
const META_SCENE := &"scene_path"
const META_NODE := &"node_path"
const META_ANIM := &"anim_name"
const META_LENGTH := &"anim_length"

var _ei: EditorInterface

var _step: Step = Step.SCENES
var _filter: LineEdit
var _crumb: Label
var _tree: Tree
var _status: Label
var _back_btn: Button
var _import_btn: Button
var _root_box: VBoxContainer

var _scene_path: String = ""
var _packed: PackedScene
var _temp_root: Node
var _scene_paths: PackedStringArray = PackedStringArray()

var _selected_ap_path: NodePath = NodePath()
var _selected_anim: StringName = &""
var _selected_length: float = 1.0


func setup_editor(ei: EditorInterface) -> void:
	_ei = ei


func _ready() -> void:
	title = "Import Animation"
	ok_button_text = "Import Clip"
	dialog_hide_on_ok = true
	# Compact like built-in editor pickers — no huge forced minimums.
	min_size = Vector2(400, 280)
	confirmed.connect(_on_confirmed)

	_root_box = VBoxContainer.new()
	_root_box.add_theme_constant_override(&"separation", 6)
	_root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_root_box)

	_crumb = Label.new()
	_crumb.text = "Select a PackedScene"
	_crumb.clip_text = true
	_root_box.add_child(_crumb)

	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override(&"separation", 6)
	_root_box.add_child(filter_row)
	var filter_icon := TextureRect.new()
	filter_icon.custom_minimum_size = Vector2(16, 16)
	filter_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	filter_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	filter_icon.texture = _icon(&"Search")
	filter_row.add_child(filter_icon)
	_filter = LineEdit.new()
	_filter.placeholder_text = "Filter…"
	_filter.clear_button_enabled = true
	_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter.text_changed.connect(func(_t): _rebuild_tree())
	filter_row.add_child(_filter)

	var tree_frame := PanelContainer.new()
	tree_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Soft floor only — dialog size clamps to the editor viewport.
	tree_frame.custom_minimum_size = Vector2(0, 140)
	_root_box.add_child(tree_frame)
	# Editor-like inset panel.
	var sb := StyleBoxFlat.new()
	sb.bg_color = _theme_color(&"dark_color_2", &"Editor", Color(0.15, 0.16, 0.18))
	sb.set_border_width_all(1)
	sb.border_color = _theme_color(&"dark_color_3", &"Editor", Color(0.2, 0.21, 0.23))
	sb.set_content_margin_all(2)
	tree_frame.add_theme_stylebox_override(&"panel", sb)

	_tree = Tree.new()
	_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.hide_root = true
	_tree.allow_reselect = true
	_tree.columns = 1
	_tree.select_mode = Tree.SELECT_SINGLE
	_tree.item_activated.connect(_on_item_activated)
	_tree.item_selected.connect(_on_item_selected)
	tree_frame.add_child(_tree)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 6)
	_root_box.add_child(footer)
	_back_btn = Button.new()
	_back_btn.text = "Back"
	_back_btn.flat = true
	_back_btn.pressed.connect(_go_scenes)
	footer.add_child(_back_btn)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true
	_status.add_theme_color_override(&"font_color", _theme_color(&"font_disabled_color", &"Editor", Color(0.65, 0.65, 0.68)))
	footer.add_child(_status)

	_import_btn = get_ok_button()
	_import_btn.disabled = true
	_back_btn.visible = false


func _popup_fit() -> void:
	# Prefer compact picker chrome; clamp to ~55% of editor so the whole dialog stays on-screen.
	var target := Vector2i(480, 340)
	if _ei:
		var base := _ei.get_base_control()
		if base:
			var avail := base.get_viewport_rect().size
			target.x = clampi(int(avail.x * 0.48), 420, 560)
			target.y = clampi(int(avail.y * 0.48), 300, 420)
	popup_centered_clamped(target)


func popup_import(prefer_path: String = "") -> void:
	_scan_scenes()
	_go_scenes()
	# Prefer starts on the scene list (chrome-first multi-step); hint filter only.
	if not prefer_path.is_empty():
		_filter.text = prefer_path.get_file().get_basename()
		_rebuild_tree()
	_popup_fit()
	_filter.grab_focus()


## Demo / screenshot helper. step: "scenes" | "nodes" | "anims"
func popup_import_demo(step: String = "scenes", scene_path: String = "res://demo/anim_source.tscn") -> void:
	_scan_scenes()
	match step:
		"nodes", "anims":
			_go_scenes()
			_open_scene(scene_path)
			if step == "anims":
				_select_first_anim_item()
		_:
			_go_scenes()
			_filter.text = ""
			_rebuild_tree()
	_popup_fit()


func _select_first_anim_item() -> void:
	var root := _tree.get_root()
	if root == null:
		return
	var stack: Array[TreeItem] = [root]
	while not stack.is_empty():
		var it: TreeItem = stack.pop_back()
		var meta = it.get_metadata(0)
		if typeof(meta) == TYPE_DICTIONARY and meta.get(META_KIND) == &"anim":
			it.select(0)
			_tree.scroll_to_item(it)
			_select_anim(meta)
			return
		var child := it.get_first_child()
		while child:
			stack.append(child)
			child = child.get_next()


func _theme_color(name: StringName, type: StringName, fallback: Color) -> Color:
	if _ei:
		var th: Theme = _ei.get_editor_theme()
		if th and th.has_color(name, type):
			return th.get_color(name, type)
	return fallback


func _icon(name: StringName) -> Texture2D:
	if _ei:
		var base := _ei.get_base_control()
		if base and base.has_theme_icon(name, &"EditorIcons"):
			return base.get_theme_icon(name, &"EditorIcons")
	return null


func _class_icon(type_name: String) -> Texture2D:
	var tex := _icon(StringName(type_name))
	if tex:
		return tex
	return _icon(&"Node")


func _scan_scenes() -> void:
	_scene_paths = PackedStringArray()
	_scan_dir("res://")
	_scene_paths.sort()


func _scan_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var full := path.path_join(name) if path != "res://" else "res://".path_join(name)
		# Skip engine cache; still scan addons (demo/user scenes live under res://).
		if dir.current_is_dir():
			if name != ".godot":
				_scan_dir(full)
		elif name.ends_with(".tscn") or name.ends_with(".scn"):
			_scene_paths.append(full)
		name = dir.get_next()
	dir.list_dir_end()


func _go_scenes() -> void:
	_clear_temp()
	_step = Step.SCENES
	_selected_ap_path = NodePath()
	_selected_anim = &""
	_selected_length = 1.0
	_crumb.text = "Select a PackedScene"
	_back_btn.visible = false
	_status.text = "%d scene(s) in project — filter, then activate a scene." % _scene_paths.size()
	_import_btn.disabled = true
	_rebuild_tree()


func _open_scene(path: String) -> void:
	_clear_temp()
	_scene_path = path
	if not ResourceLoader.exists(path):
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
	_step = Step.NODES
	_filter.text = ""
	_crumb.text = path
	_back_btn.visible = true
	_status.text = "Pick an AnimationPlayer, then an animation."
	_import_btn.disabled = true
	_rebuild_tree()


func _clear_temp() -> void:
	if _temp_root and is_instance_valid(_temp_root):
		_temp_root.free()
	_temp_root = null
	_packed = null
	_selected_ap_path = NodePath()
	_selected_anim = &""
	_selected_length = 1.0


func _rebuild_tree() -> void:
	_tree.clear()
	var root := _tree.create_item()
	var q := _filter.text.strip_edges().to_lower()
	match _step:
		Step.SCENES:
			_fill_scenes(root, q)
		Step.NODES:
			if _temp_root:
				_fill_nodes(root, _temp_root, NodePath(), q)


func _fill_scenes(parent: TreeItem, q: String) -> void:
	var packed_icon := _icon(&"PackedScene")
	if packed_icon == null:
		packed_icon = _icon(&"Scene")
	for path in _scene_paths:
		if not q.is_empty() and path.to_lower().find(q) < 0:
			continue
		var item := _tree.create_item(parent)
		item.set_text(0, path.trim_prefix("res://"))
		item.set_tooltip_text(0, path)
		if packed_icon:
			item.set_icon(0, packed_icon)
		item.set_metadata(0, {
			META_KIND: &"scene",
			META_SCENE: path,
		})


func _fill_nodes(parent: TreeItem, node: Node, path: NodePath, q: String) -> void:
	var item := _tree.create_item(parent)
	var label := "%s (%s)" % [node.name, node.get_class()] if path == NodePath() else String(node.name)
	item.set_text(0, label)
	item.set_icon(0, _class_icon(node.get_class()))
	item.set_metadata(0, {
		META_KIND: &"node",
		META_NODE: path,
		&"is_ap": node is AnimationPlayer,
	})
	if node is AnimationPlayer:
		item.set_custom_color(0, _theme_color(&"accent_color", &"Editor", Color(0.4, 0.7, 1.0)))
		item.set_tooltip_text(0, "AnimationPlayer — expand to choose an animation")
		var ap := node as AnimationPlayer
		for anim_name in ap.get_animation_list():
			if not q.is_empty() and String(anim_name).to_lower().find(q) < 0 \
					and String(node.name).to_lower().find(q) < 0:
				continue
			var anim := ap.get_animation(anim_name)
			var anim_item := _tree.create_item(item)
			var dur := anim.length if anim else 0.0
			anim_item.set_text(0, "%s  (%.2fs)" % [String(anim_name), dur])
			var anim_icon := _icon(&"Animation")
			if anim_icon:
				anim_item.set_icon(0, anim_icon)
			anim_item.set_metadata(0, {
				META_KIND: &"anim",
				META_NODE: path,
				META_ANIM: StringName(anim_name),
				META_LENGTH: dur,
			})
		item.set_collapsed(false)
	for child in node.get_children():
		var child_path: NodePath
		if path == NodePath():
			child_path = NodePath(child.name)
		else:
			child_path = NodePath("%s/%s" % [String(path), child.name])
		if not q.is_empty() and not (node is AnimationPlayer):
			# Still recurse; filter only trims animation leaves above.
			pass
		_fill_nodes(item, child, child_path, q)


func _on_item_activated() -> void:
	var item := _tree.get_selected()
	if item == null:
		return
	var meta = item.get_metadata(0)
	if typeof(meta) != TYPE_DICTIONARY:
		return
	match meta.get(META_KIND):
		&"scene":
			_open_scene(String(meta.get(META_SCENE, "")))
		&"anim":
			_select_anim(meta)
			_on_confirmed()
		&"node":
			if meta.get(&"is_ap", false):
				item.set_collapsed(not item.collapsed)


func _on_item_selected() -> void:
	var item := _tree.get_selected()
	_selected_anim = &""
	_import_btn.disabled = true
	if item == null:
		return
	var meta = item.get_metadata(0)
	if typeof(meta) != TYPE_DICTIONARY:
		return
	match meta.get(META_KIND):
		&"scene":
			_status.text = "Activate to open node tree."
		&"node":
			if meta.get(&"is_ap", false):
				_selected_ap_path = meta.get(META_NODE, NodePath()) as NodePath
				_status.text = "Expand and select an animation under this AnimationPlayer."
			else:
				_status.text = "Select an AnimationPlayer (highlighted)."
		&"anim":
			_select_anim(meta)


func _select_anim(meta: Dictionary) -> void:
	_selected_ap_path = meta.get(META_NODE, NodePath()) as NodePath
	_selected_anim = meta.get(META_ANIM, &"") as StringName
	_selected_length = float(meta.get(META_LENGTH, 1.0))
	_import_btn.disabled = String(_selected_anim).is_empty()
	_status.text = "Import “%s” (%.2fs) from %s." % [String(_selected_anim), _selected_length, _scene_path]


func _on_confirmed() -> void:
	if _packed == null or String(_selected_anim).is_empty():
		return
	import_requested.emit(_packed, _scene_path, _selected_ap_path, _selected_anim, _selected_length)


func _exit_tree() -> void:
	_clear_temp()
