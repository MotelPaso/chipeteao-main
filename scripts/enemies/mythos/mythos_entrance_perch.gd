class_name MythosEntrancePerch
extends RefCounted
## Lo que la entrada de Mythos (MythosEntrance) hace cuando su arena tiene una
## PERCHA (el ídolo del Templo del sol): golpea la percha en lugar del suelo
## donde pelea, se queda arriba con sus poses (la columna, las alas, el grito)
## y al final de la calma PLANEA hasta el punto de la pelea, donde la pelea
## empieza. Sin percha no hace nada: aterriza donde pelea, como siempre.
## El cuerpo de Mythos nunca se mueve: en la percha se corre su modelo (el
## nodo del rig) y el planeo es un vuelo dirigido (MythosRig.fly_at) que
## termina justo sobre el cuerpo.

var _rig: MythosRig = null
var _active: bool = false
## Dónde estaba el rig respecto del cuerpo, para devolverlo igual.
var _home: Vector3 = Vector3.ZERO
var _perch: Vector3 = Vector3.ZERO
var _body: Vector3 = Vector3.ZERO
## Fracción de la calma (0-1) en que deja la percha.
var _glide_from: float = 1.0
## Metros que sube el arco del planeo sobre la recta.
var _arc: float = 6.0
var _perched: bool = false
var _gliding: bool = false
## Altura del cuerpo sobre los pies al dejar la percha: en vuelo dirigido el
## rig la mide desde donde vuela, así que se fija al empezar el planeo.
var _glide_height: float = 0.0


## Prepara la percha de `rig`: aterriza en `perch` y planea hasta `body` (los
## pies del cuerpo) desde la fracción `glide_from` de la calma. Si la percha y
## el cuerpo son el mismo lugar, no hay percha.
func setup(rig: MythosRig, perch: Vector3, body: Vector3, glide_from: float, arc: float) -> void:
	stop()
	_rig = rig
	_perch = perch
	_body = body
	_glide_from = glide_from
	_arc = arc
	_active = perch.distance_to(body) > 1.0
	_home = rig.position


## True si esta entrada aterriza en una percha.
func is_active() -> bool:
	return _active


## El punto donde aterriza: la percha, o el cuerpo sin percha.
func landing() -> Vector3:
	return _perch if _active else _body


## Golpea la percha: el modelo queda parado arriba, con sus poses.
func land() -> void:
	if not _active:
		return
	_rig.stop_flying()
	_rig.global_position = _perch
	_perched = true


## Un frame después del golpe con la calma en `progress` (0-1): parado en la
## percha o planeando hacia la pelea. Devuelve dónde está el fénix (lo que
## sigue la cámara).
func advance(progress: float, body_height: float) -> Vector3:
	if not _active or not _perched:
		return _body + Vector3.UP * body_height
	if progress < _glide_from:
		return _perch + Vector3.UP * body_height
	var u := clampf((progress - _glide_from) / maxf(1.0 - _glide_from, 0.001), 0.0, 1.0)
	if not _gliding:
		_gliding = true
		_glide_height = body_height
		_rig.position = _home
		_rig.set_pose(MythosRig.Pose.GLIDE)
		_rig.gesture(&"flap")
	var ease := smoothstep(0.0, 1.0, u)
	var at := _glide_point(ease, _glide_height)
	var ahead := _glide_point(minf(ease + 0.02, 1.0), _glide_height) - at
	var flat := Vector2(ahead.x, ahead.z).length()
	var yaw := atan2(-ahead.x, -ahead.z) if flat > 0.001 else _rig.global_rotation.y
	var pitch := rad_to_deg(atan2(ahead.y, flat)) * (1.0 - u)
	_rig.fly_at(at, yaw, pitch, 0.0)
	if u >= 1.0:
		_rig.stop_flying()
	return at


## Deja el modelo sobre su cuerpo y sin vuelo dirigido. Se puede llamar siempre.
func stop() -> void:
	if _rig != null and is_instance_valid(_rig) and (_perched or _gliding):
		_rig.position = _home
		_rig.stop_flying()
	_perched = false
	_gliding = false


## Punto del planeo con avance `u` (0-1): un arco de la percha al cuerpo.
func _glide_point(u: float, body_height: float) -> Vector3:
	var from := _perch + Vector3.UP * body_height
	var to := _body + Vector3.UP * body_height
	var middle := from.lerp(to, 0.5) + Vector3.UP * _arc
	return from.lerp(middle, u).lerp(middle.lerp(to, u), u)
