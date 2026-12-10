shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

// Agua de la cascada del Templo del sol (JungleWaterfall): la cortina que cae
// desde la muesca del acantilado y la poza donde cae. Vetas de espuma que
// corren (largas y hacia abajo en la cortina, ondas que se abren en la poza),
// agua turquesa translúcida y espuma blanca, todo con ruido: sin texturas.
// JungleWaterfall arma un ShaderMaterial por malla y escribe is_pool y
// flow_speed; los colores se editan aquí.
// La malla trae UV en metros (en la cortina, x de borde a borde e y a lo largo
// de la corriente; en la poza, desde donde cae el agua) y en COLOR la espuma
// extra (r: el labio y la caída de la cortina, o la orilla de la poza) y los
// bordes de la cortina (a = 0 en el borde).
// Cuando Mythos quema la arena (HellTransformation) el frente es el mismo del
// suelo (forest_ground.gdshader), con los mismos uniforms: detrás del frente
// el agua se vuelve lava que sigue corriendo, el frente azul de la segunda
// fase le da los colores «Renacido» y al enfriarse (heat baja, ash sube)
// queda un hilo gris oscuro. Con burn_radius en 0 es agua de siempre.

group_uniforms Agua;
// Turquesa de lo hondo y de lo bajo.
uniform vec3 water_deep : source_color = vec3(0.03, 0.29, 0.33);
uniform vec3 water_shallow : source_color = vec3(0.2, 0.64, 0.6);
// Espuma.
uniform vec3 foam_color : source_color = vec3(0.93, 0.98, 0.97);
// Cuánto tapa el agua lo que hay detrás (0-1); la espuma tapa del todo.
uniform float water_alpha : hint_range(0.0, 1.0) = 0.72;
// Cuánta superficie es espuma (0-1).
uniform float foam_amount : hint_range(0.0, 1.0) = 0.45;
// Tamaño de las vetas de espuma (más alto = vetas más finas).
uniform float foam_scale = 0.8;
// Metros por segundo que corre la espuma (JungleWaterfall lo escribe en cada malla).
uniform float flow_speed = 7.0;
// true = la poza (ondas que se abren); false = la cortina (vetas que caen).
uniform bool is_pool = false;

group_uniforms Poza;
// Metros entre una onda y la siguiente.
uniform float ripple_length = 1.8;
// Metros desde la caída en que las ondas se apagan.
uniform float ripple_reach = 7.0;
// Radio en metros de la espuma revuelta donde cae el agua.
uniform float splash_radius = 2.6;

group_uniforms Quemado;
// Lava y su centro más caliente.
uniform vec3 lava_color : source_color = vec3(1.0, 0.28, 0.03);
uniform vec3 lava_core : source_color = vec3(1.0, 0.7, 0.25);
// Costra oscura entre las venas de lava.
uniform vec3 crust_color : source_color = vec3(0.12, 0.06, 0.04);
// Ceniza que queda al enfriarse.
uniform vec3 ash_color : source_color = vec3(0.3, 0.29, 0.28);
// Fuerza del brillo de la lava.
uniform float lava_glow = 1.6;
// Qué tan rápido corre la lava comparada con el agua (1 = igual).
uniform float lava_flow : hint_range(0.0, 1.0) = 0.3;

group_uniforms Renacido;
// Lava y su centro en la segunda fase del jefe (el fuego azul).
uniform vec3 ascended_lava_color : source_color = vec3(0.04, 0.34, 1.0);
uniform vec3 ascended_lava_core : source_color = vec3(0.55, 0.9, 1.0);
// El frente del fuego azul: de dónde sale y hasta dónde llegó, en metros (0 = no empezó).
uniform vec3 ascend_origin = vec3(0.0);
uniform float ascend_radius = 0.0;

group_uniforms Frente;
// Punto del mundo desde el que avanza el fuego.
uniform vec3 burn_origin = vec3(0.0);
// Metros que avanzó el frente (0 = nada quemado).
uniform float burn_radius = 0.0;
// Ancho en metros del borde encendido del frente.
uniform float burn_edge = 9.0;
// 1 = arde; 0 = ya se enfrió.
uniform float heat : hint_range(0.0, 1.0) = 1.0;
// 0 = recién quemado; 1 = frío y gris.
uniform float ash : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;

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

// Cuánto quemó en `xz` un frente que salió de `origin` y avanzó `radius`
// metros (0 = nada, 1 = todo), con el borde roto por el mismo ruido del suelo.
float fire_front(vec2 xz, vec3 origin, float radius, float edge) {
	if (radius <= 0.0) {
		return 0.0;
	}
	float reach = distance(xz, origin.xz) + (value_noise(xz * 0.08) - 0.5) * edge * 2.0;
	return 1.0 - smoothstep(radius - edge, radius, reach);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float run = TIME * flow_speed;
	vec3 water = water_deep;
	float foam = 0.0;
	float cover = 1.0;
	vec2 lava_uv = UV;
	if (is_pool) {
		// Ondas que se abren desde donde cae el agua, torcidas por ruido.
		float dist = length(UV);
		float wobble = (value_noise(UV * 0.3 + vec2(TIME * 0.05, -TIME * 0.04)) - 0.5) * 2.4;
		float crest = smoothstep(0.6, 1.0,
				sin((dist + wobble - run) / max(ripple_length, 0.01) * TAU))
				* exp(-dist / max(ripple_reach, 0.01));
		// Espuma revuelta donde cae el agua y en la orilla, y motas sueltas.
		float churn = value_noise(UV * 1.4 + vec2(TIME * 1.9, -TIME * 1.6));
		float splash = exp(-dist / max(splash_radius, 0.01)) * (0.55 + 0.45 * churn);
		float speck = value_noise(UV * foam_scale + vec2(run * 0.3, TIME * 0.11));
		float shore = smoothstep(0.82, 1.0, COLOR.r) * (0.5 + 0.5 * speck);
		foam = clamp(max(max(crest * 0.75, splash), shore)
				+ smoothstep(1.0 - foam_amount * 0.4, 1.0, speck) * 0.4, 0.0, 1.0);
		water = mix(water_deep, water_shallow, clamp(COLOR.r * 0.7 + speck * 0.3, 0.0, 1.0));
		lava_uv = UV * 0.3 + vec2(run * lava_flow * 0.2, TIME * 0.03);
	} else {
		// Vetas largas que caen a dos velocidades; los bordes se rompen.
		float slow = value_noise(vec2(UV.x * foam_scale * 2.0, (UV.y - run) * foam_scale * 0.22));
		float fast = value_noise(vec2(UV.x * foam_scale * 3.7 + 11.0,
				(UV.y - run * 1.4) * foam_scale * 0.35));
		float streak = slow * 0.6 + fast * 0.4;
		foam = max(smoothstep(1.0 - foam_amount - 0.15, 1.0 - foam_amount + 0.2, streak), COLOR.r);
		water = mix(water_deep, water_shallow, fast);
		cover = smoothstep(0.0, 0.35, COLOR.a + (slow - 0.5) * 0.5);
		lava_uv = vec2(UV.x * 0.6, (UV.y - run * lava_flow) * 0.12);
	}
	// El fuego: el mismo frente que el suelo, y el azul desde su propio origen.
	float burnt = fire_front(world_pos.xz, burn_origin, burn_radius, burn_edge);
	float ascended = fire_front(world_pos.xz, ascend_origin, ascend_radius, burn_edge);
	float rim = burnt * (1.0 - burnt) * 4.0;
	vec3 lava = mix(lava_color, ascended_lava_color, ascended);
	vec3 core = mix(lava_core, ascended_lava_core, ascended);
	// La lava corre más lenta que el agua; sus venas brillan y laten.
	float molten = value_noise(lava_uv) * 0.65
			+ value_noise(lava_uv * 2.3 + vec2(5.2, 1.3)) * 0.35;
	float vein = smoothstep(0.42, 0.78, molten);
	float pulse = 0.75 + 0.25 * sin(TIME * 2.0 + molten * 12.0);
	// Al enfriarse la costra y las venas quedan de un gris oscuro que todavía corre.
	vec3 cooled = ash_color * (0.45 + 0.3 * molten);
	vec3 rock = mix(mix(crust_color, lava * 0.55, vein), cooled, ash);
	ALBEDO = mix(mix(water, foam_color, foam), rock, burnt);
	vec3 glow = mix(lava, core, vein * pulse) * (0.2 + 0.8 * vein) * pulse * lava_glow
			+ lava * rim * 3.0 + ascended_lava_core * ascended * (1.0 - ascended) * 6.0;
	EMISSION = glow * burnt * heat;
	// La lava tapa del todo; en la cortina enfriada solo quedan hilos sueltos.
	float trickle = is_pool ? 1.0 : smoothstep(0.5, 0.7, molten);
	ALPHA = mix(mix(water_alpha, 1.0, foam), mix(1.0, trickle, ash), burnt) * cover;
	ROUGHNESS = mix(0.08, 0.85, burnt);
	SPECULAR = mix(0.5, 0.2, burnt);
	METALLIC = 0.0;
}
