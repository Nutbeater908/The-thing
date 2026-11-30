extends "res://scripts/assembly/assembly_view.gd"
## Adapter confined to the new workstation. Old assembly view remains unchanged.
signal content_changed
var _pickup_snapshot: Dictionary = {}

func _gui_input(event: InputEvent) -> void:
	super._gui_input(event)
	if event is InputEventMouseButton:
		content_changed.emit()

func _pick_up(index: int) -> void:
	_pickup_snapshot = Blueprint.to_dict(assembly)
	super._pick_up(index)

func _on_right(event: InputEventMouseButton) -> void:
	if held != null and not moving.is_empty() and not _pickup_snapshot.is_empty():
		_restore(_pickup_snapshot)
		_pickup_snapshot.clear()
		_record("取消移动，恢复部件")
		return
	if held_tool != null:
		held_tool = null
		notice.emit("取消工具安装")
		queue_redraw()
		return
	super._on_right(event)

func cancel_pending() -> void:
	if not moving.is_empty() and not _pickup_snapshot.is_empty():
		_restore(_pickup_snapshot)
		_record("取消移动，恢复部件")
	held = null
	held_tool = null
	moving = {}
	snap = {}
	_pickup_snapshot.clear()
	queue_redraw()
