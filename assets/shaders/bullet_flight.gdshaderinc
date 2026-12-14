// Lo que comparten los shaders de un BulletField (bullet_field.gdshader, el
// fuego de Mythos, y bubble_field.gdshader, las burbujas de la Langosta Azul):
// cómo vuela cada proyectil con el reloj del campo y dónde va su marca en el
// suelo. Cada shader que lo incluye pone sus colores y su fragment().
// Matriz de cada instancia (BulletField la escribe una vez, al dispararlo):
//   origen     de dónde salió, ya a la altura a la que vuela
//   columna x  (rumbo.x, rumbo.z, velocidad)
//   columna y  (segundo del campo en que arranca, aceleración, segundos de vuelo)
//   columna z  (radio, clase, tono)
// Clase: 0 orbe, 1 dardo (se estira hacia donde va); +2 = se ve desde antes de
// arrancar, latiendo donde espera.

group_uniforms Vuelo;
// Largo del dardo, en veces su ancho.
uniform float dart_stretch = 2.6;
// Metros sobre el suelo a los que vuelan (BulletField lo escribe: de ahí baja la marca).
uniform float flight_height = 1.15;
// Reloj del campo, en segundos (BulletField lo escribe en cada frame).
uniform float field_time = 0.0;
// Cuánto se bambolea el tamaño del proyectil mientras vuela (0 = nada; las burbujas sí).
uniform float wobble : hint_range(0.0, 0.5) = 0.0;
group_uniforms;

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
	float sway = 1.0 + wobble * sin(field_time * 11.0 + origin.x * 1.7 + origin.z * 2.3);
	float scale = look.x * grow * shrink * pulse * mix(sway, 1.0, waiting);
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

