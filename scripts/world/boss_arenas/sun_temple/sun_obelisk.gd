class_name SunObelisk
extends Node3D
## Un obelisco del sol para el borde de la plaza del Templo del sol: un pilar
## cuadrado que se angosta hacia arriba sobre un pie de dos escalones, con un
## sol de oro cerca de la punta en el frente (+Z), tres bandas talladas y un
## surco en cada cara que baja del sol al pie (se llena de lava en el
## infierno). La punta está despuntada; con `snap_chance` el obelisco está
## partido a SNAP_SHARE de su alto y la parte de arriba yace a un costado
## (nunca hacia el frente). Glifos a los lados del surco del frente, musgo y
## cascotes al pie.
##
## El origen está a ras de suelo bajo el centro; mira hacia +Z (ponerlo
## mirando al centro de la plaza). La huella del pie es de 2,6 m de lado y la
## punta caída llega hasta 6 m a un costado y apenas 1,5 m hacia el frente.
## No choca. Todo sale de `shape_seed`.

## Alto para el que están pensadas las medidas de abajo, en metros.
const DESIGN_HEIGHT: float = 9.0
## Escalones del pie: alto de arriba y medio lado (medidas del diseño).
const STEP_TOPS: Array[float] = [0.35, 0.85]
const STEP_HALVES: Array[float] = [1.3, 1.0]
## Metros que el pie baja bajo el suelo más bajo de su huella.
const BASE_SINK: float = 0.3
## Medio lado del pilar abajo y donde empieza la punta.
const SHAFT_HALVES := Vector2(0.62, 0.42)
## Alto donde termina el pilar y empieza la punta piramidal.
const SHAFT_TOP: float = 8.3
## Parte del alto donde se parte un obelisco partido (0-1).
const SNAP_SHARE: float = 0.6
## Alto del centro del sol, radio del sol y alto de las tres bandas.
const SUN_HEIGHT: float = 7.4
const SUN_RADIUS: float = 0.28
const BANDS: Array[float] = [2.0, 3.6, 6.4]
const BAND_HEIGHT: float = 0.22
const BAND_PROUD: float = 0.06
## Glifos del frente: altos de cada fila (entre las dos bandas de abajo), a
## cuánto del eje van y su tamaño (medidas del diseño).
const GLYPH_ROWS: Array[float] = [2.45, 2.85, 3.25]
const GLYPH_OFFSET: float = 0.3
const GLYPH_SIZE := Vector3(0.18, 0.26, 0.06)
const JungleParts := preload("res://scripts/world/boss_arenas/sun_temple/jungle_parts.gd")
## Las cuatro caras del pilar.
const FACES: Array[Vector3] = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]

@export_group("Forma")
## Semilla de la forma: la misma semilla da el mismo obelisco.
@export var shape_seed: int = 0
## Alto hasta la punta, en metros (todo escala con él).
@export_range(3.0, 20.0, 0.5) var height: float = 9.0
## Probabilidad de que esté partido, con la punta tirada al costado (0-1).
@export_range(0.0, 1.0) var snap_chance: float = 0.25
## Ancho del surco de cada cara, en metros.
@export_range(0.04, 0.4, 0.01) var groove_width: float = 0.12

@export_group("Desgaste")
## Manchas de musgo al pie.
@export_range(0, 16) var moss_patches: int = 7
## Cascotes sueltos al pie, a los costados y atrás.
@export_range(0, 6) var rubble: int = 2

@export_group("Colores")
## Piedra del pilar.
@export var stone_color: Color = Color(0.66, 0.6, 0.5)
## Piedra del pie y de las bandas talladas.
@export var carving_color: Color = Color(0.75, 0.69, 0.58)
## Oro del sol.
@export var gold_color: Color = Color(0.95, 0.74, 0.28)
## Rojo fuego del botón y los rayos del sol.
@export var ember_color: Color = Color(0.92, 0.36, 0.14)
## Fondo de los surcos.
@export var groove_color: Color = Color(0.15, 0.14, 0.13)
## Musgo.
@export var moss_color: Color = Color(0.32, 0.47, 0.22)

var _rng := RandomNumberGenerator.new()
var _scale: float = 1.0
var _triangles: int = 0


func _ready() -> void:
	_rng.seed = shape_seed
	_scale = maxf(height, 1.0) / DESIGN_HEIGHT
	var mesh := LowPolyMesh.new(shape_seed)
	var snapped := _rng.randf() < snap_chance
	_build_base(mesh)
	if snapped:
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var cut := DESIGN_HEIGHT * SNAP_SHARE
		_build_part(mesh, Transform3D.IDENTITY, STEP_TOPS[1], cut, true)
		_build_part(mesh, _fallen_frame(side, cut), cut, DESIGN_HEIGHT, false)
	else:
		_build_part(mesh, Transform3D.IDENTITY, STEP_TOPS[1], DESIGN_HEIGHT, false)
	_build_glyphs(mesh)
	_build_moss(mesh)
	_build_rubble(mesh)
	_triangles = mesh.face_count()
	add_child(mesh.instance("Obelisk"))
	TempleKit.dress_stone(self)


## Triángulos de la malla (para quien mide el costo de la arena).
func triangle_count() -> int:
	return _triangles


## Un punto del diseño, ya escalado.
func _at(design: Vector3) -> Vector3:
	return design * _scale


## Medio lado del pilar a `y` metros del diseño.
func _half_at(y: float) -> float:
	return lerpf(SHAFT_HALVES.x, SHAFT_HALVES.y, (y - STEP_TOPS[1]) / (SHAFT_TOP - STEP_TOPS[1]))


## Los dos escalones del pie. El de abajo baja hasta BASE_SINK bajo el suelo
## más bajo de su huella.
func _build_base(mesh: LowPolyMesh) -> void:
	var terrain := JungleParts.terrain_of(self)
	var lowest := 0.0
	for corner: Vector2 in TempleCarving.CORNERS:
		var spot := _at(Vector3(corner.x, 0.0, corner.y) * STEP_HALVES[0])
		lowest = minf(lowest, JungleParts.ground_y(self, terrain, spot))
	var bottom := lowest - BASE_SINK
	for step in STEP_TOPS.size():
		var top := STEP_TOPS[step] * _scale
		var half := STEP_HALVES[step] * _scale
		TempleCarving.frustum(mesh, Vector3(0.0, bottom, 0.0), top - bottom, Vector2(half, half),
				Vector2(half, half) * 0.96, carving_color.darkened(0.08 * float(1 - step)),
				carving_color)
		bottom = top


## El pedazo del obelisco entre `low` y `high` metros del diseño, puesto con
## `frame` (identidad si está parado). Con `broken_top` termina en una
## rotura dentada; si llega a la punta, la punta va despuntada. Lleva las
## bandas, el sol y los surcos que le tocan.
func _build_part(mesh: LowPolyMesh, frame: Transform3D, low: float, high: float,
		broken_top: bool) -> void:
	var lower := _section(frame, low)
	var top := minf(high, SHAFT_TOP)
	var upper := PackedVector3Array()
	for index in 4:
		var rise := _rng.randf_range(-0.3, 0.25) if broken_top else 0.0
		upper.append(_section(frame, top + rise)[index])
	if low > STEP_TOPS[1] + 0.01:
		var jagged := lower.duplicate()
		for index in 4:
			jagged[index] = _section(frame, low + _rng.randf_range(-0.2, 0.25))[index]
		mesh.cap(jagged, stone_color.lightened(0.2), frame * _at(Vector3(0.0, low + 1.0, 0.0)))
		lower = jagged
	mesh.band(lower, upper, stone_color)
	if broken_top:
		mesh.cap(upper, stone_color.lightened(0.2), frame * _at(Vector3(0.0, low, 0.0)))
	else:
		_build_tip(mesh, frame, upper)
	for y: float in BANDS:
		if y > low + 0.2 and y < top - 0.2:
			var side := (_half_at(y) + BAND_PROUD) * 2.0
			mesh.block(Transform3D(frame.basis, frame * _at(Vector3(0.0, y, 0.0))),
					Vector3(side, BAND_HEIGHT, side) * _scale, carving_color)
	var sun_low := SUN_HEIGHT - SUN_RADIUS * 1.6
	if SUN_HEIGHT > low + 0.4 and SUN_HEIGHT < top - 0.4:
		var face := Vector3(0.0, SUN_HEIGHT, _half_at(SUN_HEIGHT))
		mesh.role = TempleKit.ROLE_GOLD
		TempleCarving.sun_disc(mesh, frame * _at(face), frame.basis * Vector3.BACK,
				frame.basis * Vector3.UP, SUN_RADIUS * _scale, 0.08 * _scale, gold_color,
				ember_color, ember_color)
		mesh.role = TempleKit.ROLE_PLAIN
	# Lejos de las roturas dentadas, que suben o bajan hasta 0,3 m.
	var groove_top := minf(top - 0.35, sun_low) if broken_top else sun_low
	_build_grooves(mesh, frame, low + (0.3 if low > STEP_TOPS[1] + 0.01 else 0.0), groove_top)


## Las cuatro esquinas del pilar a `y` metros del diseño, puestas con `frame`.
func _section(frame: Transform3D, y: float) -> PackedVector3Array:
	var half := _half_at(y)
	var corners := PackedVector3Array()
	for corner: Vector2 in TempleCarving.CORNERS:
		corners.append(frame * _at(Vector3(corner.x * half, y, corner.y * half)))
	return corners


## La punta piramidal sobre las esquinas `ring`, despuntada: la cúspide corrida
## y una esquina saltada, con las dos caras de esa esquina más claras.
func _build_tip(mesh: LowPolyMesh, frame: Transform3D, ring: PackedVector3Array) -> void:
	var apex := frame * _at(Vector3(_rng.randf_range(-0.08, 0.08),
			DESIGN_HEIGHT - _rng.randf_range(0.0, 0.25), _rng.randf_range(-0.08, 0.08)))
	var chipped := _rng.randi() % 4
	var middle := frame * _at(Vector3(0.0, SHAFT_TOP - 1.0, 0.0))
	var corners := ring.duplicate()
	corners[chipped] = corners[chipped].lerp(apex, 0.3)
	for index in 4:
		var next := (index + 1) % 4
		var fresh := index == chipped or next == chipped
		mesh.triangle(corners[index], corners[next], apex,
				stone_color.lightened(0.18) if fresh else stone_color, middle)
	mesh.triangle(ring[(chipped + 3) % 4], ring[chipped], corners[chipped], stone_color.lightened(0.18),
			middle)
	mesh.triangle(ring[chipped], ring[(chipped + 1) % 4], corners[chipped], stone_color.lightened(0.18),
			middle)


## Un surco en cada cara, de `low` a `high` metros del diseño, apenas
## despegado: pide el papel de canal (TempleKit.ROLE_CHANNEL).
func _build_grooves(mesh: LowPolyMesh, frame: Transform3D, low: float, high: float) -> void:
	var from := maxf(low, STEP_TOPS[1]) + 0.05
	if high - from < 0.3:
		return
	mesh.role = TempleKit.ROLE_CHANNEL
	for normal: Vector3 in FACES:
		var bottom := normal * (_half_at(from) + 0.012) + Vector3.UP * from
		var top := normal * (_half_at(high) + 0.012) + Vector3.UP * high
		var facing := (normal + Vector3.UP * (SHAFT_HALVES.x - SHAFT_HALVES.y)
				/ (SHAFT_TOP - STEP_TOPS[1])).normalized()
		TempleCarving.strip(mesh, PackedVector3Array([frame * _at(bottom), frame * _at(top)]),
				frame.basis * facing, groove_width, groove_width, groove_color)
	mesh.role = TempleKit.ROLE_PLAIN


## Dónde yace la parte de arriba de un obelisco partido a `cut` metros del
## diseño: tendida hacia el costado `side`, con la rotura junto al pie, la
## punta un poco hacia atrás (nunca hacia el frente) y una cara apoyada.
func _fallen_frame(side: float, cut: float) -> Transform3D:
	var lie := Basis(Vector3.UP, side * _rng.randf_range(0.1, 0.45)) \
			* Basis(Vector3.BACK, -side * PI * 0.5)
	# Apenas hundida: el pilar se angosta y la punta no queda en el aire.
	var rest := _half_at(cut) * 0.85
	var spot := _at(Vector3(side * (STEP_HALVES[0] + 0.3), rest, _rng.randf_range(-0.6, 0.3)))
	var at := Transform3D(lie, spot)
	return at * Transform3D(Basis.IDENTITY, -_at(Vector3(0.0, cut, 0.0)))


## Manchas de musgo en el suelo alrededor del pie y matas chicas en el
## escalón de abajo, más hacia atrás que hacia el frente.
func _build_moss(mesh: LowPolyMesh) -> void:
	var terrain := JungleParts.terrain_of(self)
	var ground := PackedVector3Array()
	var step := PackedVector3Array()
	for index in moss_patches:
		var angle := _rng.randf() * TAU
		var on_step := index % 3 == 0
		var reach := STEP_HALVES[1] + 0.15 if on_step else STEP_HALVES[0] + _rng.randf_range(0.15, 0.5)
		var spot := _at(Vector3(cos(angle), 0.0, sin(angle) * 0.9 - 0.1) * reach)
		if on_step:
			spot.y = (STEP_TOPS[0] + 0.004 * float(index)) * _scale
			step.append(spot)
		else:
			spot.y = JungleParts.ground_y(self, terrain, spot) + 0.004 * float(index)
			ground.append(spot)
	ShrineKit.moss(mesh, ground, 0.5 * _scale, moss_color, _rng)
	ShrineKit.moss(mesh, step, 0.14 * _scale, moss_color, _rng)


## Dos columnas de glifos tallados en el frente, a los lados del surco, entre
## las dos bandas de abajo (siempre en la parte que queda parada).
func _build_glyphs(mesh: LowPolyMesh) -> void:
	var tilt := Basis(Vector3.RIGHT, -atan((SHAFT_HALVES.x - SHAFT_HALVES.y)
			/ (SHAFT_TOP - STEP_TOPS[1])))
	for y: float in GLYPH_ROWS:
		for side: float in [-1.0, 1.0]:
			var at := Vector3(side * GLYPH_OFFSET, y, _half_at(y) + GLYPH_SIZE.z * 0.3)
			mesh.block(Transform3D(tilt, _at(at)), GLYPH_SIZE * _scale,
					carving_color.lerp(stone_color, _rng.randf_range(0.0, 0.5)))


## Cascotes al pie, a los costados y atrás (nunca hacia el frente).
func _build_rubble(mesh: LowPolyMesh) -> void:
	var terrain := JungleParts.terrain_of(self)
	for _piece in rubble:
		var angle := _rng.randf_range(PI * 0.9, TAU + PI * 0.1)
		var spot := _at(Vector3(cos(angle), 0.0, sin(angle)) * _rng.randf_range(1.5, 2.1))
		var size := Vector3(_rng.randf_range(0.3, 0.55), _rng.randf_range(0.2, 0.35),
				_rng.randf_range(0.25, 0.45)) * _scale
		spot.y = JungleParts.ground_y(self, terrain, spot) + size.y * 0.3
		var turn := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.3, 0.3))
		mesh.block(Transform3D(turn, spot), size, stone_color.darkened(_rng.randf_range(0.05, 0.15)))
