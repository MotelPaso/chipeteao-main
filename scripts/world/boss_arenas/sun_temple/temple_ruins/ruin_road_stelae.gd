extends RefCounted
## Las ESTELAS de la calzada de un TempleRuins: un par cada
## road_stela_spacing metros desde la puerta hacia el sur, una a cada lado,
## mirando a la calzada, con un sol tallado y una franja de oro. El último
## par está medio hundido y ladeado hacia afuera: la calzada se pierde en la
## selva. Lo crea TempleRuins con .new(); las medidas y colores son exports de
## él, que esta clase lee de las ruinas que recibe.

# --- edita aquí ---------------------------------------------------------------------
## Grueso (hacia la calzada) y ancho (a lo largo de ella) de una estela, en metros.
const SHAFT := Vector2(0.55, 1.0)
## Zócalo de una estela: alto en metros y cuánto más ancho que ella por lado.
const PLINTH_HEIGHT: float = 0.45
const PLINTH_MARGIN: float = 0.2
## Remate: alto en metros y cuánto más ancho que la estela por lado.
const CAP_HEIGHT: float = 0.28
const CAP_MARGIN: float = 0.1
## Alto de la franja de oro (en fracción del alto de la estela y en metros).
const BAND_AT: float = 0.3
const BAND_HEIGHT: float = 0.1
## Alto del sol tallado, en fracción del alto de la estela, y su radio en metros.
const SUN_AT: float = 0.68
const SUN_RADIUS: float = 0.3
## Probabilidad de que una estela entera tenga una grieta al frente (0-1).
const CRACK_CHANCE: float = 0.5
# ------------------------------------------------------------------------------------

var _ruins: TempleRuins
var _rng: RandomNumberGenerator
var _mesh: LowPolyMesh


## `ruins` da las medidas y los colores; `rng` es el generador de las ruinas.
## Todo va a la malla del tercio sur del anillo.
func _init(ruins: TempleRuins, rng: RandomNumberGenerator) -> void:
	_ruins = ruins
	_rng = rng
	_mesh = ruins.mesh_at(PI)


func build() -> void:
	var r := _ruins
	if r.road_stela_spacing <= 0.5:
		return
	var spots: Array[float] = []
	var z := r.gate_z + r.road_stela_spacing
	while z <= r.causeway_end - 1.0:
		spots.append(z)
		z += r.road_stela_spacing
	for index in spots.size():
		for side: float in [-1.0, 1.0]:
			_stela(spots[index], side, index == spots.size() - 1)


## Una estela al lado `side` (-1 oeste, 1 este) de la calzada en `z`, mirando
## a la calzada. Si es del último par, va hundida y ladeada hacia afuera.
func _stela(z: float, side: float, last: bool) -> void:
	var r := _ruins
	var foot := Vector3(side * (r.causeway_width * 0.5 + r.road_stela_margin + SHAFT.x * 0.5),
			0.0, z + _rng.randf_range(-0.3, 0.3))
	foot.y = r.ground_y(foot)
	var height := r.road_stela_height * _rng.randf_range(0.92, 1.05)
	var face := Vector3(-side, 0.0, 0.0)
	var sink := 0.0
	var lean := 0.0
	if last:
		sink = height * r.road_last_sink * _rng.randf_range(0.85, 1.15)
		lean = r.road_last_lean * _rng.randf_range(0.7, 1.2)
	else:
		_plinth(foot)
		foot.y += PLINTH_HEIGHT - 0.03
	# Gira alrededor de su pie, a ras del suelo: lo hundido queda bajo tierra.
	var turn := Basis(Vector3.BACK, -side * lean) \
			* Basis(Vector3.RIGHT, _rng.randf_range(-0.4, 0.4) * lean) \
			* Basis(Vector3.UP, _rng.randf_range(-0.05, 0.05))
	var color := r.stone_color.lerp(r.carving_color, _rng.randf_range(0.2, 0.5))
	if last or _rng.randf() < 0.3:
		color = color.lerp(r.moss_color, _rng.randf_range(0.2, 0.4))
	var up := turn * Vector3.UP
	var base := foot - up * sink
	_mesh.block(Transform3D(turn, base + up * height * 0.5), Vector3(SHAFT.x, height, SHAFT.y), color)
	_mesh.block(Transform3D(turn, base + up * (height + CAP_HEIGHT * 0.5 - 0.02)),
			Vector3(SHAFT.x + CAP_MARGIN * 2.0, CAP_HEIGHT, SHAFT.y + CAP_MARGIN * 2.0), r.carving_color)
	var front := turn * face
	_mesh.block(Transform3D(turn, base + up * height * BAND_AT),
			Vector3(SHAFT.x + 0.04, BAND_HEIGHT, SHAFT.y + 0.04), r.gold_color)
	TempleCarving.sun_disc(_mesh, base + up * height * SUN_AT + front * (SHAFT.x * 0.5 - 0.01), front,
			up, SUN_RADIUS, 0.07, r.carving_color, r.gold_color, r.ember_color)
	if last or _rng.randf() < CRACK_CHANCE:
		_crack(base, up, front, height)
	if last:
		ShrineKit.moss(_mesh, PackedVector3Array([foot + face * 0.6, foot - face * 0.7]), 0.7,
				r.moss_color, _rng)


## El zócalo de una estela, apenas hundido.
func _plinth(foot: Vector3) -> void:
	var r := _ruins
	TempleCarving.frustum(_mesh, foot + Vector3.DOWN * 0.15, PLINTH_HEIGHT + 0.15,
			Vector2(SHAFT.x * 0.5 + PLINTH_MARGIN + 0.06, SHAFT.y * 0.5 + PLINTH_MARGIN + 0.06),
			Vector2(SHAFT.x * 0.5 + PLINTH_MARGIN, SHAFT.y * 0.5 + PLINTH_MARGIN),
			r.stone_dark_color, r.carving_color)


## Una grieta que baja por el frente de la estela desde cerca del remate.
func _crack(base: Vector3, up: Vector3, front: Vector3, height: float) -> void:
	var along := front.cross(up).normalized()
	var points := PackedVector3Array()
	var offset := _rng.randf_range(-0.25, 0.25)
	for index in 4:
		var y := height - 0.1 - float(index) * minf(height * 0.2, 0.55)
		points.append(base + up * y + front * (SHAFT.x * 0.5 + 0.012) + along * offset)
		offset = clampf(offset + _rng.randf_range(-0.15, 0.15), -0.4, 0.4)
	TempleCarving.strip(_mesh, points, front, 0.08, 0.03, _ruins.crack_color)
