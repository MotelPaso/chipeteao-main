class_name MythosJourneyShots
extends RefCounted
## Las LÍNEAS DE PLANO del viaje de Mythos (las usa MythosJourney): en cada
## frame de cada plano mide cuánto tapa la vista entre la cámara y lo que
## filma (MythosJourneySight) y cuántos de los que filma quedan en el cuadro,
## y al terminar el plano imprime su línea:
##   Boss cinematic: shot=<n> at=<s>s act=<forest|plaza> hidden=<n> blocking=<n> view=<a>/<b>
## `blocking` es lo más que tapó en algún frame del plano (0: nada tapó nunca),
## `view` lo menos que se vio en algún frame, de los que filma, y `hidden` la
## decoración chica que el plano escondió. En el bosque filma a los raiders y
## esconde lo chico que se cruza; en la plaza filma a Mythos, no esconde nada
## y también cuenta a un raider que se le pare delante. Si algo tapó, una
## segunda línea dice qué (lo del frame en que más tapó):
##   Boss cinematic: shot=<n> blocked_by=<rutas>

var _sight: MythosJourneySight = MythosJourneySight.new()
var _act: String = ""
var _hide: bool = false
var _shot: int = -1
var _number: int = 0
var _started_at: float = 0.0
var _blocking: int = 0
var _in_view: int = 0
var _subjects: int = 0
var _hidden: int = 0
var _blocked_by: Array[String] = []
## Lo que puede tapar a quien se filma sin ser decoración (los raiders en la plaza).
var _bodies: Array[Node3D] = []
## Por dónde pasará la cámara en un plano (recibe el plano): lo que se esconde al empezarlo.
var _path: Callable = Callable()


## Empieza el acto `act`: junta lo que puede tapar, de `holders`, menos lo de
## `skip`; `keep` es un punto sobre el que no se esconde nada. Con `hide`, lo
## chico que cruza la vista se esconde mientras dura cada plano, desde el ojo
## del primer frame y desde los puntos que `path` devuelve para ese plano (por
## donde pasará la cámara). `bodies` cuenta como estorbo además de la decoración.
func begin_act(act: String, holders: Array[Node], skip: Array[Node], keep: Vector3,
		hide: bool, bodies: Array[Node3D], path: Callable = Callable()) -> void:
	close()
	_act = act
	_hide = hide
	_bodies = bodies
	_path = path
	_sight.collect(holders, skip, keep)


## Un frame del plano `shot` a los `at` segundos del viaje, filmado por
## `camera`, que mira a `targets` (puntos del mundo).
func frame(shot: int, at: float, camera: Camera3D, targets: Array[Vector3]) -> void:
	if shot < 0 or camera == null:
		return
	var eyes: Array[Vector3] = [camera.global_position]
	if shot != _shot:
		close()
		_shot = shot
		_number += 1
		_started_at = at
		_blocking = 0
		_blocked_by.clear()
		_subjects = targets.size()
		_in_view = targets.size()
		if _hide:
			var path_eyes: Array[Vector3] = eyes.duplicate()
			if _path.is_valid():
				path_eyes.append_array(_path.call(shot))
			_sight.hide_crossing(path_eyes, targets)
		_hidden = _sight.hidden_count()
	var now_blocking := _sight.blocking(eyes, targets, _bodies)
	if now_blocking > _blocking:
		_blocking = now_blocking
		_blocked_by = _sight.last_blockers.duplicate()
	var seen := 0
	for point: Vector3 in targets:
		if camera.is_position_in_frustum(point):
			seen += 1
	_in_view = mini(_in_view, seen)


## Cuánta decoración grande, de la juntada en begin_act, tapa la vista entre
## `eyes` y `targets` (lo chico no cuenta: el bosque lo esconde).
func large_blocking(eyes: Array[Vector3], targets: Array[Vector3]) -> int:
	return _sight.large_blocking(eyes, targets)


## Termina el plano abierto e imprime su línea. Se puede llamar siempre.
func close() -> void:
	if _shot < 0:
		return
	# Línea de log para los soaks: revisar_mythos pide blocking=0 en cada plano.
	print("Boss cinematic: shot=%d at=%.2fs act=%s hidden=%d blocking=%d view=%d/%d" % [
			_number, _started_at, _act, _hidden, _blocking, _in_view, _subjects])
	if _blocking > 0:
		print("Boss cinematic: shot=%d blocked_by=%s" % [_number, ",".join(_blocked_by)])
	_shot = -1
	_sight.show_hidden()


## Termina el plano abierto y suelta todo lo juntado (lo escondido vuelve).
func clear() -> void:
	close()
	_sight.clear()
