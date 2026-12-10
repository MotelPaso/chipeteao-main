extends RefCounted
## La PALMERA de JungleTree (species = PALM): un tronco fino que se curva
## apenas al salir del suelo, con anillos de cicatrices y un bulbo al pie; una
## corona de frondas largas que suben y caen, cada una con su raquis y sus
## folíolos colgando en V; racimos de frutos bajo la corona y una o dos hojas
## secas pegadas al tronco. Ninguna escena usa este script: los tamaños y los
## colores son los exports del árbol (grupo «Palmera» y los verdes de la copa).

const JungleParts := preload("res://scripts/world/boss_arenas/sun_temple/jungle_parts.gd")

# --- edita aquí ---------------------------------------------------------------------
## Lados del tronco y del raquis de cada fronda.
const TRUNK_SIDES: int = 6
const RACHIS_SIDES: int = 3
## Metros entre dos anillos de cicatrices, y anillos como mínimo y como máximo.
const RING_SPACING: float = 1.6
const RINGS_MIN: int = 8
const RINGS_MAX: int = 24
## Alto de cada cicatriz en metros, y cuánto sobresale del tronco (1 = nada).
const SCAR_TALL: float = 0.2
const SCAR_FLARE: float = 1.12
## Cuánto más ancho es el bulbo del pie que el tronco, y hasta qué altura llega, en metros.
const FOOT_FLARE: float = 1.7
const FOOT_TALL: float = 2.5
## Radio de la punta del tronco, en fracciones del radio del pie.
const TOP_TAPER: float = 0.72
## Metros que el pie del tronco se hunde bajo el suelo.
const SINK: float = 0.6
## Folíolos de cada lado de una fronda, y su largo mayor en fracciones de la fronda.
const LEAFLETS: int = 12
const LEAFLET_SHARE: float = 0.24
## Frondas de la corona como mínimo y como máximo (cada palmera saca una más o una menos que palm_frond_count).
const FRONDS_MIN: int = 9
const FRONDS_MAX: int = 14
## Tramos del raquis de cada fronda.
const RACHIS_STEPS: int = 5
## Racimos de frutos (mínimo y máximo) y frutos por racimo.
const CLUSTERS_MIN: int = 1
const CLUSTERS_MAX: int = 2
const FRUITS: int = 6
## Hojas secas colgadas bajo la corona, como máximo.
const DEAD_FRONDS_MAX: int = 2
# ------------------------------------------------------------------------------------


## Arma la palmera de `tree` en `mesh`. Devuelve las anclas para lianas: un
## punto bajo la mitad de cada fronda, en el espacio del árbol.
static func build(tree: JungleTree, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		terrain: Terrain) -> PackedVector3Array:
	var length := tree.palm_frond_length
	var top := maxf(tree.height - length * 0.3, 3.0)
	var turn := rng.randf() * TAU
	var bend := Vector3(cos(turn), 0.0, sin(turn)) * tree.palm_bend * top \
			* rng.randf_range(0.6, 1.2)
	var foot := JungleParts.ground_y(tree, terrain, Vector3.ZERO)
	var crown := _trunk(tree, mesh, rng, foot, top, bend)
	var girth := tree.palm_trunk_radius * TOP_TAPER
	mesh.blob(crown + Vector3.UP * girth, Vector3(girth * 1.6, girth * 2.6, girth * 1.6),
			tree.palm_stalk_color.darkened(0.15), 7, 4, 0.15)
	var anchors := PackedVector3Array()
	var count := clampi(tree.palm_frond_count + rng.randi_range(-1, 1), FRONDS_MIN, FRONDS_MAX)
	var spin := rng.randf() * TAU
	for index in count:
		var angle := spin + TAU * (float(index) + rng.randf_range(-0.25, 0.25)) / float(count)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var rise := rng.randf_range(-0.3, 0.85)
		var tone := tree.leaf_mid_color.lerp(tree.leaf_bright_color, rng.randf())
		var path := _frond(tree, mesh, rng, crown + out * girth, out, rise,
				length * rng.randf_range(0.82, 1.08), tone)
		anchors.append(path[path.size() / 2] + Vector3.DOWN * 0.4)
	_fruit(tree, mesh, rng, crown, girth)
	var brown := tree.palm_stalk_color.darkened(0.3)
	for _dead in rng.randi_range(0, DEAD_FRONDS_MAX):
		var angle := rng.randf() * TAU
		var out := Vector3(cos(angle), 0.0, sin(angle))
		_frond(tree, mesh, rng, crown + out * girth + Vector3.DOWN * girth * 2.0, out,
				-1.25, length * 0.6, brown)
	return anchors


## El tronco del pie a la corona: anillos de cicatriz oscura que sobresalen un
## poco, separados por tramos lisos, sobre una línea que se curva hacia `bend`
## al salir del suelo y sube derecha. Devuelve la punta, donde nace la corona.
static func _trunk(tree: JungleTree, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		foot: float, top: float, bend: Vector3) -> Vector3:
	var rings := clampi(roundi((top - foot) / RING_SPACING), RINGS_MIN, RINGS_MAX)
	var heights := PackedFloat32Array([foot - SINK, foot + 0.4])
	var dark := PackedByteArray([0, 0])
	var gap := (top - foot - 0.6) / float(rings)
	for ring in rings:
		var at := foot + 0.6 + gap * (float(ring) + rng.randf_range(-0.12, 0.12))
		heights.append_array(PackedFloat32Array([at, at + SCAR_TALL]))
		dark.append_array(PackedByteArray([0, 1]))
	heights.append(top)
	dark.append(0)
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for index in heights.size():
		var t := clampf((heights[index] - foot) / maxf(top - foot, 0.1), 0.0, 1.0)
		path.append(Vector3(0.0, heights[index], 0.0) + bend * t * (2.0 - t))
		var swell := 1.0 + (FOOT_FLARE - 1.0) * pow(maxf(1.0 - (heights[index] - foot) / FOOT_TALL,
				0.0), 2.0)
		var scar := SCAR_FLARE if dark[index] == 1 else 1.0
		radii.append(tree.palm_trunk_radius * lerpf(1.0, TOP_TAPER, t) * swell * scar)
	var rings_of := JungleParts.tube_rings(path, radii, TRUNK_SIDES)
	for index in range(1, rings_of.size()):
		var scarred := dark[index] == 1 or index == 1
		var tone := tree.bark_dark_color if scarred else tree.palm_trunk_color
		mesh.band(rings_of[index - 1], rings_of[index], tone)
	return path[path.size() - 1]


## Una fronda que sale de `foot` hacia `out`, alzada `rise` radianes al
## nacer y que cae hacia la punta: el raquis es un tubo fino y los folíolos,
## triángulos de dos caras que cuelgan en V a cada lado. Devuelve la línea
## del raquis.
static func _frond(tree: JungleTree, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		foot: Vector3, out: Vector3, rise: float, length: float,
		tone: Color) -> PackedVector3Array:
	var droop := rng.randf_range(0.35, 0.6)
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for step in RACHIS_STEPS + 1:
		var s := float(step) / float(RACHIS_STEPS)
		path.append(foot + out * length * s * cos(rise)
				+ Vector3.UP * length * (s * sin(rise) - droop * s * s))
		radii.append(lerpf(0.08, 0.025, s))
	JungleParts.tube(mesh, rng, path, radii, RACHIS_SIDES, tree.palm_stalk_color)
	var back := tone.darkened(0.2)
	for index in LEAFLETS:
		var s := lerpf(0.12, 1.0, float(index) / float(LEAFLETS))
		var next := lerpf(0.12, 1.0, float(index + 1) / float(LEAFLETS))
		var a := _along(path, s)
		var b := _along(path, next)
		var tangent := (b - a).normalized()
		var side := tangent.cross(Vector3.UP).normalized()
		var size := length * LEAFLET_SHARE * sin(PI * lerpf(0.18, 0.92, s))
		for flank: float in [1.0, -1.0]:
			var aim := (side * flank + tangent * 0.5 + Vector3.DOWN * 0.6).normalized()
			var tip := a.lerp(b, 0.3) + aim * size
			_two_sided(mesh, a, b, tip, tone, back)
	return path


## Racimos de frutos que cuelgan bajo la corona: un pedúnculo corto y frutos
## redondos apretados.
static func _fruit(tree: JungleTree, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		crown: Vector3, girth: float) -> void:
	for _cluster in rng.randi_range(CLUSTERS_MIN, CLUSTERS_MAX):
		var angle := rng.randf() * TAU
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var start := crown + out * girth * 1.1 + Vector3.DOWN * girth * 0.6
		var hang := start + out * 0.5 + Vector3.DOWN * 0.9
		JungleParts.tube(mesh, rng, PackedVector3Array([start, hang]),
				PackedFloat32Array([0.06, 0.04]), RACHIS_SIDES, tree.palm_stalk_color)
		for _fruit_index in FRUITS:
			var size := rng.randf_range(0.15, 0.21)
			var spot := hang + Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.35, 0.05),
					rng.randf_range(-0.25, 0.25))
			mesh.blob(spot, Vector3.ONE * size, tree.fruit_color.lightened(rng.randf() * 0.15),
					5, 3, 0.1)


## Un punto del raquis `path` a la fracción `s` de su largo.
static func _along(path: PackedVector3Array, s: float) -> Vector3:
	var at := clampf(s, 0.0, 1.0) * float(path.size() - 1)
	var index := mini(int(at), path.size() - 2)
	return path[index].lerp(path[index + 1], at - float(index))


## Un triángulo que se ve de los dos lados: `front` arriba, `back` abajo.
static func _two_sided(mesh: LowPolyMesh, a: Vector3, b: Vector3, c: Vector3, front: Color,
		back: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	if normal.y < 0.0:
		normal = -normal
	var middle := (a + b + c) / 3.0
	mesh.triangle(a, b, c, front, middle - normal)
	mesh.triangle(a, b, c, back, middle + normal)
