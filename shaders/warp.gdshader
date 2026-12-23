shader_type canvas_item;
render_mode unshaded;
// Explosion post effect: a ring that bends the picture, with the colour channels
// split along the push, and a one-frame black and white "impact" picture.
// Offsets are rounded to whole pixels, so the pixel grid survives.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 center = vec2(128.0, 120.0); // in screen pixels
uniform float radius = 0.0;
uniform float width = 30.0;
uniform float strength = 0.0;
uniform float chroma = 0.0;
uniform float impact : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 px = floor(SCREEN_UV * size) + 0.5;
	vec2 delta = px - center;
	float dist = max(length(delta), 0.001);
	vec2 dir = delta / dist;

	float band = clamp(1.0 - abs(dist - radius) / width, 0.0, 1.0);
	band *= band * (3.0 - 2.0 * band);
	vec2 push = dir * band * strength;
	vec2 split = dir * (band + 0.35) * chroma;

	vec3 col;
	col.r = texture(screen_tex, (px - round(push + split)) * SCREEN_PIXEL_SIZE).r;
	col.g = texture(screen_tex, (px - round(push)) * SCREEN_PIXEL_SIZE).g;
	col.b = texture(screen_tex, (px - round(push - split)) * SCREEN_PIXEL_SIZE).b;

	// Compressed air: a hard bright line on the front, a dark one right behind it.
	float front = dist - radius;
	float power = clamp(strength / 12.0, 0.0, 1.0);
	col += step(abs(front), 1.5) * 0.35 * power;
	col *= 1.0 - step(abs(front + 5.0), 3.0) * 0.25 * power;

	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	// Impact picture: inverted, with a white core and speed lines out of it.
	float angle = floor((atan(delta.y, delta.x) / TAU + 0.5) * 72.0);
	float ray = fract(sin(angle * 91.7) * 4375.85);
	float lines = step(dist, 24.0) + step(0.62, ray) * step(34.0 + 40.0 * fract(ray * 17.0), dist)
			* step(dist, 60.0 + 190.0 * fract(ray * 7.3));
	float dark = step(0.4, luma) * (1.0 - min(lines, 1.0));
	vec3 ink = mix(vec3(0.98, 0.97, 0.94), vec3(0.055, 0.05, 0.04), dark);
	COLOR = vec4(mix(col, ink, step(0.5, impact)), 1.0);
}
