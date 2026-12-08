@tool
extends EditorPlugin

const PANEL_SCRIPT := preload("res://addons/cutscene_sequencer/editor/sequencer_panel.gd")
const _ClipRegistry := preload("res://addons/cutscene_sequencer/runtime/sequence_clip_registry.gd")

var _panel: Control


func _enter_tree() -> void:
	_ClipRegistry.ensure_builtins()
	_panel = PANEL_SCRIPT.new()
	_panel.name = "Sequencer"
	if _panel.has_method("setup"):
		_panel.setup(self)
	add_control_to_bottom_panel(_panel, "Sequencer")
	# Ensure the dock opens at least once so min size / layout are applied.
	call_deferred("make_bottom_panel_item_visible", _panel)


func _exit_tree() -> void:
	if _panel:
		remove_control_from_bottom_panel(_panel)
		_panel.queue_free()
		_panel = null
