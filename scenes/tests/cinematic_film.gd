extends "res://scenes/tests/arena_probe.gd"
## FILMA las cinemáticas de jefe de un soak con ventana (CinematicFilm.tscn):
## mientras una corre guarda un cuadro cada BONK_FILM_EVERY segundos de
## cinemática, y al terminar arma HOJAS DE CONTACTO (varios cuadros en una
## sola imagen, en orden) para revisar el ritmo de un vistazo. Todo lo demás
## es el soak de siempre (ArenaProbe), con sus mismas variables: se usa con
## tools/filmar_cinematica.sh.
##
## Variables de entorno:
##   BONK_FILM_DIR=<dir>    carpeta de los PNG (sin ella no filma nada)
##   BONK_FILM_EVERY=<s>    segundos de cinemática entre cuadros (0.2)
##   BONK_FILM_TAIL=<s>     segundos de pelea que filma después (2)
##   BONK_FILM_QUIT=1       cierra el juego cuando termina de filmar
##   BONK_FILM_COUNT=<n>    cinemáticas que filma antes de cerrar (1)
## Cada cuadro lleva arriba a la izquierda su acto y su segundo de cinemática.
## Con --headless no hay imagen: avisa una vez y no filma.

const DIR_ENV := "BONK_FILM_DIR"
const EVERY_ENV := "BONK_FILM_EVERY"
const TAIL_ENV := "BONK_FILM_TAIL"
const QUIT_ENV := "BONK_FILM_QUIT"
const COUNT_ENV := "BONK_FILM_COUNT"
const CINEMATIC_GROUP := &"boss_cinematic"
## Cuadros por fila y filas de cada hoja de contacto, y ancho de cada cuadro en ella.
const SHEET_COLUMNS: int = 5
const SHEET_ROWS: int = 4
const SHEET_CELL_WIDTH: int = 384
## Capa de la etiqueta: por encima de todo lo que dibuja el juego.
const LABEL_LAYER: int = 127

var _film_dir: String = ""
var _film_every: float = 0.2
var _film_tail: float = 2.0
var _film_quit: bool = false
var _film_count: int = 1
## Cinemáticas ya filmadas y cuadros de la que está en curso.
var _films_done: int = 0
var _frames_taken: int = 0
## Segundo de cinemática en que toca el próximo cuadro.
var _next_at: float = 0.0
var _filming: bool = false
## Segundos de pelea filmados después de la cinemática (< 0 = no está en eso).
var _tail_clock: float = -1.0
var _last_elapsed: float = 0.0
var _busy: bool = false
## Miniaturas de la cinemática en curso, para las hojas de contacto.
var _cells: Array[Image] = []
var _label: Label = null


func _ready() -> void:
	# Nadie juega esta corrida: el cursor no se captura, ni con la ventana oculta.
	GameConfig.free_mouse = true
	_film_dir = OS.get_environment(DIR_ENV).strip_edges()
	if not _film_dir.is_empty() and DisplayServer.get_name() == "headless":
		print("Film skipped: headless")
		_film_dir = ""
	if not _film_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_film_dir)
		_film_every = maxf(_env_float(EVERY_ENV, _film_every), 1.0 / 60.0)
		_film_tail = maxf(_env_float(TAIL_ENV, _film_tail), 0.0)
		_film_quit = OS.get_environment(QUIT_ENV) == "1"
		_film_count = maxi(int(_env_float(COUNT_ENV, 1.0)), 1)
		_build_label()
		print("Film on: dir=%s every=%.2fs tail=%.1fs" % [_film_dir, _film_every, _film_tail])
	super()


func _process(delta: float) -> void:
	super(delta)
	if _film_dir.is_empty():
		return
	var cinematic := _running_cinematic()
	if cinematic != null:
		_film_cinematic(cinematic)
	elif _filming:
		_film_fight(delta)


# --- privados ---------------------------------------------------------------------

## Un frame con una cinemática en curso: pide el cuadro si ya toca.
func _film_cinematic(cinematic: Node) -> void:
	if not _filming:
		_filming = true
		_frames_taken = 0
		_next_at = 0.0
		_cells.clear()
	_tail_clock = -1.0
	var elapsed := float(cinematic.call(&"calm_elapsed"))
	_last_elapsed = elapsed
	var act := String(cinematic.call(&"act_name")) if cinematic.has_method(&"act_name") else "calm"
	_label.text = "%s  %05.2f s" % [act, elapsed]
	if elapsed + 0.0001 >= _next_at:
		_next_at = elapsed + _film_every
		_take("%s_%05.2f" % [act, elapsed])


## La cinemática terminó: filma _film_tail segundos de pelea, arma las hojas
## y, si se pidió, cierra el juego.
func _film_fight(delta: float) -> void:
	if _tail_clock < 0.0:
		_tail_clock = 0.0
		_next_at = 0.0
	_tail_clock += delta
	_label.text = "fight  +%04.2f s" % _tail_clock
	if _tail_clock < _film_tail:
		if _tail_clock >= _next_at:
			_next_at = _tail_clock + _film_every
			_take("fight_%05.2f" % (_last_elapsed + _tail_clock))
		return
	if _busy:
		return
	_filming = false
	_label.text = ""
	_write_sheets()
	_films_done += 1
	print("Film done: cinematic=%d frames=%d" % [_films_done, _frames_taken])
	if _film_quit and _films_done >= _film_count:
		get_tree().quit(0)


## Guarda el cuadro que se está por dibujar, con nombre `stem`.
func _take(stem: String) -> void:
	if _busy:
		return
	_busy = true
	await RenderingServer.frame_post_draw
	_busy = false
	var image := Settings.viewport_image(get_viewport())
	if image == null:
		return
	var path := "%s/c%d_%03d_%s.png" % [_film_dir, _films_done + 1, _frames_taken, stem]
	if image.save_png(path) != OK:
		push_warning("CinematicFilm: cannot write '%s'" % path)
		return
	_frames_taken += 1
	var cell := image.duplicate() as Image
	var height := roundi(float(SHEET_CELL_WIDTH) * float(image.get_height())
			/ float(maxi(image.get_width(), 1)))
	cell.resize(SHEET_CELL_WIDTH, height, Image.INTERPOLATE_BILINEAR)
	_cells.append(cell)


## Arma las hojas de contacto de la cinemática recién filmada: sus cuadros en
## orden, de izquierda a derecha y de arriba abajo.
func _write_sheets() -> void:
	if _cells.is_empty():
		return
	var per_sheet := SHEET_COLUMNS * SHEET_ROWS
	var cell_size := _cells[0].get_size()
	var sheets := ceili(float(_cells.size()) / float(per_sheet))
	for sheet_index: int in sheets:
		var sheet := Image.create(cell_size.x * SHEET_COLUMNS, cell_size.y * SHEET_ROWS, false,
				_cells[0].get_format())
		for slot: int in per_sheet:
			var index := sheet_index * per_sheet + slot
			if index >= _cells.size():
				break
			@warning_ignore("integer_division")
			var at := Vector2i((slot % SHEET_COLUMNS) * cell_size.x,
					(slot / SHEET_COLUMNS) * cell_size.y)
			sheet.blit_rect(_cells[index], Rect2i(Vector2i.ZERO, cell_size), at)
		var path := "%s/sheet_c%d_%02d.png" % [_film_dir, _films_done + 1, sheet_index + 1]
		sheet.save_png(path)
		print("Film sheet: %s frames=%d-%d" % [path, sheet_index * per_sheet,
				mini((sheet_index + 1) * per_sheet, _cells.size()) - 1])
	_cells.clear()


## La cinemática de jefe que está en curso, o null (la primera del grupo: un
## viaje responde antes que la cinemática que lleva adentro).
func _running_cinematic() -> Node:
	for node: Node in get_tree().get_nodes_in_group(CINEMATIC_GROUP):
		if node.has_method(&"is_calm_active") and bool(node.call(&"is_calm_active")):
			return node
	return null


## La etiqueta con el acto y el segundo, arriba a la izquierda de cada cuadro.
func _build_label() -> void:
	var layer := CanvasLayer.new()
	layer.layer = LABEL_LAYER
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(12.0, 8.0)
	_label.add_theme_font_size_override(&"font_size", 28)
	_label.add_theme_color_override(&"font_color", Color.WHITE)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", 8)
	layer.add_child(_label)


func _env_float(variable: String, fallback: float) -> float:
	var text := OS.get_environment(variable)
	return text.to_float() if text.is_valid_float() else fallback
