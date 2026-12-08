@tool
class_name SequenceTrack
extends Resource
## One track in a sequence. Kind is a lane default; clips carry clip_kind.

enum Kind {
	ANIMATION,
	SCENE,
	AUDIO,
	CAMERA,
	SIGNAL,
	PROPERTY,
}

enum LayerMode {
	PARALLEL,
	ADDITIVE,
	INDEPENDENT,
}

@export var name: String = "Track"
@export var kind: Kind = Kind.ANIMATION
## Parallel = master clock; Independent = auto non-pausing clock; Additive = v2 mixer.
@export var layer_mode: LayerMode = LayerMode.PARALLEL
## Which clock advances this lane. Empty = master, or auto `indep_<name>` when Independent.
@export var clock_id: StringName = &""
@export var muted: bool = false
@export var solo: bool = false
@export var clips: Array[SequenceClip] = []


func kind_name() -> String:
	match kind:
		Kind.ANIMATION:
			return "animation"
		Kind.SCENE:
			return "scene"
		Kind.AUDIO:
			return "audio"
		Kind.CAMERA:
			return "camera"
		Kind.SIGNAL:
			return "signal"
		Kind.PROPERTY:
			return "property"
	return "property"


func layer_mode_name() -> String:
	match layer_mode:
		LayerMode.PARALLEL:
			return "parallel"
		LayerMode.ADDITIVE:
			return "additive"
		LayerMode.INDEPENDENT:
			return "independent"
	return "parallel"


func is_independent() -> bool:
	return layer_mode == LayerMode.INDEPENDENT


func is_additive() -> bool:
	return layer_mode == LayerMode.ADDITIVE


## Effective clock id for this track (Independent shortcut auto-binds).
func effective_clock_id() -> StringName:
	if not String(clock_id).is_empty():
		return clock_id
	if layer_mode == LayerMode.INDEPENDENT:
		var safe := name.strip_edges().to_lower().replace(" ", "_")
		if safe.is_empty():
			safe = "track"
		return StringName("indep_%s" % safe)
	return &"master"
