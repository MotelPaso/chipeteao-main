class_name EnemyFarTick
extends RefCounted
## Ritmo lejano de la horda: un enemigo más lejos que su far_tick_distance de
## todo raider y fuera de toda cámara corre su tick de física (IA, separación
## y move_and_slide) solo uno de cada far_tick_stride ticks, con el tiempo
## acumulado. Se mueve igual de rápido y sus relojes avanzan igual; solo que
## en pasos más largos, y nadie lo ve. Cada cuerpo puede negarse tick a tick
## con EnemyBase._far_tick_allowed(): los jefes siempre, el Escupesol
## mientras apunta o dispara (su línea llega al raider, que está en
## pantalla). En una partida que se mueve, la mayor parte de la horda va
## lejos y detrás de la cámara, y esto le quita casi la mitad de su costo de
## CPU.
##
## Las cámaras son las que dibujan el mundo: la del viewport raíz y la de
## cada vista de pantalla dividida (grupo Settings.WORLD_VIEW_GROUP). Se
## juntan una vez por tick. Sin ventana (soaks) las cámaras existen igual y
## la prueba es la misma: is_position_in_frustum es pura geometría.

static var _cameras: Array[Camera3D] = []
static var _cameras_frame: int = -1


## True si `body` se salta este tick. `distance` es su distancia plana al
## raider más cercano en el tick anterior.
static func skips(body: EnemyBase, distance: float, stride: int) -> bool:
	if stride <= 1 or distance <= body.far_tick_distance:
		return false
	# Turnos repartidos por instancia: cada tick corre una parte de los lejanos.
	if (Engine.get_physics_frames() + body.get_instance_id()) % stride == 0:
		return false
	return not _seen(body.get_tree(), body.aim_point())


## True si `at` cae dentro de lo que dibuja alguna cámara del juego.
static func _seen(tree: SceneTree, at: Vector3) -> bool:
	var frame := Engine.get_physics_frames()
	if frame != _cameras_frame:
		_cameras_frame = frame
		_collect_cameras(tree)
	for camera: Camera3D in _cameras:
		if is_instance_valid(camera) and camera.is_position_in_frustum(at):
			return true
	return false


static func _collect_cameras(tree: SceneTree) -> void:
	_cameras.clear()
	var main := tree.root.get_camera_3d()
	if main != null:
		_cameras.append(main)
	for node: Node in tree.get_nodes_in_group(Settings.WORLD_VIEW_GROUP):
		var view := node as Viewport
		if view == null:
			continue
		var camera := view.get_camera_3d()
		if camera != null and not _cameras.has(camera):
			_cameras.append(camera)
