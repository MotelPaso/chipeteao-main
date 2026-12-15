shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// El suelo del Remolino de la Langosta Azul (Maelstrom.tscn > Swirl): brazos
// de espuma que giran en espiral hacia el centro, un ojo oscuro en el medio
// y un borde CÁLIDO que marca hasta dónde arrastra (sobre el azul del mar lo
// que importa se lee en cálido). Late con el pulso de la canción (boss_beat).
// Va sobre un cuadrado plano del tamaño del remolino; Maelstrom escribe
// `presence` (0 apagado, 1 entero) y `spin_sign` (1 o -1) por instancia.

group_uniforms Color;
// Espuma de los brazos.
uniform vec3 foam_color : source_color = vec3(0.86, 0.97, 1.0);
// Ojo del remolino.
uniform vec3 deep_color : source_color = vec3(0.01, 0.07, 0.22);
// Borde que marca hasta dónde arrastra.
uniform vec3 edge_color : source_color = vec3(1.0, 0.6, 0.36);
// Brillo de la espuma y del borde (más de 1 = resplandece).
uniform float strength : hint_range(0.0, 4.0) = 1.4;
// Cuánto más brilla en cada pulso de la canción (0 = nada).
uniform float beat_glow : hint_range(0.0, 2.0) = 0.6;

group_uniforms Forma;
// Brazos de espuma.
uniform float arms = 5.0;
// Vueltas que da cada brazo de afuera hacia el centro.
uniform float twist = 1.6;
// Vueltas por segundo del dibujo.
uniform float turns_per_second = 0.55;
// Ancho del borde, en fracción del radio.
uniform float edge_width : hint_range(0.0, 0.3) = 0.04;
// Fracción del radio que ocupa el ojo oscuro.
uniform float eye : hint_range(0.0, 0.6) = 0.2;

global uniform float boss_beat;
instance uniform float presence = 1.0;
instance uniform float spin_sign = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float a = atan(p.y, p.x);
	float wave = arms * a + spin_sign * (twist * r - TIME * turns_per_second) * 6.2831;
	float s = 0.5 + 0.5 * sin(wave);
	float foam = smoothstep(0.62, 0.92, s) * smoothstep(1.0, 0.55, r) * smoothstep(eye * 0.5, eye, r);
	float dark = 1.0 - smoothstep(eye * 0.6, eye * 1.4, r);
	float edge = smoothstep(1.0 - edge_width * 2.5, 1.0 - edge_width, r) * (1.0 - smoothstep(0.985, 1.0, r));
	float glow = strength * (1.0 + beat_glow * boss_beat);
	vec3 color = foam_color * foam * glow + edge_color * edge * glow;
	color = mix(color, deep_color, dark * (1.0 - foam));
	ALBEDO = color;
	ALPHA = clamp(foam * 0.75 + dark * 0.7 + edge * 0.85 + 0.08 * (1.0 - r), 0.0, 1.0) * presence;
}
