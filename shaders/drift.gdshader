shader_type particles;
// Air: dust motes, ash and embers. Particles float through `area` and wrap around.
// Much smaller than a ParticleProcessMaterial, which matters for the web build.

uniform vec2 area = vec2(280.0, 260.0);
uniform vec2 drift = vec2(3.0, -1.5);
uniform float sway = 6.0;
uniform float speed_spread = 0.6;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 tint_alt : source_color = vec4(1.0);
uniform float twinkle : hint_range(0.0, 1.0) = 0.5;
uniform float big_share : hint_range(0.0, 1.0) = 0.2;

float rand(uint n) {
	// PCG: neighbouring numbers must not land next to each other.
	uint state = n * 747796405U + 2891336453U;
	uint word = ((state >> ((state >> 28U) + 4U)) ^ state) * 277803737U;
	return float(((word >> 22U) ^ word) >> 8U) / 16777216.0;
}

void start() {
	float a = rand(NUMBER * 5U + 1U);
	CUSTOM = vec4(a, rand(NUMBER * 5U + 2U), rand(NUMBER * 5U + 3U), rand(NUMBER * 5U + 4U) * 100.0);
	TRANSFORM = EMISSION_TRANSFORM;
	VELOCITY = vec3(0.0);
	COLOR = vec4(0.0);
}

void process() {
	CUSTOM.w += DELTA;
	float speed = 1.0 + (CUSTOM.z - 0.5) * 2.0 * speed_spread;
	vec2 pos = CUSTOM.xy * area + drift * speed * CUSTOM.w;
	pos.x += sin(CUSTOM.w * (0.5 + CUSTOM.z) + CUSTOM.x * 30.0) * sway;
	pos = floor(mod(pos, area)) + 0.5;
	float big = step(1.0 - big_share, CUSTOM.y);
	TRANSFORM[0].xyz = vec3(1.0 + big, 0.0, 0.0);
	TRANSFORM[1].xyz = vec3(0.0, 1.0 + big, 0.0);
	TRANSFORM[3].xyz = vec3(pos - area * 0.5, 0.0);
	// Brightness moves in three steps, never as a smooth fade.
	float wave = 0.5 + 0.5 * sin(CUSTOM.w * (1.0 + 2.0 * CUSTOM.z) + CUSTOM.y * 40.0);
	float level = floor(wave * 2.99) / 2.0;
	COLOR = mix(tint, tint_alt, step(0.6, CUSTOM.x));
	COLOR.a *= mix(1.0, level, twinkle);
}
