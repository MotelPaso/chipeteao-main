class_name ColossusStatue
extends Node3D
## Un gigante de piedra sentado en su trono, sin cabeza: la cabeza es la que
## yace en la plaza (ColossalHead) y este es el cuerpo del que cayó. Basalto
## con bandas ocre, incrustaciones de jade y oro como la cabeza: un gran sol de
## oro en el pecho y oro en muñecas y tobillos, que se ponen al rojo con el
## infierno de Mythos. Musgo en los hombros, el regazo y lo alto del trono;
## grietas, cascotes y, según la semilla, un antebrazo roto tirado a sus pies.
##
## El origen está a ras de suelo bajo el centro del trono; mira hacia +Z. A
## `height` = 15 la huella es de 9 m de ancho (X ±4,5) por 11 m de fondo (Z de
## -3 a +8: el respaldo atrás, las rodillas y los pies adelante). Todo escala
## con `height`. No choca. El cuerpo lo arma colossus_statue/colossus_figure.gd.
## Todo sale de `shape_seed`.

## Alto para el que están pensadas las medidas del trono, en metros.
const DESIGN_HEIGHT: float = 15.0
## Estrado de dos escalones: medio ancho, Z de atrás y de adelante y alto de
## arriba de cada uno (medidas del diseño).
const DAIS_LOW := Vector4(4.5, -3.0, 8.0, 0.5)
const DAIS_HIGH := Vector4(4.2, -2.8, 7.6, 0.9)
## Metros que el estrado baja bajo el suelo más bajo de su huella.
const DAIS_SINK: float = 0.4
## Asiento y respaldo del trono: medio ancho, Z de atrás, Z de adelante del
## asiento, alto del asiento, Z de adelante del respaldo y alto del respaldo.
const THRONE_HALF: float = 4.0
const THRONE_BACK: float = -2.8
const SEAT_FRONT: float = 2.6
const SEAT_TOP: float = 5.2
const BACKREST_FRONT: float = -1.4
const BACKREST_TOP: float = 11.8
## Alto de las dos bandas talladas del asiento.
const SEAT_BANDS: Array[float] = [1.65, 4.7]
## Cuánto sobresale una banda tallada, en metros del diseño.
const BAND_PROUD: float = 0.1
## Grietas como mucho y tramos de cada una.
const MAX_CRACKS: int = 9
const CRACK_SEGMENTS: int = 3
const JungleParts := preload("res://scripts/world/boss_arenas/sun_temple/jungle_parts.gd")
const ColossusFigure := preload("res://scripts/world/boss_arenas/sun_temple/colossus_statue/colossus_figure.gd")

@export_group("Forma")
## Semilla de la forma: la misma semilla da la misma estatua.
@export var shape_seed: int = 0
## Alto sentado hasta lo más alto del cuello roto, en metros (todo escala con él).
@export_range(6.0, 30.0, 0.5) var height: float = 15.0
## Qué antebrazo está roto y tirado a sus pies.
@export_enum("Según la semilla", "Izquierdo", "Derecho", "Ninguno") var broken_forearm: int = 0

@export_group("Desgaste")
## Grietas en el trono y el cuello (0 = ninguna, 1 = muchas).
@export_range(0.0, 1.0) var crack_amount: float = 0.6
## Musgo en hombros, regazo y trono (0 = nada, 1 = mucho).
@export_range(0.0, 1.0) var moss_amount: float = 0.5
## Cascotes sueltos sobre el estrado y a su pie.
@export_range(0, 16) var fragments: int = 7

@export_group("Colores")
## Basalto gastado del gigante (el mismo de la cabeza caída).
@export var stone_color: Color = Color(0.46, 0.45, 0.42)
## Piedra del trono y del estrado.
@export var throne_color: Color = Color(0.52, 0.5, 0.46)
## Ocre: cinturón, faldellín, collar y bandas del trono.
@export var ochre_color: Color = Color(0.74, 0.52, 0.26)
## Musgo.
@export var moss_color: Color = Color(0.32, 0.47, 0.22)
## Jade de las incrustaciones (cuentas del collar, glifos del trono).
@export var inlay_color: Color = Color(0.3, 0.62, 0.55)
## Oro del sol del pecho, las pulseras y las ajorcas.
@export var gold_color: Color = Color(0.95, 0.74, 0.28)
## Rojo fuego del botón y los rayos de los soles.
@export var ember_color: Color = Color(0.92, 0.36, 0.14)
## Grietas y surcos.
@export var crack_color: Color = Color(0.15, 0.14, 0.13)

var _rng := RandomNumberGenerator.new()
var _scale: float = 1.0
var _triangles: int = 0


func _ready() -> void:
	_rng.seed = shape_seed
	_scale = maxf(height, 1.0) / DESIGN_HEIGHT
	var mesh := LowPolyMesh.new(shape_seed)
	_build_dais(mesh)
	_build_throne(mesh)
	_build_carvings(mesh)
	var colors: Dictionary[StringName, Color] = {&"stone": stone_color, &"ochre": ochre_color,
			&"moss": moss_color, &"inlay": inlay_color, &"gold": gold_color,
			&"ember": ember_color, &"crack": crack_color}
	ColossusFigure.new(mesh, _rng, height, _broken_side(), moss_amount, crack_amount,
			colors).build()
	_build_throne_moss(mesh)
	_build_cracks(mesh)
	_build_fragments(mesh)
	_triangles = mesh.face_count()
	add_child(mesh.instance("Statue"))
	TempleKit.dress_stone(self)


## Triángulos de la malla (para quien mide el costo de la arena).
func triangle_count() -> int:
	return _triangles


## Un punto del diseño, ya escalado.
func _at(design: Vector3) -> Vector3:
	return design * _scale


## -1 si falta el antebrazo izquierdo, 1 el derecho, 0 ninguno.
func _broken_side() -> float:
	var roll := _rng.randf()
	match broken_forearm:
		1:
			return -1.0
		2:
			return 1.0
		3:
			return 0.0
	return -1.0 if roll < 0.5 else 1.0


## El estrado de dos escalones. El de abajo baja hasta DAIS_SINK bajo el suelo
## más bajo de su huella: una loma no lo deja en el aire.
func _build_dais(mesh: LowPolyMesh) -> void:
	var terrain := JungleParts.terrain_of(self)
	var lowest := 0.0
	for corner: Vector2 in TempleCarving.CORNERS:
		var spot := _at(Vector3(corner.x * DAIS_LOW.x, 0.0,
				DAIS_LOW.y if corner.y < 0.0 else DAIS_LOW.z))
		lowest = minf(lowest, JungleParts.ground_y(self, terrain, spot))
	var bottom := lowest - DAIS_SINK
	var previous_top := bottom
	for step: Vector4 in [DAIS_LOW, DAIS_HIGH]:
		var top := step.w * _scale
		var center := Vector3(0.0, (previous_top + top) * 0.5, (step.y + step.z) * 0.5 * _scale)
		mesh.block(Transform3D(Basis.IDENTITY, center), Vector3(step.x * 2.0 * _scale,
				top - previous_top, (step.z - step.y) * _scale), throne_color.darkened(0.06))
		previous_top = top


## El asiento y el respaldo, con dos almenas arriba del respaldo, y las bandas
## talladas ocre que los ciñen.
func _build_throne(mesh: LowPolyMesh) -> void:
	var seat_low := DAIS_HIGH.w
	mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(0.0, (seat_low + SEAT_TOP) * 0.5,
			(THRONE_BACK + SEAT_FRONT) * 0.5))), Vector3(THRONE_HALF * 2.0, SEAT_TOP - seat_low,
			SEAT_FRONT - THRONE_BACK) * _scale, throne_color)
	mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(0.0, (SEAT_TOP + BACKREST_TOP) * 0.5,
			(THRONE_BACK + BACKREST_FRONT) * 0.5))), Vector3(THRONE_HALF * 2.0,
			BACKREST_TOP - SEAT_TOP, BACKREST_FRONT - THRONE_BACK) * _scale, throne_color)
	for side: float in [-1.0, 1.0]:
		mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(side * 2.9, BACKREST_TOP + 0.4,
				(THRONE_BACK + BACKREST_FRONT) * 0.5))), Vector3(1.3, 0.8, 1.4) * _scale,
				throne_color.lightened(0.03))
	var band := throne_color.lerp(ochre_color, 0.35)
	for y: float in SEAT_BANDS:
		mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(0.0, y, (THRONE_BACK + SEAT_FRONT) * 0.5))),
				Vector3(THRONE_HALF * 2.0 + BAND_PROUD * 2.0, 0.4,
				SEAT_FRONT - THRONE_BACK + BAND_PROUD * 2.0) * _scale, band)
	mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(0.0, BACKREST_TOP - 0.35,
			(THRONE_BACK + BACKREST_FRONT) * 0.5))), Vector3(THRONE_HALF * 2.0 + BAND_PROUD * 2.0,
			0.35, BACKREST_FRONT - THRONE_BACK + BAND_PROUD * 2.0) * _scale, band)


## Los relieves del trono: un abanico de plumas en cada costado del asiento,
## un sol en la espalda del respaldo y tres glifos de jade en el frente del
## asiento, entre las canillas.
func _build_carvings(mesh: LowPolyMesh) -> void:
	for side: float in [-1.0, 1.0]:
		TempleCarving.feather_fan(mesh, _at(Vector3(side * THRONE_HALF, 3.2, -0.1)),
				Vector3(side, 0.0, 0.0), Vector3.UP, 2.2 * _scale, 0.2 * _scale, throne_color,
				ember_color)
	TempleCarving.sun_disc(mesh, _at(Vector3(0.0, 8.6, THRONE_BACK)), Vector3.FORWARD, Vector3.UP,
			1.6 * _scale, 0.25 * _scale, throne_color, gold_color, ember_color)
	for row in 3:
		mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(0.0, 2.0 + float(row) * 1.0,
				SEAT_FRONT + 0.05))), Vector3(0.8, 0.6, 0.14) * _scale, inlay_color)


## Musgo en lo alto del respaldo, en las almenas y en el asiento a los lados
## del regazo.
func _build_throne_moss(mesh: LowPolyMesh) -> void:
	var spots := PackedVector3Array()
	var count := roundi(moss_amount * 12.0)
	for index in count:
		var side := -1.0 if index % 2 == 0 else 1.0
		if index % 3 == 0:
			spots.append(_at(Vector3(side * _rng.randf_range(3.1, 3.7), SEAT_TOP + 0.005 * float(index),
					_rng.randf_range(-1.0, 2.2))))
		else:
			spots.append(_at(Vector3(_rng.randf_range(-3.6, 3.6), BACKREST_TOP + 0.005 * float(index),
					_rng.randf_range(-2.6, -1.6))))
	ShrineKit.moss(mesh, spots, 0.7 * _scale, moss_color, _rng)


## Grietas que bajan zigzagueando por los costados del asiento y por la
## espalda del respaldo, apenas despegadas (las bandas talladas las tapan).
func _build_cracks(mesh: LowPolyMesh) -> void:
	for _crack in roundi(crack_amount * float(MAX_CRACKS)):
		var pick := _rng.randi() % 3
		var normal := Vector3.FORWARD if pick == 0 else Vector3(1.0 if pick == 1 else -1.0, 0.0, 0.0)
		var along := Vector3.UP.cross(normal)
		var reach := THRONE_HALF - 0.6 if pick == 0 else (SEAT_FRONT - THRONE_BACK) * 0.5 - 0.6
		var origin := normal * (THRONE_HALF + 0.02) + Vector3.BACK * (THRONE_BACK + SEAT_FRONT) \
				* 0.5 if pick > 0 else normal * (-THRONE_BACK + 0.02)
		var offset := _rng.randf_range(-reach, reach)
		var y := _rng.randf_range(2.4, BACKREST_TOP - 0.8 if pick == 0 else SEAT_TOP - 0.3)
		var drop := _rng.randf_range(1.2, 2.4) / float(CRACK_SEGMENTS)
		var points := PackedVector3Array()
		for step in CRACK_SEGMENTS + 1:
			points.append(_at(origin + along * offset + Vector3.UP * y))
			offset = clampf(offset + _rng.randf_range(-0.4, 0.4), -reach, reach)
			y = maxf(y - drop, DAIS_HIGH.w + 0.2)
		TempleCarving.strip(mesh, points, normal, _rng.randf_range(0.12, 0.2) * _scale,
				0.04 * _scale, crack_color)


## Cascotes sobre el estrado, a los lados de los pies, y en el escalón de
## abajo, delante de los dedos: todo dentro de la huella.
func _build_fragments(mesh: LowPolyMesh) -> void:
	for _piece in fragments:
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var on_dais := _rng.randf() < 0.5
		var at := Vector3(side * _rng.randf_range(2.8, 4.0), DAIS_HIGH.w,
				_rng.randf_range(2.8, 7.2)) if on_dais else Vector3(_rng.randf_range(-4.3, 4.3),
				DAIS_LOW.w, _rng.randf_range(7.7, 7.75))
		var size := _rng.randf_range(0.2, 0.3) if not on_dais else _rng.randf_range(0.2, 0.45)
		var color := stone_color.lerp(moss_color, _rng.randf() * moss_amount * 0.6)
		mesh.blob(_at(at + Vector3.UP * size * 0.3), Vector3(size, size * 0.6, size * 0.85) * _scale,
				color, 5, 3, 0.3)
