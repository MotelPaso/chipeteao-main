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
		push_error("aligerar_modelo: falta la escena del personaje")
		quit(1)
		return
	var scene_path := args[0]
	var target := int(args[1]) if args.size() > 1 and args[1].is_valid_int() else DEFAULT_TARGET
	var packed := load(scene_path) as PackedScene
	var root := packed.instantiate() as Node3D if packed != null else null
	if root == null:
		push_error("aligerar_modelo: '%s' no carga como escena 3D" % scene_path)
		quit(1)
		return
	var found := root.find_children("*", "MeshInstance3D", true, false)
	if found.size() != 1:
		push_error("aligerar_modelo: se espera una sola malla y hay %d" % found.size())
		root.free()
		quit(1)
		return
	var source := found[0] as MeshInstance3D
	var light := _lighten(source.mesh, target)
	var out_path := scene_path.get_base_dir().path_join(
			scene_path.get_file().get_basename().trim_suffix("_character") + OUTPUT_SUFFIX)
	ResourceSaver.save(light, out_path)
	var saved := load(out_path) as ArrayMesh
	_rewrite_scene(scene_path, root, source, saved)
	print("aligerar_modelo: %s %d -> %d triángulos en %s" % [scene_path.get_file(),
			_triangles(source.mesh), _triangles(saved), out_path])
	root.free()
	quit()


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
## dentro del .glb respecto de la raíz.
func _rewrite_scene(scene_path: String, root: Node3D, source: MeshInstance3D,
		mesh: ArrayMesh) -> void:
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
	scene.pack(new_root)
	ResourceSaver.save(scene, scene_path)
	new_root.free()


func _triangles(mesh: Mesh) -> int:
	var total := 0
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		total += indices.size() / 3
	return total
