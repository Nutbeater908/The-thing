extends Control
func _ready():
    get_window().content_scale_size=Vector2i(1440,810)
    get_window().title="The Thing   /   内容编辑"
    if "--audit" not in OS.get_cmdline_user_args():Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    var ui=load("res://content/editor.gd").new()
    ui.name="ContentEditor"
    add_child(ui)
    ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    ui.setup(preload("desk.gd").new())
