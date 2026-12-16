class_name LobsterEntranceFraming
extends RefCounted
## EL ENCUADRE de la cinemática de la Langosta Azul (lo usa
## LobsterEntranceCamera): la geometría de cada plano. Dice dónde se para la
## cámara y a qué mira según lo que pide su LobsterEntranceShot, con la
## langosta, el equipo y la arena donde estén ahora.
## En el mapa de la etapa el equipo puede estar en cualquier parte (junto a
## una roca, arriba de un muro): antes de congelarlo, find_clear_views() le
## busca a cada plano el lado, y si hace falta la altura, desde los que nada
## sólido se cruza entre la cámara y cada raider (sus pies, su pecho y lo que
## pasa sobre su cabeza). En la arena del jefe los planos están armados para
## ella y no se corren.

## Altura sobre los pies de la langosta desde la que se mide la vista libre.
const SIGHT_HEIGHT: float = 1.6
## Metros mínimos de la cámara sobre el suelo.
const GROUND_CLEARANCE: float = 0.35
## Altura sobre los pies de un raider a la que se lo encuadra, la de su
## cabeza y la de lo que pasa sobre ella (los chorros del rapto).
const RAIDER_FEET: float = 0.15
const RAIDER_AIM: float = 1.0
const RAIDER_HEAD: float = 1.8
const RAIDER_ABOVE: float = 4.5
## Grados que prueba, de a uno, un plano del mapa de la etapa buscando un lado
## desde el que nada sólido se cruce (0 = el que pide el plano), y metros que
## prueba subir la cámara si ningún lado alcanza.
const CLEAR_TURNS: Array[float] = [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 135.0, -135.0,
		180.0]
const CLEAR_LIFTS: Array[float] = [0.0, 2.0, 4.5]

## Metros de aire alrededor del equipo en un plano que lo encuadra.
var party_margin: float = 2.5
## Metros mínimos de la cámara a lo que mira cuando algo la obliga a acercarse,
## y metros que queda por delante de lo que le tapa la vista.
var min_distance: float = 2.0
var sight_margin: float = 0.6

var _tree: SceneTree = null
var _shots: Array[LobsterEntranceShot] = []
## De cada plano: metros libres, grados que se corrió de lado y metros que subió.
var _clear: Array[float] = []
var _turn: Array[float] = []
var _lift: Array[float] = []
var _boss: BlueLobster = null
var _party: Array[Node3D] = []
## El mundo en que se filma: el mapa de la etapa o la arena del jefe.
var _arena: Node3D = null


func _init(tree: SceneTree, shots: Array[LobsterEntranceShot]) -> void:
	_tree = tree
	_shots = shots
	for shot: LobsterEntranceShot in shots:
		_clear.append(shot.distance)
		_turn.append(0.0)
		_lift.append(0.0)


## Fija el mundo `arena`, el equipo `party` y la langosta `boss` (null
## mientras no existe) para los planos que siguen.
func stage(arena: Node3D, party: Array[Node3D], boss: BlueLobster) -> void:
	_arena = arena
	_party = party
	_boss = boss


## Suelta todo lo fijado (la cinemática terminó).
func release() -> void:
	_arena = null
	_party = []
	_boss = null


## Busca la vista libre de los planos del acto `act` en el mapa de la etapa:
## con `space` (la física del mundo, todavía sin congelar) elige para cada uno
## el primer giro de CLEAR_TURNS, y si ninguno alcanza la primera altura de
## CLEAR_LIFTS, desde los que nada sólido se cruza; si no hay ninguno, lo que
## más deja ver. En la arena del jefe no corre nada.
func find_clear_views(act: LobsterEntranceShot.Act, space: PhysicsDirectSpaceState3D) -> void:
	for index: int in _shots.size():
		var shot := _shots[index]
		_clear[index] = shot.distance
		_turn[index] = 0.0
		_lift[index] = 0.0
		if shot.act != act or shot.isolated or shot.continues or _arena is BossArena \
				or space == null:
			continue
		var best := -1.0
		var best_turn := 0.0
		var best_lift := 0.0
		for lift: float in CLEAR_LIFTS:
			for turn: float in CLEAR_TURNS:
				_turn[index] = turn
				_lift[index] = lift
				var free := _free_view(index, space)
				if free > best:
					best = free
					best_turn = turn
					best_lift = lift
				if best >= 1.0:
					break
			if best >= 1.0:
				break
		_turn[index] = best_turn
		_lift[index] = best_lift
		if best < 1.0 and not fits_party(shot):
			_clear[index] = maxf(shot.distance * best - sight_margin, min_distance)


## Dónde está la cámara del plano `index` cuando lleva `progress` (0-1) de su
## duración.
func camera_point(index: int, progress: float) -> Vector3:
	var of := _shots[index]
	var reach := minf(of.distance, _clear[index])
	if fits_party(of):
		# Que entren todos pesa más que la vista libre: lo que tape se esconde.
		reach = maxf(reach, _party_fit(of.fov))
	reach = maxf(reach - of.push_in * progress, minf(min_distance, of.distance))
	var point := focus_point(of) + _direction(of, index, progress) * reach
	var terrain := Terrain.find(_tree)
	if of.from_ground and terrain != null:
		point.y = terrain.height_at(point.x, point.z)
	point.y += of.height + of.rise * progress + _lift[index]
	if terrain != null:
		point.y = maxf(point.y, terrain.height_at(point.x, point.z) + GROUND_CLEARANCE)
	return point


## Desde dónde mira el plano `index`: donde empieza y donde termina su movimiento.
func eyes(index: int) -> Array[Vector3]:
	return [camera_point(index, 0.0), camera_point(index, 1.0)]


## True si el plano tiene que alejarse hasta que entre todo el equipo.
func fits_party(of: LobsterEntranceShot) -> bool:
	return of.subject == LobsterEntranceShot.Subject.PARTY and not of.aim_at_boss


## True si el plano filma a la langosta (de frente o con el equipo delante).
func films_boss(of: LobsterEntranceShot) -> bool:
	return of.subject == LobsterEntranceShot.Subject.BOSS or of.aim_at_boss


## El frente de lo que filma el plano, en el suelo.
func front(of: LobsterEntranceShot) -> Vector3:
	var ahead := Vector3.FORWARD
	var boss_arena := _arena as BossArena
	match of.subject:
		LobsterEntranceShot.Subject.BOSS:
			if _boss != null:
				ahead = -_boss.rig.global_basis.z
		LobsterEntranceShot.Subject.PARTY, LobsterEntranceShot.Subject.RAIDER:
			if boss_arena != null:
				ahead = boss_arena.boss_origin() - party_center()
			else:
				ahead = Vector3.ZERO
				for raider: Node3D in _party:
					if is_instance_valid(raider):
						ahead -= raider.global_basis.z
		LobsterEntranceShot.Subject.ARENA:
			if boss_arena != null:
				ahead = boss_arena.spawn_origin() - _arena_center()
	ahead.y = 0.0
	return ahead.normalized() if ahead.length_squared() > 0.0001 else Vector3.FORWARD


## El punto del mundo alrededor del que se para la cámara del plano.
func focus_point(of: LobsterEntranceShot) -> Vector3:
	match of.subject:
		LobsterEntranceShot.Subject.PARTY:
			return party_center() + Vector3.UP * RAIDER_AIM
		LobsterEntranceShot.Subject.RAIDER:
			return _lead_raider() + Vector3.UP * RAIDER_AIM
		LobsterEntranceShot.Subject.ARENA:
			return _arena_center()
	return _boss_point(of)


## El punto del mundo al que mira el plano: lo que encuadra, o la langosta si
## el plano se para junto al equipo y la mira a ella.
func look_point(of: LobsterEntranceShot) -> Vector3:
	var point := _boss_point(of) if of.aim_at_boss and _boss != null else focus_point(of)
	return point + Vector3.UP * of.look_lift


## Lo que tiene que verse entero en el plano `of`: la langosta (cara, lomo,
## cola y pinzas) o cada raider (cuerpo y cabeza).
func targets(of: LobsterEntranceShot) -> Array[Vector3]:
	var points: Array[Vector3] = []
	if films_boss(of):
		if _boss != null:
			var rig := _boss.rig
			points = [rig.head_point(), rig.center_point() + Vector3.UP * rig.body_height(),
					rig.tail_point(), rig.claw_point(true), rig.claw_point(false)]
	elif of.subject != LobsterEntranceShot.Subject.ARENA:
		for raider: Node3D in _party:
			if is_instance_valid(raider):
				points.append(raider.global_position + Vector3.UP * RAIDER_AIM)
				points.append(raider.global_position + Vector3.UP * RAIDER_HEAD)
	return points


## El centro del equipo, a ras de sus pies.
func party_center() -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for raider: Node3D in _party:
		if is_instance_valid(raider):
			sum += raider.global_position
			count += 1
	return sum / float(count) if count > 0 else Vector3.ZERO


# --- privados ---------------------------------------------------------------------

## Hacia dónde queda la cámara del plano `index`, vista desde lo que filma,
## cuando lleva `progress` (0-1) de su duración.
func _direction(of: LobsterEntranceShot, index: int, progress: float) -> Vector3:
	return front(of).rotated(Vector3.UP,
			deg_to_rad(of.around_degrees + _turn[index] + of.orbit_degrees * progress))


## El punto de la langosta que mira el plano (su cara, su pinza grande, su
## lomo o su cola); sin langosta, el centro de la arena.
func _boss_point(of: LobsterEntranceShot) -> Vector3:
	if _boss == null:
		return _arena_center()
	var rig := _boss.rig
	var point := rig.head_point()
	match of.focus:
		LobsterEntranceShot.Focus.CLAW:
			# La pinza grande es la derecha.
			point = rig.claw_point(false)
		LobsterEntranceShot.Focus.BODY:
			point = rig.center_point() + Vector3.UP * rig.body_height()
		LobsterEntranceShot.Focus.TAIL:
			point = rig.tail_point()
	# Mientras la langosta está bajo la arena (enterrada o saliendo) se mira el
	# lugar por donde va a salir, no un punto bajo tierra.
	var terrain := Terrain.find(_tree)
	if terrain != null:
		point.y = maxf(point.y, terrain.height_at(point.x, point.z))
	return point


## Los pies del primer raider del equipo (o el centro si no queda ninguno).
func _lead_raider() -> Vector3:
	for raider: Node3D in _party:
		if is_instance_valid(raider):
			return raider.global_position
	return party_center()


## El centro de la arena del jefe, a ras de suelo (o el del equipo sin arena).
func _arena_center() -> Vector3:
	var boss_arena := _arena as BossArena
	return boss_arena.portal_origin() if boss_arena != null else party_center()


## Metros a los que tiene que estar la cámara para que entre todo el equipo
## con una apertura de `shot_fov` grados.
func _party_fit(shot_fov: float) -> float:
	var center := party_center()
	var spread := 0.0
	for raider: Node3D in _party:
		if is_instance_valid(raider):
			spread = maxf(spread, raider.global_position.distance_to(center))
	return (spread + party_margin) / maxf(sin(deg_to_rad(shot_fov) * 0.5), 0.05)


## Parte (0-1) de la vista del plano `index` que el mapa deja libre, con el
## giro y la altura que tiene puestos: lo peor entre el principio y el final
## de su movimiento y entre todo lo que tiene que verse. 1 = nada se cruza.
func _free_view(index: int, space: PhysicsDirectSpaceState3D) -> float:
	var of := _shots[index]
	var marks: Array[Vector3] = []
	if of.subject == LobsterEntranceShot.Subject.BOSS or of.subject == LobsterEntranceShot.Subject.ARENA:
		marks.append(focus_point(of) + Vector3.UP * SIGHT_HEIGHT)
	else:
		for raider: Node3D in _party:
			if is_instance_valid(raider):
				for height: float in [RAIDER_FEET, RAIDER_AIM, RAIDER_ABOVE]:
					marks.append(raider.global_position + Vector3.UP * height)
	var worst := 1.0
	for progress: float in [0.0, 1.0]:
		var eye := camera_point(index, progress)
		for mark: Vector3 in marks:
			worst = minf(worst, _free_ray(mark, eye, space))
	return worst


## Parte (0-1) del camino de `from` a `to` que el mapa deja libre. Los
## personajes no cuentan.
func _free_ray(from: Vector3, to: Vector3, space: PhysicsDirectSpaceState3D) -> float:
	var length := from.distance_to(to)
	if length < 0.01:
		return 1.0
	var skip: Array[RID] = []
	for _attempt: int in 6:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				from, to, LobsterBody.WORLD_MASK, skip))
		if hit.is_empty():
			return 1.0
		if hit["collider"] is CharacterBody3D:
			skip.append(hit["rid"] as RID)
			continue
		return clampf(from.distance_to(hit["position"] as Vector3) / length, 0.0, 1.0)
	return 1.0
