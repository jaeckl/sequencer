class_name SequenceClipRegistry
extends Object
## Static registry for built-in + custom clip kinds. No IoC — call register() from plugin/game.

static var _entries: Dictionary = {} # StringName → Dictionary
static var _builtins_ready: bool = false


static func ensure_builtins() -> void:
	if _builtins_ready:
		return
	_builtins_ready = true
	_register_builtin(&"animation", "Animation", &"Animation", SequenceClipHandlerAnimation.new())
	_register_builtin(&"wait", "Wait", &"Timer", SequenceClipHandlerWait.new())
	_register_builtin(&"audio", "Audio", &"AudioStreamPlayer", SequenceClipHandlerAudio.new())
	_register_builtin(&"scene", "Scene", &"PackedScene", SequenceClipHandlerScene.new())
	_register_builtin(&"camera", "Camera", &"Camera3D", SequenceClipHandlerCamera.new())
	_register_builtin(&"signal", "Signal", &"Signal", SequenceClipHandlerSignal.new())
	_register_builtin(&"property", "Property", &"MemberProperty", SequenceClipHandlerProperty.new())


static func _register_builtin(id: StringName, label: String, icon: StringName, handler: SequenceClipHandler) -> void:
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


static func get_handler(id: StringName) -> SequenceClipHandler:
	ensure_builtins()
	if not _entries.has(id):
		return null
	return _entries[id].get("handler") as SequenceClipHandler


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
