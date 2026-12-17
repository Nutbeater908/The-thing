extends Node

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F10:
		back()

func back():
	var tree := get_tree()
	if not tree.current_scene or tree.current_scene.scene_file_path == "res://showcase/start.tscn": return
	tree.root.set_input_as_handled()
	tree.paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tree.change_scene_to_file("res://showcase/start.tscn")
