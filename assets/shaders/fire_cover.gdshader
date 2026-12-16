shader_type canvas_item;

// El FUEGO que tapa la pantalla en el rapto de Mythos (nodo Cover del Overlay
// de MythosJourney.tscn): sube desde abajo en lenguas de fuego. Con level en
// 1 tapa la pantalla entera; con rush se vuelve el TÚNEL de fuego por el que
// el equipo es llevado (lenguas que pasan hacia afuera desde un centro que
// brilla), y con eye ese centro se abre y deja ver el templo.

// Cuánto subió el fuego: 0 = nada, 1 = tapa toda la pantalla.
uniform float level : hint_range(0.0, 1.0) = 0.0;
// Cuánto corre ya como un túnel: 0 = fuego quieto, 1 = túnel entero.
uniform float rush : hint_range(0.0, 1.0) = 0.0;
// Cuánto se abrió el centro del túnel: 0 = cerrado, 1 = no queda fuego.
uniform float eye : hint_range(0.0, 1.0) = 0.0;

group_uniforms Color;
// Lo más caliente, la llama y la brasa oscura del borde.
uniform vec3 core_color : source_color = vec3(1.0, 0.92, 0.55);
uniform vec3 flame_color : source_color = vec3(1.0, 0.44, 0.08);
uniform vec3 ember_color : source_color = vec3(0.5, 0.06, 0.02);

group_uniforms Llamas;
// Alto de las lenguas del borde, en fracción de la pantalla, y su rapidez.
uniform float flame_height : hint_range(0.0, 0.5) = 0.18;
uniform float flame_speed = 1.8;

group_uniforms Tunel;
// Lenguas de fuego alrededor del túnel y rapidez con que pasan hacia afuera.
uniform float rush_lanes = 9.0;
uniform float rush_speed = 3.4;
// Radio del centro que brilla, en altos de pantalla.
uniform float rush_core : hint_range(0.0, 1.0) = 0.2;
// Radio del centro abierto del todo, en altos de pantalla (más que la diagonal: no queda fuego).
uniform float eye_reach = 1.3;

// Azar de un punto de la grilla, con cuentas de enteros: da lo mismo en las
// cuatro celdas que comparten ese punto, así el ruido no tiene costuras.
float hash21(vec2 p) {
	uvec2 q = uvec2(ivec2(p));
	uint n = q.x * 1597334677u + q.y * 3812015801u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	n = (n ^ (n >> 13u)) * 3266489917u;
	n ^= n >> 16u;
	return float(n) / 4294967295.0;
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	// 0 en el borde de abajo de la pantalla, 1 en el de arriba.
	float up = 1.0 - UV.y;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	// El borde: lenguas de fuego que suben. Con level en 1 queda por encima de la pantalla.
	float tongues = noise2(vec2(UV.x * 5.0 * aspect, up * 2.0 - TIME * flame_speed)) * 0.6
			+ noise2(vec2(UV.x * 12.0 * aspect, up * 5.0 - TIME * flame_speed * 1.8)) * 0.4;
	float line = level * (1.0 + flame_height * 2.0) - flame_height * 2.0
			+ tongues * flame_height * 2.0;
	float under = 1.0 - smoothstep(line - 0.012, line + 0.012, up);
	float depth = clamp((line - up) / 0.5, 0.0, 1.0);
	// Adentro el fuego hierve: brasa en el filo, llama y manchas de lo más caliente.
	float boil = noise2(vec2(UV.x * 4.0 * aspect + TIME * 0.3, up * 3.0 - TIME * flame_speed));
	vec3 fire = mix(ember_color, flame_color, smoothstep(0.0, 0.3, depth));
	fire = mix(fire, core_color, smoothstep(0.45, 0.95, boil) * smoothstep(0.1, 0.6, depth) * 0.8);
	float alpha = under;
	if (rush > 0.0 || eye > 0.0) {
		// Alrededor del centro de la pantalla, en altos de pantalla.
		vec2 around = (UV - vec2(0.5)) * vec2(aspect, 1.0);
		float far = length(around);
		float angle = atan(around.y, around.x);
		if (rush > 0.0) {
			// Pasos iguales de `inward` son pasos iguales de profundidad: un túnel.
			float inward = log(far + 0.05);
			float flow = inward * 2.4 - TIME * rush_speed;
			float lanes = sin(angle * rush_lanes + sin(flow * 1.3) * 1.4);
			float pulse = 0.5 + 0.5 * sin(flow * 4.0 + angle * 3.0);
			float tongue = smoothstep(0.2, 0.95, lanes) * (0.45 + 0.55 * pulse);
			vec3 tunnel = mix(flame_color, ember_color, smoothstep(0.25, 0.95, far));
			tunnel = mix(tunnel, core_color, tongue * 0.85);
			tunnel = mix(tunnel, core_color, 1.0 - smoothstep(0.0, rush_core, far));
			fire = mix(fire, tunnel, rush);
		}
		if (eye > 0.0) {
			// El centro se abre con el borde deshilachado y lo más caliente en el filo.
			float ragged = (noise2(vec2(cos(angle), sin(angle)) * 3.0 + TIME * 2.0) - 0.5) * 0.14;
			float hole = eye * eye_reach + ragged * eye;
			fire = mix(fire, core_color, (1.0 - smoothstep(0.0, 0.08, abs(far - hole))) * 0.9);
			alpha *= smoothstep(hole - 0.012, hole + 0.012, far);
		}
	}
	COLOR = vec4(fire, alpha);
}
