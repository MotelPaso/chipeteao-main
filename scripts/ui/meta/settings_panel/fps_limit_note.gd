class_name FpsLimitNote
extends Label
## Nota bajo «Límite de FPS» en Ajustes (nodo FpsLimitNote de
## SettingsPanel.tscn): cómo convive el límite con VSync en esta pantalla.
## Con VSync el monitor ya limita a su frecuencia y manda el tope más bajo
## (ver FrameLimit).

@export_group("Textos")
## Con VSync y la frecuencia del monitor conocida (%d = Hz del monitor).
@export var vsync_format: String = "Con VSync, tu monitor ya limita a %d Hz. Este límite solo cuenta si es menor: siempre manda el más bajo."
## Con VSync, cuando el sistema no informa la frecuencia del monitor.
@export var vsync_unknown_text: String = "Con VSync, tu monitor ya limita a su frecuencia. Este límite solo cuenta si es menor: siempre manda el más bajo."
## Cuando la ventana no sincroniza con el monitor.
@export var no_vsync_text: String = "Sin VSync: este límite es el único tope de FPS."


## Vuelve a leer VSync y los Hz del monitor (la ventana pudo cambiar de pantalla).
func refresh() -> void:
	var hz := FrameLimit.monitor_hz()
	if not FrameLimit.vsync_on():
		text = no_vsync_text
	elif hz > 0:
		text = vsync_format % hz
	else:
		text = vsync_unknown_text
