extends RefCounted
## Las plantas del sotobosque de JungleUndergrowth, una función por tipo:
## helecho, hoja ancha, oreja de elefante gigante, helecho arborescente,
## heliconia, arbusto, arbolito, roca con musgo y roca con helechos. Cada una
## arma su planta con el pie en `foot`, `grow` veces más grande que lo normal
## y sin abrirse más de `room` metros (o, las altas, sin que ninguna hoja
## entre a la plaza ni a un keepout: u.room_at). Ninguna escena usa este
## script: los tamaños y los colores son los exports del sotobosque.

const JungleParts := preload("res://scripts/world/boss_arenas/sun_temple/jungle_parts.gd")

# --- edita aquí ---------------------------------------------------------------------
## El borde de una hoja en corazón, del ápice a la escotadura y de vuelta:
## (a lo largo, de lado) en largos de hoja.
const HEART: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(0.55, 0.36), Vector2(-0.06, 0.28),
		Vector2(0.03, 0.0), Vector2(-0.06, -0.28), Vector2(0.55, -0.36)]
## Cuánto más oscuro es el revés de una hoja ancha (0-1).
const HEART_BACK_SHADE: float = 0.25
## Brácteas de cada espiga de heliconia.
const BRACTS: int = 6
# ------------------------------------------------------------------------------------


## Un helecho grande: un abanico de 6 a 9 frondas que se arquean desde el pie.
static func fern(u: JungleUndergrowth, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		foot: Vector3, grow: float, room: float) -> void:
	var reach := minf(rng.randf_range(u.fern_reach_min, u.fern_reach_max) * grow, room)
	if reach < u.fern_reach_min * 0.6:
		return
	var fronds := rng.randi_range(6, 9)
	var turn := rng.randf() * TAU
	var tone := u.fern_color.lerp(u.fern_bright_color, rng.randf())
	for index in fronds:
		var angle := turn + TAU * (float(index) + rng.randf_range(-0.2, 0.2)) / float(fronds)
		var length := reach * rng.randf_range(0.75, 1.0)
		JungleParts.frond(mesh, foot + Vector3.UP * 0.05, Vector3(cos(angle), 0.0, sin(angle)),
				length, length * 0.38, length * rng.randf_range(0.45, 0.75), tone)


## Una hoja ancha baja: tres a cinco hojas en corazón, cada una en la punta
## de un tallo corto, abiertas hacia afuera e inclinadas.
static func broadleaf(u: JungleUndergrowth, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		foot: Vector3, grow: float, room: float) -> void:
	var size := rng.randf_range(u.leaf_length_min, u.leaf_length_max) * grow
	var leaves := rng.randi_range(3, 5)
	var turn := rng.randf() * TAU
	var tone := u.broadleaf_color.lerp(u.broadleaf_bright_color, rng.randf())
	for index in leaves:
		var angle := turn + TAU * (float(index) + rng.randf_range(-0.25, 0.25)) / float(leaves)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var top := foot + (out * rng.randf_range(0.25, 0.55) + Vector3.UP).normalized() \
				* size * rng.randf_range(0.7, 1.1)
		var droop := rng.randf_range(0.2, 0.5)
		if Vector2(top.x - foot.x, top.z - foot.z).length() + size > room:
			continue
		JungleParts.tube(mesh, rng, PackedVector3Array([foot, top]),
				PackedFloat32Array([0.05 * grow, 0.03 * grow]), 3, tone.lightened(0.2))
		heart(mesh, top, out, size, droop, tone)


## Una oreja de elefante gigante: tallos largos que suben y se abren, cada uno
## con una hoja en corazón enorme colgando de la punta. Las hojas que
## entrarían a la plaza o a un keepout no se ponen.
static func elephant_ear(u: JungleUndergrowth, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		foot: Vector3, grow: float) -> void:
	var tall := rng.randf_range(u.ear_height_min, u.ear_height_max) * grow
	var size := rng.randf_range(u.ear_leaf_min, u.ear_leaf_max) * grow
	var leaves := rng.randi_range(3, 4)
	var turn := rng.randf() * TAU
	var tone := u.broadleaf_color.lerp(u.broadleaf_bright_color, rng.randf())
	for index in leaves:
		var angle := turn + TAU * (float(index) + rng.randf_range(-0.2, 0.2)) / float(leaves)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var top := foot + out * tall * rng.randf_range(0.12, 0.3) \
				+ Vector3.UP * tall * rng.randf_range(0.7, 1.0)
		var droop := rng.randf_range(0.5, 0.95)
		var tip := top + out * size * cos(droop)
		if u.room_at(Vector2(tip.x, tip.z)) < size * 0.4 or u.room_at(Vector2(top.x, top.z)) < 0.3:
			continue
		var bow := foot.lerp(top, 0.5) + out * tall * 0.05
		JungleParts.tube(mesh, rng, PackedVector3Array([foot, bow, top]),
				PackedFloat32Array([0.07 * grow, 0.05 * grow, 0.035 * grow]), 3,
				tone.lightened(0.25))
		heart(mesh, top, out, size, droop, tone)


## Un helecho arborescente: un tronco fino y oscuro y una roseta de frondas de
## dos caras que se arquean y caen, para verlo desde abajo.
static func tree_fern(u: JungleUndergrowth, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		foot: Vector3, grow: float) -> void:
	var tall := rng.randf_range(u.tree_fern_height_min, u.tree_fern_height_max) * grow
	var reach := rng.randf_range(u.tree_fern_reach_min, u.tree_fern_reach_max) * grow
	var lean := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)) * tall * 0.06
	var top := foot + Vector3.UP * tall + lean
	if u.room_at(Vector2(top.x, top.z)) < 0.5:
		return
	var girth := 0.12 * sqrt(grow)
	JungleParts.tube(mesh, rng, PackedVector3Array([foot + Vector3.DOWN * 0.2,
			foot + Vector3.UP * tall * 0.5 + lean * 0.3, top]),
			PackedFloat32Array([girth * 1.4, girth, girth * 1.1]), 4, u.tree_fern_trunk_color)
	mesh.blob(top, Vector3(girth * 2.2, girth * 1.6, girth * 2.2),
			u.tree_fern_trunk_color.darkened(0.2), 5, 3, 0.15)
	var fronds := rng.randi_range(6, 8)
	var turn := rng.randf() * TAU
	var tone := u.fern_color.lerp(u.fern_bright_color, rng.randf())
	for index in fronds:
		var angle := turn + TAU * (float(index) + rng.randf_range(-0.2, 0.2)) / float(fronds)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var length := reach * rng.randf_range(0.8, 1.0)
		var tip := top + out * length
		if u.room_at(Vector2(tip.x, tip.z)) < 0.0:
			continue
		JungleParts.arched_frond(mesh, top, out, length, length * 0.34,
				length * rng.randf_range(0.3, 0.5), tone)


## Una heliconia: hojas largas como remos en tallos que suben y una o dos
## espigas de flores en zigzag, rojas con la punta amarilla (chicas: brillan
## en el infierno).
static func heliconia(u: JungleUndergrowth, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		foot: Vector3, grow: float, room: float) -> void:
	var tall := rng.randf_range(u.heliconia_height_min, u.heliconia_height_max) * grow
	var blade := tall * 0.5
	if room < blade * 0.6:
		return
	var turn := rng.randf() * TAU
	var tone := u.broadleaf_color.lerp(u.broadleaf_bright_color, rng.randf())
	var leaves := rng.randi_range(3, 5)
	for index in leaves:
		var angle := turn + TAU * (float(index) + rng.randf_range(-0.2, 0.2)) / float(leaves)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var stalk := foot + out * tall * 0.08 + Vector3.UP * tall * rng.randf_range(0.35, 0.55)
		JungleParts.tube(mesh, rng, PackedVector3Array([foot, stalk]),
				PackedFloat32Array([0.04 * grow, 0.03 * grow]), 3, tone.lightened(0.15))
		var aim := (out * rng.randf_range(0.35, 0.7) + Vector3.UP).normalized()
		JungleParts.leaf(mesh, stalk, stalk + aim * minf(blade, room), out + Vector3.UP,
				blade * 0.3, tone)
	for _spike in rng.randi_range(1, 2):
		var angle := rng.randf() * TAU
		var top := foot + Vector3(cos(angle), 0.0, sin(angle)) * tall * 0.1 \
				+ Vector3.UP * tall * rng.randf_range(0.75, 0.95)
		JungleParts.tube(mesh, rng, PackedVector3Array([foot, top]),
				PackedFloat32Array([0.03 * grow, 0.025 * grow]), 3, tone)
		_spike(u, mesh, rng, top, 0.17 * grow)


## La espiga de una heliconia: brácteas en zigzag que suben desde `base`, de
## `size` metros, del rojo de abajo al amarillo de la punta.
static func _spike(u: JungleUndergrowth, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		base: Vector3, size: float) -> void:
	var turn := rng.randf() * TAU
	var side := Vector3(cos(turn), 0.0, sin(turn))
	for index in BRACTS:
		var t := float(index) / float(BRACTS - 1)
		var flank := side * (1.0 if index % 2 == 0 else -1.0)
		var root := base + Vector3.UP * size * 0.55 * float(index)
		var tip := root + flank * size * lerpf(1.0, 0.5, t) + Vector3.UP * size * 0.6
		var tone := u.heliconia_color.lerp(u.heliconia_tip_color, t)
		JungleParts.leaf(mesh, root, tip, flank.cross(Vector3.UP), size * 0.5, tone)


## La hoja en corazón: `size` metros que salen de `top` hacia `out`, caída
## `droop` radianes, con el revés más oscuro.
static func heart(mesh: LowPolyMesh, top: Vector3, out: Vector3, size: float, droop: float,
		tone: Color) -> void:
	var along := (out * cos(droop) + Vector3.DOWN * sin(droop)) * size
	var across := Vector3(-out.z, 0.0, out.x) * size
	var face := across.cross(along).normalized()
	if face.y < 0.0:
		face = -face
	var middle := top + along * 0.38 + face * size * 0.06
	var rim := PackedVector3Array()
	for point: Vector2 in HEART:
		rim.append(top + along * point.x + across * point.y)
	var back := tone.darkened(HEART_BACK_SHADE)
	for index in rim.size():
		var next := (index + 1) % rim.size()
		mesh.triangle(middle, rim[index], rim[next], tone, middle - face)
		mesh.triangle(middle, rim[index], rim[next], back, middle + face)


## Un arbusto: dos o tres bultos de hojas apretados.
static func bush(u: JungleUndergrowth, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		foot: Vector3, grow: float, room: float) -> void:
	var radius := minf(rng.randf_range(u.bush_radius_min, u.bush_radius_max) * grow, room / 1.6)
	if radius < u.bush_radius_min * 0.5:
		return
	var tone := u.bush_color.lerp(u.bush_bright_color, rng.randf())
	mesh.blob(foot + Vector3.UP * radius * 0.55, Vector3(radius, radius * 0.8, radius), tone,
			6, 4, 0.2)
	for _lump in rng.randi_range(1, 2):
		var around := rng.randf() * TAU
		var size := radius * rng.randf_range(0.55, 0.75)
		mesh.blob(foot + Vector3(cos(around), 0.0, sin(around)) * radius * 0.6
				+ Vector3.UP * size * 0.5, Vector3(size, size * 0.75, size), tone.darkened(0.1),
				5, 3, 0.2)


## Un arbolito: un tallo fino apenas torcido y dos o tres copas chicas arriba.
static func sapling(u: JungleUndergrowth, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		foot: Vector3, grow: float, room: float) -> void:
	var tall := rng.randf_range(u.sapling_height_min, u.sapling_height_max) * grow
	var crown := minf(tall * rng.randf_range(0.2, 0.28), room / 1.7)
	if crown < 0.6:
		return
	var lean := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)) * tall * 0.05
	var top := foot + Vector3.UP * tall + lean
	var girth := 0.07 + tall * 0.012
	JungleParts.tube(mesh, rng, PackedVector3Array([foot + Vector3.DOWN * 0.3,
			foot + Vector3.UP * tall * 0.5 + lean * 0.25, top]),
			PackedFloat32Array([girth, girth * 0.8, girth * 0.55]), 5, u.stem_color)
	var tone := u.bush_color.lerp(u.bush_bright_color, rng.randf())
	mesh.blob(top, Vector3(crown, crown * 0.6, crown), tone, 7, 4, 0.2)
	for _lump in rng.randi_range(1, 2):
		var around := rng.randf() * TAU
		var size := crown * rng.randf_range(0.5, 0.7)
		mesh.blob(top + Vector3(cos(around), -0.35, sin(around)) * crown * 0.6,
				Vector3(size, size * 0.6, size), tone.darkened(0.08), 6, 3, 0.2)


## Una roca con musgo arriba, hundida un poco en el suelo. Devuelve la punta
## de la roca (o el pie, si no cupo): ahí crecen los helechos de fern_rock.
static func boulder(u: JungleUndergrowth, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		foot: Vector3, grow: float, room: float) -> Vector3:
	var radius := minf(rng.randf_range(u.boulder_radius_min, u.boulder_radius_max) * grow,
			room / 1.4)
	if radius < u.boulder_radius_min * 0.6:
		return foot
	var tall := radius * rng.randf_range(0.55, 0.85)
	JungleParts.rock(mesh, rng, foot + Vector3.UP * tall * 0.35,
			Vector3(radius, tall, radius * rng.randf_range(0.75, 1.15)), u.stone_color,
			u.moss_color, 0.25, 7, 4, 0.2)
	return foot + Vector3.UP * tall * 1.2


## Una roca grande con una mata de helechos arriba que cuelga por los bordes.
static func fern_rock(u: JungleUndergrowth, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		foot: Vector3, grow: float, room: float) -> void:
	var summit := boulder(u, mesh, rng, foot, grow * 1.25, room)
	if summit == foot:
		return
	var reach := (summit.y - foot.y) * rng.randf_range(0.8, 1.1)
	var tone := u.fern_color.lerp(u.fern_bright_color, rng.randf())
	for _clump in rng.randi_range(1, 2):
		var spot := summit + Vector3(rng.randf_range(-0.3, 0.3), -0.1,
				rng.randf_range(-0.3, 0.3)) * reach
		var fronds := rng.randi_range(5, 6)
		var turn := rng.randf() * TAU
		for index in fronds:
			var angle := turn + TAU * float(index) / float(fronds)
			JungleParts.frond(mesh, spot, Vector3(cos(angle), 0.0, sin(angle)), reach,
					reach * 0.36, reach * 0.35, tone)
