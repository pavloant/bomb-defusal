shader_type canvas_item;
render_mode unshaded;
// Red danger frame in hard bands, with a checker between two bands.

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(0.62, 0.07, 0.04);
uniform vec2 size = vec2(256.0, 240.0);

void fragment() {
	vec2 px = floor(UV * size);
	vec2 d = abs((px + 0.5) / size * 2.0 - 1.0);
	float edge = pow(pow(d.x, 4.0) + pow(d.y, 4.0), 0.25);
	float level = (edge - mix(1.12, 0.74, amount)) / 0.30;
	level = level * 4.0 + (mod(px.x + px.y, 2.0) - 0.5) * 0.35;
	level = clamp(floor(level) + 1.0, 0.0, 4.0) / 4.0;
	COLOR = vec4(tint, level * 0.62 * smoothstep(0.0, 0.25, amount));
}
