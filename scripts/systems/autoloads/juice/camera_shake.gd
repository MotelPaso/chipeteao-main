extends RefCounted
## Sacudida de cámara de Juice: un trauma compartido que mueve todas las
## vistas (bajas, jefes, clima) más un trauma propio por cámara (en co-op, el
## golpe a un raider mueve solo su vista). Cada vista tiembla con la suma de
## los dos. Juice pasa sus ajustes en cada llamada: aquí no hay valores para
## editar (grupo «Sacudida de cámara» de Juice.tscn).


## Un acumulador de trauma (0-1) que se vacía en un tiempo dado.
class Trauma:
	extends RefCounted
	var value: float = 0.0
	var decay: float = 0.0

	## Suma `strength`, que se disipa del todo en unos `duration` segundos.
	## `cap` < 1 limita cuánto puede acumular este tipo de sacudida.
	func add(strength: float, duration: float, cap: float) -> void:
		if strength <= 0.0 or duration <= 0.0 or value >= cap:
			return
		# La disipación se lleva como "tiempo que falta para vaciarse", no como
		# una tasa máxima pegajosa: si no, una sacudida rápida (la muerte de un
		# jefe) recortaría todas las siguientes a su tasa.
		var time_left := value / decay if decay > 0.0 else 0.0
		value = minf(value + strength, clampf(cap, 0.0, 1.0))
		decay = value / maxf(time_left, duration)

	func tick(delta: float) -> void:
		value = maxf(value - decay * delta, 0.0)
		if value == 0.0:
			decay = 0.0


var _shared := Trauma.new()
## Trauma propio por cámara, por id de instancia de la cámara.
var _personal: Dictionary[int, Trauma] = {}
## Lista reusada para el barrido por tick: no se puede borrar de un
## diccionario mientras se recorre.
var _expired_keys: Array[int] = []
var _time: float = 0.0
var _noise_x: FastNoiseLite = FastNoiseLite.new()
var _noise_y: FastNoiseLite = FastNoiseLite.new()
## Cámaras desplazadas ahora, con el desplazamiento h/v en que reposaba cada una.
var _cameras: Array[Camera3D] = []
var _rest: Dictionary[int, Vector2] = {}


func _init() -> void:
	_noise_x.seed = 1337
	_noise_y.seed = 7331
	_noise_x.frequency = 3.0
	_noise_y.frequency = 3.0


## Suma trauma. Sin `camera` mueve todas las vistas; con ella, solo esa.
func add(strength: float, duration: float, cap: float, camera: Camera3D = null) -> void:
	if camera == null:
		_shared.add(strength, duration, cap)
		return
	if not is_instance_valid(camera):
		return
	var key := camera.get_instance_id()
	var trauma: Trauma = _personal.get(key, null)
	if trauma == null:
		trauma = Trauma.new()
		_personal[key] = trauma
	trauma.add(strength, duration, cap)


func is_idle() -> bool:
	return _shared.value <= 0.0 and _personal.is_empty()


## Mueve `cameras` (las que Juice debe sacudir este frame) y vacía el trauma.
func tick(delta: float, cameras: Array[Camera3D], max_offset: float,
		noise_speed: float) -> void:
	if is_idle():
		return
	_time += delta * noise_speed
	_sync_cameras(cameras)
	# h/v_offset sobreviven al nodo CameraRig del Player (un SpringArm3D que
	# reescribe el transform del hijo cada frame) y nunca rotan el rig.
	var noise := Vector2(_noise_x.get_noise_1d(_time), _noise_y.get_noise_1d(_time))
	for camera: Camera3D in _cameras:
		if not is_instance_valid(camera):
			continue
		var key := camera.get_instance_id()
		var trauma := _shared.value
		var own: Trauma = _personal.get(key, null)
		if own != null:
			trauma = minf(trauma + own.value, 1.0)
		var offset := noise * pow(trauma, 1.5) * max_offset
		var rest: Vector2 = _rest.get(key, Vector2.ZERO)
		camera.h_offset = rest.x + offset.x
		camera.v_offset = rest.y + offset.y
	_shared.tick(delta)
	_tick_personal(delta)
	if is_idle():
		_release_cameras()


## Vacía el trauma propio de cada cámara y borra el que llegó a cero o cuya
## cámara ya no existe (esto vive en un autoload: cada salida de co-op deja
## cámaras liberadas).
func _tick_personal(delta: float) -> void:
	if _personal.is_empty():
		return
	_expired_keys.clear()
	for key: int in _personal:
		var trauma: Trauma = _personal[key]
		trauma.tick(delta)
		if trauma.value <= 0.0 or not is_instance_id_valid(key):
			_expired_keys.append(key)
	for key: int in _expired_keys:
		_personal.erase(key)


## Empieza a mover las cámaras que se acaban de sumar y devuelve las que
## salieron (una vista que se cierra a mitad de sacudida no debe quedar
## desplazada).
func _sync_cameras(cameras: Array[Camera3D]) -> void:
	for i in range(_cameras.size() - 1, -1, -1):
		var tracked: Object = _cameras[i]
		# Validez primero: preguntarle algo a una cámara liberada es un error.
		if is_instance_valid(tracked) and cameras.has(tracked):
			continue
		_rest_camera(tracked)
		_cameras.remove_at(i)
	for camera: Camera3D in cameras:
		if _cameras.has(camera):
			continue
		_cameras.append(camera)
		_rest[camera.get_instance_id()] = Vector2(camera.h_offset, camera.v_offset)


func _release_cameras() -> void:
	for camera: Variant in _cameras:
		_rest_camera(camera)
	_cameras.clear()
	_rest.clear()


## Sin tipo: puede llegar una cámara ya liberada (fin de partida a mitad de
## sacudida), y un parámetro tipado no la acepta.
func _rest_camera(camera: Variant) -> void:
	if camera == null:
		return
	if not is_instance_valid(camera):
		# Una cámara liberada a mitad de sacudida se lleva su id (preguntarle
		# algo a un objeto liberado es un error), así que su entrada se busca
		# resolviendo los ids.
		for key: int in _rest.keys():
			if not is_instance_id_valid(key):
				_rest.erase(key)
		return
	var view := camera as Camera3D
	var key := view.get_instance_id()
	var rest: Vector2 = _rest.get(key, Vector2.ZERO)
	view.h_offset = rest.x
	view.v_offset = rest.y
	_rest.erase(key)
