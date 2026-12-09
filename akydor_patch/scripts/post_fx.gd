extends CanvasLayer
## Full-screen film look (grain + a little chromatic aberration) under the HUD.
## Silently does nothing if the shader file is missing.

const SHADER_PATH := "res://shaders/film_post.gdshader"

var _mat: ShaderMaterial


func _ready() -> void:
	layer = 5
	if not ResourceLoader.exists(SHADER_PATH):
		return
	var shader: Shader = load(SHADER_PATH) as Shader
	if shader == null:
		return
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	var rect := ColorRect.new()
	rect.name = "FilmRect"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = _mat
	add_child(rect)


## 0..1, the same danger value that drives the heartbeat and the vignette.
func set_danger(value: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("danger", clampf(value, 0.0, 1.0))
