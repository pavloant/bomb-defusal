shader_type canvas_item;
// Burnt ground: an irregular star in dark bands, with cracks that glow while hot.

uniform vec2 size = vec2(150.0, 96.0);
uniform float glow : hint_range(0.0, 1.0) = 0.0;
uniform float clock = 0.0;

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
	vec2 px = floor(UV * size) + 0.5 - size * 0.5;
	vec2 q = px / (size * 0.5);
	float r = length(q);
	vec2 dir = q / max(r, 0.001);
	// Rays: noise sampled on the unit circle has no seam.
	float rays = noise(dir * 5.0 + 20.0) * 0.6 + noise(dir * 13.0 + 7.0) * 0.4;
	float body = 0.42 + rays * 0.62 - r + (noise(px * 0.22) - 0.5) * 0.22;

	float checker = mod(floor(px.x) + floor(px.y), 2.0) * 0.05;
	float alpha = 0.0;
	alpha = mix(alpha, 0.30, step(0.0, body - checker));
	alpha = mix(alpha, 0.58, step(0.16, body - checker));
	alpha = mix(alpha, 0.86, step(0.36, body - checker));

	float ridge = abs(noise(px * 0.13 + 40.0) - 0.5);
	float hot = glow * (0.75 + 0.25 * noise(px * 0.08 + clock)) - ridge * 5.0 - r * 0.55;
	vec3 col = vec3(0.055, 0.05, 0.04);
	float on = step(0.16, body);
	col = mix(col, vec3(0.62, 0.17, 0.08), step(0.0, hot) * on);
	col = mix(col, vec3(1.25, 0.55, 0.16), step(0.22, hot) * on);
	col = mix(col, vec3(1.8, 1.3, 0.7), step(0.5, hot) * on);
	COLOR = vec4(col, alpha);
}
