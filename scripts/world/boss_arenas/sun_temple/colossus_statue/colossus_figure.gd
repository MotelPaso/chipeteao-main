extends RefCounted
## El gigante sentado de una ColossusStatue, sin cabeza: piernas con las
## rodillas adelante, pies con dedos sobre el estrado, regazo con un faldellín
## ocre, torso con un gran sol de oro en el pecho, collar ocre con cuentas de
## jade, un abanico de plumas de piedra sobre la espalda de cada hombro (como
## el de la cabeza caída), brazos con brazaletes ocre y las manos sobre
## las rodillas y un muñón de cuello roto con el borde dentado. Oro en tobillos y muñecas. Un antebrazo puede faltar: su
## pedazo, la mano y unos cascotes quedan tirados a sus pies, sobre el estrado.
##
## Lo crea ColossusStatue con .new(). Las posiciones de abajo dibujan un
## gigante de DESIGN_HEIGHT metros (hasta lo más alto del cuello roto) con el
## origen a ras de suelo bajo el centro del trono, y se escalan al alto pedido:
## son la forma del cuerpo, no valores para tocar desde el Inspector.

## Alto para el que están pensadas las medidas de abajo, en metros.
const DESIGN_HEIGHT: float = 15.0
## Alto del piso del estrado, donde apoyan los pies (medidas del diseño).
const DAIS_TOP: float = 0.9
## Hombro, codo y muñeca del brazo derecho (+X); el izquierdo es su espejo.
const SHOULDER := Vector3(3.35, 11.2, -0.4)
const ELBOW := Vector3(3.3, 7.9, -0.1)
const WRIST := Vector3(2.35, 7.55, 3.6)
## Parte del antebrazo roto que queda pegada al codo (0-1).
const BROKEN_SHARE: float = 0.35
## Centro del cuello, alto de su pie, radio del pie y del borde roto.
const NECK_FOOT := Vector3(0.0, 12.0, -0.4)
const NECK_RADII := Vector2(1.15, 1.0)
## Alto más bajo del borde roto del cuello (el más alto es DESIGN_HEIGHT).
const NECK_RIM_LOW: float = 14.0
const NECK_SIDES: int = 8
## Torso: pie, alto, medios lados abajo y arriba (X, Z).
const TORSO_FOOT := Vector3(0.0, 6.4, -0.35)
const TORSO_HEIGHT: float = 5.9
const TORSO_LOW := Vector2(2.5, 1.1)
const TORSO_HIGH := Vector2(3.1, 1.25)
## Plumas de cada hombro: cuántas, de dónde salen (lado +X), hacia dónde va
## la de arriba y la de abajo, y su largo. Ninguna sube más que MANTLE_TOP,
## bajo el cuello roto: el gigante se tiene que leer sin cabeza.
const MANTLE_FEATHERS: int = 4
const MANTLE_ROOT := Vector3(2.4, 12.3, -1.0)
const MANTLE_HIGH := Vector3(0.35, 0.85, -0.4)
const MANTLE_LOW := Vector3(0.95, -0.1, -0.3)
const MANTLE_LENGTH: float = 2.1
const MANTLE_TOP: float = 13.8

const JungleParts := preload("res://scripts/world/boss_arenas/sun_temple/jungle_parts.gd")

var _mesh: LowPolyMesh
var _rng: RandomNumberGenerator
var _scale: float = 1.0
## Lado del antebrazo roto: -1 izquierdo, 1 derecho, 0 ninguno.
var _broken: float = 0.0
var _moss_amount: float = 0.5
var _crack_amount: float = 0.5
var _colors: Dictionary[StringName, Color] = {}


## `height` es el alto hasta lo más alto del cuello roto, en metros.
## `colors` trae &"stone", &"ochre", &"moss", &"inlay", &"gold", &"ember" y
## &"crack". `broken_side`: -1 falta el antebrazo izquierdo, 1 el derecho, 0 ninguno.
func _init(mesh: LowPolyMesh, rng: RandomNumberGenerator, height: float, broken_side: float,
		moss_amount: float, crack_amount: float, colors: Dictionary[StringName, Color]) -> void:
	_mesh = mesh
	_rng = rng
	_scale = maxf(height, 1.0) / DESIGN_HEIGHT
	_broken = broken_side
	_moss_amount = moss_amount
	_crack_amount = crack_amount
	_colors = colors


func build() -> void:
	for side: float in [-1.0, 1.0]:
		_build_leg(side)
		_build_arm(side)
	_build_torso()
	_build_mantle()
	_build_lap()
	_build_neck()


## Un punto del diseño, ya escalado.
func _at(design: Vector3) -> Vector3:
	return design * _scale


func _c(key: StringName) -> Color:
	return _colors.get(key, Color.MAGENTA)


## Una pierna: muslo, rodilla, canilla con su ajorca de oro y el pie con dedos.
func _build_leg(side: float) -> void:
	var stone := _c(&"stone")
	TempleCarving.bar(_mesh, _at(Vector3(side * 1.45, 6.1, 0.2)), _at(Vector3(side * 1.55, 6.1, 4.6)),
			2.3 * _scale, 1.9 * _scale, Vector3.UP, stone)
	TempleCarving.ellipsoid(_mesh, Transform3D(Basis.IDENTITY, _at(Vector3(side * 1.55, 6.15, 4.75))),
			Vector3(1.25, 1.1, 1.0) * _scale, stone, 6, 4)
	var knee := _at(Vector3(side * 1.55, 5.6, 4.9))
	var ankle := _at(Vector3(side * 1.65, 1.6, 5.6))
	TempleCarving.bar(_mesh, knee, ankle, 1.8 * _scale, 1.7 * _scale, Vector3.BACK, stone)
	var shin := (ankle - knee).normalized()
	_mesh.role = TempleKit.ROLE_GOLD
	TempleCarving.bar(_mesh, ankle - shin * 0.2 * _scale, ankle - shin * 0.75 * _scale,
			2.0 * _scale, 1.9 * _scale, Vector3.BACK, _c(&"gold"))
	_mesh.role = TempleKit.ROLE_PLAIN
	_mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(side * 1.7, DAIS_TOP + 0.45, 6.1))),
			Vector3(1.9, 0.9, 2.6) * _scale, stone)
	for toe in 4:
		var x := side * (1.7 + (float(toe) - 1.5) * 0.44)
		_mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(x, DAIS_TOP + 0.22, 7.5))),
				Vector3(0.38, 0.44, 0.36) * _scale, stone.lightened(0.03))


## El torso (más ancho en los hombros), el cinturón ocre, el sol de oro del
## pecho y el collar ocre con cuentas de jade.
func _build_torso() -> void:
	var stone := _c(&"stone")
	TempleCarving.frustum(_mesh, _at(TORSO_FOOT), TORSO_HEIGHT * _scale, TORSO_LOW * _scale,
			TORSO_HIGH * _scale, stone, stone)
	_mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(0.0, 6.8, -0.35))),
			Vector3(5.3, 0.6, 2.5) * _scale, _c(&"ochre"))
	var chest_y := 9.6
	var share := (chest_y - TORSO_FOOT.y) / TORSO_HEIGHT
	var chest := Vector3(0.0, chest_y, TORSO_FOOT.z + lerpf(TORSO_LOW.y, TORSO_HIGH.y, share))
	_mesh.role = TempleKit.ROLE_GOLD
	TempleCarving.sun_disc(_mesh, _at(chest), Vector3.BACK, Vector3.UP, 1.3 * _scale, 0.3 * _scale,
			_c(&"gold"), _c(&"ember"), _c(&"gold"))
	_mesh.role = TempleKit.ROLE_PLAIN
	TempleCarving.frustum(_mesh, _at(Vector3(0.0, 11.75, -0.35)), 0.85 * _scale,
			Vector2(3.25, 1.4) * _scale, Vector2(1.6, 1.2) * _scale, _c(&"ochre"),
			_c(&"ochre").darkened(0.1))
	for bead in 5:
		var x := (float(bead) - 2.0) * 0.8
		_mesh.block(Transform3D(Basis(Vector3.RIGHT, -0.25), _at(Vector3(x, 12.0, 1.03))),
				Vector3(0.36, 0.3, 0.2) * _scale, _c(&"inlay"))


## Los abanicos de los hombros: plumas de piedra que salen de la espalda de
## cada hombro y se abren hacia afuera y hacia abajo, con las puntas ocre y
## jade como las de la cabeza caída.
func _build_mantle() -> void:
	for side: float in [-1.0, 1.0]:
		var mirror := Vector3(side, 1.0, 1.0)
		var root := MANTLE_ROOT * mirror
		for index in MANTLE_FEATHERS:
			var along := (MANTLE_HIGH * mirror).lerp(MANTLE_LOW * mirror,
					float(index) / float(MANTLE_FEATHERS - 1)).normalized()
			var length := MANTLE_LENGTH - 0.15 * float(index)
			if along.y > 0.0:
				length = minf(length, (MANTLE_TOP - root.y) / along.y)
			var tip := _c(&"ochre") if index % 2 == 0 else _c(&"ochre").lerp(_c(&"inlay"), 0.5)
			TempleCarving.feather(_mesh, _at(root), along, Vector3(0.0, 0.25, 1.0),
					length * _scale, 0.7 * _scale, (0.2 + 0.02 * float(index % 2)) * _scale,
					_c(&"stone"), tip)


## El regazo: la cadera sobre el asiento, el faldellín ocre tendido entre los
## muslos que cae entre las rodillas con un disco de jade, y musgo encima.
func _build_lap() -> void:
	var ochre := _c(&"ochre")
	_mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(0.0, 5.9, 0.1))),
			Vector3(5.4, 1.4, 3.0) * _scale, _c(&"stone"))
	TempleCarving.bar(_mesh, _at(Vector3(0.0, 7.12, 0.9)), _at(Vector3(0.0, 7.08, 4.2)),
			1.0 * _scale, 0.12 * _scale, Vector3.UP, ochre)
	TempleCarving.bar(_mesh, _at(Vector3(0.0, 7.0, 4.45)), _at(Vector3(0.0, 3.4, 4.85)),
			0.9 * _scale, 0.14 * _scale, Vector3.BACK, ochre)
	_mesh.blob(_at(Vector3(0.0, 5.0, 4.76)), Vector3(0.32, 0.32, 0.08) * _scale, _c(&"inlay"),
			8, 3, 0.0)
	var spots := PackedVector3Array()
	for _patch in roundi(_moss_amount * 8.0):
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		spots.append(_at(Vector3(side * _rng.randf_range(0.9, 2.2), 7.06 + _rng.randf() * 0.01,
				_rng.randf_range(0.6, 3.4))))
	ShrineKit.moss(_mesh, spots, 0.65 * _scale, _c(&"moss"), _rng)


## Un brazo: el hombro (con musgo arriba), el brazo, el codo doblado y el
## antebrazo sobre el muslo hasta la mano en la rodilla, con su pulsera de oro.
## Si es el roto, del antebrazo queda un muñón y lo demás está en el estrado.
func _build_arm(side: float) -> void:
	var stone := _c(&"stone")
	var mirror := Vector3(side, 1.0, 1.0)
	var shoulder := _at(SHOULDER * mirror)
	var elbow := _at(ELBOW * mirror)
	var wrist := _at(WRIST * mirror)
	JungleParts.rock(_mesh, _rng, _at(Vector3(side * 3.15, 11.7, -0.4)),
			Vector3(1.35, 1.15, 1.35) * _scale, stone, _c(&"moss"), 0.55 - _moss_amount * 0.4, 7, 4,
			0.06)
	TempleCarving.tube(_mesh, shoulder, elbow, 0.95 * _scale, 0.8 * _scale, 6, stone)
	TempleCarving.tube(_mesh, shoulder.lerp(elbow, 0.45), shoulder.lerp(elbow, 0.56), 0.98 * _scale,
			0.96 * _scale, 8, _c(&"ochre"))
	if side == _broken:
		var stump := elbow.lerp(wrist, BROKEN_SHARE)
		TempleCarving.tube(_mesh, elbow, stump, 0.8 * _scale, 0.74 * _scale, 6, stone)
		_mesh.blob(stump, Vector3(0.6, 0.6, 0.6) * _scale, stone.lightened(0.2), 5, 3, 0.25)
		_build_fallen_forearm(side)
		return
	TempleCarving.tube(_mesh, elbow, wrist, 0.8 * _scale, 0.65 * _scale, 6, stone)
	_wrist_band(elbow.lerp(wrist, 0.82), elbow.lerp(wrist, 0.95))
	_build_hand(Transform3D(Basis.IDENTITY, _at(Vector3(side * 1.75, 7.35, 4.4))), stone)


## La pulsera de oro de una muñeca, de `from` a `to`.
func _wrist_band(from: Vector3, to: Vector3) -> void:
	_mesh.role = TempleKit.ROLE_GOLD
	TempleCarving.tube(_mesh, from, to, 0.78 * _scale, 0.78 * _scale, 8, _c(&"gold"))
	_mesh.role = TempleKit.ROLE_PLAIN


## Una mano con cuatro dedos que caen hacia adelante, puesta en `frame` (el
## origen es el centro de la palma; su +Z es hacia donde apuntan los dedos).
func _build_hand(frame: Transform3D, stone: Color) -> void:
	_mesh.block(frame, Vector3(1.3, 0.5, 1.6) * _scale, stone)
	for finger in 4:
		var x := (float(finger) - 1.5) * 0.31
		var drop := 0.95 - absf(float(finger) - 1.5) * 0.12
		_mesh.block(frame * Transform3D(Basis.IDENTITY, Vector3(x, -0.4 - (drop - 0.95) * 0.5,
				1.1) * _scale), Vector3(0.28, drop, 0.4) * _scale, stone.lightened(0.03))


## El antebrazo caído: el pedazo con su pulsera tendido en el estrado junto al
## pie, la mano un poco más adelante y dos cascotes. Todo dentro del estrado.
func _build_fallen_forearm(side: float) -> void:
	var stone := _c(&"stone").darkened(0.05)
	var lift := DAIS_TOP + 0.55
	var start := _at(Vector3(side * 3.42, lift, 3.1 + _rng.randf_range(-0.2, 0.3)))
	var end := _at(Vector3(side * (3.3 + _rng.randf_range(-0.05, 0.15)), lift - 0.05, 5.6))
	TempleCarving.tube(_mesh, start, end, 0.72 * _scale, 0.62 * _scale, 6, stone)
	_mesh.blob(start, Vector3(0.55, 0.55, 0.55) * _scale, stone.lightened(0.22), 5, 3, 0.25)
	_wrist_band(start.lerp(end, 0.8), start.lerp(end, 0.93))
	var turn := Basis(Vector3.UP, _rng.randf_range(-0.8, 0.8)) \
			* Basis(Vector3.FORWARD, side * _rng.randf_range(1.3, 1.6))
	_build_hand(Transform3D(turn, _at(Vector3(side * 3.25, DAIS_TOP + 0.55, 6.4))), stone)
	for chunk in 2:
		var at := _at(Vector3(side * _rng.randf_range(2.9, 3.8), DAIS_TOP + 0.15,
				_rng.randf_range(2.9, 3.4) + float(chunk) * 1.4))
		_mesh.blob(at, Vector3(0.45, 0.3, 0.4) * _scale, stone.lightened(0.1), 5, 3, 0.3)


## El muñón del cuello: un tronco que se angosta con el borde roto dentado (lo
## más alto llega a DESIGN_HEIGHT), la cara de la rotura más clara, grietas
## que bajan desde el borde y dos lascas caídas sobre los hombros.
func _build_neck() -> void:
	var stone := _c(&"stone")
	var lower := PackedVector3Array()
	var upper := PackedVector3Array()
	var peak := _rng.randi() % NECK_SIDES
	for index in NECK_SIDES:
		var angle := TAU * float(index) / float(NECK_SIDES)
		var spoke := Vector3(cos(angle), 0.0, sin(angle))
		lower.append(_at(NECK_FOOT + spoke * NECK_RADII.x))
		var y := DESIGN_HEIGHT if index == peak else _rng.randf_range(NECK_RIM_LOW, DESIGN_HEIGHT - 0.3)
		var reach := NECK_RADII.y * _rng.randf_range(0.9, 1.05)
		upper.append(_at(Vector3(NECK_FOOT.x, y, NECK_FOOT.z) + spoke * reach))
	_mesh.band(lower, upper, stone)
	_mesh.cap(upper, stone.lightened(0.22), _at(NECK_FOOT))
	for _crack in roundi(_crack_amount * 3.0):
		var index := _rng.randi() % NECK_SIDES
		var next := (index + 1) % NECK_SIDES
		var angle := TAU * (float(index) + 0.5) / float(NECK_SIDES)
		var spoke := Vector3(cos(angle), 0.0, sin(angle))
		var top := (upper[index] + upper[next]) * 0.5
		var foot := (lower[index] + lower[next]) * 0.5
		var points := PackedVector3Array()
		for step in 4:
			var point := top.lerp(foot, float(step) / 3.0 * 0.8) + spoke * 0.03 * _scale
			points.append(point + spoke.cross(Vector3.UP) * _rng.randf_range(-0.12, 0.12) * _scale)
		TempleCarving.strip(_mesh, points, spoke, 0.16 * _scale, 0.05 * _scale, _c(&"crack"))
	for side: float in [-1.0, 1.0]:
		var at := _at(Vector3(side * _rng.randf_range(1.9, 2.4), 12.65, _rng.randf_range(-0.9, 0.2)))
		_mesh.blob(at, Vector3(0.32, 0.18, 0.26) * _scale, stone.lightened(0.18), 5, 3, 0.3)
