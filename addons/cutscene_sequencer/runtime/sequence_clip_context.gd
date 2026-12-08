class_name SequenceClipContext
extends RefCounted
## Runtime/editor context passed to SequenceClipHandler methods.

var player # SequencePlayer
var sequence # SequenceResource
var track # SequenceTrack
var clip # SequenceClip
var target: Node
var clock_id: StringName = &"master"
var preview_scrub: bool = false
