shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;

// Disco de sombra bajo los pies de cada enemigo de la horda (HordeShadows):
// un plano de lado 1 mirando hacia arriba, oscuro en el centro y difuso en el
// borde. HordeShadows le escribe `shadow_color`, `edge_softness` y `view_bias`
// desde sus exports; edita los valores en el Inspector de HordeShadows.tscn.

// Color del disco; el alfa es su opacidad en el centro.
uniform vec4 shadow_color : source_color = vec4(0.0, 0.0, 0.0, 0.45);
// Fracción del radio que se desvanece hacia el borde (0 = borde duro).
uniform float edge_softness : hint_range(0.0, 1.0) = 0.6;
// Metros que el disco se acerca a la cámara al dibujarse: en una ladera, el
// lado de arriba no queda enterrado en el suelo.
uniform float view_bias = 0.35;

void vertex() {
	vec4 view_position = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view_position.xyz += normalize(-view_position.xyz) * view_bias;
	POSITION = PROJECTION_MATRIX * view_position;
}

void fragment() {
	float distance_to_center = length(UV - vec2(0.5)) * 2.0;
	float fade = 1.0 - smoothstep(1.0 - edge_softness, 1.0, distance_to_center);
	ALBEDO = shadow_color.rgb;
	ALPHA = shadow_color.a * fade;
}
