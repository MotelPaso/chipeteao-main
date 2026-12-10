// Silueta borrosa de una imagen (postal de un mapa sin descubrir): la lee de
// un nivel de mipmap más chico (desenfoque barato y parejo), la pasa a gris y
// la tiñe oscura. Con blur_lod 0 y tint blanco se ve la imagen tal cual.
// La imagen debe tener mipmaps y el nodo filtro Linear Mipmap.
shader_type canvas_item;

// Desenfoque: nivel de mipmap del que se lee (0 = nítido, 4 = muy borroso).
uniform float blur_lod : hint_range(0.0, 8.0) = 0.0;
// Color que multiplica la imagen (oscuro = silueta).
uniform vec4 tint : source_color = vec4(1.0);
// Cuánto se pasa a gris (0 = color original, 1 = gris).
uniform float desaturate : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 texel = TEXTURE_PIXEL_SIZE * exp2(blur_lod);
	vec4 sum = vec4(0.0);
	// Nueve muestras alrededor: suaviza los bloques del mipmap.
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			sum += textureLod(TEXTURE, UV + vec2(float(x), float(y)) * texel, blur_lod);
		}
	}
	vec4 c = sum / 9.0;
	float gray = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(gray), desaturate) * tint.rgb;
	COLOR = vec4(c.rgb, c.a * tint.a);
}
