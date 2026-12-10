extends RefCounted
## Lo que cuelga y crece sobre un JungleTree, sea ceiba o higuera: lianas que
## caen de las ramas con hojas a lo largo y bromelias (rosetas de hojas, a
## veces con flor) pegadas al tronco y a las ramas. Ninguna escena usa este
## script: las cantidades, largos y colores son los exports del árbol.

const JungleParts := preload("res://scripts/world/boss_arenas/sun_temple/jungle_parts.gd")

# --- edita aquí ---------------------------------------------------------------------
## Lados del tubo de cada liana.
const VINE_SIDES: int = 4
## Tramos de cada liana, y metros sobre el suelo hasta donde baja como mucho.
const VINE_SEGMENTS: int = 5
const VINE_CLEARANCE: float = 2.5
## Hojas de una bromelia, como mínimo y como máximo.
const ROSETTE_MIN: int = 6
const ROSETTE_MAX: int = 8
# ------------------------------------------------------------------------------------


## Lianas que cuelgan de las ramas (`limbs`): tubos finos que bajan con una
## curva suave y hojas a lo largo, sin llegar al suelo.
static func vines(tree: JungleTree, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		terrain: Terrain, limbs: Array[PackedVector3Array]) -> void:
	if limbs.is_empty():
		return
	for _vine in tree.vine_count:
		var start := on_limb(rng, limbs, rng.randf_range(0.35, 1.0)) + Vector3.DOWN * 0.3
		var lowest := JungleParts.ground_y(tree, terrain, start) + VINE_CLEARANCE
		var drop := minf(rng.randf_range(tree.vine_length_min, tree.vine_length_max),
				start.y - lowest)
		if drop < 1.0:
			continue
		var drift := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)) * 0.8
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for step in VINE_SEGMENTS + 1:
			var t := float(step) / float(VINE_SEGMENTS)
			path.append(start + Vector3.DOWN * drop * t + drift * sin(t * PI * 0.9))
			radii.append(lerpf(0.09, 0.06, t))
		JungleParts.tube(mesh, rng, path, radii, VINE_SIDES, tree.vine_color)
		for step in range(1, path.size()):
			if rng.randf() < 0.6:
				var around := rng.randf() * TAU
				var hang := Vector3(cos(around), -0.5, sin(around)).normalized()
				JungleParts.leaf(mesh, path[step], path[step] + hang * 0.7, Vector3.UP, 0.34,
						tree.leaf_mid_color)


## Bromelias pegadas al tronco y a las ramas. El tronco es la línea que sube
## `tall` metros corrida `lean` en la punta; una mata del tronco queda a
## `girth` * 0.88 metros de esa línea (`girth` es el radio del tronco).
static func epiphytes(tree: JungleTree, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		limbs: Array[PackedVector3Array], tall: float, lean: Vector3, girth: float) -> void:
	for _clump in tree.epiphyte_count:
		var spot := Vector3.ZERO
		var out := Vector3.RIGHT
		if limbs.is_empty() or rng.randf() < 0.65:
			var around := rng.randf() * TAU
			out = Vector3(cos(around), 0.0, sin(around))
			var at := rng.randf_range(0.15, 0.6)
			spot = Vector3.UP * at * tall + lean * at + out * girth * 0.88
		else:
			spot = on_limb(rng, limbs, rng.randf_range(0.3, 0.7)) + Vector3.UP * 0.3
			var flat := Vector3(spot.x, 0.0, spot.z)
			out = flat.normalized() if flat.length_squared() > 0.01 else Vector3.RIGHT
		_rosette(tree, mesh, rng, spot, out)


## Un punto de una rama al azar, a la fracción `at` de su largo (0 = donde
## nace, 1 = la punta).
static func on_limb(rng: RandomNumberGenerator, limbs: Array[PackedVector3Array],
		at: float) -> Vector3:
	var limb := limbs[rng.randi() % limbs.size()]
	var along := clampf(at, 0.0, 1.0) * float(limb.size() - 1)
	var index := mini(int(along), limb.size() - 2)
	return limb[index].lerp(limb[index + 1], along - float(index))


## Una roseta de hojas con el pie en `spot`, abierta en abanico hacia `out` y
## arriba, a veces con una flor en el centro.
static func _rosette(tree: JungleTree, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		spot: Vector3, out: Vector3) -> void:
	var side := out.cross(Vector3.UP).normalized()
	var leaves := rng.randi_range(ROSETTE_MIN, ROSETTE_MAX)
	var reach := rng.randf_range(0.8, 1.3)
	var tone := tree.leaf_bright_color if rng.randf() < 0.5 else tree.leaf_mid_color
	for index in leaves:
		var angle := PI * (float(index) + 0.5) / float(leaves)
		var aim := (out * 0.55 + side * cos(angle)
				+ Vector3.UP * (sin(angle) * 0.9 + 0.2)).normalized()
		var face := Vector3.UP - aim * aim.y
		if face.length_squared() < 0.01:
			face = out
		JungleParts.leaf(mesh, spot, spot + aim * reach, face, reach * 0.24, tone)
	if rng.randf() < tree.bloom_chance:
		mesh.blob(spot + out * 0.15 + Vector3.UP * 0.25, Vector3.ONE * 0.22, tree.bloom_color,
				5, 3, 0.15)
