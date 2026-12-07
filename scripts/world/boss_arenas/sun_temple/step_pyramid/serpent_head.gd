extends RefCounted
## La cabeza de serpiente emplumada en que termina, al pie de la escalera, cada
## balaustrada de una StepPyramid: un cráneo de piedra apoyado en el suelo, las
## fauces abiertas hacia la plaza (+Z) con colmillos y la lengua y la garganta
## rojo fuego, ceño pesado, ojos de oro y una cresta de cinco plumas que se
## abre hacia atrás. Lo crea PyramidStair con .new().
##
## Las posiciones de abajo dibujan una cabeza de DESIGN_LENGTH metros, con la
## nuca en el origen, y se escalan al largo pedido: son la forma de la cabeza,
## no valores para tocar desde el Inspector (el largo es un export de la pirámide).

## Largo para el que están pensadas las medidas de abajo, de la nuca al hocico, en metros.
const DESIGN_LENGTH: float = 3.0
## Cráneo: medios lados abajo y arriba (X, Z), alto y metros que baja bajo el suelo.
const SKULL_LOW := Vector2(0.95, 0.9)
const SKULL_HIGH := Vector2(0.8, 0.75)
const SKULL_HEIGHT: float = 2.2
const SKULL_SINK: float = 0.3
## Cuánto se levanta el hocico, en radianes.
const SNOUT_LIFT: float = 0.08
## Plumas de la cresta.
const CREST_FEATHERS: int = 5

var _mesh: LowPolyMesh
var _nape := Vector3.ZERO
var _scale: float = 1.0
var _stone := Color.WHITE
var _dark := Color.WHITE
var _gold := Color.WHITE
var _ember := Color.WHITE


## `nape` es el punto del suelo bajo la nuca; `length`, el largo de la nuca al
## hocico en metros. La cabeza mira hacia +Z.
func _init(mesh: LowPolyMesh, nape: Vector3, length: float, stone: Color, dark: Color,
		gold: Color, ember: Color) -> void:
	_mesh = mesh
	_nape = nape
	_scale = maxf(length, 0.5) / DESIGN_LENGTH
	_stone = stone
	_dark = dark
	_gold = gold
	_ember = ember


func build() -> void:
	_build_skull_and_jaws()
	_build_face()
	_build_crest()


## Un punto del diseño, ya escalado y puesto en la nuca.
func _at(design: Vector3) -> Vector3:
	return _nape + design * _scale


## El cráneo, la mandíbula de arriba (apenas levantada), la de abajo, la
## garganta rojo fuego entre las dos, los colmillos y la lengua.
func _build_skull_and_jaws() -> void:
	TempleCarving.frustum(_mesh, _at(Vector3(0.0, -SKULL_SINK, 0.9)), SKULL_HEIGHT * _scale,
			SKULL_LOW * _scale, SKULL_HIGH * _scale, _stone, _stone.lightened(0.05))
	_mesh.block(Transform3D(Basis(Vector3.RIGHT, -SNOUT_LIFT), _at(Vector3(0.0, 1.38, 2.3))),
			Vector3(1.6, 0.66, 1.5) * _scale, _stone)
	_mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(0.0, 0.22, 2.2))),
			Vector3(1.5, 0.52, 1.6) * _scale, _stone.darkened(0.05))
	_mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(0.0, 0.78, 1.95))),
			Vector3(1.3, 0.62, 1.2) * _scale, _ember)
	for side: float in [-1.0, 1.0]:
		TempleCarving.tube(_mesh, _at(Vector3(side * 0.52, 1.12, 2.85)),
				_at(Vector3(side * 0.5, 0.56, 2.9)), 0.12 * _scale, 0.0, 4, _stone.lightened(0.15))
	TempleCarving.strip(_mesh, PackedVector3Array([_at(Vector3(0.0, 0.5, 1.7)),
			_at(Vector3(0.0, 0.5, 2.95))]), Vector3.UP, 0.42 * _scale, 0.18 * _scale, _ember)


## El ceño sobre cada ojo, los ojos de oro y la voluta de la nariz.
func _build_face() -> void:
	for side: float in [-1.0, 1.0]:
		TempleCarving.bar(_mesh, _at(Vector3(side * 0.9, 1.95, 0.9)),
				_at(Vector3(side * 0.72, 1.85, 2.0)), 0.42 * _scale, 0.3 * _scale, Vector3.UP,
				_stone.lightened(0.04))
		_mesh.role = TempleKit.ROLE_GOLD
		_mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(side * 0.97, 1.45, 1.35))),
				Vector3(0.1, 0.34, 0.5) * _scale, _gold)
		_mesh.role = TempleKit.ROLE_PLAIN
	_mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(0.0, 1.8, 2.85))),
			Vector3(1.0, 0.28, 0.4) * _scale, _stone.lightened(0.04))
	_mesh.block(Transform3D(Basis.IDENTITY, _at(Vector3(0.0, 1.13, 3.02))),
			Vector3(1.2, 0.06, 0.06) * _scale, _dark)


## La cresta: plumas que salen de la coronilla y se abren hacia atrás y hacia
## arriba, con la cara ancha a la plaza y las puntas rojo fuego y oro.
func _build_crest() -> void:
	var face := Vector3(0.0, 0.55, 0.83)
	for index in CREST_FEATHERS:
		var spread := (float(index) - float(CREST_FEATHERS - 1) * 0.5) * 0.5
		var along := Vector3(spread * 0.55, 0.75, -0.55)
		TempleCarving.feather(_mesh, _at(Vector3(spread * 0.62, 1.75, 0.5)), along, face,
				(1.5 - absf(spread) * 0.25) * _scale, 0.42 * _scale,
				(0.14 + 0.012 * float(index % 2)) * _scale, _stone,
				_ember if index % 2 == 0 else _gold)
