extends RefCounted
## Pure inspection of assembly data. No changes to assembly, resources or gameplay.
static func structure(assembly: Assembly) -> Dictionary:
	var used := 0
	var total := 0
	var tool_total := 0
	var tool_used := 0
	var bounds := Rect2()
	var has_bounds := false
	var counts := {}
	for i in assembly.parts.size():
		var part = assembly.parts[i]
		counts[part.data.display_name] = int(counts.get(part.data.display_name, 0)) + 1
		var bound_tool_counted := false
		for socket in part.data.sockets:
			total += 1
			var occupied := assembly.is_socket_used(i, socket.uid)
			if socket.kind == SocketData.Kind.TOOL:
				tool_total += 1
				# Existing bind_tool stores one tool on the parent, not a parent_socket child.
				if part.tool != null and not bound_tool_counted and not occupied:
					occupied = true
					bound_tool_counted = true
				if occupied: tool_used += 1
			if occupied: used += 1
		for point in [Vector2.ZERO, Vector2(part.data.size.x, 0), part.data.size, Vector2(0, part.data.size.y)]:
			var world: Vector2 = part.position + SocketData.rotate_vec(point, part.rotation)
			if not has_bounds:
				bounds = Rect2(world, Vector2.ZERO)
				has_bounds = true
			else: bounds = bounds.expand(world)
	var composition := PackedStringArray()
	for name in counts: composition.append("%s ×%d" % [name, counts[name]])
	return {"used":used,"total":total,"tool_used":tool_used,"tool_total":tool_total,"bounds":bounds,"composition":"、".join(composition)}
