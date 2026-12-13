class_name RevivePrompt
extends Label3D
## Cartel flotante sobre un raider caído en co-op: pide ayuda y muestra el
## progreso del rescate. Tamaño de letra, contorno y altura son propiedades
## de este Label3D en Player.tscn (Revive > RevivePrompt); textos y colores
## son los exports de abajo. PlayerRevive lo abre, lo actualiza y lo cierra.

## Centinela de "el cartel nunca se pintó", distinto de "nadie lo revive" (-1).
const PCT_UNSET: int = -2
## Marca de down_text que se cambia por el botón de interactuar del compañero
## más cercano (Cruz, A, B, E...).
const INTERACT_TOKEN := "[Interactuar]"
## Centinela de "el botón nunca se pintó" (-1 ya es teclado).
const DEVICE_UNSET: int = -2
## "Los compañeros usan mandos de distinto tipo": el cartel va sin botón.
const MIXED_DEVICE: int = -3

@export_group("Textos")
## Texto mientras nadie lo está reviviendo.
@export var down_text: String = "CAÍDO — mantén [Interactuar] cerca"
## Texto sin botón, cuando los compañeros en pie usan mandos de distinto tipo
## (o no queda nadie que pueda apretar).
@export var down_mixed_text: String = "CAÍDO — acércate para revivir"
## Texto mientras un compañero lo revive; el porcentaje se agrega al final ("Reviviendo... 42%").
@export var reviving_text: String = "Reviviendo..."

@export_group("Colores")
## Color del cartel mientras nadie lo revive.
@export var down_color: Color = Color(1.0, 0.42, 0.35)
## Color del cartel mientras un compañero lo revive.
@export var reviving_color: Color = Color(0.5, 0.95, 0.6)

## Último porcentaje entero pintado (-1 = nadie lo revive).
var _last_pct: int = PCT_UNSET
## Dispositivo cuyo botón muestra el cartel (-1 = teclado).
var _last_device: int = DEVICE_UNSET


func _ready() -> void:
	# Letra y contorno del Theme: Lilita One con tinta, para que el cartel se
	# lea sobre cualquier suelo.
	font = UiTheme.display_font()
	outline_modulate = UiTheme.INK


func _enter_tree() -> void:
	if not PadGlyphs.changed.is_connected(_on_glyphs_changed):
		PadGlyphs.changed.connect(_on_glyphs_changed)


func _exit_tree() -> void:
	if PadGlyphs.changed.is_connected(_on_glyphs_changed):
		PadGlyphs.changed.disconnect(_on_glyphs_changed)


## Muestra el cartel en el estado "caído" con el botón de `device`, el mando
## del compañero más cercano (-1 = teclado).
func open(device: int = -1) -> void:
	visible = true
	_last_pct = PCT_UNSET
	_last_device = DEVICE_UNSET
	refresh(false, 0.0, device)


## Pinta el estado actual; `progress` va de 0 a 1 y `device` es el mando (o
## -1, teclado) del compañero más cercano, cuyo botón muestra el cartel. El
## texto solo cambia por porcentaje entero (~33 pasos en todo el rescate) o
## si cambia el compañero, así los demás ticks no arman el String.
func refresh(rescuing: bool, progress: float, device: int = -1) -> void:
	var pct := roundi(progress * 100.0) if rescuing else -1
	if pct == _last_pct and (rescuing or device == _last_device):
		return
	_last_pct = pct
	if rescuing:
		modulate = reviving_color
		PromptGlyph3D.plain(self, "%s %d%%" % [reviving_text, pct])
		# Al soltar, el botón se vuelve a pintar.
		_last_device = DEVICE_UNSET
	else:
		modulate = down_color
		_last_device = device
		if device == MIXED_DEVICE:
			PromptGlyph3D.plain(self, down_mixed_text)
		else:
			PromptGlyph3D.apply(self, down_text, device, "interact", INTERACT_TOKEN)


## Un mando nuevo (o el mismo número con otro mando): rehace el botón.
func _on_glyphs_changed() -> void:
	if visible and _last_pct == -1:
		var device := _last_device
		_last_pct = PCT_UNSET
		refresh(false, 0.0, device if device != DEVICE_UNSET else -1)


func close() -> void:
	visible = false
