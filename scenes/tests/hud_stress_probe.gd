extends Node
## Arnés del HUD con el equipo al máximo. Abre HUD.tscn solo (sin partida) en
## cada tamaño de WINDOWS y con 1 a 4 jugadores, le inyecta un caso extremo
## (MAX_SLOTS armas y tomos, BAG_ITEMS objetos, power-ups, dificultad, etapa
## con vuelta, puntos altos y una tarjeta de botín) y revisa:
##   - que nada salga de la pantalla;
##   - en solitario, con la barra del jefe a la vista (con rombos de fase y
##     plumas de carga, de un jefe de mentira que lleva las dos cuentas), que
##     ningún elemento toque a otro: información de partida, bajas, barra del
##     jefe, sus rombos, sus plumas, muelle de equipo, power-ups, tarjeta de
##     botín, nivel, vida, puntos, XP y minimapa; y que la bolsa respete su
##     tope ("+N");
##   - en co-op, con la barra del jefe y sus plumas, un cartel y un jugador
##     caído a la vista: que el bloque, la tarjeta de botín, el aviso de caído
##     y el minimapa de cada jugador queden dentro de SU vista y del margen
##     seguro de TV, que la franja de la partida no toque a ninguno y que lo de
##     la franja quepa en ella sin pisarse. Después, sin plumas, lo mismo en la
##     franja con la tarjeta de aviso: en una partida no salen juntas (el
##     presagio llega antes que el jefe y el portal cuando ya murió).
##     Por último, con dos climas en la franja, que la lista de eventos y un
##     cartel largo entren enteros en el centro (o cortados con «…», nunca
##     recortados por los bordes); que ningún mapa de Tab ni línea entre
##     vistas pise la franja y que el cartel lleve su ficha.
## También mide el costo por frame del HUD lleno.
##
## No es parte de tools/verificar.sh. Se corre a mano:
##   godot --headless --fixed-fps 60 --quit-after 3600 \
##     res://scenes/tests/HudStressProbe.tscn
## Con BONK_SHOT_DIR y sin --headless guarda una captura por caso.
##
## Salida:
##   HudStressProbe: size <ancho>x<alto> players=<n> ok ...   una por caso
##   HudStressProbe: done cases=%d                            solo si pasaron todos
## Cualquier falla es un push_error.

const HUD_SCENE: PackedScene = preload("res://scenes/ui/HUD.tscn")
## Ventanas a probar. El proyecto estira un lienzo de 1280x720, así que
## 1920x1080 es el mismo layout a 1.5x.
## 1470x956 es más alto que 16:9: el lienzo crece a 1280x832. 1512x982 es la
## pantalla mínima de la feria (16:10, la misma a 2x en 3024x1964): lienzo de
## 1280x831. 2560x1440 y 3840x2160 (el monitor principal, un 4K de 32") son
## el mismo lienzo a 2x y 3x: lo que dependa de píxeles reales salta ahí.
const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080),
	Vector2i(1470, 956), Vector2i(1512, 982), Vector2i(2560, 1440),
	Vector2i(3840, 2160)]
## Armas y tomos del caso extremo: el tope de Player (max_weapons, max_tomes).
const MAX_SLOTS: int = 4
## Objetos del caso extremo: en solitario, más que las filas de ItemCatalog
## (se repiten filas con ids inventados); en co-op, el contador de cada bloque.
const BAG_ITEMS: int = 24
## Power-ups activos del caso extremo.
const POWERUPS: int = 4
## Frames de espera: a que la ventana aplique su tamaño y a que el HUD una al
## grupo (diferido) y acomode sus contenedores.
const RESIZE_FRAMES: int = 4
const SETTLE_FRAMES: int = 12
## Frames que se promedian para el costo del HUD lleno.
const PERF_FRAMES: int = 120
## Tolerancia (píxeles) al comparar rectángulos.
const SLACK: float = 0.75
const SHOT_DIR_ENV := "BONK_SHOT_DIR"
## Elementos del HUD de solitario que no deben tocarse entre sí, por nombre de nodo.
const PARTS: Array[String] = ["RunInfo", "KillsLabel", "BossBar", "BossChargePips",
	"LoadoutDock", "PowerUpRow", "LootToast", "LevelLabel", "HpBar", "PointsLabel", "XpBar"]
## Lo que va en una sola línea dentro de la franja de co-op y no debe pisarse.
const STRIP_ROW: Array[String] = ["LevelLabel", "RunInfo", "BossBar", "BossChargePips",
	"StreakSlot", "KillsLabel"]
## Lo que va al centro de la franja (se muestra de a uno).
const STRIP_CENTER: Array[String] = ["AnnounceLabel", "Notice"]
## Nombre del jefe del caso extremo: largo, para que se note si no cabe.
const BOSS_NAME := "Mythos renacido"
## Fases del jefe de mentira (rombos) y cuántas le quedan.
const BOSS_LIVES: int = 3
const BOSS_LIVES_LEFT: int = 2
## Plumas de carga del jefe de mentira: las de Mythos (5 y 2 más por cada
## raider además del primero), la mitad juntadas.
const BOSS_CHARGE_BASE: int = 5
const BOSS_CHARGE_PER_PLAYER: int = 2


## Jugador de mentira: lo justo para que el HUD lo una (ranura, billetera y un
## Health hijo). Sin armas, tomos ni bolsa, así las franjas no pisan lo inyectado.
class FakeRaider extends Node3D:
	signal points_changed(total: int)
	var player_index: int = 0
	var points: int = 0


## Jefe de mentira con las dos cuentas que dibuja BossBar: fases (rombos) y
## carga (plumas, en su hijo FakeCharge). Un Health hijo para que BossBar lo siga.
class FakeBoss extends Node3D:
	signal lives_changed(left: int, total: int)
	var lives: int = 0
	var lives_now: int = 0
	var charge: FakeCharge = null

	func lives_left() -> int:
		return lives_now

	func lives_total() -> int:
		return lives

	func charge_source() -> Node:
		return charge


## Director de mentira: lo justo para que WeatherBadge lea dos climas largos.
class FakeDirector extends Node:
	var active_weathers: Array = [
		{"id": "eclipse", "group": "moon", "time_left": 40.0},
		{"id": "earthquake", "group": "disaster", "time_left": 25.0},
	]


class FakeCharge extends Node:
	signal charge_changed(have: int, need: int)
	var have: int = 0
	var need: int = 0

	func charge_have() -> int:
		return have

	func charge_need() -> int:
		return need


var _failed: bool = false
var _hud: CanvasLayer = null
var _raiders: Array[FakeRaider] = []
var _boss: FakeBoss = null


func _ready() -> void:
	# Con ventana, sin bordes: así el sistema no la achica a la pantalla y el
	# caso de 4K mide 3840x2160 de verdad.
	if DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_WINDOWED
		get_window().borderless = true
		get_window().position = Vector2i.ZERO
	_run.call_deferred()


func _run() -> void:
	var cases := 0
	for window: Vector2i in WINDOWS:
		for players in range(1, Coop.MAX_PLAYERS + 1):
			await _probe_case(window, players)
			cases += 1
			if _failed:
				get_tree().quit(1)
				return
	print("HudStressProbe: done cases=%d" % cases)
	get_tree().quit(0)


func _probe_case(window: Vector2i, players: int) -> void:
	get_tree().root.size = window
	_configure_party(players)
	await _frames(RESIZE_FRAMES)
	for slot in players:
		var raider := FakeRaider.new()
		raider.player_index = slot
		raider.add_child(Health.new())
		raider.add_to_group("player")
		add_child(raider)
		_raiders.append(raider)
	_hud = HUD_SCENE.instantiate() as CanvasLayer
	add_child(_hud)
	await _frames(SETTLE_FRAMES)
	_fill()
	await _frames(SETTLE_FRAMES)
	var screen := get_viewport().get_visible_rect()
	var where := "%dx%d players=%d" % [window.x, window.y, players]
	if players == 1:
		_check(where, screen)
	else:
		_check_views(where, screen, players)
		_check_strip_clear(where)
	var frame_ms := await _measure()
	await _shoot("hud_%dx%d_p%d" % [window.x, window.y, players])
	if players > 1:
		await _check_notice(where)
		await _check_events(where)
	if not _failed:
		var block := _rect("LoadoutDock") if players == 1 \
				else _coop().panel_for(0).get_node("%Block").get_global_rect() as Rect2
		print("HudStressProbe: size %dx%d players=%d ok canvas=%dx%d block=%dx%d frame_ms=%.3f" % [
				window.x, window.y, players, int(screen.size.x), int(screen.size.y),
				int(block.size.x), int(block.size.y), frame_ms])
	_hud.queue_free()
	_hud = null
	if _boss != null:
		_boss.queue_free()
		_boss = null
	for raider: FakeRaider in _raiders:
		raider.queue_free()
	_raiders.clear()
	_configure_party(1)
	await _frames(RESIZE_FRAMES)


## Arma el grupo en Coop como lo hace el lobby (crea las acciones por
## ranura): el teclado en la ranura 0 y un control por cada compañero.
func _configure_party(players: int) -> void:
	var devices: Array[int] = [Coop.KEYBOARD_DEVICE]
	for slot in range(1, players):
		devices.append(slot - 1)
	var characters: Array[String] = []
	Coop.configure(players, devices, characters)


# --- caso extremo -------------------------------------------------------------

func _fill() -> void:
	if _coop().is_active():
		_fill_panels()
	else:
		_fill_solo()
	RunState.difficulty_changed.emit(1.15)
	get_tree().call_group("hud", "show_stage_tag", 11, 11)
	for raider: FakeRaider in _raiders:
		raider.points_changed.emit(123456)
	get_tree().call_group("hud", "show_loot", "Vial de sangre",
			"Un objeto con una descripción larga para la tarjeta.", Color.WHITE, 0)


## Solitario: el equipo extremo en el muelle, la bolsa llena y la barra del jefe.
func _fill_solo() -> void:
	var build := _node("BuildStrip") as LoadoutStrip
	build.show_entries(_build_entries(build))
	(_node("BagStrip") as LoadoutStrip).show_entries(_bag_entries())
	(_node("PowerUpRow") as PowerUpRow).show_entries(_powerup_entries())
	_show_boss()


## Co-op: el equipo extremo en cada bloque, la barra del jefe con sus plumas,
## un cartel largo y el jugador 2 caído. La tarjeta de aviso va aparte
## (_check_notice).
func _fill_panels() -> void:
	for raider: FakeRaider in _raiders:
		var panel := _coop().panel_for(raider.player_index)
		panel.build_strip().show_entries(_build_entries(panel.build_strip()))
		panel.powerup_row().show_entries(_powerup_entries())
		# El contador de objetos se oculta en 0; el caso extremo lo muestra.
		var items := panel.get_node("%Items") as Label
		items.text = String(panel.items_format) % BAG_ITEMS
		items.visible = true
	_show_boss()
	get_tree().call_group("hud", "announce", "Una presencia monstruosa se acerca...")
	var downed := Health.find_in(_raiders[1])
	downed.take_damage(downed.max_hp * 10.0)


func _show_boss() -> void:
	_boss = FakeBoss.new()
	_boss.lives = BOSS_LIVES
	_boss.lives_now = BOSS_LIVES_LEFT
	_boss.add_child(Health.new())
	_boss.charge = FakeCharge.new()
	_boss.charge.need = BOSS_CHARGE_BASE + BOSS_CHARGE_PER_PLAYER * (_raiders.size() - 1)
	_boss.charge.have = floori(_boss.charge.need * 0.5)
	_boss.add_child(_boss.charge)
	add_child(_boss)
	(_node("BossBar") as BossBar).track(_boss, BOSS_NAME)


func _build_entries(strip: LoadoutStrip) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for i in MAX_SLOTS:
		var weapon: Dictionary = WeaponCatalog.WEAPON_LIBRARY[i]
		entries.append({
			"glyph": LoadoutTile.catalog_glyph(weapon, String(weapon.id)),
			"library": LoadoutTile.ICON_LIBRARY_WEAPONS, "entry_id": String(weapon.id),
			"color": strip.evolved_weapon_color if i == 0 else strip.weapon_color,
			"corner": "★3" if i == 0 else "N10", "icon": String(weapon.get("icon", "")),
			"tip": String(weapon.get("display_name", weapon.id)),
		})
	for i in MAX_SLOTS:
		var tome: Dictionary = Tome.TOME_LIBRARY[i]
		entries.append({
			"glyph": LoadoutTile.catalog_glyph(tome, String(tome.id)),
			"library": LoadoutTile.ICON_LIBRARY_TOMES, "entry_id": String(tome.id),
			"color": strip.tome_color, "corner": Tome.stack_label(10),
			"icon": String(tome.get("icon", "")), "row": tome,
			"tip": String(tome.get("display_name", tome.id)),
		})
	return entries


func _bag_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var library := ItemCatalog.ITEM_LIBRARY
	for i in BAG_ITEMS:
		var row: Dictionary = library[i % library.size()]
		entries.append({
			"glyph": LoadoutTile.catalog_glyph(row, String(row.id)),
			"library": LoadoutTile.ICON_LIBRARY_ITEMS,
			"entry_id": "%s_%d" % [row.id, i],
			"color": ItemCatalog.rarity_color(String(row.get("rarity", "Common"))),
			"corner": "x10" if i % 3 == 0 else "", "icon": String(row.get("icon", "")),
			"row": row, "tip": String(row.get("display_name", row.id)),
		})
	return entries


func _powerup_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for i in POWERUPS:
		var row: Dictionary = PowerUpCatalog.POWERUP_LIBRARY[i]
		entries.append({
			"glyph": String(row.get("glyph", "??")),
			"library": LoadoutTile.ICON_LIBRARY_POWERUPS, "entry_id": String(row.id),
			"color": row.get("color", Color.WHITE) as Color, "corner": "30s",
			"icon": String(row.get("icon", "")),
			"tip": String(row.get("display_name", row.id)),
		})
	return entries


# --- comprobaciones ----------------------------------------------------------

func _check(where: String, screen: Rect2) -> void:
	var rects: Dictionary[String, Rect2] = {}
	for node_name: String in PARTS:
		rects[node_name] = _rect(node_name)
	rects["BossPhaseRow"] = _phase_row_rect()
	var minimaps := _node("ViewWidgets").find_children("*", "Minimap", false, false)
	for i in minimaps.size():
		rects["Minimap%d" % i] = (minimaps[i] as Control).get_global_rect()
	var bounds := screen.grow(SLACK)
	var names := rects.keys()
	for i in names.size():
		var rect := rects[names[i]]
		if not rect.has_area():
			_fail(where, "%s is not on screen" % names[i])
		elif not bounds.encloses(rect):
			_fail(where, "%s leaves the screen: %s" % [names[i], rect])
		for j in range(i + 1, names.size()):
			if _touch(rect, rects[names[j]]):
				_fail(where, "%s %s overlaps %s %s" % [names[i], rect, names[j],
						rects[names[j]]])
	var bag := _node("BagStrip") as LoadoutStrip
	if bag.get_child_count() != bag.max_tiles:
		_fail(where, "BagStrip shows %d tiles, cap is %d" % [bag.get_child_count(),
				bag.max_tiles])
	if not (_node("DifficultyChip") as Control).visible:
		_fail(where, "DifficultyChip hidden with difficulty set")


## Co-op: cada parte de cada jugador dentro de su vista segura y nada se pisa.
func _check_views(where: String, screen: Rect2, players: int) -> void:
	var strip := _rect("SeamStrip")
	if not strip.has_area():
		_fail(where, "SeamStrip is not on screen")
		return
	var bounds := screen.grow(SLACK)
	var coop := _coop()
	var solid: Dictionary[String, Rect2] = {"SeamStrip": strip}
	var minimaps := _node("ViewWidgets").find_children("*", "Minimap", false, false)
	for i in players:
		var cell_anchor := coop.safe_area(SplitScreen.cell_rect(i, players))
		var cell := Rect2(screen.position + cell_anchor.position * screen.size,
				cell_anchor.size * screen.size).grow(SLACK)
		var panel := coop.panel_for(i)
		var parts: Dictionary[String, Rect2] = {
			"Block%d" % (i + 1): (panel.get_node("%Block") as Control).get_global_rect(),
			"Minimap%d" % (i + 1): (minimaps[i] as Control).get_global_rect(),
		}
		for node_name: String in ["LootToast", "DownBanner"]:
			var control := panel.get_node("%" + node_name) as Control
			if control.is_visible_in_tree():
				parts["%s%d" % [node_name, i + 1]] = control.get_global_rect()
		for part: String in parts:
			if not cell.encloses(parts[part]):
				_fail(where, "%s %s leaves its safe view %s" % [part, parts[part], cell])
			solid[part] = parts[part]
	if not (coop.panel_for(1).get_node("%DownBanner") as Control).visible:
		_fail(where, "DownBanner hidden for a downed raider")
	var names := solid.keys()
	for i in names.size():
		if not bounds.encloses(solid[names[i]]):
			_fail(where, "%s leaves the screen: %s" % [names[i], solid[names[i]]])
		for j in range(i + 1, names.size()):
			if _touch(solid[names[i]], solid[names[j]]):
				_fail(where, "%s %s overlaps %s %s" % [names[i], solid[names[i]],
						names[j], solid[names[j]]])
	_check_strip(where, strip)
	if not (_node("DifficultyChip") as Control).visible:
		_fail(where, "DifficultyChip hidden with difficulty set")


## Co-op: la franja queda a la vista con el mapa de Tab abierto (ningún mapa
## ni línea entre vistas la pisa) y el cartel lleva su propia ficha.
func _check_strip_clear(where: String) -> void:
	var strip := _rect("SeamStrip")
	for node: Node in get_tree().get_nodes_in_group(&"map_overlay"):
		var overlay := (node as Control).get_global_rect()
		if _touch(overlay, strip):
			_fail(where, "map overlay %s covers the strip %s" % [overlay, strip])
	for node: Node in _coop().get_children():
		var line := node as ColorRect
		if line != null and _touch(line.get_global_rect(), strip):
			_fail(where, "divider %s crosses the strip %s" % [line.get_global_rect(), strip])
	var announce := _node("AnnounceLabel") as Label
	if not announce.has_theme_stylebox_override(&"normal"):
		_fail(where, "AnnounceLabel has no backing in the strip")


## Co-op, segundo estado de la franja: el jefe sin plumas y la tarjeta de
## aviso a la vista (lo que dura el portal de regreso o un presagio).
func _check_notice(where: String) -> void:
	_boss.charge.need = 0
	_boss.charge.charge_changed.emit(0, 0)
	get_tree().call_group("hud", "show_seam_notice", "Portal de regreso", "se cierra en 20 s")
	await _frames(SETTLE_FRAMES)
	var row: Array[String] = STRIP_ROW.duplicate()
	row.erase("BossChargePips")
	_check_strip(where + " notice", _rect("SeamStrip"), row)
	if not (_node("Notice") as Control).visible:
		_fail(where, "Notice hidden after show_seam_notice")


## Co-op, tercer estado de la franja: dos climas largos en la fila y, en el
## centro, primero un cartel largo y después la lista de dos eventos. Cada
## texto visible del centro entra en su ancho o va cortado con «…».
func _check_events(where: String) -> void:
	get_tree().call_group("hud", "hide_seam_notice")
	var director := FakeDirector.new()
	director.add_to_group("world_director")
	add_child(director)
	await _frames(SETTLE_FRAMES)
	var hud := get_tree().get_first_node_in_group("hud")
	hud.call("announce", WeatherDirector.weather_row("eclipse").get("announce", ""))
	await _frames(SETTLE_FRAMES)
	_check_center_text(where + " announce")
	hud.call("begin_event_batch")
	hud.call("event_batch_kind", "weather")
	for id: String in ["eclipse", "earthquake"]:
		hud.call("announce", WeatherDirector.weather_row(id).get("announce", ""))
	hud.call("end_event_batch")
	for step in 3:
		await get_tree().create_timer(1.0).timeout
		_check_center_text(where + " events t=%ds" % (step + 1))
		if step == 0:
			await _shoot("hud_%s_events" % where.replace(" players=", "_p"))
	var row: Array[String] = STRIP_ROW.duplicate()
	row.erase("BossChargePips")
	_check_strip(where + " events", _rect("SeamStrip"), row)
	director.queue_free()


func _check_center_text(where: String) -> void:
	var center_node := _node("Center") as Control
	var center := center_node.get_global_rect().grow(SLACK)
	for node: Node in center_node.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree() or label.text.is_empty():
			continue
		var font_size := label.get_theme_font_size(&"font_size")
		var width := StripFit.text_width(label, label.text, font_size)
		var trimmed := label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING
		var rect := label.get_global_rect()
		if not trimmed and width > center.size.x:
			_fail(where, "%s text is %.0f px wide in a %.0f px strip center: \"%s\"" % [
					label.name, width, center.size.x, label.text])
		if rect.size.x <= center.size.x and not center.encloses(rect):
			_fail(where, "%s %s leaves the strip center %s" % [label.name, rect, center])


## Lo de la franja cabe en su alto y no se pisa; el centro va entre ambos lados.
func _check_strip(where: String, strip: Rect2, row_names: Array[String] = STRIP_ROW) -> void:
	var row: Array[Rect2] = []
	for node_name: String in row_names:
		var rect := _rect(node_name)
		if not rect.has_area():
			_fail(where, "%s is not in the strip" % node_name)
			continue
		if rect.position.y < strip.position.y - SLACK or rect.end.y > strip.end.y + SLACK:
			_fail(where, "%s %s is taller than the strip %s" % [node_name, rect, strip])
		for other: Rect2 in row:
			if _touch(rect, other):
				_fail(where, "%s %s overlaps another strip part %s" % [node_name, rect, other])
		row.append(rect)
	var center := (_node("Center") as Control).get_global_rect()
	for other: Rect2 in row:
		if _touch(center, other):
			_fail(where, "strip center %s overlaps %s" % [center, other])
	for node_name: String in STRIP_CENTER:
		var rect := _rect(node_name)
		if rect.has_area() and not center.grow(SLACK).encloses(rect):
			_fail(where, "%s %s leaves the strip center %s" % [node_name, rect, center])


## La fila de rombos de fase bajo la barra del jefe (no es un Control: la
## dibuja BossBar), a lo ancho de la barra.
func _phase_row_rect() -> Rect2:
	var bar := _rect("BossBar")
	var depth := (_node("BossBar").get_node("PhasePips") as BossPhasePips).depth_below()
	if not bar.has_area() or depth <= 0.0:
		return Rect2()
	return Rect2(bar.position.x, bar.end.y, bar.size.x, depth)


func _touch(a: Rect2, b: Rect2) -> bool:
	return a.has_area() and b.has_area() and a.grow(-SLACK).intersects(b)


## Milisegundos reales por frame con el HUD lleno, promediados.
func _measure() -> float:
	var start := Time.get_ticks_usec()
	await _frames(PERF_FRAMES)
	return float(Time.get_ticks_usec() - start) / 1000.0 / PERF_FRAMES


# --- utilidades ---------------------------------------------------------------

func _coop() -> CoopHud:
	return _node("CoopHud") as CoopHud


func _node(node_name: String) -> Node:
	return _hud.get_node("%" + node_name) if _hud.has_node("%" + node_name) \
			else _hud.find_child(node_name, true, false)


func _rect(node_name: String) -> Rect2:
	var control := _node(node_name) as Control
	if control == null or not control.is_visible_in_tree():
		return Rect2()
	return control.get_global_rect()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _shoot(stem: String) -> void:
	var dir := OS.get_environment(SHOT_DIR_ENV).strip_edges()
	if dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(dir)
	await RenderingServer.frame_post_draw
	Settings.viewport_image(get_viewport()).save_png(dir.path_join(stem + ".png"))


func _fail(where: String, message: String) -> void:
	_failed = true
	push_error("HudStressProbe: %s: %s" % [where, message])
