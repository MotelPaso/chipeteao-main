shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;

// Los proyectiles de un BulletField: cientos de orbes y dardos de fuego en
// UNA llamada de dibujo. Cada instancia del MultiMesh es un proyectil y trae
// su vuelo en su propia matriz (BulletField la escribe una vez, al dispararlo):
//   origen     de dónde salió, ya a la altura a la que vuela
//   columna x  (rumbo.x, rumbo.z, velocidad)
//   columna y  (segundo del campo en que arranca, aceleración, segundos de vuelo)
//   columna z  (radio, clase, tono)
// El shader lo mueve con el reloj del campo (field_time): la CPU no toca el
// MultiMesh mientras vuela. La malla son dos cuadrados: el proyectil, que mira
// a la cámara (UV2.x = 0), y su marca en el suelo, justo debajo (UV2.x = 1).
// Clase: 0 orbe, 1 dardo (se estira hacia donde va); +2 = se ve desde antes de
// arrancar, latiendo donde espera. Tono: 0 el color del fuego, 1 el alterno.
// Con el uniform global fire_ascend todo pasa a los colores «Renacido».
// El vuelo y la marca del suelo son de bullet_flight.gdshaderinc (los comparte
// con las burbujas de la Langosta Azul, bubble_field.gdshader).

group_uniforms Color;
// Centro, cuerpo y borde del proyectil.
uniform vec3 core_color : source_color = vec3(1.0, 0.97, 0.85);
uniform vec3 fire_color : source_color = vec3(1.0, 0.55, 0.1);
uniform vec3 rim_color : source_color = vec3(0.62, 0.06, 0.0);
// Cuerpo de los proyectiles de tono alterno (los apuntados).
uniform vec3 alt_color : source_color = vec3(1.0, 0.25, 0.5);
// Marca en el suelo.
uniform vec3 marker_color : source_color = vec3(1.0, 0.42, 0.06);
// Brillo del proyectil (más de 1 = resplandece con el glow del infierno).
uniform float strength : hint_range(0.0, 8.0) = 2.4;

group_uniforms Renacido;
// Lo mismo en la segunda fase del jefe (el fuego azul).
uniform vec3 ascended_core_color : source_color = vec3(0.95, 1.0, 1.0);
uniform vec3 ascended_fire_color : source_color = vec3(0.25, 0.7, 1.0);
uniform vec3 ascended_rim_color : source_color = vec3(0.03, 0.08, 0.62);
uniform vec3 ascended_alt_color : source_color = vec3(1.0, 0.92, 0.55);
uniform vec3 ascended_marker_color : source_color = vec3(0.3, 0.7, 1.0);
// 0 = primera fase, 1 = segunda (lo escribe FireTint).
global uniform float fire_ascend;

group_uniforms Forma;
// Opacidad del aro y del relleno de la marca del suelo (0-1).
uniform float marker_ring : hint_range(0.0, 1.0) = 0.8;
uniform float marker_fill : hint_range(0.0, 1.0) = 0.22;

#include "res://assets/shaders/bullet_flight.gdshaderinc"

void fragment() {
	vec2 p = quad_uv * 2.0 - 1.0;
	vec3 core = mix(core_color, ascended_core_color, fire_ascend);
	vec3 body = mix(mix(fire_color, ascended_fire_color, fire_ascend),
			mix(alt_color, ascended_alt_color, fire_ascend), tone);
	vec3 rim = mix(rim_color, ascended_rim_color, fire_ascend);
	if (part < 0.5) {
		// El dardo: cabeza ancha adelante y cola fina.
		float narrow = mix(0.28, 1.0, smoothstep(-1.0, 0.35, p.x));
		float d = mix(length(p), length(vec2(p.x, p.y / narrow)), dart);
		float heart = smoothstep(0.55, 0.0, d);
		float flesh = smoothstep(0.95, 0.4, d);
		vec3 color = mix(rim, body, flesh);
		color = mix(color, core, heart);
		// Esperando su turno late más apagado.
		ALBEDO = color * mix(strength, strength * 0.55, waiting) * (0.35 + 0.65 * flesh);
		ALPHA = (1.0 - smoothstep(0.9, 1.0, d)) * shown;
	} else {
		float d = length(p);
		float ring = smoothstep(0.78, 0.86, d) * (1.0 - smoothstep(0.94, 1.0, d));
		float fill = 1.0 - smoothstep(0.9, 1.0, d);
		ALBEDO = mix(marker_color, ascended_marker_color, fire_ascend) * 1.6;
		ALPHA = max(ring * marker_ring, fill * marker_fill) * shown * mix(1.0, 0.45, waiting);
	}
}
