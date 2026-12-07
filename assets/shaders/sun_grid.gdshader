shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// El tablero del Juicio solar de Mythos (SunGrid): una sola lámina sobre el
// suelo de la arena, partida en casillas de dos colores como un damero. Las
// casillas MARCADAS se llenan de fuego desde el borde hacia el centro
// mientras carga el aviso (fill) y estallan (flash); las que acaban de
// estallar quedan con brasas (scorch). SunGrid escribe todo eso; las cuentas
// de qué casilla es cuál son las mismas que hace SunGrid para golpear.
// Con el uniform global fire_ascend pasa a los colores «Renacido».

group_uniforms Color;
// Aviso (el fuego que llena la casilla) y su borde.
uniform vec3 warn_color : source_color = vec3(1.0, 0.5, 0.08);
uniform vec3 rim_color : source_color = vec3(1.0, 0.92, 0.7);
// Estallido.
uniform vec3 burst_color : source_color = vec3(1.0, 0.85, 0.5);
// Brasas que quedan.
uniform vec3 scorch_color : source_color = vec3(0.9, 0.2, 0.03);
// Brillo del tablero.
uniform float strength : hint_range(0.0, 8.0) = 2.0;

group_uniforms Renacido;
// Lo mismo en la segunda fase del jefe (el fuego azul).
uniform vec3 ascended_warn_color : source_color = vec3(0.3, 0.75, 1.0);
uniform vec3 ascended_rim_color : source_color = vec3(0.92, 1.0, 1.0);
uniform vec3 ascended_burst_color : source_color = vec3(0.75, 0.95, 1.0);
uniform vec3 ascended_scorch_color : source_color = vec3(0.1, 0.3, 1.0);
// 0 = primera fase, 1 = segunda (lo escribe FireTint).
global uniform float fire_ascend;

group_uniforms Tablero;
// Lado de cada casilla, en metros (SunGrid lo escribe).
uniform float cell_size = 12.0;
// Giro del tablero, en radianes (SunGrid lo escribe).
uniform float turn = 0.0;
// Radio hasta el que se dibuja, en metros (SunGrid lo escribe).
uniform float reach = 50.0;
// Ancho del borde de cada casilla marcada, en metros.
uniform float rim_width = 0.4;
// Qué casillas están marcadas: 0 las pares, 1 las impares.
uniform float marked = 0.0;
// Cuánto cargó el aviso (0-1).
uniform float fill = 0.0;
// Qué casillas acaban de estallar, cuánto dura todavía el estallido (1 = ya) y sus brasas.
uniform float burst_set = 0.0;
uniform float flash = 0.0;
uniform float scorch = 0.0;

varying vec2 flat_pos;

float cell_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	flat_pos = VERTEX.xz;
}

void fragment() {
	float c = cos(-turn);
	float s = sin(-turn);
	vec2 p = vec2(flat_pos.x * c - flat_pos.y * s, flat_pos.x * s + flat_pos.y * c) / cell_size;
	vec2 cell = floor(p);
	vec2 inside = fract(p);
	float odd = mod(cell.x + cell.y, 2.0);
	float edge = min(min(inside.x, 1.0 - inside.x), min(inside.y, 1.0 - inside.y)) * cell_size;
	float inward = edge / (cell_size * 0.5);
	float round_off = 1.0 - smoothstep(reach * 0.97, reach, length(flat_pos));
	float warned = 1.0 - abs(odd - marked);
	float burst = 1.0 - abs(odd - burst_set);
	vec3 warn = mix(warn_color, ascended_warn_color, fire_ascend);
	vec3 rim = mix(rim_color, ascended_rim_color, fire_ascend);
	// El aviso: el borde desde el principio y un relleno que avanza hacia el centro.
	float line = 1.0 - smoothstep(rim_width * 0.6, rim_width, edge);
	float pulse = 0.72 + 0.28 * sin(TIME * (5.0 + 12.0 * fill) + cell_hash(cell) * 6.283);
	float body = (1.0 - smoothstep(fill - 0.06, fill, inward)) * step(0.001, fill);
	vec3 color = (rim * line * (0.5 + 0.5 * fill) + warn * body * 0.42 * pulse) * warned
			* step(0.001, fill);
	// El estallido y las brasas que deja.
	float embers = step(0.55, cell_hash(floor(p * 5.0) + cell)) * (0.6 + 0.4 * sin(TIME * 3.0
			+ cell_hash(cell) * 6.283));
	color += mix(burst_color, ascended_burst_color, fire_ascend) * flash * 1.6 * burst;
	color += mix(scorch_color, ascended_scorch_color, fire_ascend) * scorch * 0.5 * embers * burst;
	ALBEDO = color * strength;
	ALPHA = round_off;
}
