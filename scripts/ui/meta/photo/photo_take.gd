class_name PhotoTake
extends RefCounted
## Una foto 3D de la UI, sacada en dos tomas de UN SubViewport que solo dibuja
## cuando se le pide (UPDATE_ONCE). La primera, chica, mide dónde quedó el
## cuerpo; la segunda recorta la cámara a ese cuerpo (frustum descentrado) y
## dibuja a los píxeles exactos del recuadro donde se va a ver. Así la foto
## nunca se estira ni se agranda: sale con el aspecto y la resolución de su
## recuadro, y con mipmaps por si se ve más chica.
##
## La usan PortraitStudio (caras de raiders) y EnemyStudio (enemigos): cada
## estudio arma el cuerpo y la encuadra a ojo (`frame`); esta clase hace el
## resto. Quien muestra la foto da el tamaño con pixel_size(). Es un ayudante
## sin escena: edita aquí.

## Lado largo de la toma de medición, en píxeles: solo ubica el cuerpo.
const MEASURE_LONG_SIDE := 320
## Frames entre pedir una toma y leerla: el SubViewport dibuja al final del
## frame en que se le pide.
const SHOOT_FRAMES := 2
## Veces que se repite una medición que salió vacía: el primer dibujo de un
## modelo puede tardar un frame más (compila sus shaders).
const EMPTY_RETRIES := 3

enum Phase { MEASURING, SHOOTING, DONE, FAILED }

## La foto terminada (con mipmaps), o null si no se dibujó nada.
var photo: ImageTexture = null
var phase: Phase = Phase.MEASURING

var _viewport: SubViewport = null
var _camera: Camera3D = null
var _pixels: Vector2i = Vector2i.ONE
var _margin: float = 0.0
var _bust_aspect: float = 0.0
var _frame: Callable
var _wait: int = 0
var _retries: int = 0


## Tamaño en píxeles reales de pantalla de `control` (el lienzo de la UI se
## estira con la ventana: en Retina o 4K un recuadro mide varias veces sus
## unidades). Vector2i.ZERO si todavía no tiene tamaño.
static func pixel_size(control: Control) -> Vector2i:
	var pixels := control.size * control.get_viewport().get_final_transform().get_scale()
	if pixels.x < 1.0 or pixels.y < 1.0:
		return Vector2i.ZERO
	return Vector2i(roundi(pixels.x), roundi(pixels.y))


## Achica `pixels` hasta que su lado largo no pase de `max_side`, sin cambiar
## su aspecto.
static func capped(pixels: Vector2i, max_side: int) -> Vector2i:
	var fit := minf(1.0, float(max_side) / float(maxi(maxi(pixels.x, pixels.y), 1)))
	return Vector2i(maxi(roundi(pixels.x * fit), 1), maxi(roundi(pixels.y * fit), 1))


## Empieza la foto. `frame` encuadra la cámara a ojo para el tamaño que tenga
## el viewport (se llama con el viewport ya en el aspecto final). `margin` es
## el aire alrededor del cuerpo, como fracción de su lado largo. Con
## `bust_aspect` 0 el cuerpo entra entero y centrado (enemigos); con un valor
## (ancho/alto) se arma un busto de esa proporción apoyado en la cabeza y la
## foto lo cubre con su propio aspecto, como STRETCH_KEEP_ASPECT_COVERED.
func _init(viewport: SubViewport, camera: Camera3D, pixels: Vector2i,
		margin: float, bust_aspect: float, frame: Callable) -> void:
	_viewport = viewport
	_camera = camera
	_pixels = pixels
	_margin = margin
	_bust_aspect = bust_aspect
	_frame = frame
	_retries = EMPTY_RETRIES
	_viewport.size = capped(pixels, MEASURE_LONG_SIDE)
	_request()


## Avanza un frame. Devuelve true cuando la foto terminó (bien o vacía).
func step() -> bool:
	if phase == Phase.DONE or phase == Phase.FAILED:
		return true
	_wait -= 1
	if _wait > 0:
		return false
	var image := _viewport.get_texture().get_image()
	if phase == Phase.MEASURING:
		_measure(image)
	else:
		_keep(image)
	return phase == Phase.DONE or phase == Phase.FAILED


## Vuelve la cámara a su perspectiva normal (encuadrar a ojo la usa así).
func _request() -> void:
	_camera.set_perspective(_camera.fov, _camera.near, _camera.far)
	_frame.call()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_wait = SHOOT_FRAMES


func _measure(image: Image) -> void:
	var used := image.get_used_rect() if image != null and not image.is_empty() else Rect2i()
	if used.size.x <= 0 or used.size.y <= 0:
		if _retries > 0:
			_retries -= 1
			_request()
		else:
			phase = Phase.FAILED
		return
	_crop_camera(used, Vector2(image.get_size()))
	_viewport.size = _pixels
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_wait = SHOOT_FRAMES
	phase = Phase.SHOOTING


func _keep(image: Image) -> void:
	if image == null or image.is_empty():
		phase = Phase.FAILED
		return
	image.generate_mipmaps()
	photo = ImageTexture.create_from_image(image)
	phase = Phase.DONE


## Lleva la cámara a dibujar solo el rectángulo de la toma de medición que
## envuelve al cuerpo (más el aire), con el aspecto de la foto final. El
## rectángulo puede pasarse del borde de la medición: ahí se ve más escena.
func _crop_camera(used: Rect2i, measured: Vector2) -> void:
	var aspect := float(_pixels.x) / float(maxi(_pixels.y, 1))
	crop_frustum(_camera, used, measured, aspect, _margin, _bust_aspect)


## Recorta `camera` (en perspectiva normal al medir) al rectángulo `used` de
## una imagen de tamaño `measured` que ella dibujó, más `margin` de aire (como
## fracción del lado largo de `used`), para un recuadro de aspecto `aspect`
## (ancho/alto). `bust_aspect` como en _init. También la usa el retrato vivo
## de enemigos (EnemyPortrait) con lo que mide de su propio escenario.
static func crop_frustum(camera: Camera3D, used: Rect2i, measured: Vector2,
		aspect: float, margin: float, bust_aspect: float = 0.0) -> void:
	var air := float(maxi(used.size.x, used.size.y)) * margin
	var fit := aspect if bust_aspect <= 0.0 else bust_aspect
	var width := maxf(used.size.x + air * 2.0, (used.size.y + air * 2.0) * fit)
	var height := width / fit
	var center := Vector2(used.get_center())
	if bust_aspect > 0.0:
		# El busto nunca corta la cabeza ni los costados; la foto toma de él
		# la franja central con su aspecto.
		center.y = float(used.position.y) - air + height * 0.5
		if aspect >= bust_aspect:
			height = width / aspect
		else:
			width = height * aspect
	# Medidas del plano cercano de la toma de medición (fov vertical).
	var half_h := camera.near * tan(deg_to_rad(camera.fov) * 0.5)
	var half_w := half_h * measured.x / measured.y
	var offset := Vector2(
			(center.x / measured.x - 0.5) * half_w * 2.0,
			(0.5 - center.y / measured.y) * half_h * 2.0)
	camera.set_frustum(height / measured.y * half_h * 2.0, offset,
			camera.near, camera.far)
