extends Node


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	OS.shell_open(OS.get_user_data_dir())


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
