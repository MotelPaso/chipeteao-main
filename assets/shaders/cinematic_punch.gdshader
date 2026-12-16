shader_type canvas_item;

// El GOLPE de las cinemáticas de jefe (nodo Screen de CinematicPunch.tscn): lo
// que le pasa a la IMAGEN ENTERA en un impacto. Lee la pantalla ya dibujada y
// le suma, cada cosa con su fuerza de 0 a 1:
//   impact      cuadro de impacto: la imagen a dos tintas, como una viñeta
//   zoom_blur   desenfoque radial desde el foco (la cámara entra de golpe)
//   aberration  los colores se separan hacia los bordes
//   lines       líneas de velocidad que apuntan al foco
//   ring_*      una onda de choque que empuja la imagen por donde pasa
//   vignette    los bordes se oscurecen
// Las fuerzas las escribe CinematicPunch en cada frame; los colores y los
// tamaños se editan en su nodo.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

// Centro del golpe en la pantalla (0-1 en cada eje).
uniform vec2 focus = vec2(0.5, 0.5);
// True si la pantalla llega en lineal (viewport con HDR 2D): el corte de las
// dos tintas se mide igual en los dos casos.
uniform bool linear_screen = false;

group_uniforms Impacto;
uniform float impact : hint_range(0.0, 1.0) = 0.0;
uniform vec3 impact_light : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 impact_dark : source_color = vec3(0.03, 0.06, 0.16);
// Brillo (0-1) desde el que un píxel cae del lado claro.
uniform float impact_threshold : hint_range(0.0, 1.0) = 0.5;

group_uniforms Imagen;
uniform float zoom_blur : hint_range(0.0, 1.0) = 0.0;
// Cuánto se estira la imagen hacia el foco con zoom_blur en 1 (fracción de la pantalla).
uniform float zoom_reach : hint_range(0.0, 0.5) = 0.14;
uniform float aberration : hint_range(0.0, 1.0) = 0.0;
// Cuánto se separan los colores en el borde con aberration en 1 (fracción de la pantalla).
uniform float aberration_reach : hint_range(0.0, 0.05) = 0.012;

group_uniforms Lineas;
uniform float lines : hint_range(0.0, 1.0) = 0.0;
uniform vec3 lines_color : source_color = vec3(1.0, 1.0, 1.0);
// Gajos en que se reparte la vuelta entera y parte de ellos que lleva línea (0-1).
uniform float lines_count = 90.0;
uniform float lines_density : hint_range(0.0, 1.0) = 0.3;
// Distancia al foco, en altos de pantalla, desde la que empiezan.
uniform float lines_inner : hint_range(0.0, 1.0) = 0.3;
// Veces por segundo que cambian de lugar.
uniform float lines_rate = 14.0;
// Reloj de la cinemática, en segundos: las anima y se detiene con la pausa.
uniform float clock = 0.0;

group_uniforms Onda;
// Radio de la onda de choque, en altos de pantalla (negativo = sin onda).
uniform float ring_radius = -1.0;
uniform float ring_width : hint_range(0.01, 0.5) = 0.09;
uniform float ring_strength : hint_range(0.0, 1.0) = 0.0;
// Cuánto empuja la imagen con ring_strength en 1 (fracción de la pantalla) y cuánto brilla su frente.
uniform float ring_push : hint_range(0.0, 0.2) = 0.06;
uniform float ring_glow : hint_range(0.0, 1.0) = 0.3;

group_uniforms Bordes;
uniform float vignette : hint_range(0.0, 1.0) = 0.0;
uniform vec3 vignette_color : source_color = vec3(0.0, 0.02, 0.07);

const int BLUR_SAMPLES = 8;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	// Distancias en altos de pantalla, para que la onda y la viñeta sean redondas.
	vec2 ratio = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 away = (uv - focus) * ratio;
	float far = length(away);
	vec2 outward = far > 0.0001 ? away / far : vec2(0.0);

	// La onda de choque empuja la imagen hacia afuera por donde pasa.
	float ring = 0.0;
	if (ring_radius >= 0.0 && ring_strength > 0.0) {
		float band = (far - ring_radius) / ring_width;
		ring = exp(-band * band) * ring_strength;
		uv -= outward / ratio * ring * ring_push;
	}

	// Desenfoque radial y separación de color: muestras hacia el foco.
	vec3 color;
	if (zoom_blur > 0.0 || aberration > 0.0) {
		vec2 pull = (uv - focus) * zoom_blur * zoom_reach;
		vec2 split = outward / ratio * aberration * aberration_reach * smoothstep(0.0, 0.7, far);
		color = vec3(0.0);
		for (int i = 0; i < BLUR_SAMPLES; i++) {
			vec2 at = uv - pull * float(i) / float(BLUR_SAMPLES - 1);
			color.r += texture(screen_texture, at + split).r;
			color.g += texture(screen_texture, at).g;
			color.b += texture(screen_texture, at - split).b;
		}
		color /= float(BLUR_SAMPLES);
	} else {
		color = texture(screen_texture, uv).rgb;
	}

	// Cuadro de impacto: dos tintas según el brillo.
	if (impact > 0.0) {
		float luma = dot(color, vec3(0.299, 0.587, 0.114));
		if (linear_screen) {
			luma = sqrt(max(luma, 0.0));
		}
		float lit = smoothstep(impact_threshold - 0.03, impact_threshold + 0.03, luma);
		color = mix(color, mix(impact_dark, impact_light, lit), impact);
	}

	// Líneas de velocidad: gajos al azar alrededor del foco.
	if (lines > 0.0) {
		float turn = (atan(away.y, away.x) / TAU + 0.5) * lines_count;
		float slice = floor(turn);
		float beat = floor(clock * lines_rate);
		float pick = hash11(slice * 1.37 + beat * 37.0);
		float half_width = mix(0.12, 0.5, hash11(slice * 7.3 + beat * 11.0));
		float across = abs(fract(turn) - 0.5) * 2.0;
		float start = lines_inner + hash11(slice * 3.1 + beat * 5.0) * 0.25;
		float streak = step(1.0 - lines_density, pick)
				* (1.0 - smoothstep(half_width * 0.5, half_width, across))
				* smoothstep(start, start + 0.3, far);
		color = mix(color, lines_color, streak * lines);
	}

	color += ring * ring_glow;
	// La viñeta va siempre centrada en la pantalla, no en el golpe.
	float edge = length((SCREEN_UV - vec2(0.5)) * ratio);
	color = mix(color, vignette_color, smoothstep(0.3, 0.95, edge) * vignette);
	COLOR = vec4(color, 1.0);
}
