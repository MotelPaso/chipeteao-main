shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// La columna de agua que sube girando en el centro del Remolino de la
// Langosta Azul (Maelstrom.tscn > Spout): franjas de espuma que suben en
// diagonal sobre un cono abierto, transparentes en el medio y más claras de
// canto. Late con el pulso de la canción (boss_beat). Maelstrom escribe
// `presence` por instancia.

group_uniforms Color;
// Agua de la columna.
uniform vec3 water_color : source_color = vec3(0.5, 0.84, 1.0);
// Espuma de las franjas.
uniform vec3 foam_color : source_color = vec3(0.95, 1.0, 1.0);
// Opacidad de la columna (0-1).
uniform float opacity : hint_range(0.0, 1.0) = 0.55;
// Cuánto más brilla en cada pulso de la canción (0 = nada).
uniform float beat_glow : hint_range(0.0, 2.0) = 0.5;

group_uniforms Forma;
// Franjas alrededor de la columna.
uniform float stripes = 7.0;
// Vueltas que da una franja de abajo arriba.
uniform float twist = 1.2;
// Vueltas por segundo con que suben las franjas.
uniform float scroll = 1.4;

global uniform float boss_beat;
instance uniform float presence = 1.0;

void fragment() {
	float s = 0.5 + 0.5 * sin((UV.x * stripes + UV.y * twist - TIME * scroll) * 6.2831);
	float foam = smoothstep(0.66, 0.94, s);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	float ends = smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.7, UV.y);
	ALBEDO = mix(water_color, foam_color, foam) * (1.15 + beat_glow * boss_beat);
	ALPHA = clamp((0.2 + 0.8 * foam) * (0.45 + 0.55 * rim) * opacity * ends * presence, 0.0, 1.0);
}
