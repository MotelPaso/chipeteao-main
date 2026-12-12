class_name UiRoles
extends RefCounted
## Los roles fijos de la UI: un solo título de pantalla, un botón principal
## (amarillo), uno secundario (papel con tinta), uno de peligro (rojo) y un
## solo movimiento de modal (el marco es UiTheme.panel). Cada pantalla pide el
## rol, nunca el color: así todas se ven iguales y cambiar un rol aquí las
## cambia todas.
##
## Significado fijo de los acentos (UiTheme):
##   amarillo ACCENT       foco, selección, acción principal
##   rojo ACCENT_RED       peligro, daño, no alcanza, abandonar la partida
##   verde ACCENT_MINT     progreso, vida, completado, compra hecha
##   azul SHARD_BLUE       la moneda (esquirlas), nada más
## Fuera de eso solo quedan las rarezas y los colores de cada personaje o jugador.
##
## Es estático y nunca va en una escena: edita los valores aquí.

# --- edita aquí ----------------------------------------------------------------
## Título de pantalla y de modal: tamaño de letra y grosor del contorno de
## tinta, en píxeles del lienzo de 1280.
const TITLE_SIZE := 40
const TITLE_OUTLINE := 10
## Espaciado extra entre letras del título, en píxeles.
const TITLE_SPACING := 1
## Modal: escala inicial, segundos de entrada (fundido y crecida con rebote
## leve) y de salida (ease-out corto).
const MODAL_START_SCALE := 0.94
const MODAL_IN_TIME := 0.18
const MODAL_OUT_TIME := 0.12


## El título de toda pantalla y modal: amarillo, Lilita, contorno de tinta.
static func style_title(label: Label) -> void:
	UiTheme.style_title(label, TITLE_SIZE, UiTheme.ACCENT, TITLE_SPACING, TITLE_OUTLINE)


## Botón principal: amarillo con tinta. Uno por pantalla.
static func primary(button: Button) -> void:
	UiTheme.style_button(button, UiTheme.ACCENT, true)


## Botón secundario: papel con tinta (Volver, Ajustes, Salir…).
static func secondary(button: Button) -> void:
	UiTheme.style_button(button, UiTheme.ACCENT, false)


## Botón de peligro: rojo con tinta (abandonar la partida).
static func danger(button: Button) -> void:
	UiTheme.style_button(button, UiTheme.ACCENT_RED, true)


## Entrada de un modal: el velo sube y el panel aparece creciendo con un rebote
## leve. Devuelve el tween para poder cortarlo.
static func modal_in(veil: CanvasItem, panel: Control) -> Tween:
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2.ONE * MODAL_START_SCALE
	panel.modulate.a = 0.0
	if veil != null:
		veil.modulate.a = 0.0
	var tween := panel.create_tween().set_parallel()
	tween.set_ignore_time_scale(true)
	if veil != null:
		tween.tween_property(veil, "modulate:a", 1.0, MODAL_IN_TIME)
	tween.tween_property(panel, "modulate:a", 1.0, MODAL_IN_TIME)
	tween.tween_property(panel, "scale", Vector2.ONE, MODAL_IN_TIME) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tween


## Salida de un modal: se achica un poco y se desvanece con ease-out; al
## terminar llama a `done` (que lo oculta). Devuelve el tween.
static func modal_out(veil: CanvasItem, panel: Control, done: Callable) -> Tween:
	panel.pivot_offset = panel.size * 0.5
	var tween := panel.create_tween().set_parallel()
	tween.set_ignore_time_scale(true)
	if veil != null:
		tween.tween_property(veil, "modulate:a", 0.0, MODAL_OUT_TIME) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "modulate:a", 0.0, MODAL_OUT_TIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "scale", Vector2.ONE * MODAL_START_SCALE, MODAL_OUT_TIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(done)
	return tween
