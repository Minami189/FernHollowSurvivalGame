extends RefCounted

static var shader: Shader

static func show(unit: CanvasItem) -> void:
	if not shader:
		shader = Shader.new()
		shader.code = "shader_type canvas_item; void fragment(){ COLOR.rgb = vec3(1.0); }"
	var flash := ShaderMaterial.new()
	flash.shader = shader
	unit.material = flash
	var fade := unit.create_tween()
	fade.tween_interval(0.5)
	fade.tween_callback(func() -> void:
		if unit.material==flash:
			unit.material = null
	)
