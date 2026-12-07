class_name CoopHud
extends Control
## Distribución del HUD por jugador (HUD.tscn > CoopHud), igual en solitario y
## en co-op: crea un PlayerPanel por jugador dentro de su vista de pantalla
## dividida (SplitScreen.cell_rect; en solitario, la ventana entera) y abre la
## franja de la partida (SeamStrip): en co-op sobre la costura horizontal, en
## solitario al pie de la pantalla. Todo queda dentro del margen seguro de TV
## (`safe_margin`) en los bordes que tocan la ventana; las costuras no llevan
## margen. Con 3 o 4 jugadores dibuja también una línea de tinta en las
## costuras verticales, para que dos vistas vecinas no se lean como una sola.

## Precargado y no por class_name: así lo resuelven también las corridas
## headless que no construyeron la caché de clases del editor.
const SplitScreenView := preload("res://scripts/systems/split_screen.gd")
const PANEL_SCENE := preload("res://scenes/ui/hud/PlayerPanel.tscn")

@export_group("Partes")
## Franja de la partida.
@export var seam_strip: SeamStrip
@export_group("Margen seguro")
## Margen seguro de TV: fracción de la ventana que queda libre en cada borde
## (0.05 = 5 %), para que un televisor que recorta la imagen no corte el HUD.
## Vale para los bloques, los minimapas y la franja; no para las costuras.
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
## Un solo jugador: la franja va al pie y el bloque no lleva etiqueta.
var _solo: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Arma el HUD para `players` (cuerpos Player ordenados por ranura). Solo la
## primera llamada hace algo.
func build(players: Array[Node]) -> void:
	if not _panels.is_empty():
		return
	var count := players.size()
	_solo = count <= 1
	seam_strip.open(_solo, safe_margin)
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
		panel.setup(slot, body, health, safe_area(cell), strip_insets(cell), _solo,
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
## segura de una vista: en solitario, su alto entero abajo; en co-op, media
## franja en el lado de la vista que toca la costura horizontal.
func strip_insets(cell: Rect2) -> Vector2:
	if _solo:
		return Vector2(0.0, seam_strip.height())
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


## Color de una barra de vida según la vida (la rampa de HpGauge de los
## bloques); blanco si todavía no hay bloques.
func hp_color(current: float, max_hp: float) -> Color:
	if _panels.is_empty():
		return Color.WHITE
	return (_panels.values()[0] as PlayerPanel).hp_color(current, max_hp)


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
