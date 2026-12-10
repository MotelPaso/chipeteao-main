class_name MythosEntranceFx
extends RefCounted
## Los EFECTOS del golpe de la entrada de Mythos (los usa MythosEntrance): la
## onda de fuego, la columna que lo tapa y los braseros de la arena. Nada de
## aquí hace daño ni toca a nadie. Cada efecto es una instancia propia colgada
## de la entrada: no sale del pool, porque lo del pool cuelga de la arena y la
## arena está congelada durante la calma.


## Una onda de fuego que no daña, desde `center`, con los valores de `entrance`.
static func send_wave(entrance: MythosEntrance, center: Vector3) -> void:
	var node := _spawn(entrance, entrance.wave_scene)
	var wave := node as FireWave
	if wave != null:
		wave.open(center, entrance.wave_start_radius, entrance.wave_radius,
				entrance.wave_speed, 0.0, 0.0, 0.0, null)
	elif node != null:
		node.queue_free()


## La columna de fuego en `center`: dura `life` segundos; no quema ni se mueve.
static func raise_pillar(entrance: MythosEntrance, center: Vector3, life: float) -> void:
	var node := _spawn(entrance, entrance.pillar_scene)
	var pillar := node as FireTornado
	if pillar != null:
		pillar.start(center, entrance.pillar_radius, entrance.pillar_form_seconds,
				maxf(life, 0.1), 0.0, 0.0, false)
	elif node != null:
		node.queue_free()


## Cada brasero de la arena se enciende cuando la onda que sale de `center`
## (desde `start_radius` metros, a `speed` m/s) llega a él.
static func light_braziers(tree: SceneTree, center: Vector3, start_radius: float,
		speed: float) -> void:
	for node: Node in tree.get_nodes_in_group(TempleBrazier.GROUP):
		var brazier := node as Node3D
		if brazier == null or not brazier.has_method(&"ignite"):
			continue
		var distance := brazier.global_position.distance_to(center) - start_radius
		brazier.call(&"ignite", maxf(distance, 0.0) / maxf(speed, 0.1))


## Enciende ya todos los braseros de la arena (la cinemática se saltó).
static func light_braziers_now(tree: SceneTree) -> void:
	for node: Node in tree.get_nodes_in_group(TempleBrazier.GROUP):
		if node.has_method(&"light_now"):
			node.call(&"light_now")


static func _spawn(entrance: MythosEntrance, scene: PackedScene) -> Node:
	if scene == null:
		return null
	var node := scene.instantiate()
	entrance.add_child(node)
	return node
