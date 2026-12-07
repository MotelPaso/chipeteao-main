extends RefCounted
## La SILLERÍA del cerco de un TempleRuins: hiladas de sillares que siguen el
## arco, el relleno macizo bajo un escalón y la piedra oscura que se ve por
## las juntas. La usan TempleRuins (los tramos) y RuinCollapse (lo que queda
## de un derrumbe); las medidas y colores son exports de las ruinas que
## reciben. Ninguna escena usa este script.


## Una hilada de sillares entre los ángulos `angles` y los radios `radii`, de
## `bottom` a `top`, con las juntas corridas de una fila a la otra. El remate
## (`coping`) sobresale hacia la plaza y es más claro.
static func course(r: TempleRuins, rng: RandomNumberGenerator, mesh: LowPolyMesh, angles: Vector2,
		radii: Vector2, rise: Vector2, row: int, coping: bool) -> void:
	var middle := (radii.x + radii.y) * 0.5
	var at := angles.x
	var piece := rng.randf_range(r.block_length_min, r.block_length_max) \
			* (0.5 if row % 2 == 1 else 1.0)
	while angles.y - at > 0.0005:
		var arc := maxf(piece, 0.3) / middle
		if angles.y - at - arc < r.block_length_min * 0.5 / middle:
			arc = angles.y - at
		_brick(r, rng, mesh, Vector2(at, at + arc), radii, rise, coping)
		at += arc
		piece = rng.randf_range(r.block_length_min, r.block_length_max)


## El relleno macizo de un escalón por debajo de sus hiladas: lo tapa el
## escalón de adelante, pero cierra la vista en los derrumbes.
static func fill(r: TempleRuins, mesh: LowPolyMesh, angles: Vector2, radii: Vector2,
		rise: Vector2) -> void:
	var theta := (angles.x + angles.y) * 0.5
	var out := TempleRuins.polar(theta, 1.0)
	var length := 2.0 * radii.y * sin((angles.y - angles.x) * 0.5)
	mesh.block(Transform3D(Basis(out, Vector3.UP, Vector3(cos(theta), 0.0, sin(theta))),
			out * (radii.x + radii.y) * 0.5 + Vector3.UP * (rise.x + rise.y) * 0.5),
			Vector3(radii.y - radii.x, rise.y - rise.x, length), r.stone_dark_color)


## La piedra oscura justo detrás de la cara de los sillares: es lo que se ve
## por las juntas (y no deja ver a través del muro).
static func back(r: TempleRuins, mesh: LowPolyMesh, angles: Vector2, radius: float,
		rise: Vector2) -> void:
	var near := TempleRuins.polar(angles.x, radius + 0.04)
	var far := TempleRuins.polar(angles.y, radius + 0.04)
	mesh.plate(near + Vector3.UP * rise.x, far + Vector3.UP * rise.x, far + Vector3.UP * rise.y,
			near + Vector3.UP * rise.y, r.stone_dark_color.darkened(0.3),
			TempleRuins.polar((angles.x + angles.y) * 0.5, radius + 1.0)
			+ Vector3.UP * (rise.x + rise.y) * 0.5)


## Un sillar de la hilada: ocupa del radio de adentro al de afuera, así el
## escalón es macizo y su cara de arriba es la terraza.
static func _brick(r: TempleRuins, rng: RandomNumberGenerator, mesh: LowPolyMesh, angles: Vector2,
		radii: Vector2, rise: Vector2, coping: bool) -> void:
	var theta := (angles.x + angles.y) * 0.5
	var out := TempleRuins.polar(theta, 1.0)
	var along := Vector3(cos(theta), 0.0, sin(theta))
	var middle := (radii.x + radii.y) * 0.5
	var length := 2.0 * middle * sin((angles.y - angles.x) * 0.5) - TempleRuins.BLOCK_JOINT
	var inner := radii.x - (TempleRuins.COPING_PROUD if coping
			else rng.randf_range(0.0, TempleRuins.BLOCK_PROUD_MAX))
	var depth := radii.y - inner
	var color := (r.carving_color if coping else r.stone_color).lerp(r.stone_dark_color,
			rng.randf_range(0.0, 0.25))
	if rng.randf() < r.mossy_block_chance:
		color = color.lerp(r.moss_color, rng.randf_range(0.25, 0.5))
	var center := out * (inner + depth * 0.5) + Vector3.UP * (rise.x + rise.y) * 0.5
	mesh.block(Transform3D(Basis(out, Vector3.UP, along), center),
			Vector3(depth, rise.y - rise.x, length), color)
