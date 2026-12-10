class_name RuinGate
extends RefCounted
## La puerta sur de un TempleRuins y la calzada que sale por ella. La puerta:
## dos pilares cuadrados de tambores de piedra (cada uno apenas corrido, como
## asentado por los siglos) con soles y plumas tallados, un capitel con franja
## de oro y un dintel tallado por las dos caras. Una punta del dintel está
## partida: se ladeó sobre su pilar y le falta la esquina de arriba, que quedó
## tirada al pie. La calzada: losas de piedra (solo dibujo) entre dos filas de
## piedras de borde, con alguna losa que falta o partida y maleza en las
## juntas. Lo crea TempleRuins con .new(); las medidas y colores son exports
## de él, que esta clase lee de las ruinas que recibe.

## Tambores de cada pilar.
const DRUMS: int = 5
## Alto del zócalo y del capitel de cada pilar, en metros.
const PLINTH_HEIGHT: float = 0.6
const CAPITAL_HEIGHT: float = 0.6
## Hueco de la grieta del dintel, en metros.
const LINTEL_GAP: float = 0.1
## Ancho de las piedras de borde de la calzada, en metros.
const KERB_WIDTH: float = 0.45
## Grueso de una losa de la calzada y cuánto asoma sobre el suelo, en metros.
const FLAG_THICKNESS: float = 0.14
const FLAG_LIFT: float = 0.06
## Junta entre losas, en metros: por ahí asoma el pasto del suelo.
const FLAG_JOINT: float = 0.07
## Probabilidad de que una losa esté partida en dos (0-1).
const CRACKED_FLAG_CHANCE: float = 0.08
## Lianas que cuelgan del dintel hacia la plaza.
const LINTEL_VINES: int = 3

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
	# El dintel va derecho: los dos pilares llegan a la altura del suelo más alto.
	var level := -INF
	for side: float in [-1.0, 1.0]:
		level = maxf(level, r.ground_y(Vector3(side * r.gate_pillar_x, 0.0, r.gate_z)))
	for side: float in [-1.0, 1.0]:
		_pillar(side * r.gate_pillar_x, level)
	_lintel(level)
	_causeway()


## Un pilar: zócalo, tambores, capitel con franja de oro, un sol tallado
## arriba en cada cara (la de la plaza y la de la calzada) y un abanico de
## plumas abajo, del lado de la plaza.
func _pillar(x: float, level: float) -> void:
	var r := _ruins
	var axis := Vector3(x, 0.0, r.gate_z)
	var ground := r.ground_y(axis)
	var half := r.gate_pillar_width * 0.5
	TempleCarving.frustum(_mesh, axis + Vector3.UP * (ground - 0.3), PLINTH_HEIGHT + 0.3,
			Vector2.ONE * (half + 0.3), Vector2.ONE * (half + 0.22), r.stone_dark_color,
			r.carving_color)
	var shaft_bottom := ground + PLINTH_HEIGHT
	var shaft_top := level + r.gate_height - CAPITAL_HEIGHT
	var drum := (shaft_top - shaft_bottom) / float(DRUMS)
	for index in DRUMS:
		var shift := Vector3(_rng.randf_range(-0.04, 0.04), 0.0, _rng.randf_range(-0.04, 0.04))
		var color := r.stone_color.lerp(r.stone_dark_color, _rng.randf_range(0.0, 0.3))
		if index < 2 and _rng.randf() < 0.5:
			color = color.lerp(r.moss_color, _rng.randf_range(0.2, 0.45))
		_mesh.block(Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.03, 0.03)),
				axis + shift + Vector3.UP * (shaft_bottom + drum * (float(index) + 0.5))),
				Vector3(half * 2.0, drum, half * 2.0), color)
	TempleCarving.frustum(_mesh, axis + Vector3.UP * shaft_top, CAPITAL_HEIGHT,
			Vector2.ONE * half * 1.02, Vector2.ONE * (half + 0.25), r.carving_color, r.carving_color)
	TempleCarving.frustum(_mesh, axis + Vector3.UP * (shaft_top + CAPITAL_HEIGHT * 0.35), 0.1,
			Vector2.ONE * (half + 0.16), Vector2.ONE * (half + 0.16), r.gold_color, r.gold_color)
	for normal: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
		TempleCarving.sun_disc(_mesh, axis + normal * (half - 0.02) + Vector3.UP * (shaft_top - 1.0),
				normal, Vector3.UP, 0.5, 0.12, r.carving_color, r.gold_color, r.ember_color)
	TempleCarving.feather_fan(_mesh, axis + Vector3.FORWARD * (half - 0.02)
			+ Vector3.UP * (shaft_bottom + 1.6), Vector3.FORWARD, Vector3.UP, 1.1, 0.12,
			r.carving_color, r.ember_color)


## El dintel sobre los pilares, tallado por las dos caras (un sol al medio y
## abanicos de plumas a los lados), con una cornisa encima, musgo y lianas.
## Una de sus puntas está partida (ver _broken_end).
func _lintel(level: float) -> void:
	var r := _ruins
	var bottom := level + r.gate_height
	var reach := r.gate_pillar_x + r.gate_pillar_width * 0.5 + 0.12
	var depth := r.gate_pillar_width + 0.2
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	var crack := side * (r.gate_pillar_x - r.gate_pillar_width * 0.3)
	# El tramo entero va de la punta sana hasta la grieta.
	var whole := (Vector2(-reach, crack - LINTEL_GAP * 0.5) if side > 0.0
			else Vector2(crack + LINTEL_GAP * 0.5, reach))
	var middle := (whole.x + whole.y) * 0.5
	var center_y := bottom + r.lintel_height * 0.5
	_mesh.block(Transform3D(Basis.IDENTITY, Vector3(middle, center_y, r.gate_z)),
			Vector3(whole.y - whole.x, r.lintel_height, depth), r.carving_color)
	var roof := bottom + r.lintel_height + 0.1
	_mesh.block(Transform3D(Basis.IDENTITY, Vector3(middle, roof, r.gate_z)),
			Vector3(whole.y - whole.x, 0.22, depth + 0.25), r.stone_color)
	for normal: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
		var face := Vector3(0.0, center_y, r.gate_z) + normal * (depth * 0.5 - 0.02)
		TempleCarving.sun_disc(_mesh, face, normal, Vector3.UP, r.lintel_height * 0.36, 0.14,
				r.carving_color, r.gold_color, r.ember_color)
		for fan: float in [-1.0, 1.0]:
			TempleCarving.feather_fan(_mesh, face + Vector3.RIGHT * fan * 2.3, normal, Vector3.UP,
					r.lintel_height * 0.78, 0.12, r.carving_color, r.ember_color)
		_lintel_crack(normal, Vector3(crack - side * (LINTEL_GAP * 0.5 + 0.06), bottom, r.gate_z)
				+ normal * (depth * 0.5 + 0.012))
	_broken_end(side, absf(crack) + LINTEL_GAP * 0.5, reach, bottom, depth)
	var top := roof + 0.11
	ShrineKit.moss(_mesh, PackedVector3Array([Vector3(lerpf(whole.x, whole.y, 0.25), top, r.gate_z),
			Vector3(lerpf(whole.x, whole.y, 0.7), top + 0.01, r.gate_z)]), 0.5, r.moss_color, _rng)
	for _vine in LINTEL_VINES:
		_lintel_vine(lerpf(whole.x + 0.4, whole.y - 0.4, _rng.randf()), roof, depth)


## La punta partida del dintel, de `from` a `to` metros del centro hacia
## `side`: más baja (le falta la esquina de arriba) y ladeada hacia afuera,
## hundida en su capitel. El pedazo que le falta quedó tirado al pie del pilar.
func _broken_end(side: float, from: float, to: float, bottom: float, depth: float) -> void:
	var r := _ruins
	var length := to - from
	var tall := r.lintel_height * 0.72
	var center := Vector3(side * (from + length * 0.5), bottom + tall * 0.5 - 0.06, r.gate_z)
	_mesh.block(Transform3D(Basis(Vector3.BACK, -side * 0.07), center),
			Vector3(length, tall, depth * 0.96), r.carving_color.darkened(0.06))
	var fallen := Vector3(side * (to + 0.7), 0.0, r.gate_z + _rng.randf_range(-1.4, 1.4))
	fallen.y = r.ground_y(fallen) + 0.22
	_mesh.block(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.4),
			fallen), Vector3(0.9, 0.55, 0.8), r.carving_color.darkened(0.1))


## La grieta que baja por una cara del dintel junto a la punta partida, desde
## `foot` (abajo) hasta arriba.
func _lintel_crack(normal: Vector3, foot: Vector3) -> void:
	var points := PackedVector3Array()
	for index in 4:
		var y := _ruins.lintel_height * float(index) / 3.0
		points.append(foot + Vector3.UP * y + Vector3.RIGHT * _rng.randf_range(-0.08, 0.08))
	TempleCarving.strip(_mesh, points, normal, 0.1, 0.06, _ruins.crack_color)


## Una liana que cae de la cornisa del dintel por el lado de la plaza, por
## delante de los relieves.
func _lintel_vine(x: float, roof: float, depth: float) -> void:
	var r := _ruins
	var hang := Vector3(x, 0.0, r.gate_z) + Vector3.FORWARD * (depth * 0.5 + 0.25)
	var length := _rng.randf_range(1.0, 2.6)
	var points := PackedVector3Array([hang + Vector3.UP * (roof + 0.12),
			hang + Vector3.UP * (roof - length * 0.4) + Vector3.RIGHT * _rng.randf_range(-0.2, 0.2),
			hang + Vector3.UP * (roof - length) + Vector3.RIGHT * _rng.randf_range(-0.3, 0.3)])
	var width := _rng.randf_range(0.3, 0.5)
	TempleCarving.strip(_mesh, points, Vector3.FORWARD, width, width * 0.45,
			r.vine_color.lerp(r.moss_color, _rng.randf() * 0.4))


## La calzada: filas de losas de una punta a la otra, sus piedras de borde y
## matas de maleza.
func _causeway() -> void:
	var r := _ruins
	var paved := r.causeway_width * 0.5 - KERB_WIDTH
	var z := r.causeway_start
	while r.causeway_end - z > 0.3:
		var row := minf(_rng.randf_range(1.1, 1.6), r.causeway_end - z)
		_flag_row(Vector2(z, z + row), paved)
		z += row
	for side: float in [-1.0, 1.0]:
		_kerb(side)
	for _weed in r.causeway_weeds:
		var at := Vector3(_rng.randf_range(-r.causeway_width, r.causeway_width) * 0.5, 0.0,
				_rng.randf_range(r.causeway_start, r.causeway_end))
		at.y = r.ground_y(at) + FLAG_LIFT * 0.5
		_tuft(at)


## Una fila de losas entre `rows.x` y `rows.y` (en Z), a lo ancho de lo
## empedrado. Donde falta una losa crece una mata; en los últimos
## causeway_fade metros faltan cada vez más, hasta la mitad.
func _flag_row(rows: Vector2, paved: float) -> void:
	var r := _ruins
	var fade := clampf((rows.x - (r.causeway_end - r.causeway_fade)) / maxf(r.causeway_fade, 0.1),
			0.0, 1.0)
	var missing := r.missing_flag_chance + (0.5 - r.missing_flag_chance) * fade
	var x := -paved
	while paved - x > 0.2:
		var width := _rng.randf_range(1.2, 2.2)
		if paved - x - width < 0.6:
			width = paved - x
		var cell := Rect2(x, rows.x, width, rows.y - rows.x).grow(-FLAG_JOINT * 0.5)
		x += width
		if _rng.randf() < missing:
			var hole := Vector3(cell.get_center().x, 0.0, cell.get_center().y)
			hole.y = _ruins.ground_y(hole)
			_tuft(hole)
		elif _rng.randf() < CRACKED_FLAG_CHANCE:
			for piece: Rect2 in _split(cell):
				_flag(piece)
		else:
			_flag(cell)


## Las dos mitades de una losa partida a lo largo de su lado más largo.
func _split(cell: Rect2) -> Array[Rect2]:
	var cut := _rng.randf_range(0.35, 0.65)
	var gap := 0.05
	if cell.size.x >= cell.size.y:
		var left := cell.size.x * cut - gap * 0.5
		return [Rect2(cell.position, Vector2(left, cell.size.y)),
				Rect2(cell.position + Vector2(left + gap, 0.0),
						Vector2(cell.size.x - left - gap, cell.size.y))]
	var near := cell.size.y * cut - gap * 0.5
	return [Rect2(cell.position, Vector2(cell.size.x, near)),
			Rect2(cell.position + Vector2(0.0, near + gap), Vector2(cell.size.x, cell.size.y - near - gap))]


## Una losa sobre el rectángulo `cell` (X, Z), apenas ladeada y con su propio
## tono; alguna con musgo.
func _flag(cell: Rect2) -> void:
	var r := _ruins
	var center := Vector3(cell.get_center().x, 0.0, cell.get_center().y)
	center.y = r.ground_y(center) + FLAG_LIFT + _rng.randf_range(0.0, 0.025) - FLAG_THICKNESS * 0.5
	var turn := Basis(Vector3.RIGHT, _rng.randf_range(-0.025, 0.025)) \
			* Basis(Vector3.BACK, _rng.randf_range(-0.025, 0.025))
	var color := r.carving_color.lerp(r.stone_color, _rng.randf_range(0.0, 0.6))
	if _rng.randf() < 0.12:
		color = color.lerp(r.moss_color, _rng.randf_range(0.3, 0.5))
	_mesh.block(Transform3D(turn, center), Vector3(cell.size.x, FLAG_THICKNESS, cell.size.y), color)


## Una fila de piedras de borde a un lado de la calzada; se corta junto a los
## zócalos de los pilares de la puerta.
func _kerb(side: float) -> void:
	var r := _ruins
	var x := side * (r.causeway_width * 0.5 - KERB_WIDTH * 0.5)
	var plinth := r.gate_pillar_width * 0.5 + 0.35
	var z := r.causeway_start
	while r.causeway_end - z > 0.3:
		var length := minf(_rng.randf_range(1.4, 2.4), r.causeway_end - z)
		if z > r.gate_z + plinth or z + length < r.gate_z - plinth:
			var center := Vector3(x, 0.0, z + length * 0.5)
			center.y = r.ground_y(center) - 0.04
			_mesh.block(Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.03, 0.03)), center),
					Vector3(KERB_WIDTH, 0.32, length - 0.08),
					r.stone_color.lerp(r.stone_dark_color, _rng.randf_range(0.1, 0.5)))
		z += length


## Una mata de maleza: tres hojas cruzadas, visibles de los dos lados.
func _tuft(at: Vector3) -> void:
	var color := _ruins.weed_color.lerp(_ruins.moss_color, _rng.randf())
	for _blade in 3:
		var turn := _rng.randf() * TAU
		var side := Vector3(cos(turn), 0.0, sin(turn))
		var facing := side.cross(Vector3.UP)
		var tip := at + Vector3.UP * _rng.randf_range(0.25, 0.55) \
				+ side * _rng.randf_range(-0.12, 0.12) + facing * _rng.randf_range(-0.1, 0.1)
		# Dos veces, una por cara: LowPolyMesh dibuja un solo lado.
		_mesh.triangle(at - side * 0.07, at + side * 0.07, tip, color, at + facing)
		_mesh.triangle(at - side * 0.07, at + side * 0.07, tip, color.darkened(0.15), at - facing)
