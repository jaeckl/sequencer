class_name SequenceClipRegistry
extends Object
## Static registry for built-in + custom clip kinds. No IoC — call register() from plugin/game.

const _HANDLER_ANIMATION := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_animation.gd")
const _HANDLER_WAIT := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_wait.gd")
const _HANDLER_AUDIO := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_audio.gd")
const _HANDLER_SPAWN := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_spawn.gd")
const _HANDLER_RESPAWN := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_respawn.gd")
const _HANDLER_METHOD := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_method.gd")
const _HANDLER_SIGNAL := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_signal.gd")
const _HANDLER_TWEEN := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_tween.gd")
const _HANDLER_SEQUENCE := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_sequence.gd")
const _HANDLER_BRANCH := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_branch.gd")
const _HANDLER_SCENE := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_scene.gd")
const _HANDLER_CAMERA := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_camera.gd")
const _HANDLER_PROPERTY := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_property.gd")

static var _entries: Dictionary = {} # StringName → Dictionary
static var _builtins_ready: bool = false


static func ensure_builtins() -> void:
	if _builtins_ready:
		return
	_builtins_ready = true
	_register_builtin(&"animation", "Animation", &"Animation", _HANDLER_ANIMATION.new())
	_register_builtin(&"wait", "Wait", &"Timer", _HANDLER_WAIT.new())
	_register_builtin(&"audio", "Audio", &"AudioStreamPlayer", _HANDLER_AUDIO.new())
	_register_builtin(&"spawn", "Spawn", &"PackedScene", _HANDLER_SPAWN.new())
	_register_builtin(&"respawn", "Respawn", &"Reload", _HANDLER_RESPAWN.new())
	_register_builtin(&"method", "Method", &"Callable", _HANDLER_METHOD.new())
	_register_builtin(&"signal", "Signal", &"Signal", _HANDLER_SIGNAL.new())
	_register_builtin(&"tween", "Tween", &"Tween", _HANDLER_TWEEN.new())
	_register_builtin(&"sequence", "Sequence", &"Animation", _HANDLER_SEQUENCE.new())
	_register_builtin(&"branch", "Branch", &"GuiTabMenuHl", _HANDLER_BRANCH.new())
	# Legacy aliases kept for old resources / track kinds.
	_register_builtin(&"scene", "Scene (legacy)", &"PackedScene", _HANDLER_SCENE.new())
	_register_builtin(&"camera", "Camera", &"Camera3D", _HANDLER_CAMERA.new())
	_register_builtin(&"property", "Property (legacy)", &"MemberProperty", _HANDLER_PROPERTY.new())


static func _register_builtin(id: StringName, label: String, icon: StringName, handler) -> void:
	register({
		"id": id,
		"label": label,
		"icon": icon,
		"builtin": true,
		"handler": handler,
	})


static func register(info: Dictionary) -> void:
	ensure_builtins()
	var id: StringName = info.get("id", &"") as StringName
	if String(id).is_empty():
		push_warning("SequenceClipRegistry.register: missing id")
		return
	if info.get("handler") == null:
		push_warning("SequenceClipRegistry.register: missing handler for %s" % String(id))
		return
	_entries[id] = {
		"id": id,
		"label": String(info.get("label", String(id))),
		"icon": info.get("icon", &"Node") as StringName,
		"builtin": bool(info.get("builtin", false)),
		"handler": info["handler"],
	}


static func unregister(id: StringName) -> void:
	_entries.erase(id)


static func has_kind(id: StringName) -> bool:
	ensure_builtins()
	return _entries.has(id)


static func get_info(id: StringName) -> Dictionary:
	ensure_builtins()
	if _entries.has(id):
		return (_entries[id] as Dictionary).duplicate()
	return {}


static func get_handler(id: StringName):
	ensure_builtins()
	if not _entries.has(id):
		return null
	return _entries[id].get("handler")


static func list_ids() -> PackedStringArray:
	ensure_builtins()
	var builtins := PackedStringArray()
	var custom := PackedStringArray()
	for id in _entries.keys():
		var e: Dictionary = _entries[id]
		if e.get("builtin", false):
			builtins.append(String(id))
		else:
			custom.append(String(id))
	builtins.sort()
	custom.sort()
	return builtins + custom


## First-class authoring kinds (hides legacy aliases from Add menus).
static func list_authoring_ids() -> PackedStringArray:
	ensure_builtins()
	var order := [
		&"animation", &"wait", &"audio", &"spawn", &"respawn",
		&"method", &"signal", &"tween", &"sequence", &"branch",
	]
	var out := PackedStringArray()
	for id in order:
		if _entries.has(id):
			out.append(String(id))
	return out
