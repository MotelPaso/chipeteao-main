shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always, specular_schlick_ggx;

// La ola de agua del tsunami (TsunamiWater). Va sobre un plano subdividido
// en XZ: x = a lo ancho de la ola, z = hacia donde avanza (z = lead es el
// borde de adelante). El vértice levanta el perfil de la ola: una cara que
// sube hasta la cresta, un labio que se adelanta y se riza, y el agua que
// queda atrás. La forma (crest, crest_back, depth, lead, curl, rise) la
// escribe TsunamiWater; aquí se edita el aspecto.

group_uniforms Color;
// Agua honda (abajo y atrás), agua clara (la cara de la ola) y espuma.
uniform vec3 deep_color : source_color = vec3(0.02, 0.2, 0.42);
uniform vec3 shallow_color : source_color = vec3(0.12, 0.62, 0.78);
uniform vec3 foam_color : source_color = vec3(0.92, 0.97, 1.0);
// Opacidad del agua (la espuma siempre es opaca).
uniform float water_alpha : hint_range(0.0, 1.0) = 0.82;
// Brillo del borde que mira de costado a la cámara.
uniform float rim_strength : hint_range(0.0, 2.0) = 0.55;

group_uniforms Movimiento;
// Altura (metros) de las ondas que corren sobre la ola.
uniform float ripple_height = 0.35;
// Rapidez de esas ondas.
uniform float ripple_speed = 3.2;
// Cuánta espuma salpica en la cresta y en la base (0-1).
uniform float foam_amount : hint_range(0.0, 1.0) = 0.7;

group_uniforms Forma;
// Altura (metros) de la cresta.
uniform float crest = 6.0;
// Metros detrás del borde de adelante donde está la cresta.
uniform float crest_back = 7.0;
// Largo total del agua (metros), del borde de adelante al de atrás.
uniform float depth = 20.0;
// Dónde está el borde de adelante en z (metros).
uniform float lead = 1.0;
// Cuánto se adelanta el labio de la cresta (metros).
uniform float curl = 2.6;
// Ancho total (metros): las puntas bajan hasta el suelo.
uniform float width = 50.0;
// 0-1: cuánto está levantada la ola (crece al nacer y se hunde al terminar).
uniform float rise = 1.0;

varying float v_height;
varying float v_back;
varying float v_crest_foam;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Altura del agua en (x, s): s = metros detrás del borde de adelante.
float profile(float x, float s, float t) {
	float h;
	if (s < crest_back) {
		h = pow(smoothstep(0.0, crest_back, s), 1.25);
	} else {
		h = 1.0 - 0.55 * smoothstep(crest_back, depth, s);
	}
	// La cresta no es pareja: sube y baja a lo ancho.
	h *= 0.85 + 0.15 * sin(x * 0.21 + t * 0.9) + 0.08 * sin(x * 0.53 - t * 1.7);
	float edge = smoothstep(0.0, 0.14, 0.5 - abs(x) / width);
	float ripples = sin(x * 0.7 + t * ripple_speed + s * 0.9) * 0.5
			+ sin(x * 1.31 - t * ripple_speed * 0.8 + s * 1.7) * 0.5;
	return (h * crest + ripples * ripple_height * smoothstep(0.0, 2.0, s)) * edge * rise;
}

void vertex() {
	float s = lead - VERTEX.z;
	float x = VERTEX.x;
	float t = TIME;
	float h = profile(x, s, t);
	float top = clamp(h / max(crest * rise, 0.001), 0.0, 1.0);
	// El labio: lo alto de la cara se adelanta y queda colgando sobre la base.
	float lip = curl * pow(top, 3.0) * (1.0 - smoothstep(crest_back, crest_back + 4.0, s)) * rise;
	VERTEX.y += h - 0.4;
	VERTEX.z += lip;
	// Normal por diferencias, con el perfil de los vecinos.
	float e = 0.5;
	float hx = profile(x + e, s, t) - profile(x - e, s, t);
	float hs = profile(x, s - e, t) - profile(x, s + e, t);
	NORMAL = normalize(vec3(-hx, 2.0 * e, -hs));
	v_height = top;
	v_back = clamp(s / depth, 0.0, 1.0);
	v_crest_foam = top * (1.0 - smoothstep(crest_back - 1.0, crest_back + 3.0, s));
}

void fragment() {
	vec3 water = mix(deep_color, shallow_color, clamp(v_height * 1.2 - v_back * 0.6, 0.0, 1.0));
	vec2 grain_uv = UV * vec2(60.0, 18.0) + vec2(TIME * 0.6, -TIME * 2.2);
	float grain = noise(grain_uv) * 0.6 + noise(grain_uv * 2.7) * 0.4;
	// Espuma en la cresta y en la base, donde la ola rompe contra el suelo.
	float crest_foam = smoothstep(0.62, 0.9, v_crest_foam + grain * 0.25);
	float base_foam = (1.0 - smoothstep(0.0, 0.12, v_height)) * step(0.45, grain);
	float foam = clamp((crest_foam + base_foam) * foam_amount * 1.4, 0.0, 1.0);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0) * rim_strength;
	ALBEDO = mix(water, foam_color, foam);
	EMISSION = water * rim * 0.6 + foam_color * foam * 0.15;
	ROUGHNESS = mix(0.08, 0.7, foam);
	SPECULAR = 0.6;
	ALPHA = mix(water_alpha, 1.0, foam);
}
