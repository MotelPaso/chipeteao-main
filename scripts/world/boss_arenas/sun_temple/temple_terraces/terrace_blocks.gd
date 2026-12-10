extends RefCounted
## Los SILLARES de las gradas del Templo del sol (ver TempleTerraces): cada
## escalón, una fila de sillares de canto gastado que siguen el arco, con un
## canal oscuro en cada junta (se llena de lava en el infierno). Algunos están
## partidos, ladeados y hundidos, o faltan; las pisadas tienen musgo y pasto;
## el escalón de arriba lleva un friso con surcos y algún glifo de oro. Las
## medidas, probabilidades y colores son exports de TempleTerraces; ninguna
## escena usa este script.

const Terraces := preload("res://scripts/world/boss_arenas/sun_temple/temple_terraces.gd")

# --- edita aquí ---------------------------------------------------------------------
## Metros que el canal de una junta queda detrás del frente del escalón.
const JOINT_BACK: float = 0.1
## Metros bajo el canto gastado por donde corre el canal de una junta.
const JOINT_DROP: float = 0.04
## Cuánto más ancho que la junta es su canal, en metros (así no se ve el borde).
const JOINT_SPREAD: float = 0.04
## Hueco de la grieta de un sillar partido en dos, en metros.
const SPLIT_GAP: float = 0.07
## Cuánto se hunde la mitad suelta de un sillar partido, en metros (mínimo, máximo).
const SPLIT_SINK: Vector2 = Vector2(0.03, 0.12)
## Giro de un sillar ladeado de costado (mínimo, máximo) y hacia la plaza o
## atrás (máximo), en radianes, y cuánto se hunde, en metros.
const TILT_ROLL: Vector2 = Vector2(0.04, 0.1)
const TILT_PITCH: float = 0.05
const TILT_SINK: float = 0.1
## Cuánto sobresale el friso del frente y alto de sus surcos, en metros.
const FRIEZE_PROUD: float = 0.025
const GROOVE: float = 0.045
## Medio alto de un glifo de oro, en metros.
const GLYPH_SIZE: float = 0.15
## Metros desde el fondo de la pisada donde crece el pasto.
const GRASS_BACK: float = 0.2
# ------------------------------------------------------------------------------------

var _t: Terraces
var _rng: RandomNumberGenerator
## Por escalón, los sillares enteros: (desde, hasta, alto de la pisada), radianes y metros.
var _tops: Array[Array] = []
## Junto a cada abertura, en el escalón de arriba: (ángulo, radio, alto de la pisada, 0).
var _flanks: Array[Vector4] = []


## `terraces` da las medidas y los colores; `rng` es su generador.
func _init(terraces: Terraces, rng: RandomNumberGenerator) -> void:
	_t = terraces
	_rng = rng
	for _step in terraces.step_count:
		var row: Array[Vector3] = []
		_tops.append(row)


## Los sillares enteros de cada escalón: (desde, hasta, alto de la pisada).
func clean_tops() -> Array[Array]:
	return _tops


## Dónde va una estela que marca una abertura: (ángulo, radio, alto, 0).
func flank_spots() -> Array[Vector4]:
	return _flanks


## Pone los sillares de todos los escalones en el arco `arc` (radianes).
## `ends` dice a qué da cada punta (ver TempleTerraces._touches_opening).
func lay_arc(arc: Vector2, ends: Vector2i) -> void:
	for step in _t.step_count:
		var front := _t.step_front(step)
		var at := arc.x
		var after_hole := false
		while arc.y - at > 0.0005:
			var width := _rng.randf_range(_t.block_length_min, _t.block_length_max) / front
			if arc.y - (at + width) < _t.block_length_min * 0.5 / front:
				width = arc.y - at
			var span := Vector2(at, at + width)
			var first := at == arc.x
			var last := arc.y - span.y < 0.0005
			var end := ends.x if first else (ends.y if last else 0)
			var hole := _block(step, span, end)
			if not first and not hole and not after_hole:
				_joint(step, at)
			after_hole = hole
			if end == 1 and step == _t.step_count - 1:
				var theta := span.x + 1.0 / front if first else span.y - 1.0 / front
				_flanks.append(Vector4(theta, front + _t.step_depth * 0.5,
						_ground(theta, step) + _t.step_top(step), 0.0))
			at = span.y


## Un bloque caído: una caja de `sizes` metros de largo (mínimo, máximo),
## girada al azar y medio hundida, apoyada en `at`.
static func rubble(mesh: LowPolyMesh, rng: RandomNumberGenerator, at: Vector3, sizes: Vector2,
		color: Color) -> void:
	var size := Vector3(rng.randf_range(sizes.x, sizes.y), rng.randf_range(sizes.x, sizes.y) * 0.6,
			rng.randf_range(sizes.x, sizes.y) * 0.75)
	var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.4, 0.4))
	mesh.block(Transform3D(turn, at + Vector3.UP * size.y * 0.25), size, color)


## Una mata de pasto: tres hojas cruzadas, visibles de los dos lados.
static func tuft(mesh: LowPolyMesh, rng: RandomNumberGenerator, at: Vector3, color: Color) -> void:
	for _blade in 3:
		var turn := rng.randf() * TAU
		var side := Vector3(cos(turn), 0.0, sin(turn))
		var facing := side.cross(Vector3.UP)
		var tip := at + Vector3.UP * rng.randf_range(0.3, 0.6) \
				+ side * rng.randf_range(-0.12, 0.12) + facing * rng.randf_range(-0.1, 0.1)
		# Dos veces, una por cara: LowPolyMesh dibuja un solo lado.
		mesh.triangle(at - side * 0.07, at + side * 0.07, tip, color, at + facing)
		mesh.triangle(at - side * 0.07, at + side * 0.07, tip, color.darkened(0.15), at - facing)


# --- privados ---------------------------------------------------------------------

## El suelo bajo el medio de la pisada del escalón `step` en el ángulo `theta`.
func _ground(theta: float, step: int) -> float:
	return _t.ground_y(Terraces.polar(theta, _t.step_front(step) + _t.step_depth * 0.5))


## Un sillar del escalón `step` entre los ángulos `span`. Su suerte: falta,
## está ladeado, partido o entero. `end` 1 (junto a una abertura) lo deja
## entero; `end` 2 (junto a un derrumbe) lo deja roto. True si falta.
func _block(step: int, span: Vector2, end: int) -> bool:
	var theta := (span.x + span.y) * 0.5
	var ground := _ground(theta, step)
	var rise := Vector2(ground - _t.ground_sink,
			ground + _t.step_top(step) + _rng.randf_range(-_t.height_jitter, _t.height_jitter))
	var fate := _rng.randf()
	if end == 2:
		fate = _t.missing_chance + _rng.randf() * (_t.tilted_chance + _t.cracked_chance)
	elif end == 1:
		fate = 1.0
	if fate < _t.missing_chance:
		_hole(step, theta, ground)
		return true
	fate -= _t.missing_chance
	var mesh := _t.mesh_at(theta)
	if fate < _t.tilted_chance:
		_slab(mesh, step, span, rise, _tilt(step, theta, rise.y))
		return false
	fate -= _t.tilted_chance
	if fate < _t.cracked_chance:
		_cracked(mesh, step, span, rise)
		return false
	var front := _slab(mesh, step, span, rise, Transform3D.IDENTITY)
	_frieze(mesh, step, span, Vector2(ground, rise.y), front)
	_tops[step].append(Vector3(span.x, span.y, rise.y))
	_dress(mesh, step, span, rise.y)
	return false


## Las esquinas de la planta de un sillar entre `span` y del radio `front` al
## `back`, con media junta descontada a cada lado: frente-a, frente-b,
## fondo-b, fondo-a.
func _corners(span: Vector2, front: float, back: float) -> PackedVector3Array:
	var half := _t.joint_width * 0.5
	return PackedVector3Array([Terraces.polar(span.x + half / front, front),
			Terraces.polar(span.y - half / front, front), Terraces.polar(span.y - half / back, back),
			Terraces.polar(span.x + half / back, back)])


## Un sillar macizo: los cuatro costados de `rise.x` a `rise.y`, el canto de
## arriba gastado y la pisada, todo movido por `frame` (un sillar ladeado).
## Devuelve el radio de su frente (corrido al azar hacia la plaza).
func _slab(mesh: LowPolyMesh, step: int, span: Vector2, rise: Vector2,
		frame: Transform3D) -> float:
	var front := _t.step_front(step) - _rng.randf_range(0.0, _t.offset_jitter)
	var plan := _corners(span, front, _t.step_front(step) + _t.step_depth)
	var middle := (plan[0] + plan[1] + plan[2] + plan[3]) * 0.25
	var bottom := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var top := PackedVector3Array()
	for corner: Vector3 in plan:
		bottom.append(frame * (corner + Vector3.UP * rise.x))
		shoulder.append(frame * (corner + Vector3.UP * (rise.y - _t.bevel)))
		var inset := corner + (middle - corner).normalized() * _t.bevel * 1.4
		top.append(frame * (inset + Vector3.UP * rise.y))
	var inside := frame * (middle + Vector3.UP * (rise.x + rise.y) * 0.5)
	var stone := _t.stone_color.lerp(_t.stone_dark_color, _rng.randf_range(0.0, 0.3))
	var tread := _t.tread_color.lerp(_t.stone_color, _rng.randf_range(0.0, 0.5))
	if _rng.randf() < _t.mossy_tread_chance:
		tread = tread.lerp(_t.moss_color, _rng.randf_range(0.35, 0.7))
	for side in 4:
		var next := (side + 1) % 4
		mesh.plate(bottom[side], bottom[next], shoulder[next], shoulder[side], stone, inside)
		mesh.plate(shoulder[side], shoulder[next], top[next], top[side], stone.lerp(tread, 0.5),
				inside)
	mesh.plate(top[0], top[1], top[2], top[3], tread, inside)
	return front


## El canal oscuro de la junta del escalón `step` en el ángulo `theta`: una
## franja que baja detrás del frente y otra que corre bajo la pisada.
func _joint(step: int, theta: float, spread: float = 0.0) -> void:
	var mesh := _t.mesh_at(theta)
	var front := _t.step_front(step) + JOINT_BACK
	var back := _t.step_front(step) + _t.step_depth
	var ground := _ground(theta, step)
	var low := ground + (_t.step_top(step - 1) if step > 0 else 0.0) - 0.05
	var high := ground + _t.step_top(step) - _t.height_jitter - _t.bevel - JOINT_DROP
	var half := (_t.joint_width + JOINT_SPREAD + spread) * 0.5
	var near := PackedVector3Array([Terraces.polar(theta - half / front, front),
			Terraces.polar(theta + half / front, front)])
	mesh.role = TempleKit.ROLE_CHANNEL
	mesh.plate(near[0] + Vector3.UP * low, near[1] + Vector3.UP * low, near[1] + Vector3.UP * high,
			near[0] + Vector3.UP * high, _t.crack_color, Terraces.polar(theta, back))
	var far := PackedVector3Array([Terraces.polar(theta - half / back, back),
			Terraces.polar(theta + half / back, back)])
	mesh.plate(near[0] + Vector3.UP * high, near[1] + Vector3.UP * high,
			far[1] + Vector3.UP * high, far[0] + Vector3.UP * high, _t.crack_color,
			Terraces.polar(theta, front) + Vector3.UP * (high - 1.0))
	mesh.role = TempleKit.ROLE_PLAIN


## El giro de un sillar ladeado: de costado y apenas hacia la plaza o atrás,
## alrededor del medio de su pisada, y hundido.
func _tilt(step: int, theta: float, top: float) -> Transform3D:
	var out := Terraces.polar(theta, 1.0)
	var along := Vector3(cos(theta), 0.0, sin(theta))
	var pivot := out * (_t.step_front(step) + _t.step_depth * 0.5) + Vector3.UP * top
	var roll := _rng.randf_range(TILT_ROLL.x, TILT_ROLL.y) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var turn := Basis(out, roll) * Basis(along, _rng.randf_range(-TILT_PITCH, TILT_PITCH))
	return Transform3D(turn, pivot + Vector3.DOWN * TILT_SINK) * Transform3D(Basis.IDENTITY, -pivot)


## Un sillar partido: en dos mitades, una hundida y apenas ladeada, con un
## canal en la grieta; o entero con una grieta por la pisada y el frente.
func _cracked(mesh: LowPolyMesh, step: int, span: Vector2, rise: Vector2) -> void:
	var front := _t.step_front(step)
	if _rng.randf() < 0.5:
		var cut := lerpf(span.x, span.y, _rng.randf_range(0.35, 0.65))
		var gap := SPLIT_GAP / front
		var loose := Vector2(cut + gap * 0.5, span.y)
		var kept := Vector2(span.x, cut - gap * 0.5)
		if _rng.randf() < 0.5:
			loose = Vector2(span.x, cut - gap * 0.5)
			kept = Vector2(cut + gap * 0.5, span.y)
		_slab(mesh, step, kept, rise, Transform3D.IDENTITY)
		var sink := _rng.randf_range(SPLIT_SINK.x, SPLIT_SINK.y)
		var theta := (loose.x + loose.y) * 0.5
		var pivot := Terraces.polar(theta, front + _t.step_depth * 0.5) + Vector3.UP * rise.y
		var turn := Basis(Terraces.polar(theta, 1.0), _rng.randf_range(-0.05, 0.05))
		_slab(mesh, step, loose, rise, Transform3D(turn, pivot + Vector3.DOWN * sink)
				* Transform3D(Basis.IDENTITY, -pivot))
		_joint(step, cut, SPLIT_GAP)
		return
	var face := _slab(mesh, step, span, rise, Transform3D.IDENTITY)
	_frieze(mesh, step, span, Vector2(_ground((span.x + span.y) * 0.5, step), rise.y), face)
	var theta := lerpf(span.x, span.y, _rng.randf_range(0.3, 0.7))
	var points := PackedVector3Array()
	var back := front + _t.step_depth - _t.bevel * 2.0
	for index in 4:
		var reach := lerpf(front + _t.bevel * 1.5, back, float(index) / 3.0)
		var drift := _rng.randf_range(-0.25, 0.25) / reach
		points.append(Terraces.polar(theta + drift, reach) + Vector3.UP * (rise.y + 0.006))
	mesh.role = TempleKit.ROLE_CHANNEL
	TempleCarving.strip(mesh, points, Vector3.UP, 0.07, 0.02, _t.crack_color)
	mesh.role = TempleKit.ROLE_PLAIN


## Donde falta un sillar: un par de pedazos en el fondo del hueco.
func _hole(step: int, theta: float, ground: float) -> void:
	var mesh := _t.mesh_at(theta)
	var front := _t.step_front(step)
	for _piece in _rng.randi_range(1, 2):
		var reach := _rng.randf_range(front + 0.9, front + _t.step_depth - 0.9)
		rubble(mesh, _rng, Terraces.polar(theta + _rng.randf_range(-0.5, 0.5) / reach, reach)
				+ Vector3.UP * ground, Vector2(0.5, 0.9),
				_t.stone_color.lerp(_t.stone_dark_color, _rng.randf_range(0.2, 0.7)))
	if _rng.randf() < _t.grass_chance:
		tuft(mesh, _rng, Terraces.polar(theta, front + _t.step_depth * 0.5) + Vector3.UP * ground,
				_t.grass_color)


## Musgo encima y una mata de pasto al fondo de la pisada de un sillar entero.
func _dress(mesh: LowPolyMesh, step: int, span: Vector2, top: float) -> void:
	var front := _t.step_front(step)
	var theta := lerpf(span.x, span.y, _rng.randf_range(0.2, 0.8))
	if _rng.randf() < _t.moss_patch_chance:
		var reach := _rng.randf_range(front + 0.5, front + _t.step_depth - 0.5)
		ShrineKit.moss(mesh, PackedVector3Array([Terraces.polar(theta, reach) + Vector3.UP * top]),
				_rng.randf_range(0.5, 1.0), _t.moss_color, _rng)
	if _rng.randf() < _t.grass_chance:
		var at := Terraces.polar(lerpf(span.x, span.y, _rng.randf()),
				front + _t.step_depth - GRASS_BACK)
		tuft(mesh, _rng, at + Vector3.UP * (top - 0.02),
				_t.grass_color.lerp(_t.moss_color, _rng.randf() * 0.5))


## El friso del escalón de arriba sobre el frente del sillar `span` (de radio
## `front`; `levels` son el suelo y la pisada): una banda tallada con un surco
## arriba y otro abajo y, a veces, un glifo de oro.
func _frieze(mesh: LowPolyMesh, step: int, span: Vector2, levels: Vector2, front: float) -> void:
	if step != _t.step_count - 1 or _t.frieze_height <= 0.0:
		return
	var ground := levels.x
	var top := levels.y
	var inset := (_t.joint_width * 0.5 + 0.08) / front
	var a := Terraces.polar(span.x + inset, front)
	var b := Terraces.polar(span.y - inset, front)
	var normal := -Terraces.polar((span.x + span.y) * 0.5, 1.0)
	var low := ground + (_t.step_top(step - 1) if step > 0 else 0.0)
	var middle := (low + top - _t.bevel) * 0.5
	var half := minf(_t.frieze_height, top - _t.bevel - low - 0.1) * 0.5
	if half < GROOVE * 2.0:
		return
	TempleCarving.prism(mesh, PackedVector3Array([a + Vector3.UP * (middle - half),
			b + Vector3.UP * (middle - half), b + Vector3.UP * (middle + half),
			a + Vector3.UP * (middle + half)]), normal, FRIEZE_PROUD * 2.0, _t.carving_color)
	var face := normal * (FRIEZE_PROUD + 0.004)
	mesh.role = TempleKit.ROLE_CHANNEL
	for edge: float in [middle - half + GROOVE, middle + half - GROOVE]:
		TempleCarving.strip(mesh, PackedVector3Array([a + face + Vector3.UP * edge,
				b + face + Vector3.UP * edge]), normal, GROOVE, GROOVE, _t.crack_color)
	mesh.role = TempleKit.ROLE_PLAIN
	if _rng.randf() < _t.glyph_chance:
		_glyph(mesh, (a + b) * 0.5 + face + Vector3.UP * middle, normal, (b - a).normalized())


## Un glifo de oro sobre el friso en `center`, mirando hacia `normal`: un
## rombo, un sol de seis lados o una greca escalonada, entre dos puntos.
func _glyph(mesh: LowPolyMesh, center: Vector3, normal: Vector3, side: Vector3) -> void:
	var size := GLYPH_SIZE
	var depth := 0.05
	mesh.role = TempleKit.ROLE_GOLD
	match _rng.randi_range(0, 2):
		0:
			TempleCarving.prism(mesh, PackedVector3Array([center + side * size,
					center + Vector3.UP * size, center - side * size,
					center + Vector3.DOWN * size]), normal, depth, _t.gold_color)
		1:
			TempleCarving.prism(mesh, TempleCarving.face_ring(center, side, Vector3.UP, size, 6),
					normal, depth, _t.gold_color)
		_:
			for index in 3:
				var at := center + side * size * (float(index) - 1.0) * 0.8 \
						+ Vector3.UP * size * (float(index) - 1.0) * 0.6
				mesh.block(Transform3D(Basis(side, Vector3.UP, normal), at),
						Vector3(size * 0.7, size * 0.7, depth), _t.gold_color)
	for dot: float in [-1.0, 1.0]:
		mesh.block(Transform3D(Basis(side, Vector3.UP, normal), center + side * dot * size * 3.0),
				Vector3(size * 0.45, size * 0.45, depth), _t.gold_color)
	mesh.role = TempleKit.ROLE_PLAIN
