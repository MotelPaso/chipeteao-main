shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// Embudo del tornado del clima (TornadoFunnel). Va sobre un cilindro sin
// tapas de alto 1, más ancho arriba que abajo, que TornadoFunnel estira. Son
// vetas de viento y polvo que suben girando, con bordes que se deshacen, y la
// punta se bambolea. TornadoFunnel usa tres copias: el embudo, el corazón
// (más oscuro y más rápido) y la nube de polvo de la base; cuál es, cuánto
// está formado y su color viajan por instancia.

group_uniforms Remolino;
// Vetas alrededor del embudo (número entero).
uniform float bands = 5.0;
// Vueltas que da cada veta de la base a la punta.
uniform float twist = 0.45;
// Rapidez con que suben las vetas.
uniform float rise_speed = 1.4;
// Cuánto se bambolea la punta (en radios) y con qué rapidez.
uniform float wobble_amount = 0.3;
uniform float wobble_speed = 1.7;
// Cuánto grano fino rompe las vetas (0 = solo vetas anchas).
uniform float detail : hint_range(0.0, 0.8) = 0.5;
// Ancho del borde que se deshace en la silueta (0 = borde duro).
uniform float soft_edge : hint_range(0.0, 1.0) = 0.4;

// 0-1: cuánto está formado (0 = invisible).
instance uniform float form = 1.0;
// Vueltas por segundo de esta copia.
instance uniform float spin_speed = 0.9;
// Color de las vetas, color entre ellas y opacidad máxima.
instance uniform vec3 streak_color = vec3(0.86, 0.86, 0.84);
instance uniform vec3 body_color = vec3(0.42, 0.42, 0.44);
instance uniform float opacity = 0.75;

varying float height;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Ruido que se repite cada `period` en x, para que cierre alrededor.
float wrap_noise(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, period);
	float x1 = mod(i.x + 1.0, period);
	float a = hash21(vec2(x0, i.y));
	float b = hash21(vec2(x1, i.y));
	float c = hash21(vec2(x0, i.y + 1.0));
	float d = hash21(vec2(x1, i.y + 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	// El cilindro va de -0.5 (base) a 0.5 (punta).
	height = VERTEX.y + 0.5;
	float lean = wobble_amount * height * height;
	VERTEX.x += sin(TIME * wobble_speed + height * 4.0) * lean;
	VERTEX.z += cos(TIME * wobble_speed * 0.8 + height * 3.0) * lean;
}

void fragment() {
	float around = UV.x - TIME * spin_speed + height * twist;
	float climb = height * 3.0 - TIME * rise_speed;
	float streak = sin((around * bands + climb * 0.12) * 6.2831) * 0.5 + 0.5;
	float grain = wrap_noise(vec2(around * 24.0, climb * 6.0), 24.0);
	float fine = wrap_noise(vec2(around * 48.0, climb * 14.0), 48.0);
	float pattern = mix(streak, grain * 0.6 + fine * 0.4, detail);
	float ends = smoothstep(0.0, 0.08, height) * (1.0 - smoothstep(0.82, 1.0, height));
	float edge = smoothstep(0.0, soft_edge, abs(dot(NORMAL, VIEW)));
	ALBEDO = mix(body_color, streak_color, smoothstep(0.35, 0.85, pattern));
	ALPHA = opacity * form * ends * mix(0.55, 1.0, pattern) * mix(0.4, 1.0, edge);
}
