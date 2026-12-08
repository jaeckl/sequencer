@tool
extends EditorPlugin

const PANEL_SCRIPT := preload("res://addons/cutscene_sequencer/editor/sequencer_panel.gd")

var _panel: Control


func _enter_tree() -> void:
	_panel = PANEL_SCRIPT.new()
	_panel.name = "Sequencer"
	if _panel.has_method("setup"):
		_panel.setup(self)
	add_control_to_bottom_panel(_panel, "Sequencer")


func _exit_tree() -> void:
	if _panel:
		remove_control_from_bottom_panel(_panel)
		_panel.queue_free()
		_panel = null
