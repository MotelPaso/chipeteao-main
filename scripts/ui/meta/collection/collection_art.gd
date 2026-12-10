class_name CollectionArt
extends Panel
## El dibujo de una entrada de la Colección (CollectionArt.tscn): un marco con
## contorno de tinta sobre el color de la entrada, y adentro lo que le toque:
## la foto de un raider o de un enemigo, la postal de un mapa, o el icono de
## un objeto, un tomo, un arma o una evolución. Sin descubrir muestra la
## silueta de la foto o de la postal si la hay, o un candado.
##
## Ningún dibujo se agranda: el icono nunca se ve más grande que su textura
## en píxeles reales de pantalla, y fotos y postales se recortan sin
## deformarse.
##
## La usan la carta (chica) y el detalle (grande). Quien la usa pasa la
## entrada de CollectionEntries (show_entry) y, cuando un estudio termina una
## foto, set_photo; el marco decide cómo se ve. El detalle llama a set_live
## cuando pone encima un retrato 3D vivo: ahí la foto y la inicial se ocultan
## (nunca se ven dos imágenes) y quedan solo como respaldo si el vivo falta.

@export_group("Marco")
## Cuánto se oscurece el color de la entrada para el fondo (0-1).
@export_range(0.0, 1.0) var body_darken: float = 0.35
## Grosor del contorno de tinta, en píxeles.
@export var border_width: int = 3
## Radio de las esquinas, en píxeles.
@export var corner_radius: int = 10

@export_group("Contenido")
## Aire alrededor del icono, como fracción del lado más corto del marco.
@export_range(0.0, 0.4) var icon_padding: float = 0.1
## Tamaño de la inicial de respaldo (raider o enemigo sin foto), como
## fracción del alto del marco.
@export_range(0.1, 0.9) var glyph_height: float = 0.42
## Cuánto se oscurece el color de la entrada para el contorno de la inicial.
@export_range(0.0, 1.0) var glyph_outline_darken: float = 0.7
## Color de la silueta de una entrada sin descubrir.
@export var silhouette_color: Color = Color(0.03, 0.08, 0.09, 0.85)
## Duración (segundos) del fundido con que aparece la foto.
@export var photo_fade_time: float = 0.18

var _style: StyleBoxFlat = null
var _locked: bool = false
var _art: String = ""
## True mientras un retrato vivo ocupa el marco (set_live).
var _live: bool = false

@onready var _postcard: MapPostcard = %Postcard
@onready var _photo: TextureRect = %Photo
@onready var _icon: TextureRect = %Icon
@onready var _glyph: Label = %Glyph
@onready var _lock: Control = %Lock


func _ready() -> void:
	_style = UiTheme.flat(UiTheme.CARD_BG, corner_radius)
	_style.set_border_width_all(border_width)
	_style.border_color = UiTheme.INK
	add_theme_stylebox_override("panel", _style)
	resized.connect(_fit)
	# El tope del icono depende de los píxeles reales, que cambian con la
	# ventana aunque el lienzo no cambie de tamaño.
	get_window().size_changed.connect(_fit)
	_fit()


## Pinta el marco con esa entrada de CollectionEntries.
func show_entry(entry: Dictionary) -> void:
	_locked = bool(entry.get("locked", false))
	_art = String(entry.get("art", ""))
	_live = false
	var tint: Color = entry.get("tint", UiTheme.CARD_BG)
	_style.bg_color = tint.darkened(body_darken)
	_photo.texture = null
	_photo.visible = false
	# La foto de un raider llena el marco (es un busto); la de un enemigo se ve
	# entera, porque su cuerpo completo es lo que se colecciona.
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED 			if _art == CollectionEntries.ART_ENEMY else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_postcard.visible = _art == CollectionEntries.ART_MAP
	if _postcard.visible:
		_postcard.show_map(String(entry.get("map", "")), entry.get("palette", []), _locked)
	var icon: Texture2D = entry.get("icon")
	_icon.texture = icon
	_icon.visible = _art == CollectionEntries.ART_ICON and icon != null and not _locked
	_glyph.visible = false
	_glyph.add_theme_color_override("font_outline_color", tint.darkened(glyph_outline_darken))
	# Respaldo de raiders y enemigos mientras no llega la foto (o si no hay
	# modelo): la inicial del nombre.
	if _uses_photo() and not _locked:
		_glyph.text = String(entry.get("name", "?")).left(1).to_upper()
		_glyph.visible = true
	_lock.visible = _locked
	_fit()


## Pone la foto de un raider o de un enemigo (de PortraitStudio o
## EnemyStudio, a la medida de photo_pixels). Sin descubrir se ve como
## silueta. Con null no cambia nada.
func set_photo(photo: Texture2D) -> void:
	if photo == null or not _uses_photo():
		return
	var had_photo := _photo.texture != null
	_photo.texture = photo
	_photo.self_modulate = silhouette_color if _locked else Color.WHITE
	_glyph.visible = false
	_lock.visible = false
	# Con un retrato vivo encima la foto se guarda oculta, como respaldo.
	_photo.visible = not _live
	if had_photo or _live:
		return
	_photo.modulate.a = 0.0
	var fade := _photo.create_tween()
	fade.set_ignore_time_scale(true)
	fade.tween_property(_photo, "modulate:a", 1.0, photo_fade_time) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


## Con `on` hay un retrato 3D vivo sobre el marco: la foto y la inicial se
## ocultan. Sin él vuelven (la foto si llegó; si no, la inicial).
func set_live(on: bool) -> void:
	_live = on
	var has_photo := _photo.texture != null
	_photo.visible = has_photo and not on
	_glyph.visible = not on and not has_photo and _uses_photo() and not _locked


## Tamaño en píxeles reales de pantalla del hueco de la foto: el estudio la
## saca a esa medida y con ese aspecto, así nunca se estira.
func photo_pixels() -> Vector2i:
	return PhotoTake.pixel_size(_photo)


func _uses_photo() -> bool:
	return _art == CollectionEntries.ART_RAIDER or _art == CollectionEntries.ART_ENEMY


## Medidas que dependen del tamaño del marco: el lado del icono y el tamaño
## de la inicial. El pivote al centro deja que la carta gire el marco.
func _fit() -> void:
	if not is_inside_tree():
		return
	pivot_offset = size * 0.5
	var side := minf(size.x, size.y) * (1.0 - 2.0 * icon_padding)
	# Tope: el lado de la textura en píxeles reales, así nunca se agranda.
	if _icon.texture != null:
		var screen_scale := get_viewport().get_final_transform().get_scale().x
		side = minf(side, float(_icon.texture.get_width()) / maxf(screen_scale, 0.01))
	_icon.offset_left = -side * 0.5
	_icon.offset_top = -side * 0.5
	_icon.offset_right = side * 0.5
	_icon.offset_bottom = side * 0.5
	_glyph.add_theme_font_size_override("font_size", maxi(roundi(size.y * glyph_height), 8))
