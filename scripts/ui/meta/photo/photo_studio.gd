class_name PhotoStudio
extends Node
## Base de los estudios de fotos 3D de la UI (PortraitStudio, EnemyStudio):
## la fila de pedidos, la caché de la sesión y los pasos de cada foto. Cada
## pedido trae el tamaño en píxeles reales del recuadro que la va a mostrar
## (PhotoTake.pixel_size), así la carta y el detalle tienen cada uno su foto,
## sin estirar una chica. Un pedido urgente (el del detalle) pasa primero y
## reemplaza al urgente anterior que no haya empezado.
##
## Avanza de a un paso por frame (_process) en vez de esperar con await: si la
## pantalla se cierra a mitad de las fotos, no queda nada pendiente. Cada
## foto dibuja dos veces su SubViewport (PhotoTake) y nada más: sin costo por
## frame. En headless no se dibuja nada, así que el estudio no trabaja.

## Los recuadros ya tienen tamaño (un frame después de abrir) o la ventana
## cambió de tamaño: quien muestra fotos vuelve a pedirlas a su tamaño nuevo.
signal sizes_changed

enum Step { IDLE, PREPARING, POSING, TAKING }
## Respuesta de _prepare_step: esperar otro frame, listo para la foto, o saltar.
enum Prep { WAIT, READY, SKIP }

## Segundos sin cambiar el tamaño de la ventana antes de avisar sizes_changed.
const RESIZE_SETTLE := 0.3

@export_group("Foto")
## Tope del lado largo de cada foto, en píxeles: en 4K o Retina un recuadro
## grande pediría más, y la foto se ve igual de nítida achicada con mipmaps.
@export var photo_max_side: int = 1280

## Fotos ya sacadas, por estudio, id y tamaño. Compartidas por toda la sesión.
static var _photos: Dictionary[String, Texture2D] = {}

## Pedidos que esperan ({key, id, source, pixels, done: Array[Callable]}).
var _queue: Array[Dictionary] = []
var _urgent: Dictionary = {}
var _job: Dictionary = {}
var _step: Step = Step.IDLE
var _wait: int = 0
var _take: PhotoTake = null
var _resize_timer: Timer = null


func _ready() -> void:
	set_process(false)
	_resize_timer = Timer.new()
	_resize_timer.one_shot = true
	_resize_timer.wait_time = RESIZE_SETTLE
	_resize_timer.timeout.connect(sizes_changed.emit)
	add_child(_resize_timer)
	get_window().size_changed.connect(_resize_timer.start)
	# Los contenedores acomodan a sus hijos al final del primer frame.
	await get_tree().process_frame
	sizes_changed.emit()


func _process(_delta: float) -> void:
	match _step:
		Step.IDLE:
			_next()
		Step.PREPARING:
			match _prepare_step(_job):
				Prep.READY:
					_wait = _pose_frames()
					_step = Step.POSING
				Prep.SKIP:
					_finish(null)
		Step.POSING:
			_wait -= 1
			if _wait <= 0:
				_take = PhotoTake.new(_stage_viewport(), _stage_camera(),
						_job.pixels, _margin(), _bust_aspect(), _frame)
				_step = Step.TAKING
		Step.TAKING:
			if _take.step():
				_finish(_take.photo)


## La foto ya sacada de ese id para un recuadro de `pixels`, o null.
func cached(id: String, pixels: Vector2i) -> Texture2D:
	return _photos.get(_key(id, PhotoTake.capped(pixels, photo_max_side))) as Texture2D


## Encola la foto de `id` para un recuadro de `pixels`; `done` recibe
## (id, foto) cuando está, al instante si ya estaba en la caché. Los
## estudios hijos la llaman desde su propio request.
func _request(id: String, source: Variant, pixels: Vector2i, done: Callable,
		urgent: bool) -> void:
	if DisplayServer.get_name() == "headless" or pixels.x <= 0 or pixels.y <= 0:
		return
	var size := PhotoTake.capped(pixels, photo_max_side)
	var key := _key(id, size)
	var photo := _photos.get(key) as Texture2D
	if photo != null:
		done.call(id, photo)
		return
	for job: Dictionary in [_job, _urgent] + _queue:
		if job.get("key", "") == key:
			(job.done as Array[Callable]).append(done)
			return
	var done_list: Array[Callable] = [done]
	var job := {"key": key, "id": id, "source": source, "pixels": size, "done": done_list}
	if urgent:
		_urgent = job
	else:
		_queue.append(job)
	set_process(true)


func _next() -> void:
	if not _urgent.is_empty():
		_job = _urgent
		_urgent = {}
	elif not _queue.is_empty():
		_job = _queue.pop_front()
	else:
		_job = {}
		_on_idle()
		set_process(false)
		return
	_prepare_start(_job)
	_step = Step.PREPARING


func _finish(photo: Texture2D) -> void:
	_step = Step.IDLE
	_take = null
	if photo == null:
		return
	_photos[String(_job.key)] = photo
	for done: Callable in _job.done:
		if done.is_valid():
			done.call(String(_job.id), photo)


func _key(id: String, size: Vector2i) -> String:
	return "%s:%s@%dx%d" % [get_script().resource_path.get_file(), id, size.x, size.y]


## --- Lo que pone cada estudio ------------------------------------------------

## Empieza a armar el cuerpo del pedido.
func _prepare_start(_request_job: Dictionary) -> void:
	pass


## Avanza el armado; READY cuando el cuerpo está en escena.
func _prepare_step(_request_job: Dictionary) -> Prep:
	return Prep.SKIP


## Frames entre armar el cuerpo y la primera toma (scripts de pose del modelo).
func _pose_frames() -> int:
	return 2


func _stage_viewport() -> SubViewport:
	return null


func _stage_camera() -> Camera3D:
	return null


## Encuadra la cámara a ojo para el tamaño actual del viewport.
func _frame() -> void:
	pass


## Aire alrededor del cuerpo, como fracción de su lado largo.
func _margin() -> float:
	return 0.08


## Proporción (ancho/alto) del busto de la foto; 0 = cuerpo entero centrado.
func _bust_aspect() -> float:
	return 0.0


## La fila quedó vacía.
func _on_idle() -> void:
	pass
