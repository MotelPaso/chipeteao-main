class_name ViewWidgets
extends Node
## Minimapa y mapa de Tab de cada vista de jugador. Se crean en código porque
## la cantidad de jugadores se conoce recién al empezar la partida: uno por
## celda de pantalla dividida (SplitScreen.cell_rect), jugador 1 incluido, y
## cada uno en la esquina de SU jugador.
## Todos muestran UN solo MapDraw, que este nodo crea y refresca: la niebla y
## los marcadores se miran una vez por refresco, no una vez por widget.
## El rectángulo del minimapa es el del hijo MinimapSlot (anclado arriba a la
## derecha de la ventana): en solitario va tal cual, debajo de las bajas. En
## co-op su tamaño (achicado por coop_size_scale) y su margen derecho se
## repiten en la esquina superior derecha del área segura de cada celda
## (CoopHud.safe_area); el margen de arriba es coop_top_margin, más la franja
## de la partida en las vistas de abajo. En co-op el minimapa sigue ahí:
## muestra dónde están los compañeros.

## Precargado y no por class_name: así lo resuelven también las corridas
## headless que no construyeron la caché de clases del editor.
const SplitScreenView := preload("res://scripts/systems/split_screen.gd")
const MINIMAP_SCENE := preload("res://scenes/ui/maps/Minimap.tscn")
const OVERLAY_SCENE := preload("res://scenes/ui/maps/MapOverlay.tscn")

@export_group("Minimapa")
## Margen superior del minimapa en co-op, en píxeles, medido desde el borde de
## arriba del área segura de su vista; en las vistas de abajo se suma lo que
## ocupa la franja de la partida. En solitario manda el de MinimapSlot, que
## deja libre la columna de bajas y FPS.
@export var coop_top_margin: float = 14.0
## Tamaño del minimapa en co-op, como fracción del de MinimapSlot: cada celda
## de pantalla dividida es más chica que la ventana.
@export_range(0.3, 1.0) var coop_size_scale: float = 0.6
@export_group("Mapa")
## Segundos entre refrescos del mapa compartido (niebla y marcadores). La
## vista de cada minimapa sigue a su jugador en cada cuadro; esto es cada
## cuánto se vuelve a mirar qué hay en el mundo.
@export var refresh_seconds: float = 0.1
## Franja de armas y tomos del HUD: el mapa de Tab le pide las fichas
## de su jugador, para mostrarlas igual que el HUD.
@export var build_strip: LoadoutStrip
## Franja de objetos del HUD: el mapa de Tab le pide las fichas de su jugador.
@export var bag_strip: LoadoutStrip

var _map: MapDraw = null
var _refresh_left: float = 0.0
var _minimaps: Array[Minimap] = []
var _overlays: Array[MapOverlay] = []
## Las razones para esconder los mapas: una cinemática en curso, el equipo
## fuera del mapa de la etapa y una capa modal abierta (carta, pausa, fin).
var _cinematic: bool = false
var _away: bool = false
var _modal: bool = false

@onready var _slot: Control = $MinimapSlot


func _process(delta: float) -> void:
	if _map == null:
		return
	_refresh_left -= delta
	if _refresh_left > 0.0:
		return
	_refresh_left = refresh_seconds
	# Un método simple, sin Control: un soak headless ejercita el mapa aunque
	# nada se dibuje.
	_map.refresh()


## Crea los mapas de cada vista; solo la primera llamada hace algo. `layout`
## da, en co-op, el área segura de cada celda y lo que ocupa en ella la franja
## de la partida (null en solitario: la ventana entera, sin franja).
func build(player_count: int, layout: CoopHud = null) -> void:
	if not _minimaps.is_empty():
		return
	_map = MapDraw.new(get_tree())
	_map.build_background()
	var count := maxi(player_count, 1)
	for slot in count:
		var cell := SplitScreenView.cell_rect(slot, count)
		var area := layout.safe_area(cell) if layout != null else cell
		var insets := layout.strip_insets(cell) if layout != null else Vector2.ZERO
		var minimap := _add_minimap(slot, area, count > 1, insets.x)
		var overlay := _add_overlay(slot, cell, insets)
		# Con su mapa de Tab abierto, el minimapa de ese jugador sobra y se
		# transparenta bajo los paneles. Por `modulate` y no por `visible`,
		# que es de quien oculta el HUD.
		overlay.visibility_changed.connect(_fade_under.bind(minimap, overlay))


## Gancho de etapa reenviado por el HUD: rehace el suelo del mapa compartido
## con la arena nueva. Los widgets nunca se vuelven a crear.
func on_stage_started(arena: Node3D = null) -> void:
	if _map != null:
		_map.build_background(arena)
	for overlay: MapOverlay in _overlays:
		if is_instance_valid(overlay):
			overlay.on_stage_started(arena)


## Durante una cinemática los minimapas se ocultan y los mapas de Tab se
## cierran y dejan de leer su tecla. Ocultar la capa del HUD no alcanza: una
## CanvasLayer solo oculta a sus hijos directos, y estos cuelgan de este nodo
## (los mapas de Tab, además, en su propia capa).
func set_cinematic(active: bool) -> void:
	_cinematic = active
	_apply_hidden()


## Con el equipo en la arena de un jefe (BossArenaHost) los mapas tampoco se
## muestran: el suelo, la niebla y los marcadores que dibujan son del mapa de
## la etapa, que quedó suspendido. Vuelven cuando el equipo regresa.
func set_away(away: bool) -> void:
	_away = away
	_apply_hidden()


## Con una capa modal abierta (el HUD la reenvía desde ModalWatch) los
## minimapas se ocultan con el resto del HUD y los mapas de Tab se cierran.
func set_modal(open: bool) -> void:
	_modal = open
	_apply_hidden()


## Minimapas a la vista y mapas de Tab disponibles solo sin cinemática, sin
## capa modal y con el equipo en el mapa de la etapa.
func _apply_hidden() -> void:
	var hidden := _cinematic or _away or _modal
	for minimap: Minimap in _minimaps:
		if is_instance_valid(minimap):
			minimap.visible = not hidden
	for overlay: MapOverlay in _overlays:
		if is_instance_valid(overlay):
			if hidden:
				overlay.visible = false
			overlay.set_process(not hidden)


func _anchor_to_cell(control: Control, cell: Rect2) -> void:
	control.anchor_left = cell.position.x
	control.anchor_top = cell.position.y
	control.anchor_right = cell.position.x + cell.size.x
	control.anchor_bottom = cell.position.y + cell.size.y
	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = 0.0
	control.offset_bottom = 0.0


## El minimapa de `slot`: no llena su área, cuelga de su esquina superior
## derecha con el tamaño y el margen derecho de MinimapSlot (el de arriba, en
## co-op, es coop_top_margin). `inset` son los píxeles de franja de la partida
## sobre el borde de arriba del área.
func _add_minimap(slot: int, area: Rect2, coop: bool, inset: float) -> Minimap:
	var minimap_size := Vector2(_slot.offset_right - _slot.offset_left,
			_slot.offset_bottom - _slot.offset_top)
	if coop:
		minimap_size *= coop_size_scale
	var minimap: Minimap = MINIMAP_SCENE.instantiate()
	minimap.slot = slot
	minimap.set_map(_map)
	minimap.anchor_left = area.end.x
	minimap.anchor_right = area.end.x
	minimap.anchor_top = area.position.y
	minimap.anchor_bottom = area.position.y
	minimap.offset_right = _slot.offset_right
	minimap.offset_left = _slot.offset_right - minimap_size.x
	var top := (coop_top_margin if coop else _slot.offset_top) + inset
	minimap.offset_top = top
	minimap.offset_bottom = top + minimap_size.y
	add_child(minimap)
	_minimaps.append(minimap)
	return minimap


## El mapa de Tab de `slot`, del tamaño de su celda menos la franja de la
## partida (`insets`: píxeles arriba y abajo, como CoopHud.strip_insets), así
## nunca tapa el nivel, el reloj ni el cartel. Va en su propia CanvasLayer
## (UiLayers.MAP_OVERLAY): dibuja SOBRE el HUD y bajo el selector de cartas,
## y un Control no cruza capas.
func _add_overlay(slot: int, cell: Rect2, insets: Vector2) -> MapOverlay:
	var layer := CanvasLayer.new()
	layer.layer = UiLayers.MAP_OVERLAY
	add_child(layer)
	var overlay: MapOverlay = OVERLAY_SCENE.instantiate()
	overlay.slot = slot
	overlay.build_strip = build_strip
	overlay.bag_strip = bag_strip
	overlay.set_map(_map)
	_anchor_to_cell(overlay, cell)
	overlay.offset_top = insets.x
	overlay.offset_bottom = -insets.y
	layer.add_child(overlay)
	_overlays.append(overlay)
	return overlay


func _fade_under(minimap: Minimap, overlay: MapOverlay) -> void:
	minimap.modulate.a = 0.0 if overlay.visible else 1.0
