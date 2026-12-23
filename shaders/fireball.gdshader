shader_type canvas_item;
render_mode unshaded;
// Fireball as thresholded noise in a fixed heat palette. `progress` 0..1.

uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float size = 224.0;
uniform float cell = 2.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 px = (floor(UV * size / cell) + 0.5) * cell - size * 0.5;
	float r = length(px) / (size * 0.5);

	float grow = 1.0 - pow(1.0 - progress, 5.0);
	float reach = 0.16 + 0.74 * grow;
	// The noise grows with the ball and streams upwards, so it billows.
	vec2 flow = px * 0.085 / (0.45 + 0.75 * grow) + vec2(seed, progress * 3.0 + seed);
	float n = noise(flow) * 0.55 + noise(flow * 2.3) * 0.3 + noise(flow * 4.7) * 0.15;

	float heat = (reach - r) / reach * 1.25 + (n - 0.5) * 1.5;
	heat += 0.75 - progress * 2.3;
	// Late on it falls apart into separate clouds, from the bottom up.
	float decay = max(progress - 0.4, 0.0) / 0.6;
	float body = (reach - r) * (1.0 - 0.6 * decay) + (n - 0.5) * (0.55 + 1.1 * decay)
			- decay * (0.55 + 0.45 * px.y / size * 2.0);

	vec3 col = vec3(0.141, 0.129, 0.102);
	col = mix(col, vec3(0.231, 0.204, 0.180), step(-0.75, heat));
	col = mix(col, vec3(0.44, 0.13, 0.08), step(-0.42, heat));
	col = mix(col, vec3(0.78, 0.25, 0.11), step(-0.16, heat));
	col = mix(col, vec3(0.96, 0.52, 0.16), step(0.12, heat));
	col = mix(col, vec3(1.0, 0.78, 0.33), step(0.42, heat));
	col = mix(col, vec3(1.0, 0.95, 0.74), step(0.72, heat));
	col = mix(col, vec3(1.0), step(1.05, heat));
	COLOR = vec4(col, step(0.0, body) * step(progress, 0.999));
}
