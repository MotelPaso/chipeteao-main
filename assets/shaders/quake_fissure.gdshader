shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Grieta abierta del terremoto (QuakeFissure): una franja oscura y dentada con
// los bordes encendidos, dibujada sobre tramos planos de 1 x 1 que siguen el
// relieve. El X local de cada tramo va a lo ancho de la grieta y el Z local a
// lo largo; INSTANCE_CUSTOM.x dice dónde empieza el tramo (0-1 del largo
// total) e INSTANCE_CUSTOM.y cuánto mide. QuakeFissure escribe `open` mientras
// se abre y se cierra; los colores los pone el nodo Weather (grupo
// «Terremoto»). Aquí solo la forma.

// Color de los bordes encendidos.
uniform vec4 glow_color : source_color = vec4(1.0, 0.42, 0.12, 1.0);
// Color del fondo de la grieta.
uniform vec4 depth_color : source_color = vec4(0.05, 0.03, 0.02, 1.0);
// 0 = cerrada, 1 = abierta del todo.
uniform float open = 0.0;
// Semilla de la forma: cada grieta zigzaguea distinto.
uniform float seed = 0.0;
// Cuánto más brillan los bordes que su color (sobre 1 encienden el glow).
uniform float glow_strength = 1.8;

varying float along;
varying float across;

void vertex() {
	along = INSTANCE_CUSTOM.x + (VERTEX.z + 0.5) * INSTANCE_CUSTOM.y;
	across = VERTEX.x;
}

float hash(float x) {
	return fract(sin(x * 127.1 + seed * 311.7) * 43758.5453);
}

float noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	// El centro zigzaguea, el ancho cambia a lo largo y se cierra en las puntas.
	float wander = (noise(along * 9.0) - 0.5) * 0.08 + (noise(along * 31.0 + 7.0) - 0.5) * 0.04;
	float taper = 1.0 - pow(abs(along * 2.0 - 1.0), 8.0);
	float half_width = (0.24 + 0.12 * noise(along * 17.0 + 3.0)) * taper * open;
	float d = abs(across - wander);
	float core = 1.0 - smoothstep(half_width * 0.5, half_width, d);
	float edge = 1.0 - smoothstep(half_width, half_width + 0.06, d);
	float pulse = 0.8 + 0.2 * sin(TIME * 7.0 + along * 25.0);
	ALBEDO = mix(glow_color.rgb * glow_strength * pulse, depth_color.rgb, core);
	ALPHA = clamp(max(core, edge * 0.9), 0.0, 1.0) * smoothstep(0.0, 0.05, open);
}
