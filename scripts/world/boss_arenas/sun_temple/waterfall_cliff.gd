extends RefCounted
## El ACANTILADO de la cascada del Templo del sol (ver JungleWaterfall): pisos
## de rocas apiladas que se corren hacia atrás al subir, con cornisas de musgo
## que asoman y peñascos encima, una cima que baja hacia los extremos, un hueco
## mojado detrás de la caída y, en lo alto, la roca del labio, más baja que sus
## vecinas, por donde corre el arroyo. El arroyo nace en una garganta entre dos
## hombros de roca más altos que la cima, cerrada atrás por otra roca. Además,
## rocas sueltas al pie, el borde de rocas mojadas de la poza (abierto donde
## sale el arroyo de abajo) y su fondo oscuro, plantas en las cornisas y lianas
## por la cara. Todo va a la LowPolyMesh que arma JungleWaterfall (color de
## vértice). Los valores son exports de JungleWaterfall; ninguna escena usa
## este script.

const JungleParts := preload("res://scripts/world/boss_arenas/sun_temple/jungle_parts.gd")

# --- edita aquí ---------------------------------------------------------------------
## La planta de cada roca de los pisos: una caja con las esquinas gastadas, en
## fracciones de su medio ancho (x hacia la plaza, y a lo largo del acantilado),
## en orden alrededor.
const BLOCK_RING: Array[Vector2] = [Vector2(1.0, -0.75), Vector2(1.0, 0.75), Vector2(0.75, 1.0),
		Vector2(-0.75, 1.0), Vector2(-1.0, 0.75), Vector2(-1.0, -0.75), Vector2(-0.75, -1.0),
		Vector2(0.75, -1.0)]
## Metros que una roca se mete en sus vecinas, para que no queden rendijas.
const OVERLAP: float = 0.6
## Metros que las rocas se corren al azar (de lado y hacia adelante o atrás).
const JITTER: float = 0.3
## Alto del canto gastado de arriba de cada roca, en fracciones de su alto, y
## cuánto más chica es su tapa (1 = igual).
const BEVEL: float = 0.18
const TOP_INSET: float = 0.85
## Metros que el hueco detrás de la caída se mete en la roca, y cuánto más
## ancho que la cortina es de cada lado.
const RECESS: float = 1.2
const RECESS_MARGIN: float = 1.5
## Cuánto baja la cima en los extremos del acantilado (0-1 de su alto).
const RIDGE_DROP: float = 0.35
## Rocas sueltas al pie, a los lados de la caída, y su radio mínimo y máximo en metros.
const TALUS_ROCKS: int = 10
## Cornisas: cuánto se meten bajo el piso de arriba y cuánto asoman sobre la
## cara del de abajo (mínimo, máximo), y su alto bajo y sobre el piso, en metros.
const LEDGE_TUCK: float = 0.6
const LEDGE_REACH: Vector2 = Vector2(0.3, 1.3)
const LEDGE_RISE: Vector2 = Vector2(0.7, 0.3)
## Radio de un peñasco de las cornisas (mínimo, máximo), en metros.
const BOULDER_RADIUS: Vector2 = Vector2(0.6, 1.3)
## Metros que los hombros de la garganta quedan detrás de la cara del piso de
## arriba, y que el pie de cada hombro baja dentro de la cima.
const CROWN_SETBACK: float = 1.5
const CROWN_SINK: float = 1.5
## Metros entre la muesca y cada hombro de la garganta.
const GORGE_MARGIN: float = 0.5
## Metros libres entre la roca del manantial y la que cierra la garganta atrás.
const GORGE_BACK: float = 1.2
const TALUS_RADIUS: Vector2 = Vector2(1.2, 2.6)
## Metros bajo el agua del fondo de la poza, y lados de sus anillos.
const BED_DEPTH: float = 0.15
const BED_SIDES: int = 16
## Tramos de cada liana de la cara, su largo mínimo y máximo en metros y
## cuánto se separa de la roca.
const VINE_SEGMENTS: int = 5
const VINE_LENGTH: Vector2 = Vector2(6.0, 16.0)
const VINE_GAP: float = 0.8
# ------------------------------------------------------------------------------------


## Arma el acantilado entero en `mesh`.
static func build(fall: JungleWaterfall, mesh: LowPolyMesh, rng: RandomNumberGenerator) -> void:
	_build_tiers(fall, mesh, rng)
	_build_ledges(fall, mesh, rng)
	_build_lip(fall, mesh, rng)
	_build_crown(fall, mesh, rng)
	_build_talus(fall, mesh, rng)
	_build_rim(fall, mesh, rng)
	_build_bed(fall, mesh)
	_build_plants(fall, mesh, rng)
	_build_vines(fall, mesh, rng)


## X de la cara del piso `tier` (0 = el de abajo), antes del hueco y del azar.
static func front(fall: JungleWaterfall, tier: int) -> float:
	return -float(tier) * fall.tier_step_back


## Altura de la cima del acantilado en `z`: pareja en el centro (la muesca y
## las rocas que la flanquean quedan a la altura entera) y bajando hacia los
## extremos.
static func ridge(fall: JungleWaterfall, z: float) -> float:
	var flat := fall.notch_width * 0.5 + fall.cliff_width / float(fall.blocks_per_tier)
	var out := clampf((absf(z) - flat) / maxf(fall.cliff_width * 0.5 - flat, 0.1), 0.0, 1.0)
	return fall.cliff_height * (1.0 - RIDGE_DROP * out * out)


## De dónde a dónde (z) va el hueco de la muesca en el piso de arriba: las
## celdas cuyo centro cae dentro de notch_width, o notch_width si no hay.
static func notch_span(fall: JungleWaterfall) -> Vector2:
	var cell := fall.cliff_width / float(fall.blocks_per_tier)
	var span := Vector2(-fall.notch_width * 0.5, fall.notch_width * 0.5)
	for slot in fall.blocks_per_tier:
		var from := -fall.cliff_width * 0.5 + cell * float(slot)
		if absf(from + cell * 0.5) < fall.notch_width * 0.5:
			span = Vector2(minf(span.x, from), maxf(span.y, from + cell))
	return span


## Una roca de piso: un prisma con la planta de BLOCK_RING que llena la caja
## (de-hasta en `xs`, `ys` y `zs`), con los puntos corridos al azar, el canto de
## arriba gastado (la tapa es más chica) y musgo encima. Con `closed` también
## se tapa por abajo (la roca del labio asoma en el aire).
static func block(mesh: LowPolyMesh, rng: RandomNumberGenerator, xs: Vector2, ys: Vector2,
		zs: Vector2, stone: Color, moss: Color, closed: bool) -> void:
	var center := Vector2((xs.x + xs.y) * 0.5, (zs.x + zs.y) * 0.5)
	var half := Vector2(absf(xs.y - xs.x) * 0.5, absf(zs.y - zs.x) * 0.5)
	var shoulder_y := ys.y - (ys.y - ys.x) * BEVEL
	var bottom := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var top := PackedVector3Array()
	for corner: Vector2 in BLOCK_RING:
		var edge := center + Vector2(corner.x * half.x, corner.y * half.y) \
				+ Vector2(rng.randf_range(-JITTER, JITTER), rng.randf_range(-JITTER, JITTER))
		var inset := center.lerp(edge, TOP_INSET)
		bottom.append(Vector3(edge.x, ys.x, edge.y))
		shoulder.append(Vector3(edge.x, shoulder_y + rng.randf_range(-0.25, 0.25), edge.y))
		top.append(Vector3(inset.x, ys.y + rng.randf_range(-0.15, 0.15), inset.y))
	var inside := Vector3(center.x, (ys.x + ys.y) * 0.5, center.y)
	mesh.band(bottom, shoulder, stone)
	mesh.band(shoulder, top, stone.lerp(moss, 0.3))
	mesh.cap(top, moss, inside)
	if closed:
		mesh.cap(bottom, stone.darkened(0.2), inside)


# --- partes ------------------------------------------------------------------------

## Los pisos: cada uno, una fila de rocas de lado a lado, corrida hacia atrás
## respecto de la de abajo. La cima baja hacia los extremos; el centro del piso
## de arriba queda para la roca del labio, y detrás de la caída la roca se
## hunde (el hueco mojado).
static func _build_tiers(fall: JungleWaterfall, mesh: LowPolyMesh,
		rng: RandomNumberGenerator) -> void:
	var tall := fall.cliff_height / float(fall.tiers)
	var cell := fall.cliff_width / float(fall.blocks_per_tier)
	for tier in fall.tiers:
		var y0 := float(tier) * tall
		for slot in fall.blocks_per_tier:
			var from := -fall.cliff_width * 0.5 + cell * float(slot)
			var middle := from + cell * 0.5
			var shift := rng.randf_range(-JITTER, JITTER)
			var y1 := minf(y0 + tall * rng.randf_range(1.0, 1.15),
					ridge(fall, middle) + rng.randf_range(0.0, 0.8))
			var wet := absf(middle) < fall.fall_width * 0.5 + RECESS_MARGIN
			var face := front(fall, tier) + rng.randf_range(-0.4, 0.4) - (RECESS if wet else 0.0)
			var in_notch := tier == fall.tiers - 1 and absf(middle) < fall.notch_width * 0.5
			if y1 - y0 < 0.8 or in_notch:
				continue
			var bottom := y0 - OVERLAP * 0.5
			if tier == 0:
				bottom = minf(-1.0, fall.ground_at(Vector3(face, 0.0, middle)) - 0.8)
			block(mesh, rng, Vector2(-fall.cliff_depth, face), Vector2(bottom, y1),
					Vector2(from - OVERLAP * 0.5 + shift, from + cell + OVERLAP * 0.5 + shift),
					fall.wet_stone_color if wet else fall.stone_color, fall.moss_color, false)


## La roca del labio: llena la muesca de lo alto, más baja que sus vecinas (el
## arroyo corre encima) y asoma sobre la cara para que el agua caiga lejos de
## la roca. Al fondo, la roca de donde nace el arroyo.
static func _build_lip(fall: JungleWaterfall, mesh: LowPolyMesh,
		rng: RandomNumberGenerator) -> void:
	var lip := fall.lip_point()
	var y0 := fall.cliff_height / float(fall.tiers) * float(fall.tiers - 1) - OVERLAP
	var gap := notch_span(fall)
	block(mesh, rng, Vector2(-fall.cliff_depth, lip.x + 0.25),
			Vector2(y0, maxf(lip.y - 0.1, y0 + 0.5)), Vector2(gap.x - OVERLAP, gap.y + OVERLAP),
			fall.wet_stone_color, fall.moss_color, true)
	var spring := lip + Vector3(-fall.stream_length - 0.4, 0.2, 0.0)
	JungleParts.rock(mesh, rng, spring, Vector3(2.2, 1.6, fall.fall_width * 0.55),
			fall.stone_color, fall.moss_color, 0.1, 8, 4, 0.2)


## Las cornisas: losas de roca con musgo encima que asoman sobre la cara del
## piso de abajo, lejos del agua; y peñascos sueltos sobre ellas.
static func _build_ledges(fall: JungleWaterfall, mesh: LowPolyMesh,
		rng: RandomNumberGenerator) -> void:
	var tall := fall.cliff_height / float(fall.tiers)
	var cell := fall.cliff_width / float(fall.blocks_per_tier)
	var dry := fall.fall_width * 0.5 + RECESS_MARGIN
	for tier in range(1, fall.tiers):
		var y := float(tier) * tall
		for slot in fall.blocks_per_tier:
			var from := -fall.cliff_width * 0.5 + cell * float(slot)
			var middle := from + cell * 0.5
			var chance := rng.randf()
			var trim := Vector2(rng.randf_range(0.5, 1.2), rng.randf_range(0.5, 1.2))
			var reach := rng.randf_range(LEDGE_REACH.x, LEDGE_REACH.y)
			if chance >= fall.ledge_chance or absf(middle) < dry + cell * 0.5 \
					or y > ridge(fall, middle) - 1.0:
				continue
			block(mesh, rng, Vector2(front(fall, tier) - LEDGE_TUCK, front(fall, tier - 1) + reach),
					Vector2(y - LEDGE_RISE.x, y + LEDGE_RISE.y),
					Vector2(from + trim.x, from + cell - trim.y), fall.stone_color, fall.moss_color,
					true)
	for _boulder in fall.ledge_boulders:
		var tier := rng.randi_range(1, fall.tiers - 1)
		var z := rng.randf_range(dry + 1.0, fall.cliff_width * 0.5 - 1.5) \
				* (-1.0 if rng.randf() < 0.5 else 1.0)
		var radius := rng.randf_range(BOULDER_RADIUS.x, BOULDER_RADIUS.y)
		var y := float(tier) * tall
		if y > ridge(fall, z) - 1.0:
			continue
		var at := Vector3(front(fall, tier) + 0.5, y + radius * 0.35, z)
		JungleParts.rock(mesh, rng, at, Vector3(radius, radius * 0.7, radius * 0.9),
				fall.stone_color, fall.moss_color, 0.1, 7, 4, 0.2)


## La garganta de lo alto, de donde viene el arroyo: un hombro de roca a cada
## lado de la muesca, más alto que la cima y corrido atrás de la cara, con un
## pico encima; y otra roca que cierra la garganta detrás del manantial.
static func _build_crown(fall: JungleWaterfall, mesh: LowPolyMesh,
		rng: RandomNumberGenerator) -> void:
	if fall.crown_rise <= 0.0 or fall.crown_width <= 0.0:
		return
	var gap := notch_span(fall)
	var face := front(fall, fall.tiers - 1) - CROWN_SETBACK
	var back := -fall.cliff_depth
	for side: float in [-1.0, 1.0]:
		var near := (gap.y if side > 0.0 else -gap.x) + GORGE_MARGIN
		var zs := Vector2(near, near + fall.crown_width) * side
		var base := ridge(fall, (zs.x + zs.y) * 0.5) - CROWN_SINK
		var peak := fall.cliff_height + fall.crown_rise * rng.randf_range(0.8, 1.0)
		block(mesh, rng, Vector2(back, face), Vector2(base, lerpf(base, peak, 0.7)), zs,
				fall.stone_color, fall.moss_color, false)
		var crest := Vector2(lerpf(zs.x, zs.y, 0.2), lerpf(zs.x, zs.y, 0.85))
		block(mesh, rng, Vector2(back + 1.0, face - rng.randf_range(1.0, 2.5)),
				Vector2(lerpf(base, peak, 0.6), peak), crest, fall.stone_color, fall.moss_color,
				false)
	var spring := fall.lip_point().x - fall.stream_length - GORGE_BACK
	if spring - back > 0.5:
		block(mesh, rng, Vector2(back, spring), Vector2(fall.cliff_height - CROWN_SINK,
				fall.cliff_height + fall.crown_rise * 0.7), Vector2(gap.x - 1.0, gap.y + 1.0),
				fall.wet_stone_color, fall.moss_color, false)


## Rocas sueltas al pie del acantilado, a los lados de la caída.
static func _build_talus(fall: JungleWaterfall, mesh: LowPolyMesh,
		rng: RandomNumberGenerator) -> void:
	var half := fall.cliff_width * 0.5
	for index in TALUS_ROCKS:
		var side := -1.0 if index % 2 == 0 else 1.0
		var z := side * rng.randf_range(fall.fall_width * 0.5 + 2.0, half - 1.0)
		var radius := rng.randf_range(TALUS_RADIUS.x, TALUS_RADIUS.y)
		var at := Vector3(rng.randf_range(-0.5, 2.0), 0.0, z)
		JungleParts.rock(mesh, rng, at + Vector3.UP * (fall.ground_at(at) + radius * 0.3),
				Vector3(radius, radius * 0.75, radius * 0.9), fall.stone_color, fall.moss_color,
				0.2, 7, 4, 0.2)


## El borde de la poza: rocas mojadas en círculo que van del suelo hasta
## rim_rise metros sobre el agua, con musgo arriba; tapan la orilla del disco
## de agua.
static func _build_rim(fall: JungleWaterfall, mesh: LowPolyMesh,
		rng: RandomNumberGenerator) -> void:
	var level := fall.water_level()
	for index in fall.rim_rocks:
		var angle := TAU * (float(index) + rng.randf_range(-0.3, 0.3)) / float(fall.rim_rocks)
		var radius := rng.randf_range(fall.rim_rock_min, fall.rim_rock_max)
		# Hacia +X el borde queda abierto: por ahí sale el arroyo.
		var outlet := (fall.brook_width * 0.5 + 0.45 + radius) / maxf(fall.pool_radius, 0.1)
		if absf(wrapf(angle, -PI, PI)) < outlet:
			continue
		var at := fall.pool_center + Vector3(cos(angle), 0.0, sin(angle)) \
				* (fall.pool_radius + radius * 0.35)
		var top := level + fall.rim_rise * rng.randf_range(0.6, 1.3)
		var bottom := minf(fall.ground_at(at), level) - 0.4
		var half_tall := maxf((top - bottom) * 0.5, radius * 0.4)
		JungleParts.rock(mesh, rng, Vector3(at.x, top - half_tall, at.z),
				Vector3(radius, half_tall, radius * rng.randf_range(0.7, 1.0)),
				fall.wet_stone_color, fall.moss_color, 0.4, 7, 4, 0.2)


## El fondo de la poza, que se ve oscuro a través del agua: más hondo en el
## centro y más claro hacia la orilla.
static func _build_bed(fall: JungleWaterfall, mesh: LowPolyMesh) -> void:
	var center := Vector3(fall.pool_center.x, fall.water_level() - BED_DEPTH, fall.pool_center.z)
	var below := center + Vector3.DOWN
	var inner := mesh.ring(center, fall.pool_radius * 0.6, BED_SIDES)
	var outer := mesh.ring(center, fall.pool_radius * 1.02, BED_SIDES)
	var shore := fall.pool_bed_color.lerp(fall.wet_stone_color, 0.5)
	for index in BED_SIDES:
		var next := (index + 1) % BED_SIDES
		mesh.triangle(center, inner[index], inner[next], fall.pool_bed_color, below)
		mesh.plate(inner[index], outer[index], outer[next], inner[next], shore, below)


## Helechos y matas en las cornisas y en la cima, lejos del agua. Cada pie
## queda apenas metido en la roca: ninguno flota.
static func _build_plants(fall: JungleWaterfall, mesh: LowPolyMesh,
		rng: RandomNumberGenerator) -> void:
	var tall := fall.cliff_height / float(fall.tiers)
	var half := fall.cliff_width * 0.5
	var gap := notch_span(fall)
	for _plant in fall.ledge_plants:
		var z := rng.randf_range(-half + 1.5, half - 1.5)
		var level := rng.randi_range(1, fall.tiers)
		var x := front(fall, level) - 0.2
		if level == fall.tiers:
			x = rng.randf_range(-fall.cliff_depth + 2.0, front(fall, fall.tiers - 1) - 2.0)
		# Bajo la cima medio metro: la roca de más arriba puede quedar un poco más baja.
		var foot := Vector3(x, minf(float(level) * tall - 0.1, ridge(fall, z) - 0.5), z)
		var reach := rng.randf_range(0.9, 1.6)
		var tone := fall.leaf_color.lerp(fall.moss_color, rng.randf())
		var bush := rng.randf() < 0.4
		if (z > gap.x - 1.0 and z < gap.y + 1.0) \
				or absf(z) < fall.fall_width * 0.5 + RECESS_MARGIN:
			continue
		if bush:
			mesh.blob(foot + Vector3.UP * reach * 0.3, Vector3(reach, reach * 0.6, reach) * 0.7,
					tone, 6, 4, 0.2)
			continue
		var fronds := rng.randi_range(5, 7)
		var turn := rng.randf() * TAU
		for index in fronds:
			var angle := turn + TAU * float(index) / float(fronds)
			JungleParts.frond(mesh, foot, Vector3(cos(angle), 0.0, sin(angle)), reach,
					reach * 0.36, reach * 0.35, tone)


## Lianas que cuelgan por la cara desde la cima: bajan siguiendo las cornisas,
## un poco separadas de la roca y lejos del agua.
static func _build_vines(fall: JungleWaterfall, mesh: LowPolyMesh,
		rng: RandomNumberGenerator) -> void:
	var tall := fall.cliff_height / float(fall.tiers)
	var half := fall.cliff_width * 0.5
	for _vine in fall.cliff_vines:
		var z := rng.randf_range(-half + 2.0, half - 2.0)
		var top := ridge(fall, z) - 0.3
		var drop := minf(rng.randf_range(VINE_LENGTH.x, VINE_LENGTH.y), top - 1.5)
		if drop < 2.0 or absf(z) < fall.notch_width * 0.5 + 1.0:
			continue
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for step in VINE_SEGMENTS + 1:
			var y := top - drop * float(step) / float(VINE_SEGMENTS)
			var tier := clampi(int(y / tall), 0, fall.tiers - 1)
			path.append(Vector3(front(fall, tier) + VINE_GAP, y, z + rng.randf_range(-0.3, 0.3)))
			radii.append(0.08)
		JungleParts.tube(mesh, rng, path, radii, 4, fall.vine_color)
		for step in range(1, path.size()):
			if rng.randf() < 0.6:
				var hang := Vector3(0.6, -0.6, rng.randf_range(-0.6, 0.6)).normalized()
				JungleParts.leaf(mesh, path[step], path[step] + hang * 0.6,
						Vector3(1.0, 0.6, 0.0), 0.3, fall.leaf_color)
