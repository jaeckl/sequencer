@tool
class_name SequenceTrack
extends Resource
## One track in a sequence. Kind selects how clips are interpreted.

enum Kind {
	ANIMATION,
	SCENE,
	AUDIO,
	CAMERA,
	SIGNAL,
	PROPERTY,
}

@export var name: String = "Track"
@export var kind: Kind = Kind.ANIMATION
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
