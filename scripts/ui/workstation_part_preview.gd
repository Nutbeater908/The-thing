extends TextureRect

var _leg_pose: LegGeometry.Preview


func set_part(part: PartData, palette: AssemblyPalette = null) -> bool:
	if palette != null:
		part = palette.part(part)
	texture = part.texture
	_leg_pose = null if texture != null else LegGeometry.make_preview(part)
	if texture == null and _leg_pose == null and not part.segment_textures.is_empty():
		texture = part.segment_textures[0]
	queue_redraw()
	return texture != null or _leg_pose != null


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if _leg_pose == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var bounds := _leg_pose.bounds
	var fit := minf(size.x / bounds.size.x, size.y / bounds.size.y)
	var origin := (size - bounds.size * fit) * 0.5 - bounds.position * fit
	_leg_pose.draw_on(self, Transform2D(0.0, Vector2.ONE * fit, 0.0, origin))
