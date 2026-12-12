## Shared appearance for the assembled machine and its part previews.
class_name AssemblyPalette
extends RefCounted

enum Preset { ID, LABEL, ARMOR, MARKING }

const STEP := 50
const PRESETS := [
	[&"neutral", "中性枪灰", Color("#68696b"), Color("#d3ab4b")],
	[&"field", "灰绿野战", Color("#6b704e"), Color("#d3ab4b")],
	[&"industrial", "蓝灰工业", Color("#56748b"), Color("#dd8942")],
	[&"heavy", "浅灰重装", Color("#b5aa99"), Color("#b65a46")],
]
const ZONES := {
	"chassis_scout_refit_2x.png": [
		[[61,33],[77,19],[153,18],[211,53],[212,129],[174,134],[77,94],[59,91]],
		[[90,184],[144,184],[144,248],[90,249]],
		[[55,291],[78,279],[189,278],[203,290],[198,381],[59,380]],
	],
	"leg_heavy_thigh.png": [[[34,44],[57,39],[67,45],[63,62],[44,91],[32,93],[24,80],[29,69]]],
	"leg_heavy_shin.png": [
		[[14,34],[31,21],[44,24],[59,32],[54,46],[44,53],[43,65],[33,77],[20,74],[12,65],[5,49]],
		[[34,80],[45,71],[43,101],[31,107],[27,95]],
	],
	"leg_heavy_foot.png": [
		[[20,13],[31,7],[45,6],[56,17],[61,29],[47,32],[34,28],[9,32],[8,24]],
		[[4,38],[24,36],[58,37],[68,44],[6,46]],
	],
	"leg_upper.png": [[[5,4],[47,4],[47,71],[28,70],[17,59],[6,27]]],
	"leg_shin.png": [[[23,14],[48,7],[47,49],[39,75],[37,104],[24,103],[23,72],[17,51]]],
	"leg_foot.png": [[[5,32],[23,32],[26,38],[92,37],[97,46],[5,46]]],
	"air_mobility_light.png": [[[8,12],[18,12],[23,19],[23,29],[17,34],[7,31],[6,22]]],
	"rifle_shoulder.png": [[[8,23],[35,18],[49,20],[144,21],[148,26],[144,36],[78,40],[51,37],[12,36]]],
}
# Preset/strength combinations are discrete. Each set is shared by every UI and rig.
static var _variants := {}
static var _source_pixels := {}

var preset_index := 0
var strength := 0


func select(index: int, percent: int) -> void:
	preset_index = clampi(index, 0, PRESETS.size() - 1)
	strength = 0 if preset_index == 0 else clampi(roundi(float(percent) / STEP) * STEP, 0, 100)


func to_dict() -> Dictionary:
	return {"preset": String(PRESETS[preset_index][Preset.ID]), "strength": strength}


func restore(record: Variant) -> void:
	select(0, 0)
	if not record is Dictionary:
		return
	var percent: Variant = record.get("strength")
	if not (percent is int or percent is float) or not is_finite(float(percent)):
		return
	for i in PRESETS.size():
		if record.get("preset") == String(PRESETS[i][Preset.ID]):
			select(i, roundi(clampf(float(percent), 0.0, 100.0)))
			return


func part(source: PartData) -> PartData:
	if source == null:
		return null
	var variant := Vector2i(preset_index if strength > 0 else 0, strength)
	if not _variants.has(variant):
		_variants[variant] = {}
	var parts: Dictionary = _variants[variant]
	if not parts.has(source):
		var visual := source.duplicate() as PartData
		var preset: Array = PRESETS[preset_index]
		var amount := strength / 100.0
		visual.color = _neutral(source.color, 0.0, 1.0).lerp(preset[Preset.ARMOR], amount * 0.65)
		visual.texture = _paint(source.texture, source.paint_mask, preset, amount)
		var segments: Array[Texture2D] = []
		for i in source.segment_textures.size():
			var mask: Texture2D = source.segment_paint_masks[i] if i < source.segment_paint_masks.size() else null
			segments.append(_paint(source.segment_textures[i], mask, preset, amount))
		visual.segment_textures = segments
		parts[source] = visual
	return parts[source]


static func _neutral(color: Color, marking: float, gain: float) -> Color:
	var level := color.get_luminance()
	var tone := level * lerpf(1.0, gain, smoothstep(0.08, 0.53, level))
	var retain := lerpf(0.24, 1.0, marking)
	return Color(tone + (color.r - level) * retain, tone + (color.g - level) * retain,
		tone + (color.b - level) * retain, color.a).clamp()


static func _paint(source: Texture2D, authored_mask: Texture2D, preset: Array, amount: float) -> Texture2D:
	if source == null:
		return null
	var key := [source, authored_mask]
	if not _source_pixels.has(key):
		_source_pixels[key] = _prepare(source, authored_mask)
	var prepared: Array = _source_pixels[key]
	if prepared.is_empty():
		return source
	var base: Image = prepared[0]
	if is_zero_approx(amount):
		return prepared[2]
	var slots: Image = prepared[1]
	var result := base.duplicate() as Image
	var paint_color: Color = preset[Preset.ARMOR]
	var marking_color: Color = preset[Preset.MARKING]
	for y in base.get_height():
		for x in base.get_width():
			var color := base.get_pixel(x, y)
			if color.a == 0.0:
				continue
			var role := slots.get_pixel(x, y)
			var light := color.get_luminance()
			var detail := (light - 0.43) * 0.95
			var paint := (paint_color + Color(detail, detail, detail, 0.0)).clamp()
			var mix_amount := amount * role.r * smoothstep(0.08, 0.28, light)
			var toned := color.lerp(paint, mix_amount)
			var mark_light := maxf(color.r, maxf(color.g, color.b))
			var marked := toned.lerp(marking_color * (0.50 + 0.68 * mark_light), amount * role.g)
			marked.a = color.a
			result.set_pixel(x, y, marked)
	return ImageTexture.create_from_image(result)


static func _prepare(source: Texture2D, authored_mask: Texture2D) -> Array:
	var image := source.get_image()
	if image == null or image.is_empty():
		return []
	image.convert(Image.FORMAT_RGBA8)
	var size := image.get_size()
	var mask := authored_mask.get_image() if authored_mask != null else null
	if mask != null and mask.get_size() != size:
		mask.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	var generated := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	var file := source.resource_path.get_file()
	var zones: Array[PackedVector2Array] = []
	for shape: Array in ZONES.get(file, []):
		var polygon := PackedVector2Array()
		for vertex: Array in shape:
			polygon.append(Vector2(vertex[0], vertex[1]))
		zones.append(polygon)
	var gain: float = {"chassis_scout_refit_2x.png": 0.88, "rifle_shoulder.png": 0.95}.get(file, 1.0)
	for y in size.y:
		for x in size.x:
			var color := image.get_pixel(x, y)
			if color.a == 0.0:
				continue
			var mark := smoothstep(0.11, 0.29, color.r - color.b) * smoothstep(0.08, 0.21, color.g - color.b)
			var paint := 0.0
			if mask != null:
				var role := mask.get_pixel(x, y)
				mark = role.g
				paint = role.r
			else:
				var point := Vector2(x + 0.5, y + 0.5)
				for zone in zones:
					if Geometry2D.is_point_in_polygon(point, zone):
						paint = 1.0
						break
				if file == "chassis_scout_refit_2x.png" and (point.distance_to(Vector2(124, 102)) < 43 or point.distance_to(Vector2(129, 322)) < 34):
					paint = 0.0
				if file == "rifle_shoulder.png":
					mark = 0.0
			generated.set_pixel(x, y, Color(paint * (1.0 - mark), mark, 0.0))
			image.set_pixel(x, y, _neutral(color, mark, gain))
	return [image, generated, ImageTexture.create_from_image(image)]
