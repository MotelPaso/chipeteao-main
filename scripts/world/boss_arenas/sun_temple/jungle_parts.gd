extends RefCounted
## Piezas de selva que comparten los props del Templo del sol en ruinas
## (JungleTree, JungleLianas, JungleUndergrowth y JungleWaterfall): tubos que
## siguen una línea, hojas en rombo, frondas de helecho, rocas con musgo y
## tramos de tronco tendido, todas sobre una LowPolyMesh (color de vértice:
## arden con el infierno de Mythos), y la altura del suelo bajo un punto.
## Ninguna escena usa este script: los tamaños y los colores llegan como
## argumentos desde los exports de cada prop.

# --- edita aquí ---------------------------------------------------------------------
## Dónde cae cada sección a lo largo de una fronda (0 = pie, 1 = punta).
const FROND_STEPS: Array[float] = [0.0, 0.35, 0.7, 1.0]
## Cuánto sube cada sección, en fracciones de la alzada de la fronda: sube y
## se dobla hacia la punta.
const FROND_ARC: Array[float] = [0.0, 0.62, 0.72, 0.3]
## Medio ancho de cada sección, en fracciones del ancho de la fronda.
const FROND_HALF: Array[float] = [0.06, 0.5, 0.4, 0.0]
## Las secciones de una fronda arqueada (arched_frond): dónde cae cada una a lo
## largo (0-1), cuánto sube en fracciones de su alzada (la punta cae bajo el
## pie) y su medio ancho en fracciones del ancho.
const ARCH_STEPS: Array[float] = [0.0, 0.3, 0.6, 0.85, 1.0]
const ARCH_RISE: Array[float] = [0.0, 0.7, 0.75, 0.35, -0.25]
const ARCH_HALF: Array[float] = [0.05, 0.45, 0.42, 0.25, 0.0]
## Cuánto más oscuro es el revés de una hoja (0-1).
const LEAF_BACK_SHADE: float = 0.2
## Cuánto se arquea una hoja en rombo hacia su cara de arriba, en largos de hoja.
const LEAF_CUP: float = 0.05
## Cuánto varía al azar la altura desde la que una cara de roca es de musgo.
const MOSS_JITTER: float = 0.15
# ------------------------------------------------------------------------------------


## El Terrain de la arena ya construido, o null si la escena no tiene uno
## (una escena de prueba): entonces el suelo es el plano y = 0 del mundo.
static func terrain_of(node: Node) -> Terrain:
	var terrain := Terrain.find(node.get_tree())
	if terrain != null:
		terrain.ensure_built()
	return terrain


## La altura del suelo bajo el punto `local` de `node`, en el espacio de
## `node`. Fuera del árbol de escenas no hay a quién preguntar: da 0.
static func ground_y(node: Node3D, terrain: Terrain, local: Vector3) -> float:
	if not node.is_inside_tree():
		return 0.0
	var world := node.to_global(local)
	var height := terrain.height_at(world.x, world.z) if terrain != null else 0.0
	return node.to_local(Vector3(world.x, height, world.z)).y


## Un tubo de `sides` lados que sigue la línea `path`, de radio `radii[i]` en
## cada punto, con los extremos abiertos. Cada tramo es de `color` o, con
## probabilidad `alt_chance`, de `alt_color` (musgo sobre la corteza).
## Devuelve los anillos, por si quien llama quiere tapar un extremo.
static func tube(mesh: LowPolyMesh, rng: RandomNumberGenerator, path: PackedVector3Array,
		radii: PackedFloat32Array, sides: int, color: Color, alt_color: Color = Color.BLACK,
		alt_chance: float = 0.0) -> Array[PackedVector3Array]:
	var rings := tube_rings(path, radii, sides)
	for index in range(1, rings.size()):
		var tone := alt_color if rng.randf() < alt_chance else color
		mesh.band(rings[index - 1], rings[index], tone)
	return rings


## Los anillos de un tubo a lo largo de `path`, sin dibujarlos (los usa tube y
## quien pinta las caras de un tubo a su manera). El costado de cada anillo es
## el del anterior proyectado sobre su plano (transporte paralelo): así el
## tubo no se retuerce cuando la línea cambia de rumbo.
static func tube_rings(path: PackedVector3Array, radii: PackedFloat32Array,
		sides: int) -> Array[PackedVector3Array]:
	var rings: Array[PackedVector3Array] = []
	var side := Vector3.ZERO
	for index in path.size():
		var tangent := _tangent(path, index)
		side -= tangent * side.dot(tangent)
		if side.length_squared() < 0.0001:
			side = tangent.cross(Vector3.UP if absf(tangent.y) < 0.9 else Vector3.RIGHT)
		side = side.normalized()
		var other := tangent.cross(side)
		var ring := PackedVector3Array()
		for corner in sides:
			var angle := TAU * float(corner) / float(sides)
			ring.append(path[index] + (side * cos(angle) + other * sin(angle)) * radii[index])
		rings.append(ring)
	return rings


## Las caras entre dos anillos de un tronco tendido: las que miran hacia
## arriba (su centro, más alto que `moss_from` veces `radius` sobre el eje)
## son de `moss`; las demás, de `wood`.
static func mossy_band(mesh: LowPolyMesh, rng: RandomNumberGenerator, lower: PackedVector3Array,
		upper: PackedVector3Array, wood: Color, moss: Color, moss_from: float,
		radius: float) -> void:
	var inside := _middle(lower, upper)
	for index in lower.size():
		var next := (index + 1) % lower.size()
		var face := (lower[index] + lower[next] + upper[next] + upper[index]) * 0.25
		var rise := (face.y - inside.y) / maxf(radius, 0.01)
		var tone := moss if rise > moss_from + rng.randf_range(-MOSS_JITTER, MOSS_JITTER) else wood
		mesh.plate(lower[index], lower[next], upper[next], upper[index], tone, inside)


## Una hoja en rombo de `base` a `tip`, de ancho `width`, con la cara de
## arriba hacia `face`. Con `both_sides` también se dibuja el revés, un poco
## más oscuro (LowPolyMesh dibuja un solo lado de cada cara).
static func leaf(mesh: LowPolyMesh, base: Vector3, tip: Vector3, face: Vector3, width: float,
		color: Color, both_sides: bool = true) -> void:
	var along := tip - base
	var up := face.normalized()
	var across := along.cross(up).normalized() * width * 0.5
	var middle := base + along * 0.42 + up * along.length() * LEAF_CUP
	mesh.triangle(base, middle + across, tip, color, middle - up)
	mesh.triangle(base, tip, middle - across, color, middle - up)
	if both_sides:
		var back := color.darkened(LEAF_BACK_SHADE)
		mesh.triangle(base, middle + across, tip, back, middle + up)
		mesh.triangle(base, tip, middle - across, back, middle + up)


## Una fronda de helecho que sale de `foot` hacia `out` (horizontal): sube,
## se arquea y cae hacia la punta. `reach` es su largo en planta, `width` su
## ancho mayor y `lift` cuánto sube, en metros. Son cinco triángulos que
## miran hacia arriba.
static func frond(mesh: LowPolyMesh, foot: Vector3, out: Vector3, reach: float, width: float,
		lift: float, color: Color) -> void:
	var side := Vector3(-out.z, 0.0, out.x).normalized()
	var lefts := PackedVector3Array()
	var rights := PackedVector3Array()
	for index in FROND_STEPS.size():
		var center := foot + out * reach * FROND_STEPS[index] \
				+ Vector3.UP * lift * FROND_ARC[index]
		lefts.append(center + side * width * FROND_HALF[index])
		rights.append(center - side * width * FROND_HALF[index])
	var under := foot + out * reach * 0.5 + Vector3.DOWN * maxf(reach, 1.0)
	var last := FROND_STEPS.size() - 2
	for index in last:
		mesh.quad(lefts[index], rights[index], rights[index + 1], lefts[index + 1], color, under)
	mesh.triangle(lefts[last], rights[last], lefts[last + 1], color, under)


## Una fronda que se ve de los dos lados (la de un helecho arborescente, que
## se mira desde abajo): sale de `foot` hacia `out`, sube `lift` metros, se
## arquea y cae con la punta bajo el pie. `reach` es su largo en planta y
## `width` su ancho mayor. Son catorce triángulos.
static func arched_frond(mesh: LowPolyMesh, foot: Vector3, out: Vector3, reach: float,
		width: float, lift: float, color: Color) -> void:
	var side := Vector3(-out.z, 0.0, out.x).normalized()
	var lefts := PackedVector3Array()
	var rights := PackedVector3Array()
	for index in ARCH_STEPS.size():
		var center := foot + out * reach * ARCH_STEPS[index] + Vector3.UP * lift * ARCH_RISE[index]
		lefts.append(center + side * width * ARCH_HALF[index])
		rights.append(center - side * width * ARCH_HALF[index])
	var under := foot + out * reach * 0.5 + Vector3.DOWN * maxf(reach, 1.0) * 2.0
	var back := color.darkened(LEAF_BACK_SHADE)
	var last := ARCH_STEPS.size() - 2
	for index in last:
		_two_faced(mesh, lefts[index], rights[index], rights[index + 1], color, back, under)
		_two_faced(mesh, lefts[index], rights[index + 1], lefts[index + 1], color, back, under)
	_two_faced(mesh, lefts[last], rights[last], lefts[last + 1], color, back, under)


## Una roca facetada (una esfera de pocas caras de semiejes `radii`, ondulada
## `wobble`) con musgo arriba: una cara cuyo centro queda más alto que
## `moss_from` (fracción del semieje vertical, de -1 a 1) es de `moss`; las
## demás, de `stone`. Cada cara tiene un solo tono (LowPolyMesh.plate).
static func rock(mesh: LowPolyMesh, rng: RandomNumberGenerator, center: Vector3, radii: Vector3,
		stone: Color, moss: Color, moss_from: float, segments: int = 7, rings: int = 4,
		wobble: float = 0.18) -> void:
	var rows: Array[PackedVector3Array] = []
	for row in range(1, rings):
		var polar := PI * float(row) / float(rings)
		var points := PackedVector3Array()
		for index in segments:
			var angle := TAU * (float(index) + 0.5 * float(row % 2)) / float(segments)
			var reach := 1.0 + rng.randf_range(-wobble, wobble)
			points.append(center + Vector3(sin(polar) * cos(angle) * radii.x,
					cos(polar) * radii.y, sin(polar) * sin(angle) * radii.z) * reach)
		rows.append(points)
	var top := center + Vector3.UP * radii.y
	var bottom := center + Vector3.DOWN * radii.y
	var last := rows.size() - 1
	for index in segments:
		var next := (index + 1) % segments
		var crown := _rock_tone(rng, (top + rows[0][index] + rows[0][next]) / 3.0, center,
				radii.y, stone, moss, moss_from)
		mesh.triangle(top, rows[0][index], rows[0][next], crown, center)
		mesh.triangle(bottom, rows[last][next], rows[last][index], stone, center)
		for row in last:
			var a := rows[row][index]
			var b := rows[row][next]
			var c := rows[row + 1][next]
			var d := rows[row + 1][index]
			var shade := _rock_tone(rng, (a + b + c + d) * 0.25, center, radii.y, stone, moss,
					moss_from)
			mesh.plate(a, b, c, d, shade, center)


## El tono de una cara de roca cuyo centro es `face`: musgo si queda alto.
static func _rock_tone(rng: RandomNumberGenerator, face: Vector3, center: Vector3, half_tall: float,
		stone: Color, moss: Color, moss_from: float) -> Color:
	var rise := (face.y - center.y) / maxf(half_tall, 0.01)
	return moss if rise > moss_from + rng.randf_range(-MOSS_JITTER, MOSS_JITTER) else stone


## El triángulo a-b-c de los dos lados: de `front` el que mira lejos de
## `under`, de `back` el otro.
static func _two_faced(mesh: LowPolyMesh, a: Vector3, b: Vector3, c: Vector3, front: Color,
		back: Color, under: Vector3) -> void:
	var middle := (a + b + c) / 3.0
	var normal := (b - a).cross(c - a).normalized()
	if normal.dot(middle - under) < 0.0:
		normal = -normal
	mesh.triangle(a, b, c, front, middle - normal)
	mesh.triangle(a, b, c, back, middle + normal)


## Hacia dónde sigue la línea `path` en su punto `index`.
static func _tangent(path: PackedVector3Array, index: int) -> Vector3:
	var along := path[mini(index + 1, path.size() - 1)] - path[maxi(index - 1, 0)]
	return along.normalized() if along.length_squared() > 0.000001 else Vector3.UP


## El centro de dos anillos juntos.
static func _middle(lower: PackedVector3Array, upper: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for point: Vector3 in lower:
		sum += point
	for point: Vector3 in upper:
		sum += point
	return sum / float(maxi(lower.size() + upper.size(), 1))
