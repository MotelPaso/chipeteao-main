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
// Largo del dardo, en veces su ancho.
uniform float dart_stretch = 2.6;
// Metros sobre el suelo a los que vuelan (BulletField lo escribe: de ahí baja la marca).
uniform float flight_height = 1.15;
// Opacidad del aro y del relleno de la marca del suelo (0-1).
uniform float marker_ring : hint_range(0.0, 1.0) = 0.8;
uniform float marker_fill : hint_range(0.0, 1.0) = 0.22;
// Reloj del campo, en segundos (BulletField lo escribe en cada frame).
uniform float field_time = 0.0;

varying vec2 quad_uv;
varying float part;
varying float shown;
varying float dart;
varying float tone;
varying float waiting;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 flight = MODEL_MATRIX[0].xyz;
	vec3 timing = MODEL_MATRIX[1].xyz;
	vec3 look = MODEL_MATRIX[2].xyz;
	vec3 heading = vec3(flight.x, 0.0, flight.y);
	float age = field_time - timing.x;
	float moving = max(age, 0.0);
	vec3 center = origin + heading * (flight.z + 0.5 * timing.y * moving) * moving;
	float early = step(1.5, look.y);
	dart = step(0.5, mod(look.y, 2.0));
	tone = look.z;
	waiting = 1.0 - step(0.0, age);
	float grow = mix(smoothstep(0.0, 0.12, age), 1.0, early);
	float shrink = 1.0 - smoothstep(timing.z - 0.22, timing.z, age);
	float pulse = mix(1.0, 0.72 + 0.28 * sin(field_time * 17.0 + origin.x * 3.1 + origin.z),
			waiting);
	float scale = look.x * grow * shrink * pulse;
	shown = grow * shrink;
	part = UV2.x;
	quad_uv = UV;
	vec2 corner = VERTEX.xy * 2.0;
	if (UV2.x < 0.5) {
		// El proyectil mira a la cámara; el dardo se estira hacia donde va.
		vec3 view_center = (VIEW_MATRIX * vec4(center, 1.0)).xyz;
		vec2 along = vec2(1.0, 0.0);
		float stretch = 1.0;
		if (dart > 0.5) {
			vec2 view_heading = (VIEW_MATRIX * vec4(heading, 0.0)).xy;
			if (dot(view_heading, view_heading) > 0.00001) {
				along = normalize(view_heading);
			}
			stretch = dart_stretch;
		}
		vec2 across = vec2(-along.y, along.x);
		VERTEX = view_center
				+ vec3((along * corner.x * stretch + across * corner.y) * scale, 0.0);
	} else {
		// La marca: plana en el suelo, del tamaño de lo que golpea.
		vec3 flat_spot = vec3(center.x + corner.x * scale,
				origin.y - flight_height + 0.07, center.z + corner.y * scale);
		VERTEX = (VIEW_MATRIX * vec4(flat_spot, 1.0)).xyz;
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}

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
