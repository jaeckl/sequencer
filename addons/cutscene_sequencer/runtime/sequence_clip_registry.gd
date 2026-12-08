class_name SequenceClipRegistry
extends Object
## Static registry for built-in + custom clip kinds. No IoC — call register() from plugin/game.

const _HANDLER_ANIMATION := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_animation.gd")
const _HANDLER_WAIT := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_wait.gd")
const _HANDLER_AUDIO := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_audio.gd")
const _HANDLER_SCENE := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_scene.gd")
const _HANDLER_CAMERA := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_camera.gd")
const _HANDLER_SIGNAL := preload("res://addons/cutscene_sequencer/runtime/handlers/sequence_clip_handler_signal.gd")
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
	_register_builtin(&"scene", "Scene", &"PackedScene", _HANDLER_SCENE.new())
	_register_builtin(&"camera", "Camera", &"Camera3D", _HANDLER_CAMERA.new())
	_register_builtin(&"signal", "Signal", &"Signal", _HANDLER_SIGNAL.new())
	_register_builtin(&"property", "Property", &"MemberProperty", _HANDLER_PROPERTY.new())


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
