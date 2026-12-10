extends RefCounted
## La HIGUERA ESTRANGULADORA de JungleTree (species = FIG): varios troncos
## que suben desde un anillo ancho, se tuercen y se funden arriba en uno solo,
## con huecos entre ellos y puentes de madera que los unen; ramas largas casi
## horizontales; una copa ancha y chata, más baja que la de una ceiba; raíces
## aéreas que bajan de las ramas hasta el suelo y barbas de musgo colgando.
## Ninguna escena usa este script: los tamaños y los colores son los exports
## del árbol (grupo «Higuera», corteza, musgo y verdes de la copa).

const JungleParts := preload("res://scripts/world/boss_arenas/sun_temple/jungle_parts.gd")
const TreeDressing := preload("res://scripts/world/boss_arenas/sun_temple/jungle/tree_dressing.gd")

# --- edita aquí ---------------------------------------------------------------------
## Lados de cada tronco, de cada rama, de cada rama chica y de cada raíz aérea.
const TRUNK_SIDES: int = 6
const BRANCH_SIDES: int = 6
const TWIG_SIDES: int = 4
const ROOT_SIDES: int = 4
## Puntos a lo largo de cada tronco, del pie a donde se funden.
const TRUNK_STEPS: int = 6
## Dónde se funden los troncos, en fracciones del alto de la higuera.
const FUSE_AT: float = 0.6
## Cuánto se tuercen los troncos al subir, en radianes.
const TWIST: float = 0.7
## Radio del anillo de troncos al pie, en radios de tronco (trunk_radius).
const SPLAY: float = 1.15
## Puentes de madera entre troncos vecinos, por cada par.
const BRIDGES: int = 2
## Metros que los troncos y las raíces se hunden bajo el suelo.
const SINK: float = 0.6
## Grosor de la copa, en fracciones de su radio.
const CROWN_THICK: float = 0.3
## Bultos de la capa de abajo de la copa, en sombra.
const UNDER_LAYER: int = 5
## Hebras de cada barba de musgo.
const BEARD_STRANDS: int = 3
# ------------------------------------------------------------------------------------


## Arma la higuera de `tree` en `mesh`. Llena `limbs` con la línea de cada
## rama (de ahí cuelgan lianas y raíces) y devuelve las anclas para lianas,
## bajo la punta de cada rama, en el espacio del árbol.
static func build(tree: JungleTree, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		terrain: Terrain, limbs: Array[PackedVector3Array]) -> PackedVector3Array:
	var top := tree.height * tree.fig_height_share
	var spread := tree.canopy_spread * 0.5 * tree.fig_spread_scale
	var fuse := top * FUSE_AT
	var turn := rng.randf() * TAU
	_trunks(tree, mesh, rng, terrain, fuse, turn)
	var tips := _branches(tree, mesh, rng, limbs, fuse, top, spread, turn)
	_crown(tree, mesh, rng, tips, fuse, top, spread)
	_aerial_roots(tree, mesh, rng, terrain, limbs)
	_beards(tree, mesh, rng, limbs)
	TreeDressing.vines(tree, mesh, rng, terrain, limbs)
	TreeDressing.epiphytes(tree, mesh, rng, limbs, fuse, Vector3.ZERO,
			tree.trunk_radius * SPLAY * 0.8)
	var anchors := PackedVector3Array()
	for tip: Vector3 in tips:
		anchors.append(tip + Vector3.DOWN * 0.6)
	return anchors


## Los troncos: suben desde un anillo ancho, se tuercen y se juntan en `fuse`,
## donde un tramo corto y grueso los funde. Entre vecinos hay puentes.
static func _trunks(tree: JungleTree, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		terrain: Terrain, fuse: float, turn: float) -> void:
	var count := tree.fig_trunk_count
	var splay := tree.trunk_radius * SPLAY
	var lines: Array[PackedVector3Array] = []
	var girths := PackedFloat32Array()
	for trunk in count:
		var angle := turn + TAU * (float(trunk) + rng.randf_range(-0.15, 0.15)) / float(count)
		var girth := tree.trunk_radius * rng.randf_range(0.3, 0.4)
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for step in TRUNK_STEPS:
			var u := float(step) / float(TRUNK_STEPS - 1)
			var around := angle + TWIST * u
			var reach := lerpf(splay, splay * 0.3, pow(u, 0.8))
			var point := Vector3(cos(around) * reach, 0.0, sin(around) * reach)
			var ground := JungleParts.ground_y(tree, terrain, point)
			point.y = ground - SINK if step == 0 else lerpf(ground, fuse, u)
			path.append(point)
			radii.append(girth * (1.7 if step == 0 else lerpf(1.25, 0.85, u)))
		JungleParts.tube(mesh, rng, path, radii, TRUNK_SIDES, tree.bark_color,
				tree.moss_color, tree.moss_amount * 0.5)
		lines.append(path)
		girths.append(girth)
	var core := tree.trunk_radius * 0.75
	JungleParts.tube(mesh, rng, PackedVector3Array([Vector3.UP * (fuse - core),
			Vector3.UP * (fuse + core * 1.6)]), PackedFloat32Array([core, core * 0.8]),
			TRUNK_SIDES + 2, tree.bark_color)
	for trunk in count:
		var other := (trunk + 1) % count
		for _bridge in BRIDGES:
			var low := _on_line(lines[trunk], rng.randf_range(0.15, 0.75))
			var high := _on_line(lines[other], rng.randf_range(0.15, 0.75))
			var thick := minf(girths[trunk], girths[other]) * rng.randf_range(0.35, 0.55)
			JungleParts.tube(mesh, rng, PackedVector3Array([low, high]),
					PackedFloat32Array([thick, thick]), 5, tree.bark_color)


## Las ramas: salen de donde se funden los troncos casi horizontales, largas,
## y la mitad echa una rama chica. Devuelve dónde termina cada una.
static func _branches(tree: JungleTree, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		limbs: Array[PackedVector3Array], fuse: float, top: float, spread: float,
		turn: float) -> PackedVector3Array:
	var tips := PackedVector3Array()
	var count := tree.branch_count + 2
	var ceiling := top - spread * CROWN_THICK * 0.6
	for branch in count:
		var angle := turn + TAU * (float(branch) + 0.5 + rng.randf_range(-0.2, 0.2)) / float(count)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var start := Vector3.UP * (fuse + rng.randf_range(0.0, 1.5))
		var reach := spread * rng.randf_range(0.7, 0.95)
		var bend := start + (out + Vector3.UP * rng.randf_range(0.25, 0.45)).normalized() \
				* reach * 0.5
		var tip := bend + (out + Vector3.UP * 0.12).normalized() * reach * 0.5
		tip.y = minf(tip.y, ceiling)
		var girth := tree.trunk_radius * rng.randf_range(0.26, 0.34)
		var limb := PackedVector3Array([start, bend, tip])
		JungleParts.tube(mesh, rng, limb, PackedFloat32Array([girth, girth * 0.7, girth * 0.4]),
				BRANCH_SIDES, tree.bark_color, tree.moss_color, tree.moss_amount * 0.3)
		limbs.append(limb)
		tips.append(tip)
		if rng.randf() < 0.5:
			var fork := out.rotated(Vector3.UP, rng.randf_range(0.5, 0.8)
					* (1.0 if rng.randf() < 0.5 else -1.0))
			var twig := bend + (fork + Vector3.UP * 0.2).normalized() * reach * 0.45
			twig.y = minf(twig.y, ceiling)
			var sprig := PackedVector3Array([bend, twig])
			JungleParts.tube(mesh, rng, sprig, PackedFloat32Array([girth * 0.5, girth * 0.3]),
					TWIG_SIDES, tree.bark_color)
			limbs.append(sprig)
			tips.append(twig)
	return tips


## La copa ancha y chata: una masa baja sobre la fusión, un lóbulo aplastado
## con un satélite en la punta de cada rama y una capa de abajo en sombra.
static func _crown(tree: JungleTree, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		tips: PackedVector3Array, fuse: float, top: float, spread: float) -> void:
	var thick := spread * CROWN_THICK
	mesh.blob(Vector3.UP * (top - thick * 0.5), Vector3(spread * 0.55, thick * 0.5, spread * 0.55),
			tree.leaf_mid_color, 12, 4, 0.16)
	for tip: Vector3 in tips:
		var lobe := spread * rng.randf_range(0.32, 0.42)
		mesh.blob(tip + Vector3.UP * lobe * 0.15, Vector3(lobe, lobe * 0.3, lobe),
				_tone(tree, rng), 10, 4, 0.18)
		var around := rng.randf() * TAU
		var size := lobe * rng.randf_range(0.5, 0.65)
		mesh.blob(tip + Vector3(cos(around), 0.0, sin(around)) * lobe * 0.7
				+ Vector3.UP * lobe * 0.25, Vector3(size, size * 0.4, size),
				tree.leaf_bright_color, 8, 3, 0.2)
	for under in UNDER_LAYER:
		var around := TAU * (float(under) + rng.randf_range(-0.3, 0.3)) / float(UNDER_LAYER)
		var size := spread * rng.randf_range(0.22, 0.3)
		var offset := Vector3(cos(around), 0.0, sin(around)) * spread * rng.randf_range(0.35, 0.65)
		mesh.blob(Vector3.UP * (fuse + spread * 0.1) + offset, Vector3(size, size * 0.32, size),
				tree.leaf_dark_color, 8, 3, 0.2)


## Raíces aéreas: bajan de las ramas hasta clavarse en el suelo, casi rectas
## y con un leve vaivén; una de cada cuatro todavía cuelga sin llegar.
static func _aerial_roots(tree: JungleTree, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		terrain: Terrain, limbs: Array[PackedVector3Array]) -> void:
	if limbs.is_empty():
		return
	for _root in tree.aerial_root_count:
		var start := TreeDressing.on_limb(rng, limbs, rng.randf_range(0.3, 0.95))
		var ground := JungleParts.ground_y(tree, terrain, start)
		var young := rng.randf() < 0.25
		var end := ground - SINK if not young else lerpf(ground, start.y, rng.randf_range(0.3, 0.6))
		var sway := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)) * 0.5
		var thick := rng.randf_range(0.06, 0.16) * (0.6 if young else 1.0)
		var path := PackedVector3Array()
		for step in 4:
			var t := float(step) / 3.0
			path.append(Vector3(start.x, lerpf(start.y, end, t), start.z) + sway * sin(t * PI))
		JungleParts.tube(mesh, rng, path, PackedFloat32Array([thick, thick, thick * 1.1,
				thick * (1.0 if young else 1.8)]), ROOT_SIDES, tree.bark_color.lightened(0.08))


## Barbas de musgo que cuelgan de las ramas: unas hebras finas de dos caras.
static func _beards(tree: JungleTree, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		limbs: Array[PackedVector3Array]) -> void:
	if limbs.is_empty():
		return
	for _beard in tree.moss_beard_count:
		var start := TreeDressing.on_limb(rng, limbs, rng.randf_range(0.2, 1.0))
		var length := rng.randf_range(1.5, 4.0)
		var turn := rng.randf() * TAU
		for strand in BEARD_STRANDS:
			var side := Vector3(cos(turn + strand * 2.1), 0.0, sin(turn + strand * 2.1)) * 0.25
			var drift := Vector3(rng.randf_range(-0.3, 0.3), 0.0, rng.randf_range(-0.3, 0.3))
			var tip := start + side * 0.6 + drift \
					+ Vector3.DOWN * length * rng.randf_range(0.6, 1.0)
			var face := side.cross(Vector3.UP)
			var tone := tree.beard_color.darkened(rng.randf() * 0.15)
			mesh.triangle(start + side, start - side * 0.3, tip, tone, tip + face)
			mesh.triangle(start + side, start - side * 0.3, tip, tone.darkened(0.1), tip - face)


## Un punto de la línea `path` a la fracción `at` de su largo.
static func _on_line(path: PackedVector3Array, at: float) -> Vector3:
	var along := clampf(at, 0.0, 1.0) * float(path.size() - 1)
	var index := mini(int(along), path.size() - 2)
	return path[index].lerp(path[index + 1], along - float(index))


## Uno de los verdes de la copa, al azar.
static func _tone(tree: JungleTree, rng: RandomNumberGenerator) -> Color:
	var roll := rng.randf()
	if roll < 0.3:
		return tree.leaf_dark_color
	return tree.leaf_mid_color if roll < 0.75 else tree.leaf_bright_color
