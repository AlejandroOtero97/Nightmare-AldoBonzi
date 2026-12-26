// Pantalla de tubo: nieve azulada o, con slide_mix en 1, una diapositiva del
// noticiero con líneas de barrido y parpadeo.
shader_type spatial;
render_mode unshaded, cull_back;

uniform sampler2D slide : source_color, filter_nearest, repeat_disable;
uniform float slide_mix : hint_range(0.0, 1.0) = 0.0;
uniform float brightness : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	// Esquinas redondeadas del vidrio.
	if (length(max(abs(UV - vec2(0.5)) - vec2(0.42, 0.4), vec2(0.0))) > 0.08) {
		discard;
	}
	vec2 cell = floor(UV * vec2(64.0, 48.0));
	float noise = fract(sin(dot(cell + floor(TIME * 20.0) * 7.31, vec2(12.9898, 78.233))) * 43758.5453);
	float lines = 0.85 + 0.15 * sin((UV.y - TIME * 0.35) * 90.0);
	float edge = 1.0 - smoothstep(0.35, 0.72, distance(UV, vec2(0.5)));
	vec3 snow = mix(vec3(0.05, 0.09, 0.18), vec3(0.55, 0.68, 0.85), noise) * (0.45 + 0.55 * edge);

	// La señal tiembla apenas y arrastra algo de nieve.
	float jitter = step(0.97, fract(sin(floor(TIME * 12.0) * 91.7) * 47.3)) * 0.008;
	vec3 picture = texture(slide, UV + vec2(jitter, 0.0)).rgb;
	picture = mix(picture, vec3(noise), 0.025) * (0.93 + 0.07 * sin(TIME * 47.0)) * (0.7 + 0.3 * edge);
	float scan = 0.96 + 0.04 * sin(UV.y * 80.0 * PI);

	ALBEDO = mix(snow * lines, picture * scan, slide_mix) * brightness;
}
