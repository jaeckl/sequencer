@tool
class_name SequenceLibrary
extends Resource
## Named bag of SequenceResources — AnimationLibrary analogue for the Sequencer.

## Keys are sequence names (String); values are SequenceResource.
@export var sequences: Dictionary = {}


func list_names() -> PackedStringArray:
	var names := PackedStringArray()
	for k in sequences.keys():
		names.append(String(k))
	names.sort()
	return names


func has_sequence(seq_name: StringName) -> bool:
	return sequences.has(String(seq_name)) or sequences.has(seq_name)


func get_sequence(seq_name: StringName) -> SequenceResource:
	var key := String(seq_name)
	if sequences.has(key):
		return sequences[key] as SequenceResource
	if sequences.has(seq_name):
		return sequences[seq_name] as SequenceResource
	return null


func add_sequence(seq_name: StringName, seq: SequenceResource, overwrite: bool = true) -> void:
	if seq == null:
		return
	var key := String(seq_name)
	if key.is_empty():
		key = seq.title if seq.title else "Sequence"
	if sequences.has(key) and not overwrite:
		var i := 2
		var base := key
		while sequences.has(key):
			key = "%s %d" % [base, i]
			i += 1
	sequences[key] = seq
	emit_changed()


func remove_sequence(seq_name: StringName) -> void:
	var key := String(seq_name)
	if sequences.erase(key) or sequences.erase(seq_name):
		emit_changed()


func rename_sequence(from_name: StringName, to_name: StringName) -> bool:
	var from_key := String(from_name)
	var to_key := String(to_name)
	if to_key.is_empty() or not has_sequence(from_name):
		return false
	if from_key == to_key:
		return true
	if has_sequence(to_name):
		return false
	var seq: SequenceResource = get_sequence(from_name)
	sequences.erase(from_key)
	sequences.erase(from_name)
	sequences[to_key] = seq
	emit_changed()
	return true


func find_name_for(seq: SequenceResource) -> StringName:
	if seq == null:
		return &""
	for k in sequences.keys():
		if sequences[k] == seq:
			return StringName(String(k))
	return &""
