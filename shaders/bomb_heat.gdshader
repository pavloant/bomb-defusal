shader_type canvas_item;
// Red-hot bomb: heat spreads from the collar down over the ball in hard bands.
// The outline and the shadow on the floor stay as they are.

uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform float frost : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE) + 0.5;
	float luma = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	float ball = step(length(px - vec2(32.0, 28.0)), 23.6) + step(px.y, 5.0);
	ball = min(ball, 1.0) * step(0.03, luma);

	float depth = length(px - vec2(32.0, 0.0)) / 54.0;
	// The shading of the ball bends the bands, so it still reads as a sphere.
	float level = floor((heat * 1.22 - depth + (luma - 0.18) * 1.5) * 4.0);
	vec3 col = COLOR.rgb;
	col = mix(col, vec3(0.27, 0.07, 0.05), step(0.0, level) * ball);
	col = mix(col, vec3(0.50, 0.11, 0.06), step(1.0, level) * ball);
	col = mix(col, vec3(0.76, 0.20, 0.08), step(2.0, level) * ball);
	col = mix(col, vec3(0.96, 0.42, 0.13), step(3.0, level) * ball);
	col = mix(col, vec3(1.0, 0.72, 0.32), step(4.0, level) * ball);
	COLOR.rgb = mix(COLOR.rgb, col, step(0.01, heat));

	float cold = step(depth + (1.0 - luma) * 0.25, frost * 1.4);
	COLOR.rgb = mix(COLOR.rgb, COLOR.rgb * 0.55 + vec3(0.30, 0.46, 0.55), ball * cold * 0.7);
}
