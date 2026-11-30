@tool
extends TextureRect
## Geometry stays in the scene; each panel instance owns its size-dependent shader parameters.
func _ready() -> void:
	if material != null:
		material = material.duplicate()
	resized.connect(_sync_extent)
	_sync_extent()
func _sync_extent() -> void:
	if material is ShaderMaterial:
		material.set_shader_parameter("extent", size)
