extends RefCounted
## Ablaciones del benchmark de rendimiento: con BONK_BENCH_ABLATE=a,b,c apaga
## esas piezas de la partida al empezar a medir (y en todo lo que nazca
## después) para leer cuánto cuesta cada una. Solo sirve para medir: nada de
## esto es una opción del juego.
##   enemy_shadows  los enemigos no proyectan sombra
##   enemy_outline  los enemigos pierden el borde negro (Outline)
##   enemy_anim     los esqueletos de los enemigos dejan de animar
##   enemy_hide     los enemigos no se dibujan
##   sun_shadows    el sol no proyecta sombras
##   sun_2splits    sombras del sol en 2 cortes y a 50 m
##   msaa           sin MSAA en ninguna vista
##   lights         sin luces omni ni focos
##   fog            sin niebla
##   freeze         congela la partida entera (process_mode DISABLED en la
##                  raíz de la partida): queda solo el costo de dibujarla

var _tree: SceneTree = null
var _what: PackedStringArray = PackedStringArray()


func _init(tree: SceneTree, what: String) -> void:
	_tree = tree
	for part in what.split(",", false):
		_what.append(part.strip_edges())


func has_any() -> bool:
	return not _what.is_empty()


## Aplica todo lo pedido a lo que ya existe y queda atento a lo que nazca.
func apply_all() -> void:
	if not has_any():
		return
	print("BenchAblation: %s" % ",".join(_what))
	for node in _tree.root.find_children("*", "", true, false):
		_apply(node)
	if _what.has("enemy_outline"):
		for material: Material in Outline._copies.values():
			if is_instance_valid(material):
				material.next_pass = null
	if _what.has("freeze"):
		for root in _tree.get_nodes_in_group(&"run_root"):
			root.process_mode = Node.PROCESS_MODE_DISABLED
	_tree.node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	_apply.call_deferred(node)


func _apply(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node is Viewport and _what.has("msaa"):
		(node as Viewport).msaa_3d = Viewport.MSAA_DISABLED
	if node is DirectionalLight3D:
		var sun := node as DirectionalLight3D
		if _what.has("sun_shadows"):
			sun.shadow_enabled = false
		if _what.has("sun_2splits"):
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 50.0
	elif node is Light3D and _what.has("lights"):
		(node as Light3D).visible = false
	if node is WorldEnvironment and _what.has("fog"):
		var env := (node as WorldEnvironment).environment
		if env != null:
			env.fog_enabled = false
	if not _under_enemy(node):
		return
	if node is GeometryInstance3D:
		if _what.has("enemy_shadows"):
			(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _what.has("enemy_hide"):
			(node as GeometryInstance3D).visible = false
		if _what.has("enemy_outline") and node is MeshInstance3D:
			var mesh := node as MeshInstance3D
			for surface in mesh.get_surface_override_material_count():
				var material := mesh.get_surface_override_material(surface)
				if material != null and material.next_pass == Outline.OUTLINE_MATERIAL:
					material.next_pass = null
	if _what.has("enemy_anim"):
		# Los cuerpos con reloj de poses (ZombieRig, DuendeLanzadardosRig) salen
		# de él con stop_animating(): si no, el reloj los sigue avanzando.
		if node.has_method(&"stop_animating"):
			node.call(&"stop_animating")
		if node is AnimationMixer:
			(node as AnimationMixer).callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


func _under_enemy(node: Node) -> bool:
	var at := node
	while at != null:
		if at.is_in_group(&"enemies"):
			return true
		at = at.get_parent()
	return false
