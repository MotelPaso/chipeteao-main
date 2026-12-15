shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

// La banda y la luz de una mina del cementerio (SeaMine): dorado encendido,
// el color de lo que es del jugador, que late con el pulso de la canción del
// jefe (boss_beat). La luz de arriba late más fuerte que la banda (`blink`
// por instancia: lo escribe SeaMine).

group_uniforms Color;
// Color del brillo.
uniform vec3 glow_color : source_color = vec3(1.0, 0.8, 0.28);
// Brillo sin pulso (más de 1 = resplandece).
uniform float strength : hint_range(0.0, 6.0) = 1.6;
// Cuánto más brilla en cada pulso (0 = nada).
uniform float beat_glow : hint_range(0.0, 4.0) = 1.4;

global uniform float boss_beat;
instance uniform float blink = 0.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = glow_color * (strength * (0.75 + 0.25 * rim)) * (1.0 + beat_glow * boss_beat * (0.4 + blink));
}
