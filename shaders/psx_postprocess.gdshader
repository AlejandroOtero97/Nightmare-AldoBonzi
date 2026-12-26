// Post-procesado PS1: color de 15 bits con tramado Bayer 4x4, viñeta y grano.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform float dither_strength : hint_range(0.0, 1.0) = 1.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.38;
uniform float grain_amount : hint_range(0.0, 0.2) = 0.035;

void fragment() {
	vec3 color = texture(screen_tex, SCREEN_UV).rgb;

	// Viñeta: solo las esquinas.
	float edge = distance(SCREEN_UV, vec2(0.5));
	color *= 1.0 - vignette_strength * smoothstep(0.38, 0.75, edge);

	// Grano, renovado 24 veces por segundo; el negro puro queda negro.
	vec2 seed = FRAGCOORD.xy + floor(TIME * 24.0) * vec2(17.0, 43.0);
	float noise = fract(sin(dot(seed, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	color += noise * grain_amount * smoothstep(0.0, 0.06, dot(color, vec3(0.333)));

	// 5 bits por canal, con la trama ordenada de la época.
	const float bayer[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };
	ivec2 cell = ivec2(FRAGCOORD.xy) % 4;
	float threshold = mix(0.5, (bayer[cell.y * 4 + cell.x] + 0.5) / 16.0, dither_strength);
	color = floor(clamp(color, 0.0, 1.0) * 31.0 + threshold) / 31.0;

	COLOR = vec4(color, 1.0);
}
