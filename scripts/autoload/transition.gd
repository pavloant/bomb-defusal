extends CanvasLayer
## Scene changes with a wipe: the picture burns away towards the middle and the
## next scene burns back in. Autoload: Transition.
##
## The tree is paused while the old scene is being covered, so nothing can happen
## in it any more; the new scene always starts unpaused.

const COVER_TIME: float = 0.38
const REVEAL_TIME: float = 0.42
const HOLD_TIME: float = 0.06

const SHADER_CODE := "
shader_type canvas_item;

uniform float cover = 0.0; // 0 = nothing covered, 1 = everything
uniform vec2 screen_size = vec2(256.0, 240.0);

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	vec2 cell = floor(UV * screen_size / 4.0);
	vec2 from_centre = (cell + 0.5) * 4.0 - screen_size * 0.5;
	float ragged = hash(cell) * 14.0 + hash(floor(cell / 3.0)) * 22.0;
	float hole = mix(length(screen_size) * 0.5 + 50.0, -26.0, cover);
	float burnt = length(from_centre) + ragged - hole;

	if (burnt < 0.0) {
		discard;
	}
	vec3 colour = vec3(0.055, 0.051, 0.039);
	if (burnt < 5.0) {
		colour = vec3(1.0, 0.86, 0.5);
	} else if (burnt < 12.0) {
		colour = vec3(0.95, 0.5, 0.15);
	} else if (burnt < 20.0) {
		colour = vec3(0.62, 0.2, 0.1);
	} else if (burnt < 30.0) {
		colour = vec3(0.2, 0.11, 0.08);
	}
	COLOR = vec4(colour, 1.0);
}
"

var is_busy: bool = false

var _curtain: ColorRect
var _material: ShaderMaterial


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

	var shader := Shader.new()
	shader.code = SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = shader

	_curtain = ColorRect.new()
	_curtain.material = _material
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain.visible = false
	add_child(_curtain)


func change_scene(path: String) -> void:
	if is_busy:
		return
	is_busy = true

	var tree := get_tree()
	var viewport := get_viewport()
	viewport.gui_disable_input = true
	tree.paused = true
	_material.set_shader_parameter("screen_size", viewport.get_visible_rect().size)
	_curtain.visible = true
	Sfx.play(&"wipe", 0.9)
	await _animate(0.0, 1.0, COVER_TIME)

	var error := tree.change_scene_to_file(path)
	if error == OK:
		await tree.scene_changed
	else:
		push_error("Transition: cannot open '%s' (%s)" % [path, error_string(error)])
	tree.paused = false
	await tree.create_timer(HOLD_TIME).timeout

	Sfx.play(&"wipe", 1.2)
	await _animate(1.0, 0.0, REVEAL_TIME)
	_curtain.visible = false
	viewport.gui_disable_input = false
	is_busy = false


func _animate(from: float, to: float, seconds: float) -> void:
	_set_cover(from)
	var tween := create_tween()
	tween.tween_method(_set_cover, from, to, seconds)
	await tween.finished


func _set_cover(amount: float) -> void:
	_material.set_shader_parameter("cover", amount)
