shader_type spatial;

// La piedra y la jungla del Templo del sol (TempleKit): color de vértice con
// veta, y un infierno dibujado para esta arena. Cada cara dice qué es con el
// ALFA de su color de vértice (LowPolyMesh.role, constantes en TempleKit):
//   1.0  lo de siempre: piedra, corteza, hojas
//   0.5  oro: incrustaciones que se ponen al rojo
//   0.15 acequia: un canal ancho, con agua en la arena verde y lava en el infierno
//   0.0  canal: juntas y surcos por donde corre la lava
// También cuenta como oro, sin pedirlo, lo pintado de un color cálido, vivo y
// claro (el sol del piso, las incrustaciones del ídolo y de los relieves).
// Lo VERDE es follaje (arde con llamas y se deshace al enfriarse) en el
// material de la jungla, y musgo (solo se carboniza) en el de la piedra: lo
// decide `foliage`.
// Con burn_radius en 0 es la arena verde. Detrás del frente de fuego
// (HellTransformation, los mismos uniforms que forest_ground y burnt_prop: el
// frente tiene que coincidir con el del suelo) la piedra queda de basalto
// oscuro con grietas al rojo y el resplandor de la lava en el pie de las
// paredes, los canales se llenan de lava que corre, el oro brilla y la jungla
// arde. El frente azul de la segunda fase cambia todo eso a los colores
// «Renacido». Al enfriarse (heat baja, ash sube) queda ceniza posada, lava
// fría con un hilo de brasa y ramas peladas.
// HellDressing le da una copia propia a cada material que usa este shader
// (declara burn_origin: sabe arder por sí mismo) y escribe el frente en ella.

group_uniforms Superficie;
// Rugosidad de la superficie (0-1).
uniform float roughness : hint_range(0.0, 1.0) = 1.0;
// Veta: cuánto aclara y oscurece el color (0 = liso).
uniform float grain_amount : hint_range(0.0, 0.3) = 0.08;
// Tamaño de la veta (más alto = más fina).
uniform float grain_scale = 1.3;
// Chorreaduras oscuras en las caras verticales (0 = ninguna).
uniform float streak_amount : hint_range(0.0, 0.4) = 0.12;
// Cuánto más verde que rojo o azul debe ser un punto para contar como verde.
uniform float leaf_threshold = 0.04;
// 1 = lo verde es follaje (arde con llamas y se deshace); 0 = es musgo (se carboniza).
uniform float foliage : hint_range(0.0, 1.0) = 0.0;
// Altura del suelo de la arena, en metros: desde ahí sube el resplandor de la lava.
uniform float floor_height = 0.0;
// Qué tan claro y qué tan vivo tiene que ser un color cálido para contar como oro (0-1).
uniform float gold_value : hint_range(0.0, 1.0) = 0.55;
uniform float gold_saturation : hint_range(0.0, 1.0) = 0.62;

group_uniforms Agua;
// Agua de las acequias en la arena verde: lo hondo, lo bajo y qué tan rápido corre.
uniform vec3 water_deep : source_color = vec3(0.04, 0.27, 0.3);
uniform vec3 water_shallow : source_color = vec3(0.22, 0.62, 0.58);
uniform float water_flow = 0.25;

group_uniforms Infierno;
// Basalto en que queda la piedra, y cuánto conserva de su color (0-1).
uniform vec3 basalt_color : source_color = vec3(0.06, 0.05, 0.055);
uniform float stone_keep : hint_range(0.0, 1.0) = 0.28;
// Lava de los canales, su centro más caliente y la costra que flota.
uniform vec3 lava_color : source_color = vec3(1.0, 0.3, 0.04);
uniform vec3 lava_core : source_color = vec3(1.0, 0.78, 0.32);
uniform vec3 crust_color : source_color = vec3(0.1, 0.03, 0.02);
// Fuerza del brillo de la lava y qué tan rápido corre.
uniform float lava_glow = 2.4;
uniform float lava_flow = 0.35;
// Metros desde los que el brillo de los canales empieza a bajar y a los que
// queda en lava_far (así las juntas lejanas no titilan).
uniform float lava_near = 14.0;
uniform float lava_fade = 70.0;
uniform float lava_far : hint_range(0.0, 1.0) = 0.45;
// Brasa de las grietas, cuánta superficie tiene grietas (0-1) y su brillo.
uniform vec3 ember_color : source_color = vec3(1.0, 0.36, 0.05);
uniform float crack_amount : hint_range(0.0, 1.0) = 0.45;
uniform float crack_glow = 1.1;
// Resplandor de la lava en el pie de las paredes y hasta qué altura sube, en metros.
uniform float underglow = 0.5;
uniform float underglow_height = 4.0;
// Llamas del follaje, su centro y su brillo.
uniform vec3 fire_color : source_color = vec3(1.0, 0.42, 0.06);
uniform vec3 fire_core : source_color = vec3(1.0, 0.85, 0.4);
uniform float fire_glow = 1.6;
// El oro al rojo y su brillo.
uniform vec3 gold_hot : source_color = vec3(1.0, 0.45, 0.1);
uniform float gold_glow = 1.8;
// Brillo de la línea de fuego que avanza con el frente.
uniform float front_glow = 2.2;
// Metros que el follaje en llamas se estira hacia arriba, como lenguas de fuego (0 = quieto).
uniform float flame_lick = 0.0;

group_uniforms Renacido;
// Lo mismo en la segunda fase del jefe (el fuego azul).
uniform vec3 ascended_lava_color : source_color = vec3(0.04, 0.34, 1.0);
uniform vec3 ascended_lava_core : source_color = vec3(0.62, 0.93, 1.0);
uniform vec3 ascended_crust_color : source_color = vec3(0.02, 0.03, 0.1);
uniform vec3 ascended_ember_color : source_color = vec3(0.05, 0.36, 1.0);
uniform vec3 ascended_fire_color : source_color = vec3(0.06, 0.42, 1.0);
uniform vec3 ascended_fire_core : source_color = vec3(0.6, 0.92, 1.0);
uniform vec3 ascended_gold_hot : source_color = vec3(0.25, 0.5, 1.0);

group_uniforms Carbonizado;
// Ceniza que se posa en lo que mira hacia arriba, y cuánta (0-1).
uniform vec3 ash_color : source_color = vec3(0.42, 0.4, 0.39);
uniform float ash_dust : hint_range(0.0, 1.0) = 0.5;
// Brasa que le queda a la lava de los canales ya fría, y su brillo (0 = ninguno).
uniform vec3 residual_color : source_color = vec3(0.9, 0.22, 0.04);
uniform float residual_glow : hint_range(0.0, 1.0) = 0.25;

group_uniforms Frente;
// Punto del mundo desde el que avanza el fuego.
uniform vec3 burn_origin = vec3(0.0);
// Metros que avanzó el frente (0 = nada quemado).
uniform float burn_radius = 0.0;
// Ancho en metros del borde encendido del frente.
uniform float burn_edge = 9.0;
// 1 = arde; 0 = ya se enfrió.
uniform float heat : hint_range(0.0, 1.0) = 1.0;
// 0 = recién quemado; 1 = cubierto de ceniza y sin follaje.
uniform float ash : hint_range(0.0, 1.0) = 0.0;
// El frente del fuego azul: de dónde sale y hasta dónde llegó, en metros (0 = no empezó).
uniform vec3 ascend_origin = vec3(0.0);
uniform float ascend_radius = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;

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

// Color de vértice guardado en sRGB, llevado a lineal.
vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92,
			lessThan(c, vec3(0.04045)));
}

// El plano en que se dibuja una cara: el suelo para lo que mira arriba o
// abajo, y la pared (x a lo largo, y hacia arriba) para lo demás. Así ningún
// dibujo se estira en las caras verticales.
vec2 face_plane(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y > 0.62) {
		return p.xz;
	}
	return a.x > a.z ? p.zy : p.xy;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	// El follaje en llamas se estira hacia arriba con un ruido que sube. Los
	// vértices que comparten lugar se mueven igual: la malla no se abre.
	if (flame_lick > 0.0 && foliage > 0.0 && burn_radius > 0.0) {
		vec3 tone = srgb_to_linear(COLOR.rgb);
		float green = smoothstep(leaf_threshold, leaf_threshold + 0.08,
				tone.g - max(tone.r, tone.b));
		float front_noise = (value_noise(world_pos.xz * 0.08) - 0.5) * burn_edge * 2.0;
		float burnt = 1.0 - smoothstep(burn_radius - burn_edge, burn_radius,
				distance(world_pos.xz, burn_origin.xz) + front_noise);
		float lick = value_noise(world_pos.xz * 0.7 + vec2(world_pos.y * 0.3, -TIME * 2.4));
		VERTEX.y += green * foliage * burnt * heat * (1.0 - ash) * flame_lick * lick * lick;
	}
}

void fragment() {
	vec3 base = srgb_to_linear(COLOR.rgb);
	float channel = 1.0 - step(0.25, COLOR.a);
	float canal = channel * step(0.08, COLOR.a);
	float green = smoothstep(leaf_threshold, leaf_threshold + 0.08,
			base.g - max(base.r, base.b));
	// Oro: el que lo pide con su papel, y lo cálido, vivo y claro.
	float top = max(base.r, max(base.g, base.b));
	float vivid = (top - min(base.r, min(base.g, base.b))) / max(top, 0.001);
	float warm = smoothstep(gold_value, gold_value + 0.12, top)
			* smoothstep(gold_saturation, gold_saturation + 0.12, vivid)
			* step(base.b, base.g) * step(base.g, base.r);
	float gold = max(step(0.25, COLOR.a) * (1.0 - step(0.75, COLOR.a)), warm)
			* (1.0 - channel);
	float leaf = green * foliage;
	vec3 n = normalize(world_normal);
	vec2 uv = face_plane(world_pos, n);
	float wall = 1.0 - abs(n.y);
	// La veta: dos ruidos sobre el plano de la cara, y chorreaduras en las paredes.
	float coarse = value_noise(uv * grain_scale);
	float fine = value_noise(uv * grain_scale * 4.3 + 7.0);
	float plain = 1.0 - max(leaf, max(channel, gold));
	float tone = 1.0 + ((coarse * 0.65 + fine * 0.35) - 0.5) * 2.0 * grain_amount * plain;
	float streak = value_noise(vec2(uv.x * 1.9, uv.y * 0.25));
	tone -= wall * streak_amount * smoothstep(0.55, 0.9, streak) * plain;
	base *= tone;
	// Las acequias llevan agua mientras la arena está verde.
	float ripple = value_noise(world_pos.xz * 1.4 + vec2(TIME, TIME * 0.7) * water_flow);
	base = mix(base, mix(water_deep, water_shallow, smoothstep(0.35, 0.75, ripple)), canal);
	// El mismo frente que el suelo (forest_ground.gdshader): tienen que coincidir.
	float front_noise = (value_noise(world_pos.xz * 0.08) - 0.5) * burn_edge * 2.0;
	float burnt = burn_radius <= 0.0 ? 0.0 : 1.0 - smoothstep(burn_radius - burn_edge,
			burn_radius, distance(world_pos.xz, burn_origin.xz) + front_noise);
	ROUGHNESS = mix(mix(roughness, 0.35, gold), 0.12, canal);
	METALLIC = gold * 0.55;
	if (burnt <= 0.0) {
		ALBEDO = base;
	} else {
		float ascended = ascend_radius <= 0.0 ? 0.0 : 1.0 - smoothstep(
				ascend_radius - burn_edge, ascend_radius,
				distance(world_pos.xz, ascend_origin.xz) + front_noise);
		vec3 lava = mix(lava_color, ascended_lava_color, ascended);
		vec3 core = mix(lava_core, ascended_lava_core, ascended);
		vec3 crust = mix(crust_color, ascended_crust_color, ascended);
		vec3 ember = mix(ember_color, ascended_ember_color, ascended);
		// Piedra y corteza: basalto con grietas al rojo que laten, y el
		// resplandor de la lava en el pie de las paredes.
		vec3 stone = mix(basalt_color, base * 0.5, stone_keep);
		float vein = abs(value_noise(uv * 0.55 + 11.0) - 0.5) * 2.0;
		float patches = smoothstep(1.0 - crack_amount, 1.0 - crack_amount + 0.2,
				value_noise(uv * 0.17 + 5.0));
		float crack = (1.0 - smoothstep(0.0, 0.075, vein)) * patches
				* (0.75 + 0.25 * sin(TIME * 1.7 + coarse * 6.283));
		float low = 1.0 - smoothstep(0.0, underglow_height, world_pos.y - floor_height);
		vec3 stone_glow = ember * crack * crack_glow + lava * wall * low * low * underglow;
		// Canales: lava que corre, con costra que flota.
		float drift = TIME * lava_flow;
		float melt = value_noise(world_pos.xz * 0.9 + vec2(drift, -drift * 0.6)) * 0.6
				+ value_noise(world_pos.xz * 2.3 - vec2(drift * 0.7, drift * 0.4)) * 0.4;
		vec3 molten = mix(crust, mix(lava, core, smoothstep(0.55, 0.9, melt)),
				smoothstep(0.22, 0.55, melt));
		// Las juntas lejanas se apagan un poco; una acequia es ancha y no titila.
		float far = mix(mix(1.0, lava_far, smoothstep(lava_near, lava_fade,
				distance(world_pos, CAMERA_POSITION_WORLD))), 1.0, canal);
		vec3 channel_glow = molten * lava_glow * (0.6 + 0.4 * melt) * far;
		// Follaje: carbón del color del fuego y llamas que suben en parches.
		vec3 fire = mix(fire_color, ascended_fire_color, ascended);
		vec3 fire_hot = mix(fire_core, ascended_fire_core, ascended);
		float flicker = value_noise(world_pos.xz * 0.9
				+ vec2(world_pos.y * 0.7, -TIME * 1.8)) * 0.6
				+ value_noise(world_pos.xy * 1.7 + vec2(TIME * 0.9, -TIME * 2.6)) * 0.4;
		float flame = smoothstep(0.5, 0.82, flicker);
		vec3 canopy = mix(basalt_color, fire * 0.22, 0.5);
		vec3 leaf_glow = mix(fire, fire_hot, flame) * flame * fire_glow + fire * 0.12;
		// Oro al rojo.
		vec3 gold_light = mix(gold_hot, ascended_gold_hot, ascended) * gold_glow
				* (0.85 + 0.15 * sin(TIME * 2.3 + coarse * 6.283));
		vec3 hell = mix(stone, canopy, leaf);
		hell = mix(hell, crust, channel);
		// El oro queda tiznado cuando se enfría.
		hell = mix(hell, mix(base * 0.6, base * 0.16 + ash_color * 0.1, ash), gold);
		vec3 glow = mix(stone_glow, leaf_glow, leaf);
		glow = mix(glow, channel_glow, channel);
		glow = mix(glow, gold_light, gold);
		// Ceniza posada en lo que mira hacia arriba, y la lava fría con su hilo de brasa.
		float dust = ash * ash_dust * smoothstep(0.2, 0.9, n.y) * (0.55 + 0.45 * fine)
				* (1.0 - channel);
		hell = mix(hell, ash_color, dust);
		vec3 residual = channel * residual_color * residual_glow * ash
				* smoothstep(0.5, 0.85, melt);
		// La línea de fuego que avanza con el frente.
		float rim = burnt * (1.0 - burnt) * 4.0;
		ALBEDO = mix(base, hell, burnt);
		EMISSION = (glow * heat + residual) * burnt + lava * rim * front_glow * heat;
		// Al enfriarse el follaje quemado se deshace en huecos.
		if (leaf > 0.5 && burnt > 0.5) {
			float hole = value_noise(world_pos.xz * 3.1 + vec2(world_pos.y * 2.7, 7.0));
			if (hole < ash * 0.92) {
				discard;
			}
		}
	}
}
