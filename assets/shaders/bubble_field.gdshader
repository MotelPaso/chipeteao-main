shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;

// Las burbujas de presión de la Langosta Azul: los proyectiles de su
// BulletField (BulletField.of(langosta, ruta de este shader)). Vuelan igual
// que el fuego de Mythos (bullet_flight.gdshaderinc); lo propio es el aspecto:
// una burbuja casi transparente con borde claro, un brillo arriba y un aro
// CÁLIDO, porque sobre el fondo azul del mar lo que daña tiene que leerse en
// cálido (igual que los avisos de la langosta). Laten con el pulso de la
// canción (uniform global boss_beat).
// Tono 1 = la burbuja grande de un remate (aro más encendido).

group_uniforms Color;
// Interior de la burbuja (casi transparente).
uniform vec3 inside_color : source_color = vec3(0.62, 0.9, 1.0);
// Borde claro de la burbuja.
uniform vec3 edge_color : source_color = vec3(0.92, 1.0, 1.0);
// Aro cálido que dice que daña.
uniform vec3 danger_color : source_color = vec3(1.0, 0.45, 0.24);
// Aro de las burbujas grandes (tono 1).
uniform vec3 big_color : source_color = vec3(1.0, 0.82, 0.3);
// Marca en el suelo.
uniform vec3 marker_color : source_color = vec3(1.0, 0.42, 0.22);
// Brillo de la burbuja (más de 1 = resplandece).
uniform float strength : hint_range(0.0, 8.0) = 1.9;
// Opacidad del interior (0-1).
uniform float inside_alpha : hint_range(0.0, 1.0) = 0.22;
// Cuánto más brilla el aro en cada pulso de la canción (0 = nada).
uniform float beat_glow : hint_range(0.0, 2.0) = 0.8;
// 1 en cada pulso de la canción del jefe, se apaga hasta el siguiente (lo escribe BossSong).
global uniform float boss_beat;

group_uniforms Forma;
// Opacidad del aro y del relleno de la marca del suelo (0-1).
uniform float marker_ring : hint_range(0.0, 1.0) = 0.7;
uniform float marker_fill : hint_range(0.0, 1.0) = 0.16;

#include "res://assets/shaders/bullet_flight.gdshaderinc"

void fragment() {
	vec2 p = quad_uv * 2.0 - 1.0;
	if (part < 0.5) {
		float narrow = mix(0.45, 1.0, smoothstep(-1.0, 0.35, p.x));
		float d = mix(length(p), length(vec2(p.x, p.y / narrow)), dart);
		// Borde de la burbuja: un anillo fino y claro.
		float edge = smoothstep(0.62, 0.86, d) * (1.0 - smoothstep(0.9, 1.0, d));
		// Aro cálido apenas por dentro del borde.
		float warm = smoothstep(0.5, 0.72, d) * (1.0 - smoothstep(0.78, 0.9, d));
		// Brillo arriba a la izquierda, como una burbuja de verdad.
		float shine = 1.0 - smoothstep(0.0, 0.26, length(p - vec2(-0.32, 0.34)));
		float glow = 1.0 + beat_glow * boss_beat;
		vec3 ring = mix(danger_color, big_color, tone) * warm * glow;
		vec3 color = inside_color * inside_alpha + edge_color * edge + ring + vec3(shine);
		ALBEDO = color * mix(strength, strength * 0.55, waiting);
		float body = 1.0 - smoothstep(0.9, 1.0, d);
		ALPHA = clamp(max(inside_alpha * body, max(edge, max(warm * 0.85, shine))), 0.0, 1.0)
				* shown;
	} else {
		float d = length(p);
		float ring = smoothstep(0.78, 0.86, d) * (1.0 - smoothstep(0.94, 1.0, d));
		float fill = 1.0 - smoothstep(0.9, 1.0, d);
		ALBEDO = marker_color * 1.5;
		ALPHA = max(ring * marker_ring, fill * marker_fill) * shown * mix(1.0, 0.45, waiting);
	}
}
