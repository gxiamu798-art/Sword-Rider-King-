extends Node2D

func _ready() -> void:
	print("GODOT_TEST_OK version=", Engine.get_version_info().string)
	get_tree().quit()
