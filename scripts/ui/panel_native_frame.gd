@tool
extends Control
## Assemble in original image pixels; scale once at the shared parent.
## Fixed nodes/textures stay editor-editable; no shader or per-piece resize.
func _ready() -> void:
	resized.connect(_sync_native_size)
	_sync_native_size()
func _sync_native_size() -> void:
	$Native.size = size * 4.0
