class_name WrappedTooltipButton
extends Button
## Botón de Ajustes con una ayuda (tooltip) larga: la parte en varias líneas
## con un ancho máximo, para que no cruce la pantalla ni tape las filas de
## abajo. Una ayuda corta se queda en una línea, de su propio ancho. Usa los
## colores y el panel de ayuda del tema (TooltipLabel, TooltipPanel).

@export_group("Ayuda")
## Ancho máximo de la ayuda, en píxeles del lienzo de diseño (1280x720).
@export var tooltip_max_width: float = 540.0


func _make_custom_tooltip(for_text: String) -> Object:
	var label := Label.new()
	label.theme_type_variation = &"TooltipLabel"
	label.text = for_text
	var font := get_theme_font(&"font", &"TooltipLabel")
	var font_size := get_theme_font_size(&"font_size", &"TooltipLabel")
	var line_width := font.get_string_size(for_text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size).x
	if line_width > tooltip_max_width:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = tooltip_max_width
	return label
