class_name MythosArrival
extends Node
## La llegada de Mythos (nodo Arrival de Mythos.tscn). Trae la cinemática y
## la transformación del mapa y las cuelga de la ARENA, no de Mythos: siguen
## ahí cuando él ya murió (la canción se apaga sola y el bosque queda
## quemado). Con cinemática, lo que el fénix hace en pantalla lo lleva ella
## (su nodo Entrance); sin cinemática este nodo lleva la entrada simple:
## Mythos baja del cielo en plain_arrival_seconds.
## Si llega por el VIAJE a su arena (MythosJourney en curso), la cinemática
## es la de ese viaje, no una nueva: el viaje arranca la calma cuando
## termina el cambio de mundo, y el renacer también es de esa instancia. La
## transformación cuelga igual de la arena viva, que entonces es la suya.
## La calma termina cuando alguien llama a Mythos.finish_calm(): la
## cinemática, o este nodo en la entrada simple.

@export_group("Llegada")
## Escena de la cinemática de llegada: es la dueña de la calma y de la canción. Vacío = entrada simple.
@export var cinematic_scene: PackedScene = preload(
		"res://scenes/enemies/mythos/MythosCinematic.tscn")
## Escena que quema el mapa mientras llega. Vacío = el mapa no cambia.
@export var transformation_scene: PackedScene = preload(
		"res://scenes/enemies/mythos/HellTransformation.tscn")
## Segundos de la entrada simple, cuando llega sin cinemática.
@export var plain_arrival_seconds: float = 1.2
## Altura en metros desde la que baja en la entrada simple.
@export var plain_arrival_height: float = 70.0

var _boss: Mythos = null
var _cinematic: MythosCinematic = null
var _transformation: HellTransformation = null
var _calm_seconds: float = 0.0
var _plain_left: float = 0.0


## Arranca la calma con Mythos ya ubicado en la arena (con un viaje en
## curso, la deja lista y el viaje la arranca).
func begin(boss: Mythos) -> void:
	_boss = boss
	var stage := RunRoot.stage_parent(get_tree())
	var journey := _running_journey()
	if transformation_scene != null and stage != null:
		_transformation = transformation_scene.instantiate() as HellTransformation
		if _transformation != null:
			stage.add_child(_transformation)
	if journey != null:
		_cinematic = journey.arrival()
	elif cinematic_scene != null and stage != null:
		_cinematic = cinematic_scene.instantiate() as MythosCinematic
		if _cinematic != null:
			stage.add_child(_cinematic)
	# Con cinemática, ella lleva el reloj de la calma y llama a finish_calm().
	_calm_seconds = _cinematic.calm_seconds if _cinematic != null else plain_arrival_seconds
	_plain_left = 0.0 if _cinematic != null else plain_arrival_seconds
	if _cinematic == null:
		_descend(0.0)
	if journey != null:
		journey.arrive(boss, _start_calm)
		return
	_start_calm()


## La calma empieza: su línea de log, el fuego del mapa y la cinemática. Sin
## viaje corre en begin(); con viaje la llama él, al destaparse la plaza.
func _start_calm() -> void:
	if _boss == null or not is_instance_valid(_boss):
		return
	# Línea de log para los soaks: la calma se mide desde aquí.
	print("%s calm started: seconds=%.2f at %.1fs" % [
			_boss.boss_title, _calm_seconds, RunState.stage_time])
	if _transformation != null:
		# El mapa empieza a arder cuando Mythos golpea el suelo (o la percha de
		# su arena, MythosCinematic.landing_point); en la entrada simple, enseguida.
		var front_delay := _cinematic.impact_seconds() if _cinematic != null else 0.0
		var origin := _cinematic.landing_point(_boss) if _cinematic != null \
				else _boss.global_position
		_transformation.begin(origin, _calm_seconds, front_delay)
	if _cinematic != null:
		_cinematic.play(_boss, _transformation)


## El viaje a la arena de Mythos que espera a su jefe (MythosJourney), o null:
## sin viaje, la llegada trae su propia cinemática.
func _running_journey() -> MythosJourney:
	for node: Node in get_tree().get_nodes_in_group(MythosJourney.GROUP):
		var journey := node as MythosJourney
		if journey != null and journey.waiting_for_boss():
			return journey
	return null


## Un frame de física de la llegada: solo trabaja en la entrada simple.
func tick(delta: float) -> void:
	if _plain_left <= 0.0 or _boss == null:
		return
	_plain_left -= delta
	_descend(1.0 - _plain_left / maxf(_calm_seconds, 0.01))
	if _plain_left <= 0.0:
		_boss.finish_calm(_calm_seconds, false)


## La última muerte de Mythos: el mapa se enfría y la canción se apaga.
func on_boss_dead() -> void:
	if _transformation != null and is_instance_valid(_transformation):
		_transformation.cool_down()
	if _cinematic != null and is_instance_valid(_cinematic):
		_cinematic.fade_out_song()


## La entrada simple con avance `progress` (0-1): baja frenando, rápido en lo
## alto y suave al llegar a su altura de vuelo.
func _descend(progress: float) -> void:
	var rig := _boss.rig
	var ease_out := 1.0 - pow(1.0 - clampf(progress, 0.0, 1.0), 3.0)
	var height := lerpf(plain_arrival_height, rig.hover_height, ease_out)
	rig.fly_at(_boss.global_position + Vector3.UP * height, _boss.global_rotation.y,
			rig.fly_pitch_degrees, 0.0)


## Mythos parece haber muerto: la canción se apaga y las llamas del mapa
## bajan durante `seconds`, como si la pelea hubiera terminado. La canción
## de la segunda fase queda avisada de que el renacer empieza al cabo.
func feign_death(seconds: float) -> void:
	if _transformation != null and is_instance_valid(_transformation):
		_transformation.falter(seconds)
	if _cinematic != null and is_instance_valid(_cinematic):
		_cinematic.fade_out_song(seconds)


## True si el renacer lo va a llevar una cinemática, con el mundo congelado.
func stages_rebirth() -> bool:
	return cinematic_scene != null


## Mythos cayó en cenizas: si hay cinemática, ella lleva el renacer y avisa
## con Mythos.finish_rebirth(). True si lo lleva.
func play_rebirth(boss: Mythos) -> bool:
	return _cinematic != null and is_instance_valid(_cinematic) \
			and _cinematic.play_rebirth(boss)


## El fuego de la segunda fase recorre el mapa desde `origin` en `seconds`.
func ascend_world(origin: Vector3, seconds: float) -> void:
	if _transformation != null and is_instance_valid(_transformation):
		_transformation.ascend(origin, seconds)


## Destello a pantalla completa (el de la cinemática); sin cinemática no hace nada.
func flash() -> void:
	if _cinematic != null and is_instance_valid(_cinematic):
		_cinematic.flash()
