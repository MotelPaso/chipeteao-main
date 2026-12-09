class_name PortraitStudio
extends PhotoStudio
## Estudio de fotos de los raiders (PortraitStudio.tscn): arma el cuerpo 3D de
## cada raider en UN SubViewport, lo encuadra en la cabeza y el busto y le
## saca la foto que pide cada recuadro (carta del selector, carta y detalle
## de la Colección, tarjeta Cacería del menú), al tamaño real de cada uno
## (PhotoStudio, PhotoTake). Las fotos quedan en memoria toda la sesión. Un
## raider cuyo modelo no existe o no carga se salta sin avisar y su recuadro
## conserva la inicial.

## Frames entre armar el cuerpo y encuadrarlo: el script de pose del modelo
## (brazos abajo, animación de reposo) corre después de entrar al árbol.
const POSE_FRAMES := 3

@export_group("Encuadre")
## Las filas sin model_scene muestran la foca teñida (su cuerpo en la partida).
@export var seal_for_rows_without_model: bool = true
## Ángulo (grados) del cuerpo en la foto: 0 = de frente a la cámara.
@export var pose_angle: float = -22.0
## Alto de la ventana de la foto, como múltiplo del ancho del cuerpo: un
## cuerpo alto y angosto (humanoide) queda recortado en el busto y uno ancho
## (la foca) sale entero.
@export var window_per_width: float = 0.85
## Límites de esa ventana, como fracción del alto del cuerpo.
@export_range(0.1, 1.0) var window_min: float = 0.42
@export_range(0.1, 1.0) var window_max: float = 1.0
## Aire sobre la cabeza, como fracción de la ventana.
@export var headroom: float = 0.08
## Aire alrededor: 1.0 ajusta la ventana justo al borde de la foto.
@export var framing_margin: float = 1.12
## Cuánto sube la cámara sobre el punto que mira, como fracción de la ventana.
@export var camera_lift: float = 0.12
## Holgura alrededor de las articulaciones de un cuerpo con esqueleto, como
## fracción de su alto.
@export var skin_padding: float = 0.14

@export_group("Foto")
## Aire que se deja alrededor del cuerpo al recortar la foto, como fracción
## del lado más largo de lo dibujado.
@export var crop_margin: float = 0.06
## Proporción (ancho/alto) del busto que se fotografía. Cada recuadro toma de
## él la franja central con su propio aspecto: una carta ancha ve la cabeza
## y una alta, el busto entero.
@export var bust_aspect: float = 1.333

## Ruta y tinte del cuerpo que está armado en el rig ("" = ninguno).
var _shown_path: String = ""
var _shown_tint: Color = Color.TRANSPARENT
var _row: Dictionary = {}
var _path: String = ""
## Escenas de modelo cargadas aquí; guardarlas las mantiene en la caché del
## motor mientras dura la pantalla.
var _scenes: Dictionary[String, PackedScene] = {}

@onready var _viewport: SubViewport = $Viewport
@onready var _camera: Camera3D = $Viewport/Stage/Camera
@onready var _pivot: Node3D = $Viewport/Stage/Pivot
@onready var _rig: SealRig = $Viewport/Stage/Pivot/Rig


## Pide la cara de esa fila del catálogo para un recuadro de `pixels`
## (PhotoTake.pixel_size). `done` recibe (id, foto). `urgent` la pasa
## primero (el detalle).
func request(row: Dictionary, pixels: Vector2i, done: Callable,
		urgent: bool = false) -> void:
	_request(String(row.id), row, pixels, done, urgent)


func _prepare_start(job: Dictionary) -> void:
	_row = job.source
	_path = _model_path(_row)
	if _path.is_empty() or (_path == _shown_path and Color(_row.tint) == _shown_tint):
		return
	_shown_path = ""
	if not ResourceLoader.has_cached(_path):
		ResourceLoader.load_threaded_request(_path, "PackedScene")


## La escena puede llegar por este pedido o por el del retrato del detalle,
## que carga los mismos modelos: lo que cuenta es que ya esté en la caché.
func _prepare_step(_job: Dictionary) -> Prep:
	if _path.is_empty():
		return Prep.SKIP
	if _path == _shown_path:
		return Prep.READY
	if not ResourceLoader.has_cached(_path):
		match ResourceLoader.load_threaded_get_status(_path):
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return Prep.WAIT
			ResourceLoader.THREAD_LOAD_LOADED:
				var scene := ResourceLoader.load_threaded_get(_path) as PackedScene
				if scene == null:
					return Prep.SKIP
				_scenes[_path] = scene
			_:
				return Prep.SKIP
	# Igual que Player._apply_character: primero el modelo, después el tinte.
	_rig.setup(_path, float(_row.get("model_scale", 1.0)),
			String(_row.get("tint_material_prefix", "")))
	_rig.apply_tint(Color(_row.tint))
	_pivot.rotation = Vector3(0.0, deg_to_rad(pose_angle), 0.0)
	_shown_path = _path
	_shown_tint = Color(_row.tint)
	return Prep.READY


func _pose_frames() -> int:
	return POSE_FRAMES


func _stage_viewport() -> SubViewport:
	return _viewport


func _stage_camera() -> Camera3D:
	return _camera


func _frame() -> void:
	_frame_camera()


func _margin() -> float:
	return crop_margin


func _bust_aspect() -> float:
	return bust_aspect


## Ruta del cuerpo de la fila, o "" si no hay modelo que fotografiar.
func _model_path(row: Dictionary) -> String:
	var path := String(row.get("model_scene", ""))
	if path.is_empty() and seal_for_rows_without_model:
		path = SealRig.DEFAULT_MODEL_SCENE
	if path.is_empty() or not ResourceLoader.exists(path, "PackedScene"):
		return ""
	return path


## Apunta la cámara a la parte de arriba del cuerpo. La ventana de la foto
## mide según el ANCHO del cuerpo, así un humanoide sale de busto y un cuerpo
## redondo sale entero. Devuelve false si no hay cuerpo que medir.
func _frame_camera() -> bool:
	var bounds := BodyBounds.of(_rig, _pivot, skin_padding)
	if bounds.size.is_zero_approx():
		return false
	var height := bounds.size.y
	var width := maxf(bounds.size.x, bounds.size.z)
	var window := clampf(width * window_per_width, height * window_min, height * window_max)
	var top := bounds.end.y + window * headroom
	var target := Vector3(bounds.get_center().x, top - window * 0.5, bounds.get_center().z)
	var aspect := float(_viewport.size.x) / float(maxi(_viewport.size.y, 1))
	var half_extent := maxf(window * 0.5, width * 0.5 / aspect) * framing_margin
	var distance := half_extent / tan(deg_to_rad(_camera.fov) * 0.5)
	_camera.position = target + Vector3(0.0, window * camera_lift, -distance)
	_camera.look_at(target)
	return true
