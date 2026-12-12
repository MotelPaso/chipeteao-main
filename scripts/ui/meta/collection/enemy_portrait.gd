class_name EnemyPortrait
extends Control
## Retrato 3D vivo de un enemigo en el detalle de la Colección
## (EnemyPortrait.tscn): su cuerpo, animado por su propio rig, dentro de UN
## EnemyStage. Se gira arrastrando con el mouse o con el stick derecho, con
## inercia, y vuelve solo a su pose de frente (hijo Spin, PortraitSpin).
##
## El escenario mide los píxeles reales del retrato en pantalla (con tope, sin
## cambiar el aspecto) y dibuja cada frame solo mientras se ve
## (UPDATE_WHEN_VISIBLE). Sin cuerpo que mostrar se oculta y deja ver el
## marco de abajo (la foto o la inicial).
##
## El encuadre se mide sobre lo dibujado, como la foto (PhotoTake): el
## escenario lo encuadra a ojo, se dibuja el cuerpo en FIT_ANGLES, y la cámara
## se recorta a la unión de lo dibujado más fit_margin de aire. Así el cuerpo
## llena el recuadro y entra entero gire como gire. Mientras mide, el cuerpo
## no se ve (aparece con su fundido al terminar).

## Tope del lado largo del escenario (píxeles), para pantallas 4K y Retina.
const MAX_VIEWPORT_SIDE := 1400
## Ángulos (grados) en que se mide el cuerpo para encuadrarlo. De 0 a 135 cada
## 45: el resto de la vuelta es casi su espejo.
const FIT_ANGLES: Array[float] = [0.0, 45.0, 90.0, 135.0]
## Frames de más que se espera una medición vacía (el primer dibujo de un
## modelo puede tardar mientras compila sus shaders).
const FIT_RETRIES := 4

@export_group("Modelo")
## Ángulo (grados) de la pose de frente, a la que vuelve solo tras girarlo:
## 0 = de frente a la cámara.
@export var start_angle: float = -22.0
## Duración (segundos) del fundido con que aparece el cuerpo.
@export var model_fade_time: float = 0.18
## Aire alrededor del cuerpo medido, como fracción de su lado largo.
@export_range(0.0, 0.5) var fit_margin: float = 0.08

var _fade: Tween = null
## Cuenta de mediciones: una nueva (otro enemigo, otro tamaño) corta la vieja.
var _fit_serial: int = 0
## True mientras se mide: el giro no toca el cuerpo hasta terminar.
var _measuring: bool = false

@onready var _stage: EnemyStage = $Stage
@onready var _view: TextureRect = $View
@onready var _spin: PortraitSpin = $Spin


func _ready() -> void:
	_view.texture = _stage.get_texture()
	_spin.bind(self)
	_spin.angle_changed.connect(_on_angle_changed)
	# El lienzo no cambia de tamaño cuando la ventana crece en proporción, pero
	# sus píxeles sí: también se sigue a la ventana.
	resized.connect(_fit_viewport)
	get_window().size_changed.connect(_fit_viewport)
	_fit_viewport()
	visible = false


## Muestra al enemigo de esa escena. Devuelve false (y se oculta) si no hay
## cuerpo que mostrar.
func show_enemy(scene_path: String) -> bool:
	_fit_serial += 1
	_measuring = false
	var shown := _stage.show_enemy(scene_path)
	visible = shown
	_spin.set_process(shown)
	_stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if shown \
			else SubViewport.UPDATE_DISABLED
	if not shown:
		return false
	_spin.reset(start_angle)
	_kill_fade()
	_view.modulate.a = 0.0
	_fit_to_drawn()
	return true


## Saca al enemigo y deja de dibujar.
func clear() -> void:
	_fit_serial += 1
	_measuring = false
	_stage.clear()
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_spin.set_process(false)
	visible = false


## True mientras se ve un cuerpo (para los arneses de prueba).
func shows_model() -> bool:
	return visible


## El escenario dibuja a la resolución real de pantalla del retrato, con su
## aspecto: el cuerpo no se ve borroso ni estirado.
func _fit_viewport() -> void:
	var pixels := PhotoTake.pixel_size(self)
	if pixels == Vector2i.ZERO:
		return
	_stage.size = PhotoTake.capped(pixels, MAX_VIEWPORT_SIDE)
	if visible:
		_fit_to_drawn()


## Encuadra midiendo lo dibujado (ver la cabecera) y luego muestra el cuerpo
## con su fundido. Si la medición sale vacía o toca el borde queda el
## encuadre a ojo.
func _fit_to_drawn() -> void:
	_fit_serial += 1
	var serial := _fit_serial
	var camera := _stage.camera()
	camera.set_perspective(camera.fov, camera.near, camera.far)
	if not _stage.frame_camera():
		# Nada que medir: igual se muestra, nunca queda invisible.
		_fade_in()
		return
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_measuring = true
	var union := Rect2i()
	for angle: float in FIT_ANGLES:
		_stage.set_angle(angle)
		var used := Rect2i()
		for attempt: int in FIT_RETRIES + 1:
			await RenderingServer.frame_post_draw
			if serial != _fit_serial:
				return
			var image := _stage.get_texture().get_image()
			used = image.get_used_rect() if image != null else Rect2i()
			if used.has_area():
				break
		if used.has_area():
			union = used if not union.has_area() else union.merge(used)
	_measuring = false
	_stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_stage.set_angle(_spin.angle)
	var measured := Vector2(_stage.size)
	# Una medición que toca el borde viene de un encuadre a ojo que cortó algo:
	# ahí queda ese encuadre, que siempre entra entero.
	if union.has_area() and Rect2i(Vector2i.ONE, _stage.size - Vector2i(2, 2)) \
			.encloses(union):
		PhotoTake.crop_frustum(camera, union, measured,
				measured.x / maxf(measured.y, 1.0), fit_margin)
	_fade_in()


func _fade_in() -> void:
	_kill_fade()
	_view.modulate.a = 0.0
	_fade = create_tween()
	_fade.set_ignore_time_scale(true)
	_fade.tween_property(_view, "modulate:a", 1.0, model_fade_time) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _kill_fade() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = null


func _on_angle_changed(degrees: float) -> void:
	if not _measuring:
		_stage.set_angle(degrees)
