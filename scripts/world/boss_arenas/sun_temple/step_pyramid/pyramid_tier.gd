extends RefCounted
## Arma un cuerpo (escalón grande) de una StepPyramid: el núcleo oscuro con la
## terraza arriba y, en cada cara, la cornisa, los sillares y el friso de soles
## y plumas, más un contrafuerte en cada esquina (alguno derrumbado, con sus
## pedazos en la terraza de abajo). Lo crea StepPyramid con .new(); los valores
## que se ajustan son exports de ella, que este script lee de la pirámide.

## Metros que el contrafuerte se corre hacia afuera de la esquina del cuerpo.
const BUTTRESS_OUT: float = 0.15
## Cuánto se angosta el talud del contrafuerte hacia arriba (fracción de su base).
const BUTTRESS_TAPER: float = 0.82
## Pedazos que deja en la terraza un contrafuerte derrumbado.
const BUTTRESS_CHUNKS: int = 2

var _pyramid: StepPyramid
var _mesh: LowPolyMesh
var _rng: RandomNumberGenerator


## `pyramid` da las medidas y los colores; `mesh` recibe las caras; `rng` es el
## generador de la pirámide, así la misma semilla da los mismos cuerpos.
func _init(pyramid: StepPyramid, mesh: LowPolyMesh, rng: RandomNumberGenerator) -> void:
	_pyramid = pyramid
	_mesh = mesh
	_rng = rng


## Un cuerpo: su núcleo con la terraza arriba, sus cuatro caras y sus esquinas.
func build(tier: int) -> void:
	var p := _pyramid
	var half := p.tier_half(tier)
	var bottom := -p.sink_depth if tier == 0 else p.tier_height * float(tier)
	var top := p.tier_height * float(tier + 1)
	TempleCarving.frustum(_mesh, Vector3(0.0, bottom, 0.0), top - bottom, Vector2(half, half),
			Vector2(half, half), p.joint_color, p.terrace_color)
	for normal: Vector3 in StepPyramid.FACES:
		_build_cornice(tier, normal)
		_build_masonry(tier, normal)
		_build_frieze(tier, normal)
	_build_buttresses(tier)


## La cornisa de una cara: una banda que sobresale arriba del cuerpo, con un
## pretil bajo sobre la terraza. Las del frente y de atrás tapan las esquinas;
## las de los costados llegan justo hasta ellas.
func _build_cornice(tier: int, normal: Vector3) -> void:
	var p := _pyramid
	var half := p.tier_half(tier)
	var along := Vector3.UP.cross(normal)
	var reach := half + p.cornice_depth if absf(normal.z) > 0.5 else half - StepPyramid.CORNICE_EMBED
	var depth := p.cornice_depth + StepPyramid.CORNICE_EMBED
	var tall := p.cornice_height + StepPyramid.CORNICE_LIP
	var y := p.tier_height * float(tier + 1) + StepPyramid.CORNICE_LIP - tall * 0.5
	for span: Vector2 in p.face_spans(normal, reach):
		var center := normal * (half + p.cornice_depth - depth * 0.5) \
				+ along * (span.x + span.y) * 0.5 + Vector3.UP * y
		_mesh.block(Transform3D(Basis(along, Vector3.UP, normal), center),
				Vector3(span.y - span.x, tall, depth), p.carving_color)


## Las hiladas de sillares de una cara, del piso del cuerpo hasta el friso,
## con las juntas corridas de una hilada a la otra.
func _build_masonry(tier: int, normal: Vector3) -> void:
	var p := _pyramid
	var low := -StepPyramid.GROUND_COURSE_SINK if tier == 0 else p.tier_height * float(tier)
	var high := p.tier_height * float(tier + 1) - p.cornice_height - p.frieze_height
	if high - low < 0.3:
		return
	var courses := maxi(roundi((high - low) / p.course_height), 1)
	var course := (high - low) / float(courses)
	var half := p.tier_half(tier)
	var reach := half + StepPyramid.BLOCK_PROUD_MAX if absf(normal.z) > 0.5 \
			else half - StepPyramid.BLOCK_EMBED
	for span: Vector2 in p.face_spans(normal, reach):
		for row in courses:
			var cursor := span.x
			var length := _rng.randf_range(p.block_length_min, p.block_length_max)
			if row % 2 == 1:
				length *= 0.5
			while span.y - cursor > 0.05:
				# Un resto más corto que medio sillar se suma al último.
				if span.y - cursor - length < p.block_length_min * 0.5:
					length = span.y - cursor
				_lay_block(tier, normal, cursor + length * 0.5, low + course * (float(row) + 0.5),
						Vector2(length, course))
				cursor += length
				length = _rng.randf_range(p.block_length_min, p.block_length_max)


## Un sillar de la cara de normal `normal`, centrado a `offset` metros del
## centro de la cara y a la altura `y`. Si falta, queda el hueco y a veces el
## bloque aparece caído abajo.
func _lay_block(tier: int, normal: Vector3, offset: float, y: float, face_size: Vector2) -> void:
	var p := _pyramid
	var proud := _rng.randf_range(StepPyramid.BLOCK_PROUD_MIN, StepPyramid.BLOCK_PROUD_MAX)
	var depth := proud + StepPyramid.BLOCK_EMBED
	var along := Vector3.UP.cross(normal)
	var center := normal * (p.tier_half(tier) + proud - depth * 0.5) + along * offset \
			+ Vector3.UP * y
	var block_size := Vector3(face_size.x - StepPyramid.BLOCK_JOINT,
			face_size.y - StepPyramid.BLOCK_JOINT, depth)
	if _rng.randf() < p.missing_block_chance:
		if _rng.randf() < StepPyramid.DROP_CHANCE:
			_drop_block(tier, normal, center, block_size)
		return
	var color := p.stone_color.lerp(p.joint_color, _rng.randf_range(0.0, 0.2))
	if _rng.randf() < p.mossy_block_chance:
		color = color.lerp(p.moss_color, _rng.randf_range(0.25, 0.55))
	_proud_block(Transform3D(Basis(along, Vector3.UP, normal), center), block_size, color)


## Un sillar puesto en la cara: el frente, la cara de arriba y los costados.
## El fondo queda dentro del núcleo y la cara de abajo, sobre el sillar de
## abajo: no se dibujan (es lo que más pesa de la pirámide).
func _proud_block(frame: Transform3D, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var front_low_left := frame * Vector3(-h.x, -h.y, h.z)
	var front_low_right := frame * Vector3(h.x, -h.y, h.z)
	var front_high_right := frame * Vector3(h.x, h.y, h.z)
	var front_high_left := frame * Vector3(-h.x, h.y, h.z)
	var back_low_left := frame * Vector3(-h.x, -h.y, -h.z)
	var back_low_right := frame * Vector3(h.x, -h.y, -h.z)
	var back_high_right := frame * Vector3(h.x, h.y, -h.z)
	var back_high_left := frame * Vector3(-h.x, h.y, -h.z)
	var inside := frame.origin
	_mesh.plate(front_low_left, front_low_right, front_high_right, front_high_left, color, inside)
	_mesh.plate(front_high_left, front_high_right, back_high_right, back_high_left, color, inside)
	_mesh.plate(back_low_left, front_low_left, front_high_left, back_high_left, color, inside)
	_mesh.plate(front_low_right, back_low_right, back_high_right, front_high_right, color, inside)


## El pedazo del sillar que se cayó de su hueco: tirado en la terraza de abajo
## (o en el suelo, junto a la base), girado y medio hundido.
func _drop_block(tier: int, normal: Vector3, hole: Vector3, block_size: Vector3) -> void:
	var p := _pyramid
	var room := p.tier_inset if tier > 0 else 3.0
	var out := p.tier_half(tier) + _rng.randf_range(0.5, maxf(room - 0.6, 0.7))
	var at := hole - normal * hole.dot(normal) + normal * out
	at.y = (p.tier_height * float(tier) if tier > 0 else p.ground_y(at)) + block_size.y * 0.3
	var turn := Basis(Vector3.UP, _rng.randf() * TAU) \
			* Basis(Vector3.RIGHT, _rng.randf_range(-0.3, 0.3))
	_mesh.block(Transform3D(turn, at), Vector3(minf(block_size.x * 0.5, 1.4), block_size.y,
			block_size.z), p.stone_color.darkened(_rng.randf_range(0.08, 0.2)))


## Los relieves del friso de una cara: soles y abanicos de plumas alternados,
## parados sobre el núcleo oscuro entre los sillares y la cornisa. En el frente,
## a cada lado de la escalera, se cuentan desde ella (quedan en espejo).
func _build_frieze(tier: int, normal: Vector3) -> void:
	var p := _pyramid
	var half := p.tier_half(tier)
	var along := Vector3.UP.cross(normal)
	var y := p.tier_height * float(tier + 1) - p.cornice_height - p.frieze_height * 0.5
	for span: Vector2 in p.face_spans(normal, half - StepPyramid.CORNER_MARGIN):
		var count := int((span.y - span.x) / p.frieze_spacing)
		var first := (span.x + span.y) * 0.5 - float(count - 1) * p.frieze_spacing * 0.5
		for index in count:
			var center := normal * (half - 0.02) \
					+ along * (first + p.frieze_spacing * float(index)) + Vector3.UP * y
			var kind := index if span.x >= 0.0 else count - 1 - index
			if (kind + tier) % 2 == 0:
				TempleCarving.sun_disc(_mesh, center, normal, Vector3.UP, p.frieze_height * 0.34,
						StepPyramid.RELIEF_DEPTH, p.carving_color, p.gold_color, p.ember_color)
			else:
				TempleCarving.feather_fan(_mesh, center, normal, Vector3.UP, p.frieze_height * 0.8,
						StepPyramid.RELIEF_DEPTH, p.carving_color, p.ember_color)


## Un contrafuerte en cada esquina del cuerpo: un talud de sillares desde el
## piso hasta el friso y un pilar que enmarca el friso hasta la cornisa. Con
## `broken_buttress_chance` está derrumbado: queda el talud cortado, sin pilar,
## y sus pedazos en la terraza de abajo (o en el suelo).
func _build_buttresses(tier: int) -> void:
	var p := _pyramid
	var half := p.tier_half(tier)
	var bottom := -StepPyramid.GROUND_COURSE_SINK if tier == 0 else p.tier_height * float(tier)
	var frieze_low := p.tier_height * float(tier + 1) - p.cornice_height - p.frieze_height
	var size := p.buttress_size * 0.5
	for corner: Vector2 in TempleCarving.CORNERS:
		var spot := Vector3(corner.x, 0.0, corner.y) * (half + BUTTRESS_OUT)
		if _rng.randf() < p.broken_buttress_chance:
			var stump := (frieze_low - bottom) * _rng.randf_range(0.4, 0.7)
			TempleCarving.frustum(_mesh, spot + Vector3.UP * bottom, stump, Vector2(size, size),
					Vector2(size, size) * lerpf(1.0, BUTTRESS_TAPER, 0.6), p.stone_color,
					p.stone_color.lightened(0.18))
			_scatter_buttress(tier, spot, corner, size)
			continue
		TempleCarving.frustum(_mesh, spot + Vector3.UP * bottom, frieze_low - bottom,
				Vector2(size, size), Vector2(size, size) * BUTTRESS_TAPER, p.stone_color,
				p.terrace_color)
		var pillar := size * BUTTRESS_TAPER * 1.6
		_mesh.block(Transform3D(Basis.IDENTITY, spot + Vector3.UP * (frieze_low
				+ p.frieze_height * 0.5)), Vector3(pillar, p.frieze_height + 0.02, pillar),
				p.carving_color)


## Los pedazos de un contrafuerte derrumbado, tirados afuera de la esquina.
func _scatter_buttress(tier: int, spot: Vector3, corner: Vector2, size: float) -> void:
	var p := _pyramid
	var outward := Vector3(corner.x, 0.0, corner.y).normalized()
	for _chunk in BUTTRESS_CHUNKS:
		var at := spot + outward * _rng.randf_range(size + 0.4, size + 1.6) \
				+ outward.cross(Vector3.UP) * _rng.randf_range(-1.0, 1.0)
		var chunk := Vector3(_rng.randf_range(0.8, 1.3), _rng.randf_range(0.6, 0.9),
				_rng.randf_range(0.7, 1.1))
		at.y = (p.tier_height * float(tier) if tier > 0 else p.ground_y(at)) + chunk.y * 0.3
		var turn := Basis(Vector3.UP, _rng.randf() * TAU) \
				* Basis(Vector3.RIGHT, _rng.randf_range(-0.35, 0.35))
		var color := p.stone_color.darkened(_rng.randf_range(0.05, 0.15))
		if _rng.randf() < p.mossy_block_chance * 2.0:
			color = color.lerp(p.moss_color, 0.45)
		_mesh.block(Transform3D(turn, at), chunk, color)
