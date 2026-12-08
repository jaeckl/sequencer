extends ColorRect
## Demo actor; beat is fired by sequence Signal clips / triggers.

signal beat

var prefer_true_branch: bool = true


func take_true_branch() -> bool:
	return prefer_true_branch
