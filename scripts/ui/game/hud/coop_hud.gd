class_name CoopHud
extends Control
## Distribución del HUD en co-op (HUD.tscn > CoopHud). Con 2 a 4 jugadores
## esconde el HUD de solitario (vida, puntos, equipo, power-ups y botín, la
## lista solo_parts), crea un PlayerPanel por jugador dentro de su vista de
## pantalla dividida (SplitScreen.cell_rect) y abre la franja de la partida
## (SeamStrip) sobre la costura horizontal. Todo queda dentro del margen
## seguro de TV (`safe_margin`) en los bordes que tocan la ventana; las
## costuras no llevan margen. Con 3 o 4 jugadores dibuja también una línea de
## tinta en las costuras verticales, para que dos vistas vecinas no se lean
## como una sola; la línea no cruza la franja. En solitario no se llama y el HUD queda como en HUD.tscn.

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
@export_group("Margen seguro")
## Margen seguro de TV: fracción de la ventana que queda libre en cada borde
## (0.05 = 5 %), para que un televisor que recorta la imagen no corte el HUD.
## Vale en co-op para los bloques, los minimapas y la franja; no para las
## costuras.
@export_range(0.0, 0.1, 0.005) var safe_margin: float = 0.05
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
	var count := players.size()
	seam_strip.open(safe_margin)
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
		panel.setup(slot, body, health, safe_area(cell), strip_insets(cell),
				seam_strip.enter_time + enter_stagger * float(i))
		_panels[slot] = panel
	_add_dividers(count)


## `cell` (anclas 0-1 de una vista) recortada por el margen seguro en cada
## borde que toca la ventana.
func safe_area(cell: Rect2) -> Rect2:
	var left := cell.position.x + (safe_margin if is_zero_approx(cell.position.x) else 0.0)
	var top := cell.position.y + (safe_margin if is_zero_approx(cell.position.y) else 0.0)
	var right := cell.end.x - (safe_margin if is_equal_approx(cell.end.x, 1.0) else 0.0)
	var bottom := cell.end.y - (safe_margin if is_equal_approx(cell.end.y, 1.0) else 0.0)
	return Rect2(left, top, right - left, bottom - top)


## Píxeles que la franja de la partida ocupa arriba (x) y abajo (y) del área
## segura de una vista: media franja en el lado de la vista que toca la
## costura horizontal.
func strip_insets(cell: Rect2) -> Vector2:
	var half := seam_strip.half_height()
	return Vector2(half if cell.position.y > 0.0 else 0.0,
			half if cell.end.y < 1.0 else 0.0)


## Tarjeta de botín en la vista de `player_index` (o en la del primer jugador
## si esa ranura no tiene bloque); false si todavía no hay bloques.
func show_loot(title: String, description: String, color: Color,
		player_index: int) -> bool:
	if _panels.is_empty():
		return false
	var target: PlayerPanel = _panels.get(player_index, _panels.values()[0])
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
## jugadores y las dos mitades con 4. Se corta en la franja de la partida,
## para no cruzar el cartel que va en su centro.
func _add_dividers(count: int) -> void:
	if count < 3:
		return
	if count >= 4:
		_add_divider(0.0, 0.5, 0.0, -seam_strip.half_height())
	_add_divider(0.5, 1.0, seam_strip.half_height(), 0.0)


## Una línea vertical al centro, de `top` a `bottom` (anclas 0-1), con esos
## píxeles de más arriba y abajo.
func _add_divider(top: float, bottom: float, offset_top_px: float,
		offset_bottom_px: float) -> void:
	var line := ColorRect.new()
	line.color = divider_color
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.anchor_left = 0.5
	line.anchor_right = 0.5
	line.anchor_top = top
	line.anchor_bottom = bottom
	line.offset_left = -divider_width * 0.5
	line.offset_right = divider_width * 0.5
	line.offset_top = offset_top_px
	line.offset_bottom = offset_bottom_px
	add_child(line)
	move_child(line, 0)
