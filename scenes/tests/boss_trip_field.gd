class_name BossTripField
extends RefCounted
## Lo que BossTripProbe mide del CAMPO durante la pelea de un viaje sin
## vuelta: dónde anda el jefe de etapa respecto del claro y de lo sólido, y
## dónde caen los círculos a salvo de cada Amanecer. Solo observa.
## Imprime:
##   Probe trip field: al morir el jefe (report): lo más lejos que estuvo del
##                     centro del claro, el tiempo más largo seguido fuera de
##                     él y los frames con su cuerpo dentro de algo sólido del
##                     mundo que no sea el suelo (una cobertura, la pirámide)
##   Probe trip field detail: los primeros frames con el cuerpo dentro de
##                     algo sólido: dónde, en qué andaba y con qué choca
##   Probe trip dawn:  cada Amanecer: cuántos de sus círculos cayeron fuera del
##                     suelo pisable y cuántos pisan una cobertura

## Capa de colisión del mundo.
const WORLD_LAYER: int = 1
## Frames con el cuerpo dentro de algo sólido que se cuentan con detalle.
const DETAIL_LIMIT: int = 3

var _tree: SceneTree = null
var _max_distance: float = 0.0
var _outside_run: float = 0.0
var _outside_longest: float = 0.0
var _inside_solid_frames: int = 0
var _on: bool = false
var _dawn_seen: Dictionary[int, bool] = {}


func _init(tree: SceneTree) -> void:
	_tree = tree


## Un viaje nuevo: nada medido todavía.
func reset() -> void:
	_on = false
	_dawn_seen.clear()


## Un frame de física con el equipo en la arena del jefe.
func tick(delta: float) -> void:
	var boss := _boss()
	var field := _tree.get_first_node_in_group(&"arena_bounds") as BossField
	var fighting := boss != null and field != null \
			and String(boss.call(&"fight_state")) in ["flight", "move", "ashes"]
	if fighting and not _on:
		_on = true
		_max_distance = 0.0
		_outside_run = 0.0
		_outside_longest = 0.0
		_inside_solid_frames = 0
	if not fighting:
		return
	var at := Vector2(boss.global_position.x, boss.global_position.z)
	var distance := at.distance_to(Vector2(field.global_position.x, field.global_position.z))
	_max_distance = maxf(_max_distance, distance)
	if distance > field.clearing_radius:
		_outside_run += delta
		_outside_longest = maxf(_outside_longest, _outside_run)
	else:
		_outside_run = 0.0
	var solid := _solid_under(boss)
	if solid != null:
		_inside_solid_frames += 1
		if _inside_solid_frames <= DETAIL_LIMIT:
			var move := boss.get(&"_move") as Node
			print("Probe trip field detail: inside=%s at=(%.1f,%.1f,%.1f) state=%s move=%s" % [
					solid.name, boss.global_position.x, boss.global_position.y,
					boss.global_position.z, boss.call(&"fight_state"),
					move.name if move != null else "none"])
	_watch_dawn(field)


## El jefe murió: la línea del campo de esta pelea.
func report() -> void:
	if not _on:
		return
	_on = false
	var field := _tree.get_first_node_in_group(&"arena_bounds") as BossField
	print(("Probe trip field: max_distance=%.1fm clearing=%.1fm outside_longest=%.1fs"
			+ " inside_solid=%d") % [_max_distance,
			field.clearing_radius if field != null else -1.0, _outside_longest,
			_inside_solid_frames])


## Lo sólido del mundo (que no sea el suelo) donde está el cuerpo del jefe (su
## centro, a un metro del suelo), o null. Los raiders también están en la capa
## del mundo y el jefe les pasa por encima: no cuentan.
func _solid_under(boss: Node3D) -> Node:
	var params := PhysicsPointQueryParameters3D.new()
	params.position = boss.global_position + Vector3.UP
	params.collision_mask = WORLD_LAYER
	var skip: Array[RID] = []
	var terrain := Terrain.find(_tree)
	if terrain != null:
		skip.append(terrain.get_rid())
	for group: StringName in [&"player", &"downed_players"]:
		for node: Node in _tree.get_nodes_in_group(group):
			if node is CollisionObject3D:
				skip.append((node as CollisionObject3D).get_rid())
	params.exclude = skip
	var hits := boss.get_world_3d().direct_space_state.intersect_point(params, 1)
	return hits[0].get("collider") as Node if not hits.is_empty() else null


## Los círculos a salvo de un Amanecer nuevo: el centro sobre suelo pisable y
## el círculo entero fuera de toda cobertura.
func _watch_dawn(field: BossField) -> void:
	var fresh: Array[SafeCircle] = []
	for node: Node in _tree.get_nodes_in_group(SafeCircle.GROUP):
		var circle := node as SafeCircle
		if circle != null and not _dawn_seen.has(circle.get_instance_id()):
			fresh.append(circle)
	if fresh.is_empty():
		return
	var unwalkable := 0
	var overlapping := 0
	for circle: SafeCircle in fresh:
		_dawn_seen[circle.get_instance_id()] = true
		var xz := Vector2(circle.global_position.x, circle.global_position.z)
		if not field.is_walkable(xz):
			unwalkable += 1
		if field.cover_distance(xz) < float(circle.get("_radius")):
			overlapping += 1
	print("Probe trip dawn: circles=%d off_walkable=%d over_cover=%d at %.1fs" % [
			fresh.size(), unwalkable, overlapping, RunState.stage_time])


func _boss() -> Node3D:
	var boss := _tree.get_first_node_in_group(BossSchedule.STAGE_BOSS_GROUP) as Node3D
	if boss == null or not is_instance_valid(boss) or not boss.is_inside_tree() \
			or not boss.has_method(&"fight_state"):
		return null
	return boss
