class_name EnemyStudio
extends PhotoStudio
## Estudio de fotos de los enemigos de la Colección (EnemyStudio.tscn): para a
## cada enemigo en UN EnemyStage y le saca la foto que pide cada recuadro, la
## carta y el detalle por separado, al tamaño real de cada uno (PhotoStudio,
## PhotoTake). Las fotos quedan en memoria toda la sesión: volver a Enemigos
## no las repite. Un enemigo sin escena o sin cuerpo se salta y su recuadro
## conserva la inicial.

## Frames entre parar el cuerpo y la primera toma.
const POSE_FRAMES := 2

@export_group("Encuadre")
## Ángulo (grados) del cuerpo en la foto: 0 = de frente a la cámara.
@export var pose_angle: float = -22.0
## Aire alrededor del cuerpo, como fracción de su lado más largo.
@export var crop_margin: float = 0.08

## Escena del cuerpo que está en el escenario ("" = ninguno).
var _shown_scene: String = ""
var _shown_ok: bool = false

@onready var _stage: EnemyStage = $Stage


## Pide la foto de esa entrada de CollectionEntries (usa `id` y `scene`) para
## un recuadro de `pixels` (PhotoTake.pixel_size). `done` recibe
## (id, foto). `urgent` la pasa primero (el detalle).
func request(entry: Dictionary, pixels: Vector2i, done: Callable,
		urgent: bool = false) -> void:
	var scene := String(entry.get("scene", ""))
	if not scene.is_empty():
		_request(String(entry.id), scene, pixels, done, urgent)


func _prepare_start(job: Dictionary) -> void:
	var scene := String(job.source)
	if scene == _shown_scene:
		return
	_shown_scene = scene
	_stage.set_angle(pose_angle)
	_shown_ok = _stage.show_enemy(scene)


func _prepare_step(_job: Dictionary) -> Prep:
	return Prep.READY if _shown_ok else Prep.SKIP


func _pose_frames() -> int:
	return POSE_FRAMES


func _stage_viewport() -> SubViewport:
	return _stage


func _stage_camera() -> Camera3D:
	return _stage.camera()


func _frame() -> void:
	_stage.frame_camera()


func _margin() -> float:
	return crop_margin


func _on_idle() -> void:
	_stage.clear()
	_shown_scene = ""
	_shown_ok = false
