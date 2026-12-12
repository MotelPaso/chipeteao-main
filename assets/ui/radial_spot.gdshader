// Foco de luz suave detrás del cuerpo de un retrato: un degradado radial
// calculado aquí (sin textura), así se ve liso a cualquier tamaño de pantalla.
// El color lo pone el modulate del nodo (llega en COLOR); aquí solo el alfa.
shader_type canvas_item;

// Centro del foco, como fracción del rectángulo (0-1).
uniform vec2 center = vec2(0.5, 0.62);
// Radio del foco, como fracción del alto del rectángulo.
uniform float radius = 0.62;
// Alfa a la mitad del recorrido (punto medio del degradado).
uniform float mid_alpha = 0.3;
// Dónde cae ese punto medio, como fracción del radio.
uniform float mid_point = 0.55;

void fragment() {
	float d = distance(UV, center) / radius;
	float a = d < mid_point ? mix(1.0, mid_alpha, d / mid_point)
			: mix(mid_alpha, 0.0, clamp((d - mid_point) / (1.0 - mid_point), 0.0, 1.0));
	COLOR.a *= a;
}
