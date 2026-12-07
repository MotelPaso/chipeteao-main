shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Las marcas DORADAS de la pelea con Mythos, las que son del jugador (las arma
// scripts/fx/sun_mark.gd). El dorado no cambia con la fase del jefe: en el
// infierno rojo y en el azul quiere decir lo mismo, «esto es tuyo». Por eso
// llevan un borde de tinta: se leen igual sobre la lava que sobre el suelo azul.
// Cada malla dice qué dibuja con el instance uniform `part`:
//   0  el SELLO del Rito del sol: aro, marcas que giran y un relleno que
//      avanza con `progress` (0-1); encendido (`lit`) queda lleno y brillante
//   1  una columna de luz que mira a la cámara (tenue con `lit` 0, plena con
//      1; con `urgency` 1 brilla igual de arriba abajo, como un rayo)
//   2  la PLUMA solar: una pluma con borde de tinta que mira a la cámara
//   3  el charco de luz bajo una pluma
//   4  una onda: un aro que la malla agranda mientras `fade` lo apaga
//   5  la aureola del aturdimiento: marcas que le dan vueltas sobre la cabeza

group_uniforms Color;
// Dorado de las marcas y su centro más claro.
uniform vec3 gold_color : source_color = vec3(1.0, 0.76, 0.16);
uniform vec3 bright_color : source_color = vec3(1.0, 0.96, 0.74);
// Tinta del borde y cuánto tapa (0-1).
uniform vec3 ink_color : source_color = vec3(0.07, 0.04, 0.02);
uniform float ink_alpha : hint_range(0.0, 1.0) = 0.82;
// Brillo del dorado (más de 1 lo hace resplandecer).
uniform float strength : hint_range(0.0, 8.0) = 2.0;

group_uniforms Sello;
// Marcas que giran sobre el aro del sello y vueltas por segundo.
uniform float marks = 12.0;
uniform float spin = 0.15;
// Cuánto oscurece el fondo del sello vacío (0-1): lo separa del suelo.
uniform float pad_alpha : hint_range(0.0, 1.0) = 0.42;
// Brillo de la columna de un sello todavía apagado (0-1).
uniform float dim_column : hint_range(0.0, 1.0) = 0.3;

group_uniforms Aureola;
// Marcas de la aureola del aturdimiento y vueltas por segundo.
uniform float halo_marks = 5.0;
uniform float halo_spin = 0.8;
// Brillo de la aureola (bajo, para que siga dorada sobre cualquier fondo).
uniform float halo_strength : hint_range(0.0, 4.0) = 1.25;

// Qué dibuja esta malla (ver arriba).
instance uniform float part = 0.0;
// Cuánto se llenó el sello (0-1).
instance uniform float progress = 0.0;
// 1 = encendido.
instance uniform float lit = 0.0;
// Qué tan poco tiempo queda (0-1): late más rápido.
instance uniform float urgency = 0.0;
// Opacidad general (0-1): aparece y se va.
instance uniform float fade = 1.0;

void vertex() {
	if (part > 1.5 && part < 2.5) {
		// La pluma mira a la cámara entera.
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(MAIN_CAM_INV_VIEW_MATRIX[0],
				MAIN_CAM_INV_VIEW_MATRIX[1], MAIN_CAM_INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	} else if (part > 0.5 && part < 1.5) {
		// La columna gira sobre su eje para mirar a la cámara y sigue de pie.
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
				vec4(normalize(cross(vec3(0.0, 1.0, 0.0), MAIN_CAM_INV_VIEW_MATRIX[2].xyz)), 0.0),
				vec4(0.0, 1.0, 0.0, 0.0),
				vec4(normalize(cross(MAIN_CAM_INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
				MODEL_MATRIX[3]);
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	vec3 color = gold_color * strength;
	float alpha = 0.0;
	if (part < 0.5) {
		float inside = 1.0 - smoothstep(0.97, 1.0, d);
		float ink = smoothstep(0.79, 0.82, d) * inside;
		float ring = smoothstep(0.86, 0.885, d) * (1.0 - smoothstep(0.935, 0.96, d));
		float angle = atan(p.y, p.x) / 6.2832 + TIME * spin;
		float ticks = step(0.55, fract(angle * marks)) * smoothstep(0.64, 0.66, d)
				* (1.0 - smoothstep(0.75, 0.77, d));
		float pad = (1.0 - smoothstep(0.78, 0.82, d)) * pad_alpha;
		float fill = (1.0 - smoothstep(progress * 0.8 - 0.03, progress * 0.8, d))
				* step(0.001, progress);
		float pulse = 0.8 + 0.2 * sin(TIME * (4.0 + 12.0 * urgency));
		float whole = lit * (1.0 - 0.45 * smoothstep(0.0, 0.95, d)) * inside;
		float gold = clamp(max(max(ring, ticks) * pulse, max(fill, whole)), 0.0, 1.0);
		vec3 lighted = mix(gold_color, bright_color, max(fill * 0.6, lit * 0.7)) * strength;
		color = mix(ink_color, lighted, gold);
		alpha = max(max(ink * ink_alpha, pad), gold);
	} else if (part < 1.5) {
		float across = 1.0 - smoothstep(0.0, 1.0, abs(p.x));
		float foot = UV.y;
		color = mix(gold_color, bright_color, across * 0.7) * strength;
		alpha = across * across * mix(0.18 + 0.82 * foot * foot, 1.0, urgency)
				* (0.85 + 0.15 * sin(TIME * 5.0 + foot * 9.0)) * mix(dim_column, 1.0, lit);
	} else if (part < 2.5) {
		// La pluma: cañón abajo, barbas que se abren y se cierran en la punta.
		float along = 1.0 - UV.y;
		float x = p.x - 0.14 * sin(along * 2.6) - 0.08 * sin(TIME * 2.2) * (along - 0.3);
		float t = clamp((along - 0.14) / 0.8, 0.0, 1.0);
		float vane = 0.6 * pow(sin(3.1416 * pow(t, 0.8)), 0.8) * (1.0 - 0.3 * along);
		float body = (1.0 - smoothstep(vane - 0.05, vane, abs(x))) * step(0.001, vane);
		float quill = (1.0 - smoothstep(0.03, 0.06, abs(x))) * step(along, 0.2) * step(0.04, along);
		float border = (1.0 - smoothstep(vane + 0.06, vane + 0.11, abs(x)))
				* step(0.02, along) * step(along, 0.98);
		float rachis = 1.0 - smoothstep(0.015, 0.05, abs(x));
		float barbs = 0.78 + 0.22 * step(0.5, fract((along - abs(x) * 0.9) * 8.0));
		float gold = max(body, quill);
		color = mix(ink_color, mix(gold_color * barbs, bright_color, rachis) * strength, gold);
		alpha = max(border * ink_alpha, gold);
	} else if (part < 3.5) {
		float soft = 1.0 - smoothstep(0.0, 1.0, d);
		float ring = smoothstep(0.8, 0.86, d) * (1.0 - smoothstep(0.92, 0.98, d));
		alpha = (soft * soft * 0.6 + ring * 0.55) * (0.8 + 0.2 * sin(TIME * 3.0));
	} else if (part < 4.5) {
		float ring = smoothstep(0.62, 0.86, d) * (1.0 - smoothstep(0.9, 1.0, d));
		float flash = (1.0 - smoothstep(0.0, 0.9, d)) * 0.45 * fade;
		color = mix(gold_color, bright_color, ring) * strength;
		alpha = max(ring, flash);
	} else {
		float angle = atan(p.y, p.x) / 6.2832 + TIME * halo_spin;
		float band = smoothstep(0.5, 0.56, d) * (1.0 - smoothstep(0.92, 0.98, d));
		float stars = step(0.5, fract(angle * halo_marks)) * band;
		float ring = smoothstep(0.7, 0.73, d) * (1.0 - smoothstep(0.78, 0.81, d)) * 0.6;
		color = gold_color * halo_strength;
		alpha = max(stars, ring);
	}
	ALBEDO = color;
	ALPHA = clamp(alpha, 0.0, 1.0) * fade;
}
