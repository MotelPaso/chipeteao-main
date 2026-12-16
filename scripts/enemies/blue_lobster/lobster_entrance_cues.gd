class_name LobsterEntranceCues
extends RefCounted
## LAS INDICACIONES de la cinemática de la Langosta Azul (las usa
## LobsterEntrance): cuando entra un plano o un momento, hace lo que pide su
## LobsterEntranceShot, en este orden: lo que pasa en la escena (Actors), la
## pose de la langosta, el corte de cámara (o solo su temblor, si es un
## momento que sigue con el plano anterior), el gesto, el sonido y el golpe en
## la imagen entera (Punch). Al final escribe su línea de log:
##   Boss cinematic: shot=<n> at=<s>s song=<pos> isolated=<bool> hidden=<n>
##       act=<acto> blocking=<n> view=<a>/<b>
##   Boss cinematic: beat=<n> at=<s>s act=<acto>      (un momento)
## `blocking` es lo que quedó tapando a quien se filma (tiene que dar 0) y
## `view`, cuántos raiders entran en cuadro.

var _camera: LobsterEntranceCamera = null
var _actors: LobsterEntranceActors = null
var _fx: LobsterAbductionFx = null
var _punch: CinematicPunch = null


func _init(camera: LobsterEntranceCamera, actors: LobsterEntranceActors, fx: LobsterAbductionFx,
		punch: CinematicPunch) -> void:
	_camera = camera
	_actors = actors
	_fx = fx
	_punch = punch


## Entra el plano o momento `index` a los `clock` segundos de su acto
## (`act_name` para el log). `boss` es la langosta (null en el rapto), `arena`
## la arena del jefe (null en el mapa), `party` los raiders y `song` dónde va
## la canción, para el log.
func enter(index: int, clock: float, act_name: StringName, boss: BlueLobster, arena: BossArena,
		party: Array[Node3D], song: String) -> void:
	var shot := _camera.shot(index)
	if shot == null:
		return
	_actors.play(shot.event, _camera.next_time(index) - shot.at_seconds, _fx, arena)
	if boss != null and not shot.pose.is_empty() and LobsterRig.Pose.has(String(shot.pose)):
		boss.rig.set_pose(LobsterRig.Pose[String(shot.pose)])
		if shot.snap_pose:
			boss.rig.snap_to_pose()
	if shot.continues:
		_camera.shake(shot.hit_shake)
	else:
		_camera.cut_to(index)
		_punch.set_rush(shot.rush)
		_punch.set_dread(shot.dread)
	if boss != null and not shot.gesture.is_empty():
		boss.rig.gesture(shot.gesture)
	if not shot.sfx.is_empty():
		Sfx.play(shot.sfx)
	if shot.screen_hit > 0.0 or shot.shockwave > 0.0:
		var at := CinematicPunch.screen_point(_camera, _hit_point(boss, party))
		_punch.hit(shot.screen_hit, at)
		_punch.shockwave(shot.shockwave, at)
	if shot.continues:
		print("Boss cinematic: beat=%d at=%.2fs act=%s" % [index + 1, clock, act_name])
		return
	var view := _camera.party_in_view()
	print(("Boss cinematic: shot=%d at=%.2fs song=%s isolated=%s hidden=%d act=%s"
			+ " blocking=%d view=%d/%d") % [index + 1, clock, song, shot.isolated,
			_camera.hidden_count(), act_name, _camera.blocking_count(), view.x, view.y])


## El punto del mundo donde cae un golpe: la langosta, si ya está a la vista,
## o el equipo.
func _hit_point(boss: BlueLobster, party: Array[Node3D]) -> Vector3:
	if boss != null and boss.rig.visible:
		return boss.rig.center_point() + Vector3.UP * boss.rig.body_height()
	var center := Vector3.ZERO
	var count := 0
	for raider: Node3D in party:
		if is_instance_valid(raider):
			center += raider.global_position
			count += 1
	return center / float(maxi(count, 1)) + Vector3.UP
