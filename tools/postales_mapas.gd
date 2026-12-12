extends Node
## Herramienta de una sola vez (no corre en el juego): saca la «postal» de
## cada mapa para la Colección, assets/ui/maps/<id>.png a 1600x900. Arma cada
## arena como el fondo del menú (sin enemigos, altares, cofres ni sonido),
## pone una cámara alta en el punto de SHOTS, aclara la niebla para que se
## vea lo característico del mapa y guarda la foto.
##
## Uso (con ventana: en headless no se dibuja nada):
##   godot --path . res://tools/PostalesMapas.tscn
## Con POSTALES_PRUEBA=<carpeta> no escribe las postales: guarda en esa
## carpeta cuatro vistas de prueba por mapa (norte, este, sur, oeste) para
## elegir el encuadre de SHOTS.
## Después de sacarlas, activa mipmaps en el .import de cada PNG.

## Tamaño de cada postal, en píxeles.
const SIZE := Vector2i(1600, 900)
## Carpeta de las postales (%s = id de MapCatalog).
const OUT_FORMAT := "res://assets/ui/maps/%s.png"
## Hijos de la arena que la postal no usa (los mismos del fondo del menú).
const STRIPPED_NODES: Array[String] = [
	"EnemySpawner", "Interactables", "AmbientBed", "Perimeter",
]
## Frames entre armar la arena y sacar la foto: el relieve, el scatter y el
## borde del bosque terminan de armarse y las sombras se asientan.
const SETTLE_FRAMES := 90
## Cuánto se aclara la niebla de la arena (1 = igual que en la partida).
const FOG_SCALE := 0.12

## Edita aquí: encuadre de cada mapa. `from` y `look` en metros (la altura se
## suma al suelo bajo cada punto), `fov` en grados.
const SHOTS: Dictionary[String, Dictionary] = {
	"hollow_woods": {"from": Vector3(0.0, 16.0, -70.0), "look": Vector3(0.0, 2.0, 0.0), "fov": 55.0},
	"ash_dunes": {"from": Vector3(-70.0, 16.0, 0.0), "look": Vector3(0.0, 2.0, 0.0), "fov": 55.0},
	"gloomfen": {"from": Vector3(70.0, 16.0, 0.0), "look": Vector3(0.0, 2.0, 0.0), "fov": 55.0},
}
## Vistas de prueba: distancia horizontal y altura de la cámara.
const PROBE_DISTANCE := 70.0
const PROBE_HEIGHT := 16.0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var probe_dir := OS.get_environment("POSTALES_PRUEBA")
	for row: Dictionary in MapCatalog.MAP_LIBRARY:
		var id := String(row.id)
		var arena := _build(String(row.scene_path))
		if arena == null:
			push_warning("Postales: cannot build '%s'" % id)
			continue
		var view := _make_view(arena)
		for i: int in SETTLE_FRAMES:
			await get_tree().process_frame
		if probe_dir.is_empty():
			var shot: Dictionary = SHOTS.get(id, SHOTS.hollow_woods)
			await _shoot(view, shot.from, shot.look, float(shot.fov), OUT_FORMAT % id)
		else:
			for k: int in 4:
				var angle := TAU * float(k) / 4.0
				var from := Vector3(sin(angle), 0.0, cos(angle)) * PROBE_DISTANCE
				from.y = PROBE_HEIGHT
				await _shoot(view, from, Vector3(0.0, 2.0, 0.0), 55.0,
						probe_dir.path_join("%s_%d.png" % [id, k]))
		view.queue_free()
		arena.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	print("Postales: done")
	get_tree().quit()


func _build(scene_path: String) -> Node3D:
	var packed := load(scene_path) as PackedScene
	var arena := packed.instantiate() as Node3D if packed != null else null
	if arena == null:
		return null
	for node_name: String in STRIPPED_NODES:
		var node := arena.get_node_or_null(node_name)
		if node != null:
			arena.remove_child(node)
			node.free()
	add_child(arena)
	return arena


func _make_view(arena: Node3D) -> SubViewport:
	var view := SubViewport.new()
	view.size = SIZE
	view.msaa_3d = Viewport.MSAA_8X
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.far = 1200.0
	camera.environment = _soft_fog(arena)
	view.add_child(camera)
	add_child(view)
	camera.make_current()
	return view


func _shoot(view: SubViewport, from: Vector3, look: Vector3, fov: float,
		path: String) -> void:
	var camera := view.get_node("Camera") as Camera3D
	var terrain := Terrain.find(get_tree())
	var ground_from := terrain.height_at(from.x, from.z) if terrain != null else 0.0
	var ground_look := terrain.height_at(look.x, look.z) if terrain != null else 0.0
	camera.fov = fov
	camera.look_at_from_position(from + Vector3.UP * ground_from,
			look + Vector3.UP * ground_look)
	for i: int in 6:
		await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	if image == null or image.save_png(path) != OK:
		push_warning("Postales: cannot write '%s'" % path)
	else:
		print("Postales: wrote %s" % path)


## Copia del Environment de la arena con la niebla más suave, puesta solo en
## la cámara de la postal.
func _soft_fog(arena: Node3D) -> Environment:
	for node: Node in arena.find_children("*", "WorldEnvironment", true, false):
		var source := (node as WorldEnvironment).environment
		if source == null:
			return null
		var copy := source.duplicate() as Environment
		copy.fog_density *= FOG_SCALE
		copy.volumetric_fog_density *= FOG_SCALE
		return copy
	return null
