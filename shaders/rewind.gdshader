shader_type canvas_item;
render_mode unshaded;
// Rewinding tape: rows torn sideways, washed-out colour, tracking bands running up.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float clock = 0.0;
uniform float noise_level : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 px = floor(SCREEN_UV * size);
	float tick = floor(clock * 24.0);

	// Rows come in blocks of uneven height; about a third of them tears far.
	float block = floor((px.y + hash(vec2(tick, 3.0)) * 9.0) / (hash(vec2(floor(px.y / 24.0), tick)) > 0.5 ? 3.0 : 8.0));
	float shift = (hash(vec2(block, tick)) - 0.5) * 6.0;
	shift += step(0.72, hash(vec2(block, tick + 17.0))) * (hash(vec2(block, tick + 5.0)) - 0.5) * 44.0;

	// Two tracking bands travel upwards and drag the picture with them.
	float band_y = fract(px.y / size.y + clock * 2.2);
	float band = step(0.90, band_y) + step(0.42, band_y) * step(band_y, 0.47);
	shift += band * (12.0 + 8.0 * sin(px.y * 0.9));
	shift = round(shift * amount);

	float split = round(2.0 * amount);
	vec3 col;
	col.r = texture(screen_tex, (px + 0.5 + vec2(shift + split, 0.0)) * SCREEN_PIXEL_SIZE).r;
	col.g = texture(screen_tex, (px + 0.5 + vec2(shift, 0.0)) * SCREEN_PIXEL_SIZE).g;
	col.b = texture(screen_tex, (px + 0.5 + vec2(shift - split, 0.0)) * SCREEN_PIXEL_SIZE).b;

	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(luma) * vec3(0.96, 1.0, 1.06), 0.8 * amount);
	col *= 1.0 - 0.22 * amount * mod(px.y, 2.0);
	col += band * 0.16 * amount;

	// Snow: short horizontal dashes, mostly inside the bands.
	float snow = hash(vec2(floor(px.x / 5.0) + tick * 7.0, px.y + tick * 13.0));
	col = mix(col, vec3(0.95), step(mix(0.988, 0.8, band), snow) * amount * noise_level);
	COLOR = vec4(col, 1.0);
}
