class_name CoopHud
extends Control
## Distribución del HUD en co-op (HUD.tscn > CoopHud). Con 2 a 4 jugadores
## esconde el HUD de solitario de un jugador (vida, puntos, equipo, power-ups y
## botín, la lista solo_parts), crea un PlayerPanel por jugador dentro de su
## vista de pantalla dividida (SplitScreen.cell_rect) y abre la franja de la
## partida (SeamStrip) sobre la costura horizontal. Dibuja también una línea
## de tinta en las costuras verticales, para que dos vistas vecinas no se
## lean como una sola. En solitario no hace nada.

## Precargado y no por class_name: así lo resuelven también las corridas
## headless que no construyeron la caché de clases del editor.
const SplitScreenView := preload("res://scripts/systems/split_screen.gd")
const PANEL_SCENE := preload("res://scenes/ui/hud/PlayerPanel.tscn")

@export_group("Partes")
## Franja de la partida.
@export var seam_strip: SeamStrip
## Partes del HUD de solitario que se esconden en co-op (cada jugador tiene
## las suyas en su PlayerPanel).
@export var solo_parts: Array[Control] = []
@export_group("Costuras verticales")
## Ancho de la línea entre dos vistas lado a lado, en píxeles.
@export var divider_width: float = 4.0
## Color de esa línea.
@export var divider_color: Color = UiTheme.INK
@export_group("Animación")
## Segundos entre la entrada del bloque de un jugador y la del siguiente.
@export var enter_stagger: float = 0.05

## PlayerPanel por ranura de jugador.
var _panels: Dictionary[int, PlayerPanel] = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Arma el HUD de co-op para `players` (cuerpos Player ordenados por ranura).
## Solo la primera llamada hace algo.
func build(players: Array[Node]) -> void:
	if not _panels.is_empty():
		return
	for part: Control in solo_parts:
		part.visible = false
	seam_strip.open()
	var count := players.size()
	for i in count:
		var body := players[i]
		var health := Health.find_in(body)
		if health == null:
			continue
		var slot := int(body.get("player_index"))
		var cell := SplitScreenView.cell_rect(i, count)
		var panel: PlayerPanel = PANEL_SCENE.instantiate()
		panel.name = "PlayerPanel%d" % (slot + 1)
		add_child(panel)
		panel.setup(slot, body, health, cell, seam_inset_for(cell),
				seam_strip.enter_time + enter_stagger * float(i))
		_panels[slot] = panel
	_add_dividers(count)


## Píxeles que la franja ocupa en el borde de arriba de una vista que empieza
## en la costura (0 para las vistas que tocan el borde de la ventana).
func seam_inset_for(cell: Rect2) -> float:
	return seam_strip.half_height() if cell.position.y > 0.0 else 0.0


## Tarjeta de botín en la vista de `player_index`; false si no hay bloque
## para esa ranura (el HUD usa entonces su tarjeta de solitario).
func show_loot(title: String, description: String, color: Color,
		player_index: int) -> bool:
	var target: PlayerPanel = _panels.get(player_index)
	if target == null:
		return false
	target.show_loot(title, description, color)
	return true


## El bloque de `slot`, o null (lo usa la prueba del HUD).
func panel_for(slot: int) -> PlayerPanel:
	return _panels.get(slot)


func is_active() -> bool:
	return not _panels.is_empty()


func show_notice(title: String, subtitle: String) -> void:
	seam_strip.show_notice(title, subtitle)


func hide_notice() -> void:
	seam_strip.hide_notice()


## Una línea por cada borde vertical entre dos vistas: la mitad de abajo con 3
## jugadores y toda la altura con 4.
func _add_dividers(count: int) -> void:
	if count < 3:
		return
	var line := ColorRect.new()
	line.color = divider_color
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.anchor_left = 0.5
	line.anchor_right = 0.5
	line.anchor_top = 0.0 if count >= 4 else 0.5
	line.anchor_bottom = 1.0
	line.offset_left = -divider_width * 0.5
	line.offset_right = divider_width * 0.5
	add_child(line)
	move_child(line, 0)
