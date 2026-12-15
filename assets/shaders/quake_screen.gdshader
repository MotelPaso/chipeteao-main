shader_type canvas_item;
render_mode unshaded;

// Terremoto: mueve TODA la imagen del mundo (QuakeScreen, capa 4, debajo del
// HUD). Lee la pantalla ya dibujada y la vuelve a dibujar corrida, girada y un
// poco ampliada (la ampliación tapa los bordes que dejaría el corrimiento).
// Los valores de cada frame los escribe QuakeScreen; aquí solo el aspecto.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;

// Corrimiento de la imagen, en fracción de la pantalla (x = ancho, y = alto).
uniform vec2 shift = vec2(0.0);
// Giro de la imagen, en radianes.
uniform float tilt = 0.0;
// Ampliación (1 = sin ampliar).
uniform float zoom = 1.0;
// Separación de colores en los sacudones, en fracción de la pantalla.
uniform float split = 0.0;
// Cuánto se oscurecen los bordes en los sacudones (0-1).
uniform float vignette = 0.0;

void fragment() {
	vec2 pixel = SCREEN_PIXEL_SIZE;
	float aspect = pixel.y / pixel.x;
	vec2 uv = SCREEN_UV - 0.5;
	uv.x *= aspect;
	float c = cos(tilt);
	float s = sin(tilt);
	uv = mat2(vec2(c, s), vec2(-s, c)) * uv;
	uv.x /= aspect;
	uv = uv / zoom + 0.5 + shift;
	vec2 dir = normalize(shift + vec2(0.00001, 0.0));
	float r = texture(screen_tex, uv + dir * split).r;
	vec3 base = texture(screen_tex, uv).rgb;
	float b = texture(screen_tex, uv - dir * split).b;
	vec3 color = vec3(r, base.g, b);
	float edge = smoothstep(0.35, 0.75, length(SCREEN_UV - 0.5));
	color *= 1.0 - edge * vignette;
	COLOR = vec4(color, 1.0);
}
