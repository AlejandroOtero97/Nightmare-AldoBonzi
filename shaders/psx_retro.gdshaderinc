// Cuerpo común del material retro PSX: vertex snapping y mapeo afín.
// La niebla la pone Godot a partir del Environment de la escena (no usar
// render_mode fog_disabled ni escribir FOG aquí).

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.0;

// Rejilla a la que se "pegan" los vértices. Menor = más temblor.
uniform vec2 snap_resolution = vec2(320.0, 180.0);
// 0 = perspectiva correcta, 1 = totalmente afín.
uniform float affine_strength : hint_range(0.0, 1.0) = 0.18;

varying vec3 affine_uv;
varying vec3 world_position;

// Volumen: las caras de costado y las de abajo reciben un poco menos, y las
// paredes se oscurecen junto al piso y al techo.
uniform float relief : hint_range(0.0, 1.0) = 0.22;
uniform float corner_shade : hint_range(0.0, 1.0) = 0.4;
uniform float floor_height = -1000.0;
uniform float ceiling_height = 1000.0;

#ifdef WINDOW_GLOW
uniform vec3 interior_glow : source_color = vec3(0.95, 0.72, 0.38);
#endif
#ifdef NEAR_FADE
// Recorte por cercanía a la cámara (0 = desactivado). Se usa en el follaje.
uniform float fade_start = 0.0;
uniform float fade_end = 0.0;
#endif
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	// Los vértices detrás de la cámara no se ajustan.
	if (clip.w > 0.0) {
		vec2 grid = snap_resolution * 0.5;
		clip.xy = floor(clip.xy / clip.w * grid + 0.5) / grid * clip.w;
	}
	POSITION = clip;

	// Multiplicar por w anula la corrección de perspectiva al dividir en fragment().
	vec2 uv = UV * uv_scale + uv_offset;
	affine_uv = vec3(uv * clip.w, clip.w);
}

void fragment() {
	vec2 correct_uv = UV * uv_scale + uv_offset;
	vec2 uv = mix(correct_uv, affine_uv.xy / affine_uv.z, affine_strength);
	vec4 tex = texture(albedo_tex, uv) * albedo_color;
	if (tex.a < alpha_cut) {
		discard;
	}
#ifdef NEAR_FADE
	if (fade_end > 0.0) {
		// Trama ordenada 4x4: se desvanece sin usar transparencia.
		const float bayer[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
			3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };
		ivec2 cell = ivec2(FRAGCOORD.xy) % 4;
		float visibility = smoothstep(fade_start, fade_end, length(VERTEX));
		if (visibility <= (bayer[cell.y * 4 + cell.x] + 0.5) / 16.0) {
			discard;
		}
	}
#endif

	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float vertical = 1.0 - abs(n.y);
	float shade = 1.0 - relief * (abs(n.x) * 0.7 + max(-n.y, 0.0));
	shade *= 1.0 - corner_shade * vertical * (1.0 - smoothstep(0.0, 0.55, world_position.y - floor_height));
	shade *= 1.0 - corner_shade * 0.7 * vertical * smoothstep(ceiling_height - 0.6, ceiling_height, world_position.y);
	ALBEDO = tex.rgb * shade;
	ROUGHNESS = 1.0;

#ifdef WINDOW_GLOW
	EMISSION = interior_glow * (1.0 - tex.a) * 0.55;
#endif
}
