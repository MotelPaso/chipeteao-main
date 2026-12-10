class_name PhoenixIdol
extends RefCounted
## El ídolo del fénix que corona la pirámide del Templo del sol: un ave de
## piedra parada sobre una percha tallada, con las alas a medio abrir, la
## cresta echada hacia atrás y la cola larga cayendo por detrás del pedestal.
## El pico, las garras, el sol del pecho y las puntas de las plumas van
## incrustados en oro y rojo fuego; los ojos brillan. Mira hacia +Z. Detrás,
## sobre una estela que sale de la plataforma, se alza un sol de oro con
## rayos (build_sunburst): lejos de la cola y de las alas, y abierto abajo.
##
## Lo crea StepPyramid con .new(); el alto, la envergadura y los colores son
## exports de ella. Las posiciones de abajo dibujan el ave para un ídolo de
## DESIGN_HEIGHT metros y se escalan al alto pedido: son la forma del ave, no
## valores para tocar desde el Inspector.

## Alto para el que están pensadas las medidas de abajo, en metros.
const DESIGN_HEIGHT: float = 8.0
## Centro y semiejes de la cabeza. Su coronilla es donde se posa Mythos.
const HEAD_CENTER := Vector3(0.0, 6.3, 0.5)
const HEAD_RADII := Vector3(0.6, 0.62, 0.72)
## Cuánto se echa atrás el plano de las alas y cuánto se van atrás sus puntas, en radianes.
const WING_TILT: float = 0.25
const WING_SWEEP: float = 0.2
## Largo de cada pluma grande del ala (de la de arriba a la de abajo), en
## fracciones de lo que va de la muñeca a la punta del ala.
const PRIMARY_LENGTHS: Array[float] = [0.8, 0.95, 1.0, 0.92, 0.78]
## Centro del sol de detrás, en las medidas del diseño: detrás de la punta de
## la cola, que cae hasta Z -3,5.
const SUNBURST_CENTER := Vector3(0.0, 5.4, -4.0)
## Lados del disco del sol y rayos (los que apuntan hacia abajo no se arman:
## ahí va la estela).
const SUNBURST_SIDES: int = 12
const SUNBURST_RAYS: int = 12
## El sol mira un poco hacia abajo, a la plaza: lo mismo que el sol del pecho.
const SUNBURST_FACING := Vector3(0.0, -0.12, 0.99)

var _stone: LowPolyMesh
var _glow: LowPolyMesh
var _foot := Vector3.ZERO
var _scale: float = 1.0
## Media envergadura, en las medidas del diseño.
var _half_span: float = 4.5
var _body := Color.WHITE
var _gold := Color.WHITE
var _ember := Color.WHITE
var _eyes := Color.WHITE


## `foot` es el centro de la cara de arriba del pedestal; `height` y `span`,
## el alto (hasta la punta de la cresta) y la envergadura del ave, en metros.
## La piedra va a `stone` y los ojos a `glow`.
func _init(stone: LowPolyMesh, glow: LowPolyMesh, foot: Vector3, height: float, span: float,
		body: Color, gold: Color, ember: Color, eyes: Color) -> void:
	_stone = stone
	_glow = glow
	_foot = foot
	_scale = maxf(height, 0.5) / DESIGN_HEIGHT
	_half_span = maxf(span * 0.5 / _scale, 2.0)
	_body = body
	_gold = gold
	_ember = ember
	_eyes = eyes


## La coronilla del ídolo de alto `height` cuyo pedestal termina en `foot`:
## el punto más alto de la cabeza (la cresta sale detrás de él).
static func crown(foot: Vector3, height: float) -> Vector3:
	var size := maxf(height, 0.5) / DESIGN_HEIGHT
	return foot + (HEAD_CENTER + Vector3.UP * HEAD_RADII.y) * size


## Agrega el ave entera a las mallas.
func build() -> void:
	_build_perch()
	_build_body()
	_build_head()
	for side: float in [-1.0, 1.0]:
		_build_leg(side)
		_build_wing(side)
	_build_tail()


## Un punto del diseño, ya escalado y puesto sobre el pedestal.
func _at(design: Vector3) -> Vector3:
	return _foot + design * _scale


## La percha tallada donde se para el ave, con una franja de oro.
func _build_perch() -> void:
	_stone.block(Transform3D(Basis.IDENTITY, _at(Vector3(0.0, 0.35, -0.1))),
			Vector3(2.4, 0.7, 2.0) * _scale, _body.darkened(0.1))
	_stone.block(Transform3D(Basis.IDENTITY, _at(Vector3(0.0, 0.58, -0.1))),
			Vector3(2.5, 0.1, 2.1) * _scale, _gold)


## El cuerpo, inclinado hacia adelante, con el sol de oro en el pecho, y el cuello.
func _build_body() -> void:
	var lean := Basis(Vector3.RIGHT, 0.14)
	TempleCarving.ellipsoid(_stone, Transform3D(lean, _at(Vector3(0.0, 3.05, -0.05))),
			Vector3(1.2, 1.75, 1.0) * _scale, _body, 8, 5)
	# El sol mira un poco hacia abajo: el ídolo se ve desde la plaza, muy por debajo.
	var chest := Vector3(0.0, -0.14, 0.99).normalized()
	var up := Vector3(0.0, 0.99, 0.14).normalized()
	TempleCarving.sun_disc(_stone, _at(Vector3(0.0, 3.0, 0.88)), chest, up, 0.46 * _scale,
			0.14 * _scale, _gold, _ember, _gold)
	TempleCarving.tube(_stone, _at(Vector3(0.0, 4.4, 0.12)), _at(Vector3(0.0, 5.9, 0.42)),
			0.62 * _scale, 0.45 * _scale, 8, _body)


## La cabeza con el pico ganchudo de oro, los ojos que brillan y la cresta de
## cinco plumas que sale detrás de la coronilla.
func _build_head() -> void:
	TempleCarving.ellipsoid(_stone, Transform3D(Basis.IDENTITY, _at(HEAD_CENTER)),
			HEAD_RADII * _scale, _body, 8, 4)
	var bend := _at(Vector3(0.0, 6.14, 1.6))
	TempleCarving.tube(_stone, _at(Vector3(0.0, 6.3, 1.05)), bend, 0.24 * _scale,
			0.15 * _scale, 4, _gold)
	TempleCarving.tube(_stone, bend, _at(Vector3(0.0, 5.86, 1.78)), 0.15 * _scale, 0.0, 4, _gold)
	for side: float in [-1.0, 1.0]:
		_glow.blob(_at(Vector3(side * 0.4, 6.42, 0.98)), Vector3(0.11, 0.13, 0.1) * _scale,
				_eyes, 5, 3, 0.0)
	for index in 5:
		var spread := float(index - 2) * 0.5
		var along := Vector3(spread * 0.42, 0.66, -0.75)
		var length := (1.75 - absf(spread) * 0.45) * _scale
		var thickness := (0.12 + 0.015 * float(index % 2)) * _scale
		TempleCarving.feather(_stone, _at(Vector3(spread * 0.28, 6.78, 0.22)), along,
				Vector3(0.0, 0.75, 0.66), length, 0.3 * _scale, thickness, _body,
				_ember if index % 2 == 0 else _gold)


## Una pata con sus tres garras de oro agarradas al borde de la percha.
func _build_leg(side: float) -> void:
	TempleCarving.tube(_stone, _at(Vector3(side * 0.5, 0.62, 0.12)),
			_at(Vector3(side * 0.44, 2.1, 0.0)), 0.3 * _scale, 0.25 * _scale, 6, _body)
	for toe: float in [-1.0, 0.0, 1.0]:
		TempleCarving.tube(_stone, _at(Vector3(side * 0.5 + toe * 0.2, 0.8, 0.3)),
				_at(Vector3(side * 0.5 + toe * 0.32, 0.55, 1.02)), 0.11 * _scale, 0.0, 4, _gold)


## Un ala a medio abrir: la cubierta del brazo (que nace dentro del cuerpo),
## cinco plumas grandes que se abren desde la muñeca y cuatro más cortas que
## cuelgan del borde de abajo.
func _build_wing(side: float) -> void:
	var shoulder := Vector3(side * 0.6, 4.25, -0.15)
	var wrist := Vector3(side * (1.0 + 0.42 * (_half_span - 1.0)), 6.05, -0.62)
	var up := Vector3(0.0, cos(WING_TILT), -sin(WING_TILT))
	var out := Vector3(side * cos(WING_SWEEP), 0.0, -sin(WING_SWEEP))
	var face := out.cross(up).normalized()
	if face.z < 0.0:
		face = -face
	var low_in := shoulder + out * 0.35 - up * 1.45
	var low_out := wrist + out * 0.15 - up * 1.05
	var cover := PackedVector3Array([_at(shoulder + up * 0.3), _at(wrist + up * 0.12),
			_at(low_out), _at(low_in)])
	TempleCarving.prism(_stone, cover, face, 0.34 * _scale, _body)
	var reach := maxf(_half_span - absf(wrist.x), 0.8)
	var last := PRIMARY_LENGTHS.size() - 1
	for index in PRIMARY_LENGTHS.size():
		var t := float(index) / float(last)
		var angle := lerpf(0.5, 2.0, t)
		var root := (wrist + up * 0.05).lerp(wrist + out * 0.12 - up * 0.9, t)
		TempleCarving.feather(_stone, _at(root), up * cos(angle) + out * sin(angle), face,
				reach * PRIMARY_LENGTHS[index] * _scale, 0.46 * _scale,
				(0.15 + 0.012 * float(index)) * _scale, _body, _gold if index % 2 == 0 else _ember)
	for index in 4:
		var t := (float(index) + 0.5) / 4.0
		var angle := lerpf(2.75, 2.35, t)
		var root := low_in.lerp(low_out, t) + up * 0.3
		TempleCarving.feather(_stone, _at(root), up * cos(angle) + out * sin(angle), face,
				lerpf(1.25, 1.6, t) * _scale, 0.4 * _scale, (0.13 + 0.01 * float(index)) * _scale,
				_body, _ember if index % 2 == 0 else _gold)


## La cola: cinco plumas largas en abanico que salen de atrás del cuerpo y caen
## por detrás del pedestal, dobladas hacia abajo a mitad de camino.
func _build_tail() -> void:
	for index in 5:
		var spread := float(index - 2) * 0.5
		var root := _at(Vector3(spread * 0.36, 1.95, -0.78))
		var along := Vector3(spread * 0.46, -0.55, -0.83).normalized()
		var bend := (along + Vector3(0.0, -0.36, 0.0)).normalized()
		var joint := root + along * (2.0 - absf(spread) * 0.3) * _scale
		var thickness := (0.14 + 0.012 * float(index % 2)) * _scale
		TempleCarving.bar(_stone, root, joint, 0.42 * _scale, thickness, Vector3.UP, _body)
		TempleCarving.feather(_stone, joint - bend * 0.12 * _scale, bend, Vector3.UP,
				1.6 * _scale, 0.4 * _scale, thickness * 1.1, _body,
				_gold if index % 2 == 0 else _ember)


## El sol de detrás del ídolo: un disco de oro de `radius` metros sobre un
## aro de piedra, con un botón rojo fuego y rayos largos y cortos alternados,
## parado sobre una estela de `stele` que nace en la plataforma (a `base_y`).
## Todo lo de oro pide el papel de oro: se pone al rojo en el infierno.
func build_sunburst(radius: float, base_y: float, stele: Color) -> void:
	var center := _at(SUNBURST_CENTER)
	var normal := SUNBURST_FACING.normalized()
	var up := Vector3.UP.slide(normal).normalized()
	var side := up.cross(normal).normalized()
	var stele_top := center.y - radius * 0.6
	var stele_size := Vector3(radius * 0.7, stele_top - base_y + 0.2, 0.7)
	_stone.block(Transform3D(Basis.IDENTITY, Vector3(center.x, base_y - 0.2 + stele_size.y * 0.5,
			center.z - 0.45)), stele_size, stele)
	TempleCarving.prism(_stone, TempleCarving.face_ring(center - normal * 0.2, side, up,
			radius * 1.1, SUNBURST_SIDES), normal, 0.35, stele)
	_stone.role = TempleKit.ROLE_GOLD
	TempleCarving.prism(_stone, TempleCarving.face_ring(center + normal * 0.05, side, up, radius,
			SUNBURST_SIDES, PI / float(SUNBURST_SIDES)), normal, 0.2, _gold)
	TempleCarving.prism(_stone, TempleCarving.face_ring(center + normal * 0.2, side, up,
			radius * 0.45, 8), normal, 0.15, _ember)
	for index in SUNBURST_RAYS:
		var angle := TAU * float(index) / float(SUNBURST_RAYS)
		if sin(angle) < -0.55:
			continue
		var out := side * cos(angle) + up * sin(angle)
		var across := up * cos(angle) - side * sin(angle)
		var base := center + normal * 0.1 + out * radius * 0.95
		var reach := 1.55 if index % 2 == 0 else 1.3
		TempleCarving.prism(_stone, PackedVector3Array([base + across * radius * 0.13,
				base - across * radius * 0.13, center + normal * 0.1 + out * radius * reach]),
				normal, 0.16, _gold if index % 2 == 0 else _ember)
	_stone.role = TempleKit.ROLE_PLAIN
