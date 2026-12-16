class_name MythosArrivalStage
extends RefCounted
## DÓNDE pasa la llegada de Mythos (la usa MythosCinematic): alrededor de qué
## gira el anillo de fuego, dónde golpea y por dónde vuela la cámara que trae
## al equipo. Sin percha (el bosque) todo pasa donde Mythos aparece, como
## siempre. Con la percha de una arena (BossArena.perch_path: el ídolo del
## Templo del sol) el anillo gira alrededor del centro de la arena, golpea la
## percha, planea hasta donde pelea y la cámara del cometa vuela por el camino
## de llegada de la arena (BossArena.arrival_flight_path).

## Donde golpea (INF: donde aparece), el centro del anillo y el camino de la cámara.
var perch: Vector3 = Vector3.INF
var center: Vector3 = Vector3.ZERO
var flight: Path3D = null


## Lo que `arena` dice de la llegada: su percha, su centro y su camino. Una
## arena sin percha da la llegada de siempre.
static func of_arena(arena: BossArena) -> MythosArrivalStage:
	var stage := MythosArrivalStage.new()
	if arena == null or not arena.has_perch():
		return stage
	stage.perch = arena.perch_point()
	stage.center = arena.global_position
	stage.flight = arena.arrival_flight()
	return stage


## Donde golpea `boss` (lo que arde primero): la percha, o donde aparece.
func landing(boss: Node3D) -> Vector3:
	return perch if perch.is_finite() else boss.global_position


## Fija el acto de la llegada en `camera` y `entrance` para `boss`, con una
## calma de `seconds`. Devuelve hacia dónde queda el plano héroe (hacia ahí
## mira Mythos cuando sale de la columna).
func stage(boss: Mythos, camera: MythosCinematicCamera, entrance: MythosEntrance,
		seconds: float) -> Vector3:
	var boss_point := boss.global_position
	var ring_center := center if perch.is_finite() else boss_point
	var toward := party_offset(boss.get_tree(), ring_center)
	var away := toward.normalized() if toward.length_squared() > 0.01 else Vector3.BACK
	var radius := entrance.ring_radius_for(toward.length())
	camera.set_stage(perch, boss_point, flight, entrance.glide_fraction)
	camera.frame(ring_center, away, radius, entrance.impact_fraction, seconds)
	entrance.begin(boss, ring_center, camera.side(), radius, seconds, perch)
	camera.set_flyby_spot(entrance.path_point(camera.flyby_from + camera.flyby_lead))
	return camera.hero_side()


## Desde `point` hasta el centro de la party (vivos y caídos), a ras de suelo.
static func party_offset(tree: SceneTree, point: Vector3) -> Vector3:
	var centroid := Vector3.ZERO
	var count := 0
	for group: StringName in [&"player", &"downed_players"]:
		for node: Node in tree.get_nodes_in_group(group):
			var body := node as Node3D
			if body != null:
				centroid += body.global_position
				count += 1
	var toward := (centroid / float(maxi(count, 1))) - point
	toward.y = 0.0
	return toward
