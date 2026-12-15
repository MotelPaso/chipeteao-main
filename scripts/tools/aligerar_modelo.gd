extends SceneTree
## Herramienta de una sola vez (no corre en el juego): aligera el cuerpo de un
## raider hecho con demasiados triángulos (los modelos generados por IA traen
## cientos de miles). Toma la escena de personaje que nombra model_scene en
## CharacterCatalog, simplifica su malla con el mismo simplificador de la
## importación de Godot hasta el primer nivel que baja del objetivo, la guarda
## en <carpeta>/<nombre>_ligero.res (con sus propios niveles de detalle para
## la distancia) y reescribe la escena para que use esa malla en vez del
## .glb, con la misma transformación y el mismo material. El .glb original
## queda en la carpeta: es el arte fuente, por si hay que repetirlo.
##
## Solo sirve para un cuerpo estático de una malla: la escena reescrita es la
## raíz más esa malla. Si la raíz tiene un script o la escena trae un
## esqueleto (Skeleton3D) o animaciones (AnimationPlayer o AnimationTree), se
## perderían, así que la herramienta se niega con un error y no toca nada. Un
## cuerpo animado se aligera en el programa 3D antes de exportarlo.
##
## Córrelo desde la raíz del proyecto y luego reimporta:
##   godot --headless --path . -s res://scripts/tools/aligerar_modelo.gd -- <escena> [triángulos]
##   godot --headless --import
## No usa autoloads ni class_name del proyecto: es una herramienta suelta.

## Triángulos a los que bajar si no se dice otra cosa (Madara, el raider más
## detallado que no viene de IA, tiene unos 53 000).
const DEFAULT_TARGET: int = 50000
## Ángulos (grados) con que el simplificador funde y separa normales.
const NORMAL_MERGE_ANGLE: float = 60.0
const NORMAL_SPLIT_ANGLE: float = 25.0
## Sufijo del archivo de la malla aligerada.
const OUTPUT_SUFFIX: String = "_ligero.res"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_finish("missing the character scene (usage: -- <scene> [triangles])")
		return
	var scene_path := args[0]
	var target := int(args[1]) if args.size() > 1 and args[1].is_valid_int() else DEFAULT_TARGET
	var packed := load(scene_path) as PackedScene
	var root: Node = packed.instantiate() if packed != null else null
	var error := "'%s' does not load as a 3D scene" % scene_path
	if root is Node3D:
		error = _lighten_scene(scene_path, root as Node3D, target)
	if root != null:
		root.free()
	_finish(error)


## Cierra la herramienta: sin error, con éxito; con uno, lo avisa y sale con código 1.
func _finish(error: String) -> void:
	if error.is_empty():
		quit()
		return
	push_error("aligerar_modelo: " + error)
	quit(1)


## Aligera la malla de la escena y la reescribe. Devuelve "" si salió bien, o
## qué falló; la escena solo se reescribe con la malla nueva ya guardada.
func _lighten_scene(scene_path: String, root: Node3D, target: int) -> String:
	var problem := _unsupported(root)
	if not problem.is_empty():
		return "%s %s. Nothing was changed." % [scene_path, problem]
	var source := root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var out_path := scene_path.get_base_dir().path_join(
			scene_path.get_file().get_basename().trim_suffix("_character") + OUTPUT_SUFFIX)
	var status := ResourceSaver.save(_lighten(source.mesh, target), out_path)
	# Solo con el guardado bien se lee el archivo: si falló, ahí puede haber
	# una malla vieja de otra corrida.
	var saved := load(out_path) as ArrayMesh if status == OK else null
	if saved == null:
		return "cannot save the lighter mesh to %s (error %d). Nothing was changed." % [
				out_path, status]
	status = _rewrite_scene(scene_path, root, source, saved)
	if status != OK:
		return "saved %s but cannot rewrite %s (error %d); the scene is unchanged." % [
				out_path, scene_path, status]
	print("aligerar_modelo: %s %d -> %d triangles in %s" % [scene_path.get_file(),
			_triangles(source.mesh), _triangles(saved), out_path])
	return ""


## Por qué la escena no se puede aligerar (en inglés, para el error), o "" si
## es un cuerpo estático de una sola malla: un script en la raíz, un esqueleto
## o animaciones se perderían, y la herramienta aligera exactamente una malla.
func _unsupported(root: Node3D) -> String:
	const DROPPED := "which the rewritten scene (a bare root plus one mesh) would drop"
	var root_script := root.get_script() as Script
	if root_script != null:
		return "has a script on its root (%s), %s" % [root_script.resource_path, DROPPED]
	# AnimationMixer cubre AnimationPlayer y AnimationTree.
	for kind: String in ["Skeleton3D", "AnimationMixer"]:
		var found := root.find_children("*", kind, true, false)
		if not found.is_empty():
			return "has a %s ('%s'), %s" % [found[0].get_class(), found[0].name, DROPPED]
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if meshes.size() != 1:
		return "has %d meshes and the tool lightens a scene with exactly one" % meshes.size()
	if (meshes[0] as MeshInstance3D).mesh == null:
		return "has a MeshInstance3D ('%s') without a mesh" % meshes[0].name
	return ""


## La malla de `mesh` en el primer nivel de detalle con a lo más `target`
## triángulos, sin los vértices que ese nivel ya no usa, y con niveles de
## detalle propios para la distancia.
func _lighten(mesh: Mesh, target: int) -> ArrayMesh:
	var full := ImporterMesh.new()
	for surface in mesh.get_surface_count():
		full.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(surface), [], {},
				mesh.surface_get_material(surface))
	full.generate_lods(NORMAL_MERGE_ANGLE, NORMAL_SPLIT_ANGLE, [])
	var light := ImporterMesh.new()
	var share := float(target) / float(maxi(_triangles(mesh), 1))
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var wanted := int(indices.size() * share)
		for lod in full.get_surface_lod_count(surface):
			var lod_indices := full.get_surface_lod_indices(surface, lod)
			indices = lod_indices
			if lod_indices.size() <= wanted:
				break
		light.add_surface(Mesh.PRIMITIVE_TRIANGLES, _compact(arrays, indices), [], {},
				mesh.surface_get_material(surface))
	light.generate_lods(NORMAL_MERGE_ANGLE, NORMAL_SPLIT_ANGLE, [])
	return light.get_mesh()


## Las mismas listas de `arrays`, solo con los vértices que usa `indices`
## (renumerados en orden de aparición).
func _compact(arrays: Array, indices: PackedInt32Array) -> Array:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var remap := PackedInt32Array()
	remap.resize(vertices.size())
	remap.fill(-1)
	var order := PackedInt32Array()
	var new_indices := PackedInt32Array()
	new_indices.resize(indices.size())
	for i in indices.size():
		var old := indices[i]
		if remap[old] < 0:
			remap[old] = order.size()
			order.append(old)
		new_indices[i] = remap[old]
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	for kind in Mesh.ARRAY_MAX:
		if kind == Mesh.ARRAY_INDEX or arrays[kind] == null:
			continue
		result[kind] = _gather(arrays[kind], vertices.size(), order)
	result[Mesh.ARRAY_INDEX] = new_indices
	return result


## Los elementos de `data` (con data.size() / count componentes por vértice)
## de los vértices de `order`, en ese orden.
func _gather(data: Variant, count: int, order: PackedInt32Array) -> Variant:
	var width: int = data.size() / count
	var out: Variant = data.duplicate()
	out.resize(order.size() * width)
	for i in order.size():
		for k in width:
			out[i * width + k] = data[order[i] * width + k]
	return out


## Reescribe la escena del personaje: la raíz de siempre y un MeshInstance3D
## «Model» con la malla aligerada, en la transformación que la malla tenía
## dentro del .glb respecto de la raíz. Devuelve el error de empaquetarla o
## guardarla (OK si salió bien).
func _rewrite_scene(scene_path: String, root: Node3D, source: MeshInstance3D,
		mesh: ArrayMesh) -> Error:
	var offset := source.transform
	var node := source.get_parent()
	while node != root and node != null:
		offset = (node as Node3D).transform * offset
		node = node.get_parent()
	var new_root := Node3D.new()
	new_root.name = root.name
	new_root.transform = root.transform
	var model := MeshInstance3D.new()
	model.name = "Model"
	model.mesh = mesh
	model.transform = offset
	model.cast_shadow = source.cast_shadow
	new_root.add_child(model)
	model.owner = new_root
	var scene := PackedScene.new()
	var status := scene.pack(new_root)
	if status == OK:
		status = ResourceSaver.save(scene, scene_path)
	new_root.free()
	return status


func _triangles(mesh: Mesh) -> int:
	var total := 0
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		total += indices.size() / 3
	return total
