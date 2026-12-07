extends RefCounted
## Lo que hay ENCIMA de las gradas del Templo del sol (ver TempleTerraces): el
## montón de bloques de cada derrumbe (con lo que quedó del primer escalón y
## algún sillar entero tumbado), las estelas que marcan cada abertura, estelas
## sueltas (algunas partidas, con la punta tirada al lado) y tambores de
## columna caídos o de pie. Las cantidades, medidas y colores son exports de
## TempleTerraces; ninguna escena usa este script.

const Terraces := preload("res://scripts/world/boss_arenas/sun_temple/temple_terraces.gd")
const TerraceBlocks := preload(
		"res://scripts/world/boss_arenas/sun_temple/temple_terraces/terrace_blocks.gd")

# --- edita aquí ---------------------------------------------------------------------
## Medio ancho (de costado) y medio fondo de una estela abajo y arriba, en metros.
const STELA_BOTTOM := Vector2(0.42, 0.22)
const STELA_TOP := Vector2(0.34, 0.18)
## Alto del zócalo de una estela, en metros.
const STELA_BASE: float = 0.3
## Probabilidad de que una estela suelta esté partida (0-1).
const BROKEN_CHANCE: float = 0.4
## Cuánto más alta es una estela que marca una abertura (1 = igual).
const FLANK_SCALE: float = 1.3
## Metros mínimos entre dos cosas puestas sobre las pisadas.
const SPACING: float = 2.6
## Intentos para ubicar cada estela o tambor.
const TRIES: int = 8
## Lados de un tambor de columna, y su largo en radios (mínimo, máximo).
const DRUM_SIDES: int = 8
const DRUM_LENGTH: Vector2 = Vector2(1.2, 1.8)
## Probabilidad de que un tambor esté de pie (0-1).
const UPRIGHT_CHANCE: float = 0.35
## Sillares enteros tumbados en cada derrumbe (mínimo, máximo).
const TOPPLED: Vector2i = Vector2i(1, 3)
## Probabilidad de que quede un pedazo del primer escalón en cada metro de derrumbe (0-1).
const STUB_CHANCE: float = 0.45
# ------------------------------------------------------------------------------------

var _t: Terraces
var _rng: RandomNumberGenerator
var _used := PackedVector3Array()


## `terraces` da las medidas y los colores; `rng` es su generador.
func _init(terraces: Terraces, rng: RandomNumberGenerator) -> void:
	_t = terraces
	_rng = rng


## El derrumbe entre los ángulos `span`: lo que queda del primer escalón,
## sillares enteros tumbados y un montón de bloques que sube hacia atrás.
func rubble_heap(span: Vector2) -> void:
	var inner := _t.step_front(0)
	var outer := _t.outer_radius()
	var middle := (inner + outer) * 0.5
	var length := (span.y - span.x) * middle
	var mesh := _t.mesh_at((span.x + span.y) * 0.5)
	for index in floori(length):
		if _rng.randf() < STUB_CHANCE:
			_stub(mesh, Vector2(span.x + float(index) / middle,
					span.x + minf(float(index) + 1.0, length) / middle))
	for _slab in _rng.randi_range(TOPPLED.x, TOPPLED.y):
		_toppled(mesh, _rng.randf_range(span.x, span.y))
	var top := _t.step_top(_t.step_count - 1)
	for _piece in roundi(length * _t.rubble_per_meter):
		var reach := _rng.randf_range(inner + 0.8, outer - 1.1)
		var theta := _rng.randf_range(span.x, span.y)
		var spot := Terraces.polar(theta, reach)
		var heap := (reach - inner) / maxf(outer - inner, 0.1) * top * 0.75
		spot.y = _t.ground_y(spot) + heap * _rng.randf_range(0.35, 1.0)
		TerraceBlocks.rubble(_t.mesh_at(theta), _rng, spot, Vector2(0.5, 1.4),
				_t.stone_color.lerp(_t.stone_dark_color, _rng.randf_range(0.2, 0.7)))
		if _rng.randf() < 0.2:
			TerraceBlocks.tuft(_t.mesh_at(theta), _rng, spot + Vector3.UP * 0.2, _t.grass_color)


## Estelas que marcan las aberturas (`flanks`), estelas sueltas y tambores
## sobre los sillares enteros (`tops`, por escalón).
func dress(tops: Array[Array], flanks: Array[Vector4]) -> void:
	for flank: Vector4 in flanks:
		_used.append(Terraces.polar(flank.x, flank.y))
		_stela(flank.x, flank.y, flank.z, _t.stela_height * FLANK_SCALE, false, true)
	for _stela_index in _t.stela_count:
		var spot := _free_spot(tops)
		if spot != Vector3.INF:
			_stela(spot.x, spot.y, spot.z, _t.stela_height * _rng.randf_range(0.85, 1.1),
					_rng.randf() < BROKEN_CHANCE, false)
	for _drum in _t.drum_count:
		var spot := _free_spot(tops)
		if spot != Vector3.INF:
			_drum_at(spot.x, spot.y, spot.z)


# --- privados ---------------------------------------------------------------------

## Un lugar libre sobre un sillar entero: (ángulo, radio del medio de la
## pisada, alto), o Vector3.INF si no lo encuentra.
func _free_spot(tops: Array[Array]) -> Vector3:
	for _try in TRIES:
		var step := _rng.randi_range(0, tops.size() - 1)
		var row: Array = tops[step]
		if row.is_empty():
			continue
		var top: Vector3 = row[_rng.randi_range(0, row.size() - 1)]
		var theta := (top.x + top.y) * 0.5
		var radius := _t.step_front(step) + _t.step_depth * 0.5
		var at := Terraces.polar(theta, radius)
		var crowded := false
		for other: Vector3 in _used:
			if other.distance_to(at) < SPACING:
				crowded = true
				break
		if not crowded:
			_used.append(at)
			return Vector3(theta, radius, top.z)
	return Vector3.INF


## Una estela que mira a la plaza sobre su zócalo, con un rombo de oro tallado
## (o un sol, si marca una abertura). Si está partida, la punta queda clara y
## el pedazo de arriba, tirado al lado sobre la pisada.
func _stela(theta: float, radius: float, base_y: float, height: float, broken: bool,
		flank: bool) -> void:
	var mesh := _t.mesh_at(theta)
	var front := -Terraces.polar(theta, 1.0)
	var foot := Terraces.polar(theta, radius) + Vector3.UP * base_y
	# Girada así, la X del tronco corre a lo largo del anillo y su Z mira a la plaza.
	var yaw := -theta
	TempleCarving.frustum(mesh, foot + Vector3.DOWN * 0.1, STELA_BASE + 0.1,
			STELA_BOTTOM + Vector2(0.14, 0.14), STELA_BOTTOM + Vector2(0.1, 0.1),
			_t.stone_dark_color, _t.carving_color, yaw)
	var tall := height * (_rng.randf_range(0.4, 0.65) if broken else 1.0)
	var top_half := STELA_BOTTOM.lerp(STELA_TOP, tall / height)
	var color := _t.stone_color.lerp(_t.carving_color, 0.4)
	if _rng.randf() < 0.3:
		color = color.lerp(_t.moss_color, 0.3)
	TempleCarving.frustum(mesh, foot + Vector3.UP * (STELA_BASE - 0.02), tall, STELA_BOTTOM,
			top_half, color, _t.carving_color.lightened(0.12) if broken else _t.carving_color, yaw)
	if not broken:
		TempleCarving.frustum(mesh, foot + Vector3.UP * (STELA_BASE + tall - 0.03), 0.22, top_half,
				top_half * 0.55, _t.carving_color, _t.carving_color, yaw)
	var mark_y := minf(height * 0.62, tall - 0.4)
	var face := foot + Vector3.UP * (STELA_BASE + mark_y) \
			+ front * (lerpf(STELA_BOTTOM.y, STELA_TOP.y, mark_y / height) - 0.01)
	if flank:
		TempleCarving.sun_disc(mesh, face, front, Vector3.UP, 0.26, 0.06, _t.carving_color,
				_t.gold_color, _t.ember_color)
	elif mark_y > 0.3:
		var side := Vector3.UP.cross(front).normalized()
		mesh.role = TempleKit.ROLE_GOLD
		TempleCarving.prism(mesh, PackedVector3Array([face + side * 0.16, face + Vector3.UP * 0.2,
				face - side * 0.16, face + Vector3.DOWN * 0.2]), front, 0.06, _t.gold_color)
		mesh.role = TempleKit.ROLE_PLAIN
	if broken:
		var along := Vector3(cos(theta), 0.0, sin(theta)) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var piece := Vector3(clampf(height - tall, 0.5, 1.3), top_half.y * 2.0, top_half.x * 2.0)
		var spot := foot + along * 1.2 + Vector3.UP * piece.y * 0.45
		mesh.block(Transform3D(Basis(Vector3.UP, yaw + _rng.randf_range(-0.4, 0.4)), spot), piece,
				color)


## Un tambor de columna: de pie, o tumbado de costado (hundido apenas en la pisada).
func _drum_at(theta: float, radius: float, base_y: float) -> void:
	var mesh := _t.mesh_at(theta)
	var size := _t.drum_radius * _rng.randf_range(0.85, 1.1)
	var length := size * _rng.randf_range(DRUM_LENGTH.x, DRUM_LENGTH.y)
	var foot := Terraces.polar(theta, radius) + Vector3.UP * base_y
	var color := _t.carving_color.lerp(_t.stone_color, _rng.randf_range(0.2, 0.7))
	if _rng.randf() < UPRIGHT_CHANCE:
		_drum(mesh, foot + Vector3.DOWN * 0.03, foot + Vector3.UP * length, size, color)
		if _rng.randf() < 0.5:
			ShrineKit.moss(mesh, PackedVector3Array([foot + Vector3.UP * length]), size * 0.7,
					_t.moss_color, _rng)
		return
	var along := Vector3(cos(theta), 0.0, sin(theta)).rotated(Vector3.UP,
			_rng.randf_range(-0.6, 0.6))
	var axis := foot + Vector3.UP * size * 0.92
	_drum(mesh, axis - along * length * 0.5, axis + along * length * 0.5, size, color)


## Un cilindro de DRUM_SIDES lados de `from` a `to`, tapado en las dos puntas.
func _drum(mesh: LowPolyMesh, from: Vector3, to: Vector3, size: float, color: Color) -> void:
	var axis := (to - from).normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var other := axis.cross(side)
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	var turn := _rng.randf() * TAU
	for index in DRUM_SIDES:
		var angle := turn + TAU * float(index) / float(DRUM_SIDES)
		var spoke := (side * cos(angle) + other * sin(angle)) * size
		low.append(from + spoke)
		high.append(to + spoke)
	var middle := (from + to) * 0.5
	mesh.band(low, high, color)
	mesh.cap(low, color.darkened(0.08), middle)
	mesh.cap(high, color.lightened(0.05), middle)


## Lo que quedó del primer escalón en un metro de derrumbe: un pedazo bajo.
func _stub(mesh: LowPolyMesh, span: Vector2) -> void:
	var front := _t.step_front(0) + _rng.randf_range(0.0, 0.3)
	var theta := (span.x + span.y) * 0.5
	var ground := _t.ground_y(Terraces.polar(theta, front + 1.0))
	var out := Terraces.polar(theta, 1.0)
	var along := Vector3(cos(theta), 0.0, sin(theta))
	var tall := _rng.randf_range(0.25, 0.6)
	var depth := _rng.randf_range(1.0, 2.2)
	var length := (span.y - span.x) * front - _t.joint_width
	var center := out * (front + depth * 0.5) + Vector3.UP * (ground + (tall - _t.ground_sink) * 0.5)
	mesh.block(Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.06, 0.06))
			* Basis(out, Vector3.UP, along), center),
			Vector3(depth, tall + _t.ground_sink, maxf(length, 0.3)),
			_t.stone_color.lerp(_t.stone_dark_color, _rng.randf_range(0.0, 0.4)))


## Un sillar entero tumbado en el derrumbe: caído hacia la plaza sobre los
## demás, ladeado.
func _toppled(mesh: LowPolyMesh, theta: float) -> void:
	var out := Terraces.polar(theta, 1.0)
	var along := Vector3(cos(theta), 0.0, sin(theta))
	var reach := _rng.randf_range(_t.step_front(0) + 2.0, _t.outer_radius() - 2.2)
	var spot := out * reach
	spot.y = _t.ground_y(spot) + _rng.randf_range(0.2, 0.7)
	var turn := Basis(Vector3.UP, _rng.randf_range(-0.5, 0.5)) * Basis(along, _rng.randf_range(0.2, 0.5)) \
			* Basis(out, Vector3.UP, along)
	mesh.block(Transform3D(turn, spot), Vector3(_rng.randf_range(1.6, 2.4), 0.8,
			_rng.randf_range(2.0, 3.0)), _t.stone_color.lerp(_t.tread_color, 0.3))
