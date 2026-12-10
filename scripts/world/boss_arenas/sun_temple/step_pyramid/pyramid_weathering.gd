class_name PyramidWeathering
extends RefCounted
## El desgaste de una StepPyramid: grietas que bajan por los sillares, lianas
## que cuelgan de las cornisas (con una mata de musgo arriba), manchas de
## musgo en las terrazas, las cornisas y la plataforma, y bloques y losas del
## friso caídos alrededor de la base. Lo crea StepPyramid con .new(); cuántos
## de cada uno y sus colores son exports de ella, que esta clase lee de la
## pirámide que recibe.

## Tramos de cada grieta y de cada liana.
const CRACK_SEGMENTS: int = 3
const VINE_SEGMENTS: int = 3
## Radio máximo de una mancha de musgo de terraza, en metros.
const MOSS_SIZE: float = 1.1
## Radio máximo de la mata de musgo donde nace una liana, en metros.
const TUFT_SIZE: float = 0.3
## Radio máximo de una mancha de musgo sobre una cornisa, en metros.
const CORNICE_MOSS_SIZE: float = 0.55
## Losa del friso caída: largo, alto y grueso, en metros.
const RELIEF_SLAB := Vector3(2.4, 1.25, 0.55)
## Metros libres a cada lado de la escalera (cabezas de serpiente incluidas)
## donde no cae nada al pie del frente.
const STAIR_FOOT_MARGIN: float = 4.0

var _pyramid: StepPyramid
var _mesh: LowPolyMesh
var _rng: RandomNumberGenerator


## `pyramid` da las medidas, las cantidades y los colores; `mesh` recibe las
## caras; `rng` es el generador de la pirámide.
func _init(pyramid: StepPyramid, mesh: LowPolyMesh, rng: RandomNumberGenerator) -> void:
	_pyramid = pyramid
	_mesh = mesh
	_rng = rng


func build() -> void:
	for _crack in _pyramid.cracks:
		_add_crack()
	for _vine in _pyramid.vines:
		_add_vine()
	_add_moss()
	_add_cornice_moss()
	for _block in _pyramid.fallen_blocks:
		_add_rubble()
	for _slab in _pyramid.fallen_reliefs:
		_add_fallen_relief()


## Una cara al azar de un cuerpo al azar.
func _random_face() -> Vector3:
	return StepPyramid.FACES[_rng.randi() % StepPyramid.FACES.size()]


## Una grieta que baja zigzagueando por los sillares de una cara, desde debajo
## del friso. Va apenas por delante del sillar que más sobresale.
func _add_crack() -> void:
	var p := _pyramid
	var tier := _rng.randi() % p.tiers()
	var normal := _random_face()
	var spans := p.face_spans(normal, p.tier_half(tier) - 1.0)
	var low := p.tier_height * float(tier)
	var high := p.tier_height * float(tier + 1) - p.cornice_height - p.frieze_height
	if spans.is_empty() or high - low < 0.8:
		return
	var span := spans[_rng.randi() % spans.size()]
	var along := Vector3.UP.cross(normal)
	var plane := normal * (p.tier_half(tier) + StepPyramid.BLOCK_PROUD_MAX + 0.015)
	var offset := _rng.randf_range(span.x, span.y)
	var y := _rng.randf_range(high - 0.4, high - 0.05)
	var drop := _rng.randf_range(1.0, minf(2.6, high - low)) / float(CRACK_SEGMENTS)
	var points := PackedVector3Array([plane + along * offset + Vector3.UP * y])
	for _segment in CRACK_SEGMENTS:
		offset = clampf(offset + _rng.randf_range(-0.45, 0.45), span.x, span.y)
		y -= drop
		points.append(plane + along * offset + Vector3.UP * y)
	TempleCarving.strip(_mesh, points, normal, _rng.randf_range(0.14, 0.22), 0.05, p.crack_color)


## Una liana que cuelga del borde de una cornisa: baja por su frente, se mete
## un poco bajo ella y cuelga por delante del friso y los sillares. Arriba, una
## mata de musgo sobre la cornisa.
func _add_vine() -> void:
	var p := _pyramid
	var tier := _rng.randi() % p.tiers()
	var normal := _random_face()
	var half := p.tier_half(tier)
	var spans := p.face_spans(normal, half - 0.6)
	if spans.is_empty():
		return
	var span := spans[_rng.randi() % spans.size()]
	var along := Vector3.UP.cross(normal)
	var start := _rng.randf_range(span.x, span.y)
	var top := p.tier_height * float(tier + 1) + StepPyramid.CORNICE_LIP
	var under := top - StepPyramid.CORNICE_LIP - p.cornice_height - 0.03
	var lip := normal * (half + p.cornice_depth + 0.025) + along * start
	var points := PackedVector3Array([lip + Vector3.UP * (top + 0.01), lip + Vector3.UP * under])
	# Por delante de los relieves del friso, que son lo que más sobresale bajo la cornisa.
	var hang := normal * (half + maxf(p.cornice_depth - 0.02, StepPyramid.RELIEF_DEPTH * 1.5))
	var length := _rng.randf_range(1.0, maxf(p.tier_height * 0.9 - p.cornice_height, 1.1))
	var offset := start
	for index in VINE_SEGMENTS:
		offset += _rng.randf_range(-0.25, 0.25)
		var y := under - length * float(index + 1) / float(VINE_SEGMENTS)
		points.append(hang + along * offset + Vector3.UP * y)
	var width := _rng.randf_range(0.3, 0.55)
	TempleCarving.strip(_mesh, points, normal, width, width * 0.45,
			p.vine_color.lerp(p.moss_color, _rng.randf() * 0.4))
	var tuft := normal * (half + 0.05) + along * start + Vector3.UP * top
	ShrineKit.moss(_mesh, PackedVector3Array([tuft]), TUFT_SIZE, p.moss_color, _rng)


## Manchas de musgo en las terrazas, contra el pie del cuerpo de arriba, y en
## la plataforma, lejos del pedestal. Cada una a una altura apenas distinta:
## dos que se pisan no titilan.
func _add_moss() -> void:
	var p := _pyramid
	var last := p.tiers() - 1
	var spots := PackedVector3Array()
	for _patch in p.moss_patches:
		var tier := _rng.randi() % p.tiers()
		var y := p.tier_height * float(tier + 1) + _rng.randf_range(0.0, 0.015)
		if tier == last:
			var reach := p.tier_half(tier) - 0.8
			var platform := Vector3(_rng.randf_range(-reach, reach), y, _rng.randf_range(-reach, reach))
			var on_canal := absf(platform.x) < p.curb_reach() + MOSS_SIZE and platform.z > 0.0
			if maxf(absf(platform.x), absf(platform.z)) > p.pedestal_size * 0.5 + 0.6 \
					and not on_canal:
				spots.append(platform)
			continue
		var normal := _random_face()
		var inner := p.tier_half(tier + 1)
		var offset := _rng.randf_range(-inner, inner)
		if normal.is_equal_approx(Vector3.BACK) and absf(offset) < p.stair_clear() + 1.3:
			continue
		var terrace := normal * (inner + _rng.randf_range(0.1, 1.2)) + Vector3.UP.cross(normal) * offset
		terrace.y = y
		spots.append(terrace)
	ShrineKit.moss(_mesh, spots, MOSS_SIZE, p.moss_color, _rng)


## Un bloque caído en el suelo alrededor de la base, fuera del pie de la escalera.
func _add_rubble() -> void:
	var p := _pyramid
	var normal := _random_face()
	var half := p.tier_half(0)
	var offset := _rng.randf_range(-half, half)
	if normal.is_equal_approx(Vector3.BACK) and absf(offset) < p.stair_clear() + 1.5:
		return
	var at := normal * (half + _rng.randf_range(0.6, 3.2)) + Vector3.UP.cross(normal) * offset
	var size := Vector3(_rng.randf_range(0.7, 1.6), _rng.randf_range(0.45, 0.8),
			_rng.randf_range(0.5, 0.9))
	at.y = p.ground_y(at) + size.y * 0.25
	var turn := Basis(Vector3.UP, _rng.randf() * TAU) \
			* Basis(Vector3.FORWARD, _rng.randf_range(-0.35, 0.35))
	_mesh.block(Transform3D(turn, at), size, p.stone_color.darkened(_rng.randf_range(0.05, 0.2)))


## Manchas de musgo sobre el pretil de las cornisas, fuera de la escalera.
func _add_cornice_moss() -> void:
	var p := _pyramid
	var spots := PackedVector3Array()
	for _patch in p.cornice_moss:
		var tier := _rng.randi() % p.tiers()
		var normal := _random_face()
		var half := p.tier_half(tier)
		var spans := p.face_spans(normal, half)
		if spans.is_empty():
			continue
		var span := spans[_rng.randi() % spans.size()]
		var spot := normal * (half + p.cornice_depth * 0.4) \
				+ Vector3.UP.cross(normal) * _rng.randf_range(span.x, span.y)
		spot.y = p.tier_height * float(tier + 1) + StepPyramid.CORNICE_LIP + _rng.randf_range(0.0, 0.01)
		spots.append(spot)
	ShrineKit.moss(_mesh, spots, CORNICE_MOSS_SIZE, p.moss_color, _rng)


## Una losa del friso caída al pie de la base, tendida y apenas ladeada, con
## su sol tallado mirando al cielo. Al frente no cae junto a la escalera.
func _add_fallen_relief() -> void:
	var p := _pyramid
	var normal := _random_face()
	var half := p.tier_half(0)
	var offset := _rng.randf_range(-half + 1.5, half - 1.5)
	if normal.is_equal_approx(Vector3.BACK) and absf(offset) < p.stair_clear() + STAIR_FOOT_MARGIN:
		return
	var along := Vector3.UP.cross(normal)
	var at := normal * (half + _rng.randf_range(1.6, 3.4)) + along * offset
	at.y = p.ground_y(at) + RELIEF_SLAB.z * 0.3
	# Cayó hacia afuera de espaldas: su alto apunta lejos de la pirámide y su
	# cara tallada (el -Z de la losa) mira al cielo.
	var spin := Basis(Vector3.UP, _rng.randf_range(-0.5, 0.5))
	var face := spin * Basis(along, normal, Vector3.DOWN) \
			* Basis(Vector3.RIGHT, _rng.randf_range(-0.12, 0.12))
	_mesh.block(Transform3D(face, at), RELIEF_SLAB,
			p.stone_color.darkened(_rng.randf_range(0.05, 0.15)))
	var up := -face.z
	TempleCarving.sun_disc(_mesh, at + up * (RELIEF_SLAB.z * 0.5 - 0.02), up, face.y,
			RELIEF_SLAB.y * 0.3, StepPyramid.RELIEF_DEPTH, p.carving_color, p.gold_color,
			p.ember_color)
