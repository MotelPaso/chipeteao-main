class_name StripFit
extends RefCounted
## Ayudante de los avisos de la franja de co-op (AnnounceBanner y EventBurst):
## un texto de una línea que no cabe en el centro de la franja achica su letra
## hasta un mínimo; si ni así cabe, queda solo su cabeza («ECLIPSE — …» pasa a
## «ECLIPSE», «¡TERREMOTO! …» a «¡TERREMOTO!») y, como último recurso, se
## corta con «…». Así nunca lo recorta el centro por los dos lados.

## Dónde se corta un aviso para quedarse con su cabeza, en orden.
const HEAD_BREAKS: Array[String] = [" — ", "! "]
## Píxeles del lienzo que se dejan libres: el centro cambia un poco de ancho
## mientras corre el reloj de la fila.
const SLACK: float = 6.0


## Ancho en píxeles del lienzo de `text` con esa letra, contorno y ficha
## incluidos (la ficha es el estilo "normal" del Label, si tiene).
static func text_width(label: Label, text: String, font_size: int) -> float:
	var font := label.get_theme_font(&"font")
	var outline := float(label.get_theme_constant(&"outline_size"))
	var box := label.get_theme_stylebox(&"normal")
	var margins := box.get_minimum_size().x if box != null else 0.0
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x \
			+ outline + margins


## Pone en `label` la letra más grande, entre `min_size` y `max_size`, con la
## que su texto entra en `room_width` (menos SLACK). Si ni con `min_size`
## entra, se queda con la cabeza del aviso y, si aún no entra, corta con «…».
static func fit(label: Label, room_width: float, max_size: int, min_size: int) -> void:
	var width := room_width - SLACK
	if width > 0.0 and text_width(label, label.text, min_size) > width:
		label.text = head(label.text)
	var size := max_size
	while size > min_size and text_width(label, label.text, size) > width:
		size -= 1
	label.add_theme_font_size_override("font_size", size)
	var overflow := width > 0.0 and text_width(label, label.text, size) > width
	label.clip_text = overflow
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if overflow \
			else TextServer.OVERRUN_NO_TRIMMING


## Ancho que tiene el aviso para dibujarse: el del centro de la franja que lo
## contiene. El propio no sirve, porque crece con el texto que no cabe.
static func room(control: Control) -> float:
	var parent := control.get_parent_control()
	return parent.size.x if parent != null else control.size.x


## La cabeza de un aviso: lo que va antes de « — » o hasta el primer «!» con
## texto detrás. Sin ninguno de los dos, el aviso entero.
static func head(text: String) -> String:
	for mark: String in HEAD_BREAKS:
		var at := text.find(mark)
		if at > 0:
			# El «!» se queda; el espacio y la raya no.
			var keep := 1 if mark.begins_with("!") else 0
			return text.substr(0, at + keep)
	return text
