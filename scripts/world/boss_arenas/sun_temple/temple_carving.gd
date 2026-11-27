class_name TempleCarving
extends RefCounted
## Piezas talladas que comparten las ruinas del Templo del sol (la pirámide,
## el ídolo del fénix, el cerco, la puerta y los braseros): soles en relieve,
## plumas y abanicos de plumas, troncos de pirámide, barras, tubos, prismas,
## elipsoides y tiras planas (grietas, lianas). Cada pieza agrega caras a un
## LowPolyMesh; quien la usa elige medidas y colores con sus propios exports.
##
## Ninguna escena usa este script: no tiene valores que tocar.

## Lados del disco de un sol y del botón de oro de su centro.
const SUN_SIDES: int = 8
const SUN_BOSS_SIDES: int = 6
## Rayos de un sol.
const SUN_RAYS: int = 8
## Esquinas de una caja vista desde arriba, en orden alrededor.
const CORNERS: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]


## Un anillo de `sides` puntos de radio `radius` alrededor de `center`, en el
## plano que forman `side` y `up` (por ejemplo, el de una pared), girado `turn`.
static func face_ring(center: Vector3, side: Vector3, up: Vector3, radius: float, sides: int,
		turn: float = 0.0) -> PackedVector3Array:
	var points := PackedVector3Array()
	for index in sides:
		var angle := turn + TAU * float(index) / float(sides)
		points.append(center + (side * cos(angle) + up * sin(angle)) * radius)
	return points


## Un sol tallado en una pared: un disco de `radius` metros que sobresale
## `depth` metros desde `center` (sobre la pared) hacia `normal`, con un botón
## de `gold` en el centro y rayos de `rays` alrededor. Su parte de atrás se
## mete en la pared, así apoya también sobre una superficie curva.
static func sun_disc(mesh: LowPolyMesh, center: Vector3, normal: Vector3, up: Vector3,
		radius: float, depth: float, stone: Color, gold: Color, rays: Color) -> void:
	var side := up.cross(normal).normalized()
	var face := center + normal * depth
	var turn := PI / float(SUN_SIDES)
	var back := face_ring(center - normal * depth * 0.5, side, up, radius, SUN_SIDES, turn)
	var front := face_ring(face, side, up, radius, SUN_SIDES, turn)
	mesh.band(back, front, stone)
	mesh.cap(front, stone, center)
	var boss_low := face_ring(face - normal * 0.02, side, up, radius * 0.42, SUN_BOSS_SIDES)
	var boss_high := face_ring(face + normal * depth * 0.45, side, up, radius * 0.42,
			SUN_BOSS_SIDES)
	mesh.band(boss_low, boss_high, gold)
	mesh.cap(boss_high, gold, face)
	# Los rayos salen de la mitad del grosor del disco: su base queda tapada por él.
	var plane := center + normal * depth * 0.5
	for index in SUN_RAYS:
		var angle := TAU * float(index) / float(SUN_RAYS)
		var out := side * cos(angle) + up * sin(angle)
		var across := up * cos(angle) - side * sin(angle)
		var base := plane + out * radius * 0.9
		mesh.triangle(base + across * radius * 0.2, base - across * radius * 0.2,
				plane + out * radius * 1.5, rays, plane - normal)


## Una pluma: un tallo de `width` metros de ancho y `thickness` de grosor que
## sale de `root` hacia `along`, `length` metros, y termina en una punta de
## color `tip`. `face` es hacia dónde mira su cara ancha.
static func feather(mesh: LowPolyMesh, root: Vector3, along: Vector3, face: Vector3,
		length: float, width: float, thickness: float, color: Color, tip: Color) -> void:
	var axis := along.normalized()
	var across := face.cross(axis).normalized()
	var normal := axis.cross(across).normalized()
	mesh.block(Transform3D(Basis(across, axis, normal), root + axis * length * 0.36),
			Vector3(width, length * 0.72, thickness), color)
	# La punta es más gruesa que el tallo: así sus caras no caen en el mismo plano.
	var start := root + axis * length * 0.66
	var outline := PackedVector3Array([start + across * width * 0.46,
			start - across * width * 0.46, root + axis * length])
	prism(mesh, outline, normal, thickness * 1.3, tip)


## Tres plumas en abanico talladas en una pared, de `size` metros de alto con
## la base abajo al medio, que sobresalen hasta `depth` metros, con la punta
## de color `tip`.
static func feather_fan(mesh: LowPolyMesh, center: Vector3, normal: Vector3, up: Vector3,
		size: float, depth: float, stone: Color, tip: Color) -> void:
	var side := up.cross(normal).normalized()
	var root := center - up * size * 0.48 + normal * (depth * 0.5 - 0.02)
	# Cada pluma con otro grosor: así sus caras no coinciden donde se cruzan.
	for lean: float in [-0.5, 0.0, 0.5]:
		var along := up * cos(lean) + side * sin(lean)
		var length := size * (1.0 if lean == 0.0 else 0.84)
		feather(mesh, root, along, normal, length, size * 0.27, depth * (1.12 - lean * 0.2),
				stone, tip)


## Un tronco de pirámide (o una caja, con las dos mitades iguales) de `height`
## metros con el pie en `foot`: `bottom_half` y `top_half` son sus medios
## lados en X y Z, girados `yaw` radianes alrededor del eje vertical. Cada
## cara va de un tono; no tiene cara de abajo.
static func frustum(mesh: LowPolyMesh, foot: Vector3, height: float, bottom_half: Vector2,
		top_half: Vector2, sides: Color, top: Color, yaw: float = 0.0) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for corner: Vector2 in CORNERS:
		low.append(foot + turn * Vector3(corner.x * bottom_half.x, 0.0, corner.y * bottom_half.y))
		high.append(foot + turn * Vector3(corner.x * top_half.x, height, corner.y * top_half.y))
	var inside := foot + Vector3.UP * height * 0.5
	for index in 4:
		var next := (index + 1) % 4
		mesh.plate(low[index], low[next], high[next], high[index], sides, inside)
	mesh.plate(high[0], high[1], high[2], high[3], top, inside)


## Una barra de sección rectangular de `from` a `to`, de `width` metros de
## ancho y `thickness` de grosor, con la cara ancha hacia `face`.
static func bar(mesh: LowPolyMesh, from: Vector3, to: Vector3, width: float, thickness: float,
		face: Vector3, color: Color) -> void:
	var axis := to - from
	var length := axis.length()
	if length < 0.01:
		return
	axis /= length
	var across := face.cross(axis).normalized()
	var normal := axis.cross(across).normalized()
	mesh.block(Transform3D(Basis(across, axis, normal), (from + to) * 0.5),
			Vector3(width, length, thickness), color)


## Un tubo de `sides` lados de `from` a `to`, de radio `from_radius` en el pie
## y `to_radius` en la punta (0 = en punta), tapado arriba.
static func tube(mesh: LowPolyMesh, from: Vector3, to: Vector3, from_radius: float,
		to_radius: float, sides: int, color: Color) -> void:
	var axis := (to - from).normalized()
	var side := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var other := axis.cross(side)
	var lower := PackedVector3Array()
	var upper := PackedVector3Array()
	for index in sides:
		var angle := TAU * float(index) / float(sides)
		var spoke := side * cos(angle) + other * sin(angle)
		lower.append(from + spoke * from_radius)
		upper.append(to + spoke * to_radius)
	mesh.band(lower, upper, color)
	if to_radius > 0.03:
		mesh.cap(upper, color, from)


## Un prisma: el polígono plano y convexo `outline` con `thickness` metros de
## grosor a lo largo de `normal`, centrado en el polígono.
static func prism(mesh: LowPolyMesh, outline: PackedVector3Array, normal: Vector3,
		thickness: float, color: Color) -> void:
	var half := normal.normalized() * thickness * 0.5
	var middle := Vector3.ZERO
	for point: Vector3 in outline:
		middle += point
	middle /= float(outline.size())
	var front := PackedVector3Array()
	var back := PackedVector3Array()
	for point: Vector3 in outline:
		front.append(point + half)
		back.append(point - half)
	_flat(mesh, front, color, middle)
	_flat(mesh, back, color, middle)
	var count := outline.size()
	for index in count:
		var next := (index + 1) % count
		mesh.plate(back[index], back[next], front[next], front[index], color, middle)


## Una tira plana que pasa por `points`, mirando hacia `normal`, de
## `start_width` metros de ancho en el primer punto a `end_width` en el
## último: una grieta, una liana.
static func strip(mesh: LowPolyMesh, points: PackedVector3Array, normal: Vector3,
		start_width: float, end_width: float, color: Color) -> void:
	var last := points.size() - 1
	for index in last:
		var a := points[index]
		var b := points[index + 1]
		var across := (b - a).cross(normal).normalized()
		var width_a := lerpf(start_width, end_width, float(index) / float(last)) * 0.5
		var width_b := lerpf(start_width, end_width, float(index + 1) / float(last)) * 0.5
		mesh.plate(a + across * width_a, b + across * width_b, b - across * width_b,
				a - across * width_a, color, (a + b) * 0.5 - normal)


## Una elipsoide de pocas caras con semiejes `radii` sobre los ejes de `frame`
## (que la gira y la ubica). Los polos quedan justo en ±Y del marco, así quien
## la usa sabe dónde está su punto más alto.
static func ellipsoid(mesh: LowPolyMesh, frame: Transform3D, radii: Vector3, color: Color,
		segments: int, rings: int) -> void:
	var rows: Array[PackedVector3Array] = []
	for row in range(1, maxi(rings, 2)):
		var polar := PI * float(row) / float(maxi(rings, 2))
		var points := PackedVector3Array()
		for index in segments:
			var angle := TAU * (float(index) + 0.5 * float(row % 2)) / float(segments)
			points.append(frame * Vector3(sin(polar) * cos(angle) * radii.x,
					cos(polar) * radii.y, sin(polar) * sin(angle) * radii.z))
		rows.append(points)
	var top := frame * Vector3(0.0, radii.y, 0.0)
	var bottom := frame * Vector3(0.0, -radii.y, 0.0)
	var last := rows.size() - 1
	for index in segments:
		var next := (index + 1) % segments
		mesh.triangle(top, rows[0][index], rows[0][next], color, frame.origin)
		mesh.triangle(bottom, rows[last][index], rows[last][next], color, frame.origin)
	for row in last:
		for index in segments:
			var next := (index + 1) % segments
			mesh.quad(rows[row][index], rows[row][next], rows[row + 1][next],
					rows[row + 1][index], color, frame.origin)


## Una cara plana: de un solo tono si tiene tres o cuatro puntos, en abanico
## si tiene más.
static func _flat(mesh: LowPolyMesh, ring: PackedVector3Array, color: Color,
		inside: Vector3) -> void:
	match ring.size():
		3:
			mesh.triangle(ring[0], ring[1], ring[2], color, inside)
		4:
			mesh.plate(ring[0], ring[1], ring[2], ring[3], color, inside)
		_:
			mesh.cap(ring, color, inside)
