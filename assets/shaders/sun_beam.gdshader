shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// El haz del Rayo solar de Mythos (SunBeam): llamas que corren del origen a la
// punta sobre una lámina (UV.x a lo largo, UV.y de borde a borde). SunBeam
// dibuja dos láminas cruzadas y una tercera en el suelo (instance uniform
// `ground`), y escribe `power` y `beam_length` en cada frame. Con el uniform
// global fire_ascend pasa a los colores «Renacido».

group_uniforms Color;
// Centro, cuerpo y borde del haz.
uniform vec3 core_color : source_color = vec3(1.0, 0.98, 0.9);
uniform vec3 fire_color : source_color = vec3(1.0, 0.6, 0.12);
uniform vec3 edge_color : source_color = vec3(1.0, 0.2, 0.02);
// Brillo del haz.
uniform float strength : hint_range(0.0, 8.0) = 1.7;

group_uniforms Renacido;
// Lo mismo en la segunda fase del jefe (el fuego azul).
uniform vec3 ascended_core_color : source_color = vec3(0.96, 1.0, 1.0);
uniform vec3 ascended_fire_color : source_color = vec3(0.3, 0.75, 1.0);
uniform vec3 ascended_edge_color : source_color = vec3(0.08, 0.2, 1.0);
// 0 = primera fase, 1 = segunda (lo escribe FireTint).
global uniform float fire_ascend;

group_uniforms Forma;
// Metros por segundo a los que corren las llamas hacia la punta.
uniform float flow_speed = 26.0;
// Cuánto se desflecan los bordes (0 = recto).
uniform float fray : hint_range(0.0, 1.0) = 0.55;
// Fuerza del haz, de 0 (apagado) a 1 (a pleno); SunBeam lo escribe.
uniform float power = 1.0;
// Largo del haz, en metros; SunBeam lo escribe.
uniform float beam_length = 40.0;

// 1 = la lámina del suelo (un resplandor ancho y bajo).
instance uniform float ground = 0.0;

float cell_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(cell_hash(cell), cell_hash(cell + vec2(1.0, 0.0)), u.x),
			mix(cell_hash(cell + vec2(0.0, 1.0)), cell_hash(cell + vec2(1.0, 1.0)), u.x),
			u.y);
}

void fragment() {
	float across = abs(UV.y - 0.5) * 2.0;
	float metres = UV.x * beam_length;
	float drift = TIME * flow_speed;
	float flames = value_noise(vec2((metres - drift) * 0.32, across * 2.2 + TIME * 0.6)) * 0.6
			+ value_noise(vec2((metres - drift * 1.7) * 0.9, across * 5.0 - TIME)) * 0.4;
	float ends = smoothstep(0.0, 1.2, metres) * (1.0 - smoothstep(beam_length - 1.5,
			beam_length, metres));
	vec3 core = mix(core_color, ascended_core_color, fire_ascend);
	vec3 fire = mix(fire_color, ascended_fire_color, fire_ascend);
	vec3 edge = mix(edge_color, ascended_edge_color, fire_ascend);
	if (ground > 0.5) {
		float spill = (1.0 - across) * (1.0 - across);
		ALBEDO = fire * strength * 0.35 * spill * (0.7 + 0.3 * flames);
		ALPHA = ends * power;
	} else {
		float body = 1.0 - smoothstep(0.15, 1.0, across + (flames - 0.5) * fray);
		float heart = 1.0 - smoothstep(0.0, 0.3, across);
		vec3 color = mix(edge, fire, body) * body + core * heart * 1.3;
		ALBEDO = color * strength * (0.75 + 0.25 * flames);
		ALPHA = clamp(body + heart, 0.0, 1.0) * ends * power;
	}
}
