shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;

// Una burbuja de partícula (las que suben girando en el Remolino de la
// Langosta Azul, Maelstrom.tscn > Bubbles): transparente al centro y clara
// en el borde. La opacidad de cada una llega con el color de su partícula.

group_uniforms Color;
// Color del borde de la burbuja.
uniform vec3 bubble_color : source_color = vec3(0.88, 0.98, 1.0);
// Opacidad del borde (0-1).
uniform float opacity : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - facing, 1.6);
	ALBEDO = bubble_color * 1.3;
	ALPHA = clamp(edge * opacity + 0.06, 0.0, 1.0) * COLOR.a;
}
