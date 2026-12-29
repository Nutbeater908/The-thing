extends TextureRect
## Independent monochrome readout. Content is visual-only, button input belongs to its host.
const GLASS = preload("glass.gdshader")
const Decay = preload("persistence.gdshader")
enum Look { ORIGINAL, SERVICE, AGED }
@export_enum("A · 原版", "B · 军用", "C · 老式") var look:int=Look.ORIGINAL:
	set(v):
		look=clampi(v,0,2)
		if is_node_ready():_apply_look()
@export var dot_supersampling:=false
@export_range(0.04,0.30,.01) var half_life:=.115
var memory:SubViewport
var decay:ShaderMaterial
var energized:=true
var still_frame:=false
@export var raster := Vector2i(800,540)
@export var phosphor := Color("67ff95"):
	set(v):
		phosphor = v
		tune(&"phosphor",v)
@export_range(0.,1.6,.05) var brightness := 1.0:
	set(v):
		brightness = v
		tune(&"brightness",v)
@export var fine := true:
	set(v):
		fine = v
		tune(&"fine",v)
var viewport: SubViewport
var effect := ShaderMaterial.new()

func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if DisplayServer.get_name() != "headless":
		effect.shader = GLASS
		material = effect
	tune(&"phosphor",phosphor)
	tune(&"brightness",brightness)
	tune(&"fine",fine)
	viewport = SubViewport.new()
	viewport.size = raster
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	texture = viewport.get_texture()
	_apply_look()

func _apply_look():
	var samples:=2 if dot_supersampling and look!=Look.ORIGINAL else 1
	viewport.size=raster*samples
	viewport.size_2d_override=raster
	viewport.size_2d_override_stretch=samples!=1
	tune(&"oversample",float(samples))
	tune(&"style",look)
	if look==Look.AGED and not memory:
		memory=SubViewport.new()
		memory.disable_3d=true
		memory.size=raster
		memory.gui_disable_input=true
		memory.render_target_update_mode=SubViewport.UPDATE_DISABLED
		add_child(memory)
		move_child(memory,0)
		var phosphor_image:=TextureRect.new()
		phosphor_image.texture=viewport.get_texture()
		phosphor_image.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		phosphor_image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		phosphor_image.size=raster
		decay=ShaderMaterial.new()
		decay.shader=Decay
		phosphor_image.material=decay
		memory.add_child(phosphor_image)
		tune(&"past",memory.get_texture())
	clear_memory()
	_sync_updates()

func clear_memory():
	if memory:memory.render_target_clear_mode=SubViewport.CLEAR_MODE_ONCE

func _sync_updates():
	var active:=look==Look.AGED and energized and not still_frame
	set_process(active)
	if memory:memory.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE if active else SubViewport.UPDATE_DISABLED
	tune(&"persistence",active)
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED if not energized else (SubViewport.UPDATE_ONCE if still_frame else SubViewport.UPDATE_WHEN_VISIBLE)

func _process(delta):
	if not decay:return
	var fade:=1.-exp(-.693147*delta/half_life)
	decay.set_shader_parameter("fade",fade)
	# Ignore the last half of an 8-bit blend step, even on fast monitors.
	tune(&"trail_floor",clampf(.5 / maxf(1.,roundf(255.*fade))+.004,.026,.5))

func set_content(content: Control) -> void:
	for old in viewport.get_children():
		viewport.remove_child(old)
		old.queue_free()
	viewport.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_diagram(content.crt_diagram() if content.has_method("crt_diagram") else Rect2())
	clear_memory()
	_sync_updates()

func set_diagram(area:Rect2) -> void:
	tune(&"diagram_rect",Vector4(area.position.x,area.position.y,area.size.x,area.size.y))

func tune(key: StringName, value: Variant) -> void:
	effect.set_shader_parameter(key,value)

func set_static_image(still: bool) -> void:
	still_frame=still
	clear_memory()
	_sync_updates()

func set_power(enabled: bool) -> void:
	tune(&"power",float(enabled))
	energized=enabled
	clear_memory()
	_sync_updates()
