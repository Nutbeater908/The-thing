extends "res://scripts/assembly/assembly_view.gd"
## Adapter confined to the new workstation. Old assembly view remains unchanged.
signal content_changed
var _pickup_snapshot: Dictionary = {}

var _zoom_target := -1.0
var _zoom_anchor := Vector2.ZERO

func _process(delta: float) -> void:
	if _zoom_target < 0.0: return
	var before := screen_to_world(_zoom_anchor)
	zoom = lerpf(zoom, _zoom_target, 1.0 - exp(-22.0 * delta))
	if absf(zoom - _zoom_target) < 0.0001:
		zoom = _zoom_target
		_zoom_target = -1.0
	pan = _zoom_anchor - before * zoom
	_update_held(get_local_mouse_position())
	queue_redraw()
	content_changed.emit()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			_zoom_anchor = event.position
			var factor: float = event.factor if event.factor > 0.0 else 1.0
			var base := _zoom_target if _zoom_target > 0.0 else zoom
			_zoom_target = clampf(base * exp(0.12 * factor * (1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)), MIN_ZOOM, MAX_ZOOM)
		accept_event()
		return
	if event is InputEventMouseButton:
		if event.pressed:
			grab_focus()
			_zoom_target = -1.0
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		if held != null:
			held_rotation = (held_rotation + 1) % 4
			_update_held(get_local_mouse_position())
			queue_redraw()
		accept_event()
		return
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
