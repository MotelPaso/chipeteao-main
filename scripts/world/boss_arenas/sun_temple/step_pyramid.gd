class_name StepPyramid
extends StaticBody3D
## La pirámide escalonada del Templo del sol en ruinas: cuerpos de piedra que
## se achican hacia arriba, con la escalera en la cara que mira a la plaza
## (+Z) entre dos balaustradas inclinadas, un friso de soles y plumas bajo la
## cornisa de cada cuerpo, sillares que faltan, grietas, musgo y lianas.
## Arriba, sobre un pedestal, el ídolo del fénix (PhoenixIdol): en su cabeza
## se posa Mythos en la cinemática (idol_top()).
##
## El origen es el centro de la base, a ras de suelo. Todo se arma en _ready
## desde `shape_seed` (la misma semilla da la misma pirámide) en dos mallas:
## la piedra, que arde con el infierno de Mythos, y el brillo de los ojos del
## ídolo. Frena una caja por cuerpo (capa 1); la escalera, el ídolo y los
## adornos no chocan. La escalera la arma PyramidStair y el desgaste,
## PyramidWeathering (los dos en step_pyramid/, junto a este script).

## Las cuatro caras de un cuerpo: el frente (+Z, con la escalera), los dos costados y atrás.
const FACES: Array[Vector3] = [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]
## Medio lado mínimo del cuerpo de arriba, en metros: los cuerpos que no caben no se arman.
const MIN_TOP_HALF: float = 2.0
## Metros que la cornisa sube sobre la terraza de su cuerpo (un pretil bajo).
const CORNICE_LIP: float = 0.12
## Metros que la cornisa y los sillares se meten en el núcleo del cuerpo.
const CORNICE_EMBED: float = 0.3
const BLOCK_EMBED: float = 0.35
## Junta entre sillares vecinos, en metros: deja ver el núcleo oscuro.
const BLOCK_JOINT: float = 0.08
## Cuánto sobresale un sillar del núcleo, en metros (cada uno, al azar entre ambos).
const BLOCK_PROUD_MIN: float = 0.11
const BLOCK_PROUD_MAX: float = 0.17
## Metros que la primera hilada del cuerpo de abajo baja bajo el suelo.
const GROUND_COURSE_SINK: float = 0.5
## Metros libres entre un relieve del friso y la esquina de su cuerpo.
const CORNER_MARGIN: float = 0.9
## Cuánto sobresale un relieve del friso del núcleo, en metros.
const RELIEF_DEPTH: float = 0.2
## Probabilidad de que un sillar que falta aparezca caído abajo (0-1).
const DROP_CHANCE: float = 0.6

@export_group("Forma")
## Semilla de la forma: la misma semilla da la misma pirámide.
@export var shape_seed: int = 0
## Lado de la base, en metros.
@export var base_size: float = 40.0
## Cuerpos (escalones grandes) de la pirámide; los que no caben en la base no se arman.
@export_range(1, 8) var tier_count: int = 5
## Alto de cada cuerpo, en metros.
@export_range(1.0, 10.0, 0.1) var tier_height: float = 3.6
## Cuánto se mete cada cuerpo respecto del de abajo, por lado, en metros.
@export_range(0.5, 10.0, 0.1) var tier_inset: float = 3.0
## Metros que la base se hunde bajo el suelo (así una loma no la deja en el aire).
@export var sink_depth: float = 1.0

@export_group("Escalera")
## Ancho de la escalera sin las balaustradas, en metros.
@export var stair_width: float = 8.0
## Alto buscado de cada peldaño, en metros (la cantidad sale redonda con el alto total).
@export_range(0.2, 1.0, 0.01) var step_rise: float = 0.45
## Cuánto sobresale la escalera de las esquinas de los cuerpos, en metros.
@export var stair_lead: float = 0.6
## Ancho de cada balaustrada, en metros.
@export var balustrade_width: float = 1.1
## Cuánto sube la balaustrada sobre los peldaños, en metros.
@export var balustrade_height: float = 0.7

@export_group("Sillares y frisos")
## Alto buscado de cada hilada de sillares, en metros.
@export_range(0.4, 3.0, 0.05) var course_height: float = 1.0
## Largo mínimo de un sillar, en metros.
@export_range(0.5, 8.0, 0.1) var block_length_min: float = 2.2
## Largo máximo de un sillar, en metros.
@export_range(0.5, 8.0, 0.1) var block_length_max: float = 3.8
## Alto de la cornisa de cada cuerpo, en metros.
@export var cornice_height: float = 0.45
## Cuánto sobresale la cornisa, en metros.
@export var cornice_depth: float = 0.3
## Alto de la franja del friso bajo la cornisa, en metros.
@export var frieze_height: float = 1.25
## Metros entre un relieve del friso (sol o plumas) y el siguiente: más, menos relieves.
@export_range(1.5, 12.0, 0.1) var frieze_spacing: float = 3.6

@export_group("Desgaste")
## Probabilidad de que falte un sillar (0-1): queda el hueco oscuro y el bloque cae abajo.
@export_range(0.0, 1.0) var missing_block_chance: float = 0.06
## Probabilidad de que un sillar o una piedra de peldaño tenga musgo (0-1).
@export_range(0.0, 1.0) var mossy_block_chance: float = 0.14
## Grietas en las caras.
@export_range(0, 60) var cracks: int = 14
## Lianas que cuelgan de las cornisas.
@export_range(0, 80) var vines: int = 28
## Manchas de musgo en las terrazas y en la plataforma de arriba.
@export_range(0, 120) var moss_patches: int = 36
## Bloques caídos alrededor de la base (además de los que caen de los huecos).
@export_range(0, 40) var fallen_blocks: int = 10

@export_group("Santuario e ídolo")
## Alto del pedestal del ídolo, en metros.
@export var pedestal_height: float = 1.5
## Lado de la base del pedestal, en metros.
@export var pedestal_size: float = 5.0
## Alto del ídolo del fénix sobre el pedestal, hasta la punta de la cresta, en metros.
@export var idol_height: float = 8.0
## Envergadura del ídolo, de punta a punta de las alas, en metros.
@export var wing_span: float = 9.0

@export_group("Colores")
## Piedra de los sillares.
@export var stone_color: Color = Color(0.66, 0.6, 0.5)
## Núcleo que se ve en las juntas, el fondo del friso y los huecos.
@export var joint_color: Color = Color(0.3, 0.28, 0.25)
## Piso de las terrazas, los peldaños y la plataforma de arriba.
@export var terrace_color: Color = Color(0.71, 0.66, 0.56)
## Relieves del friso, cornisas y balaustradas.
@export var carving_color: Color = Color(0.75, 0.69, 0.58)
## Musgo.
@export var moss_color: Color = Color(0.32, 0.47, 0.22)
## Lianas.
@export var vine_color: Color = Color(0.22, 0.4, 0.17)
## Grietas.
@export var crack_color: Color = Color(0.15, 0.14, 0.13)
## Incrustaciones de oro (centros de los soles, pico y garras del ídolo).
@export var gold_color: Color = Color(0.95, 0.74, 0.28)
## Incrustaciones rojo fuego (rayos de los soles, puntas de las plumas, franja de las balaustradas).
@export var ember_color: Color = Color(0.92, 0.36, 0.14)
## Piedra del ídolo del fénix.
@export var idol_color: Color = Color(0.72, 0.64, 0.52)
## Ojos del ídolo (brillan).
@export var eye_color: Color = Color(1.0, 0.45, 0.12)

var _rng := RandomNumberGenerator.new()
var _terrain: Terrain = null
var _triangles: int = 0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_rng.seed = shape_seed
	_terrain = Terrain.find(get_tree())
	if _terrain != null:
		_terrain.ensure_built()
	var stone := LowPolyMesh.new(shape_seed)
	var glow := LowPolyMesh.new(shape_seed + 1)
	for tier in tiers():
		_add_tier_shape(tier)
		_build_tier(stone, tier)
	PyramidStair.new(self, stone, _rng).build()
	PyramidWeathering.new(self, stone, _rng).build()
	var foot := _build_shrine(stone)
	PhoenixIdol.new(stone, glow, foot, idol_height, wing_span, idol_color, gold_color,
			ember_color, eye_color).build()
	_triangles = stone.face_count() + glow.face_count()
	ShrineKit.hang(self, stone, glow)
	TempleKit.dress_stone(self)


## Punto de mundo de la coronilla del ídolo: donde se posa Mythos. La cresta
## sale por detrás de ese punto, así que nada lo tapa.
func idol_top() -> Vector3:
	var local := PhoenixIdol.crown(Vector3(0.0, platform_y() + pedestal_height, 0.0), idol_height)
	return global_transform * local if is_inside_tree() else transform * local


## Donde se posa el jefe al llegar (BossArena.perch_path apunta a esta
## pirámide): la coronilla del ídolo.
func perch_point() -> Vector3:
	return idol_top()


## Altura de mundo de la plataforma de arriba, donde apoya el pedestal.
func top_height() -> float:
	var local := Vector3(0.0, platform_y(), 0.0)
	return (global_transform * local).y if is_inside_tree() else (transform * local).y


## Triángulos de las dos mallas (para quien mide el costo de la arena).
func triangle_count() -> int:
	return _triangles


## Cuerpos que se arman de verdad: tier_count, sin los que no caben en la base.
func tiers() -> int:
	var fit := int((base_size * 0.5 - MIN_TOP_HALF) / tier_inset) + 1
	return clampi(tier_count, 1, maxi(fit, 1))


## Medio lado del núcleo del cuerpo `tier`, en metros (sin sillares ni cornisa).
func tier_half(tier: int) -> float:
	return base_size * 0.5 - tier_inset * float(tier)


## Alto local de la plataforma de arriba sobre la base, en metros.
func platform_y() -> float:
	return tier_height * float(tiers())


## Cuánto sube la escalera por cada metro que avanza hacia atrás.
func stair_slope() -> float:
	return tier_height / tier_inset


## Z local de la línea que une las puntas de los peldaños, a la altura `y`:
## pasa `stair_lead` metros por delante de la esquina de cada cuerpo.
func nose_z(y: float) -> float:
	return tier_half(0) + tier_inset + stair_lead - y / stair_slope()


## Medio ancho de la franja del frente que se deja libre para la escalera:
## termina dentro de las balaustradas.
func stair_clear() -> float:
	return (stair_width + balustrade_width) * 0.5


## Los tramos (desde, hasta) a lo largo de la cara de normal `normal`, hasta
## `reach` metros de su centro, sin la franja de la escalera en el frente.
func face_spans(normal: Vector3, reach: float) -> Array[Vector2]:
	var spans: Array[Vector2] = []
	if reach <= 0.0:
		return spans
	if not normal.is_equal_approx(Vector3.BACK):
		spans.append(Vector2(-reach, reach))
	elif reach > stair_clear() + 0.05:
		spans.append(Vector2(-reach, -stair_clear()))
		spans.append(Vector2(stair_clear(), reach))
	return spans


## Altura del suelo bajo el punto local `local`, relativa a la pirámide (0 sin Terrain).
func ground_y(local: Vector3) -> float:
	if _terrain == null or not is_inside_tree():
		return 0.0
	var spot := to_global(local)
	return _terrain.height_at(spot.x, spot.z) - global_position.y


## La caja que frena del cuerpo `tier` (la de abajo baja hasta el fondo hundido).
func _add_tier_shape(tier: int) -> void:
	var half := tier_half(tier)
	var low := -sink_depth if tier == 0 else tier_height * float(tier)
	var high := tier_height * float(tier + 1)
	var shape := BoxShape3D.new()
	shape.size = Vector3(half * 2.0, high - low, half * 2.0)
	var holder := CollisionShape3D.new()
	holder.name = "Tier%d" % tier
	holder.shape = shape
	holder.position = Vector3(0.0, (low + high) * 0.5, 0.0)
	add_child(holder)


## Un cuerpo: su núcleo oscuro con la terraza arriba y, en cada cara, la
## cornisa, los sillares y el friso, más los pilares de las esquinas del friso.
func _build_tier(mesh: LowPolyMesh, tier: int) -> void:
	var half := tier_half(tier)
	var bottom := -sink_depth if tier == 0 else tier_height * float(tier)
	var top := tier_height * float(tier + 1)
	TempleCarving.frustum(mesh, Vector3(0.0, bottom, 0.0), top - bottom, Vector2(half, half),
			Vector2(half, half), joint_color, terrace_color)
	for normal: Vector3 in FACES:
		_build_cornice(mesh, tier, normal)
		_build_masonry(mesh, tier, normal)
		_build_frieze(mesh, tier, normal)
	_build_frieze_corners(mesh, tier)


## La cornisa de una cara: una banda que sobresale arriba del cuerpo, con un
## pretil bajo sobre la terraza. Las del frente y de atrás tapan las esquinas;
## las de los costados llegan justo hasta ellas.
func _build_cornice(mesh: LowPolyMesh, tier: int, normal: Vector3) -> void:
	var half := tier_half(tier)
	var along := Vector3.UP.cross(normal)
	var reach := half + cornice_depth if absf(normal.z) > 0.5 else half - CORNICE_EMBED
	var depth := cornice_depth + CORNICE_EMBED
	var tall := cornice_height + CORNICE_LIP
	var y := tier_height * float(tier + 1) + CORNICE_LIP - tall * 0.5
	for span: Vector2 in face_spans(normal, reach):
		var center := normal * (half + cornice_depth - depth * 0.5) \
				+ along * (span.x + span.y) * 0.5 + Vector3.UP * y
		mesh.block(Transform3D(Basis(along, Vector3.UP, normal), center),
				Vector3(span.y - span.x, tall, depth), carving_color)


## Las hiladas de sillares de una cara, del piso del cuerpo hasta el friso,
## con las juntas corridas de una hilada a la otra.
func _build_masonry(mesh: LowPolyMesh, tier: int, normal: Vector3) -> void:
	var low := -GROUND_COURSE_SINK if tier == 0 else tier_height * float(tier)
	var high := tier_height * float(tier + 1) - cornice_height - frieze_height
	if high - low < 0.3:
		return
	var courses := maxi(roundi((high - low) / course_height), 1)
	var course := (high - low) / float(courses)
	var half := tier_half(tier)
	var reach := half + BLOCK_PROUD_MAX if absf(normal.z) > 0.5 else half - BLOCK_EMBED
	for span: Vector2 in face_spans(normal, reach):
		for row in courses:
			var cursor := span.x
			var length := _rng.randf_range(block_length_min, block_length_max)
			if row % 2 == 1:
				length *= 0.5
			while span.y - cursor > 0.05:
				# Un resto más corto que medio sillar se suma al último.
				if span.y - cursor - length < block_length_min * 0.5:
					length = span.y - cursor
				_lay_block(mesh, tier, normal, cursor + length * 0.5,
						low + course * (float(row) + 0.5), Vector2(length, course))
				cursor += length
				length = _rng.randf_range(block_length_min, block_length_max)


## Un sillar de la cara de normal `normal`, centrado a `offset` metros del
## centro de la cara y a la altura `y`. Si falta, queda el hueco y a veces el
## bloque aparece caído abajo.
func _lay_block(mesh: LowPolyMesh, tier: int, normal: Vector3, offset: float, y: float,
		face_size: Vector2) -> void:
	var proud := _rng.randf_range(BLOCK_PROUD_MIN, BLOCK_PROUD_MAX)
	var depth := proud + BLOCK_EMBED
	var along := Vector3.UP.cross(normal)
	var center := normal * (tier_half(tier) + proud - depth * 0.5) + along * offset \
			+ Vector3.UP * y
	var block_size := Vector3(face_size.x - BLOCK_JOINT, face_size.y - BLOCK_JOINT, depth)
	if _rng.randf() < missing_block_chance:
		if _rng.randf() < DROP_CHANCE:
			_drop_block(mesh, tier, normal, center, block_size)
		return
	var color := stone_color.lerp(joint_color, _rng.randf_range(0.0, 0.2))
	if _rng.randf() < mossy_block_chance:
		color = color.lerp(moss_color, _rng.randf_range(0.25, 0.55))
	mesh.block(Transform3D(Basis(along, Vector3.UP, normal), center), block_size, color)


## El pedazo del sillar que se cayó de su hueco: tirado en la terraza de abajo
## (o en el suelo, junto a la base), girado y medio hundido.
func _drop_block(mesh: LowPolyMesh, tier: int, normal: Vector3, hole: Vector3,
		block_size: Vector3) -> void:
	var room := tier_inset if tier > 0 else 3.0
	var out := tier_half(tier) + _rng.randf_range(0.5, maxf(room - 0.6, 0.7))
	var at := hole - normal * hole.dot(normal) + normal * out
	at.y = (tier_height * float(tier) if tier > 0 else ground_y(at)) + block_size.y * 0.3
	var turn := Basis(Vector3.UP, _rng.randf() * TAU) \
			* Basis(Vector3.RIGHT, _rng.randf_range(-0.3, 0.3))
	mesh.block(Transform3D(turn, at), Vector3(minf(block_size.x * 0.5, 1.4), block_size.y,
			block_size.z), stone_color.darkened(_rng.randf_range(0.08, 0.2)))


## Los relieves del friso de una cara: soles y abanicos de plumas alternados,
## parados sobre el núcleo oscuro entre los sillares y la cornisa. En el frente,
## a cada lado de la escalera, se cuentan desde ella (quedan en espejo).
func _build_frieze(mesh: LowPolyMesh, tier: int, normal: Vector3) -> void:
	var half := tier_half(tier)
	var along := Vector3.UP.cross(normal)
	var y := tier_height * float(tier + 1) - cornice_height - frieze_height * 0.5
	for span: Vector2 in face_spans(normal, half - CORNER_MARGIN):
		var count := int((span.y - span.x) / frieze_spacing)
		var first := (span.x + span.y) * 0.5 - float(count - 1) * frieze_spacing * 0.5
		for index in count:
			var center := normal * (half - 0.02) + along * (first + frieze_spacing * float(index)) \
					+ Vector3.UP * y
			var kind := index if span.x >= 0.0 else count - 1 - index
			if (kind + tier) % 2 == 0:
				TempleCarving.sun_disc(mesh, center, normal, Vector3.UP, frieze_height * 0.34,
						RELIEF_DEPTH, carving_color, gold_color, ember_color)
			else:
				TempleCarving.feather_fan(mesh, center, normal, Vector3.UP, frieze_height * 0.8,
						RELIEF_DEPTH, carving_color, ember_color)


## Un pilar en cada esquina del cuerpo, a la altura del friso: enmarca la franja.
func _build_frieze_corners(mesh: LowPolyMesh, tier: int) -> void:
	var size := BLOCK_EMBED + BLOCK_PROUD_MAX + 0.15
	var reach := tier_half(tier) + BLOCK_PROUD_MAX - size * 0.5
	var y := tier_height * float(tier + 1) - cornice_height - frieze_height * 0.5
	for corner: Vector2 in TempleCarving.CORNERS:
		mesh.block(Transform3D(Basis.IDENTITY, Vector3(corner.x * reach, y, corner.y * reach)),
				Vector3(size, frieze_height + 0.02, size), stone_color)


## El pedestal escalonado del ídolo en el centro de la plataforma. Devuelve el
## centro de su cara de arriba.
func _build_shrine(mesh: LowPolyMesh) -> Vector3:
	var top := ShrineKit.plinth(mesh, Vector3(0.0, platform_y(), 0.0),
			pedestal_size * 0.5 * sqrt(2.0), 3, pedestal_height / 3.0, 0.8, 4, stone_color,
			terrace_color, PI * 0.25)
	return Vector3(0.0, top, 0.0)
