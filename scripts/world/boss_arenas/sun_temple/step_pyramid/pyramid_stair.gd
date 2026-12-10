class_name PyramidStair
extends RefCounted
## Arma la escalera de una StepPyramid: los peldaños desde el suelo hasta la
## plataforma de arriba (a cada lado de la acequia, una o dos piedras por
## peldaño, alguna gastada o con musgo), las dos balaustradas inclinadas con
## su franja rojo fuego, una cabeza de serpiente emplumada al pie de cada una
## y un poste arriba. La acequia, sus bordillos y sus pilas los arma
## lava_stair.gd. Lo crea StepPyramid con .new(); los valores que se ajustan
## son exports de ella, que esta clase lee de la pirámide que recibe. Nada de
## esto choca.

## Metros que el primer peldaño baja bajo el suelo.
const FIRST_STEP_SINK: float = 0.4
## Probabilidad de que una piedra de peldaño esté gastada y hundida (0-1).
const WORN_CHANCE: float = 0.07
## Probabilidad de que la piedra de un lado de un peldaño sean dos (0-1).
const SPLIT_CHANCE: float = 0.5
## Probabilidad de que una huella tenga una franja de musgo en su rincón (0-1).
const STEP_MOSS_CHANCE: float = 0.25
## Largo mínimo y máximo de esa franja, en metros.
const STEP_MOSS_LENGTH := Vector2(0.6, 1.6)
## Escamas de oro a lo largo de la franja de cada balaustrada (el cuerpo de la serpiente).
const SCALES: int = 12
## Largo y ancho de cada escama, en metros.
const SCALE_SIZE := Vector2(0.8, 0.36)
const LavaStair := preload("res://scripts/world/boss_arenas/sun_temple/step_pyramid/lava_stair.gd")
const SerpentHead := preload("res://scripts/world/boss_arenas/sun_temple/step_pyramid/serpent_head.gd")

var _pyramid: StepPyramid
var _mesh: LowPolyMesh
var _rng: RandomNumberGenerator


## `pyramid` da las medidas y los colores; `mesh` recibe las caras; `rng` es el
## generador de la pirámide, así la misma semilla da la misma escalera.
func _init(pyramid: StepPyramid, mesh: LowPolyMesh, rng: RandomNumberGenerator) -> void:
	_pyramid = pyramid
	_mesh = mesh
	_rng = rng


func build() -> void:
	_build_steps()
	for side: float in [-1.0, 1.0]:
		_build_balustrade(side)
		_build_posts(side)
	LavaStair.new(_pyramid, _mesh).build()


## Los peldaños: a cada lado de la acequia, una losa de un peldaño de alto que
## va de su punta hasta la cara del cuerpo que tiene detrás (así no queda hueco
## debajo). Los primeros se cortan donde empieza la pila del pie.
func _build_steps() -> void:
	var p := _pyramid
	var rise := p.stair_rise()
	var steps := roundi(p.platform_y() / rise)
	var inner := p.curb_reach()
	var outer := p.stair_width * 0.5
	var basin_half := p.basin_size * 0.5
	for step in steps:
		var low := -FIRST_STEP_SINK if step == 0 else rise * float(step)
		var high := rise * float(step + 1)
		var front := p.nose_z(rise * float(step))
		var tier := clampi(int(rise * (float(step) + 0.5) / p.tier_height), 0, p.tiers() - 1)
		var back := p.tier_half(tier)
		for side: float in [-1.0, 1.0]:
			if front > p.basin_back() and basin_half > inner and basin_half < outer:
				_lay_tread(side, Vector2(inner, basin_half), low, high, p.basin_back(), back, false)
				_lay_tread(side, Vector2(basin_half, outer), low, high, front, back, true)
			elif _rng.randf() < SPLIT_CHANCE:
				var split := lerpf(inner, outer, _rng.randf_range(0.35, 0.65))
				_lay_tread(side, Vector2(inner, split), low, high, front, back, false, false)
				_lay_tread(side, Vector2(split, outer), low, high, front, back, false, false)
			else:
				_lay_tread(side, Vector2(inner, outer), low, high, front, back, false)


## La piedra de un peldaño del lado `side`, de `across.x` a `across.y` metros
## del eje. Solo se ven su contrahuella y su huella: el bordillo, la
## balaustrada y el peldaño de arriba tapan lo demás. Con `whole` (o gastada y
## hundida) se dibuja la losa entera. Una piedra con vecina en el mismo peldaño
## no se gasta (`can_wear` en false): dejaría ver el hueco de la vecina.
func _lay_tread(side: float, across: Vector2, low: float, high: float, front: float,
		back: float, whole: bool, can_wear: bool = true) -> void:
	var p := _pyramid
	var color := p.terrace_color.lerp(p.stone_color, _rng.randf_range(0.0, 0.4))
	if can_wear and _rng.randf() < WORN_CHANCE:
		high -= (high - maxf(low, 0.0)) * 0.3
		color = color.darkened(0.12)
		whole = true
	elif _rng.randf() < p.mossy_block_chance * 0.6:
		color = color.lerp(p.moss_color, 0.35)
	var x0 := side * across.x
	var x1 := side * across.y
	if not whole and _rng.randf() < STEP_MOSS_CHANCE:
		_add_step_moss(Vector2(x0, x1), high)
	if whole:
		_mesh.block(Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, (low + high) * 0.5,
				(front + back) * 0.5)), Vector3(absf(x1 - x0), high - low, front - back), color)
		return
	var inside := Vector3((x0 + x1) * 0.5, (low + high) * 0.5, (front + back) * 0.5)
	_mesh.plate(Vector3(x0, low, front), Vector3(x1, low, front), Vector3(x1, high, front),
			Vector3(x0, high, front), color, inside)
	_mesh.plate(Vector3(x0, high, front), Vector3(x1, high, front), Vector3(x1, high, back),
			Vector3(x0, high, back), color, inside)


## Una balaustrada: una losa inclinada que acompaña a los peldaños y sube
## `balustrade_height` sobre ellos, con el canto de abajo metido dentro de los
## cuerpos (así no deja ver el costado dentado de la escalera) y una franja
## rojo fuego en la cara de afuera.
func _build_balustrade(side: float) -> void:
	var p := _pyramid
	var top := p.platform_y()
	var drop := p.tier_height + p.stair_slope() * (p.stair_lead + StepPyramid.BLOCK_EMBED) + 0.3
	var foot_z := p.nose_z(0.0)
	var top_z := p.nose_z(top)
	var corners := PackedVector3Array()
	for x: float in [side * p.stair_width * 0.5, side * (p.stair_width * 0.5 + p.balustrade_width)]:
		corners.append(Vector3(x, -drop, foot_z))
		corners.append(Vector3(x, p.balustrade_height, foot_z))
		corners.append(Vector3(x, top + p.balustrade_height, top_z))
		corners.append(Vector3(x, top - drop, top_z))
	var inside := Vector3.ZERO
	for corner: Vector3 in corners:
		inside += corner / float(corners.size())
	# 0-3: la cara de adentro (pie abajo, pie arriba, cima arriba, cima abajo); 4-7: la de afuera.
	# La cara de abajo no se dibuja: queda dentro de los cuerpos y bajo el suelo.
	_mesh.plate(corners[0], corners[1], corners[2], corners[3], p.stone_color, inside)
	_mesh.plate(corners[4], corners[5], corners[6], corners[7], p.stone_color, inside)
	_mesh.plate(corners[1], corners[2], corners[6], corners[5], p.carving_color, inside)
	_mesh.plate(corners[0], corners[1], corners[5], corners[4], p.carving_color, inside)
	_mesh.plate(corners[3], corners[2], corners[6], corners[7], p.carving_color, inside)
	var stripe := PackedVector3Array([corners[5] + Vector3.DOWN * 0.12,
			corners[6] + Vector3.DOWN * 0.12, corners[6] + Vector3.DOWN * 0.34,
			corners[5] + Vector3.DOWN * 0.34])
	TempleCarving.prism(_mesh, stripe, Vector3(side, 0.0, 0.0), 0.06, p.ember_color)
	_build_scales(side, corners[5] + Vector3.DOWN * 0.23, corners[6] + Vector3.DOWN * 0.23)


## Escamas de oro en rombo sobre la franja de la balaustrada del lado `side`,
## de `foot` a `top`: el cuerpo de la serpiente cuya cabeza está al pie. La
## primera queda pasada la cresta de la cabeza.
func _build_scales(side: float, foot: Vector3, top: Vector3) -> void:
	var p := _pyramid
	var normal := Vector3(side, 0.0, 0.0)
	var along := (top - foot).normalized()
	var across := normal.cross(along).normalized()
	_mesh.role = TempleKit.ROLE_GOLD
	for index in SCALES:
		var at := foot.lerp(top, lerpf(0.12, 0.96, float(index) / float(SCALES - 1))) \
				+ normal * 0.04
		TempleCarving.prism(_mesh, PackedVector3Array([at + along * SCALE_SIZE.x * 0.5,
				at + across * SCALE_SIZE.y * 0.5, at - along * SCALE_SIZE.x * 0.5,
				at - across * SCALE_SIZE.y * 0.5]), normal, 0.08, p.gold_color)
	_mesh.role = TempleKit.ROLE_PLAIN


## Una franja de musgo en el rincón de la huella a la altura `high`, contra la
## contrahuella del peldaño de arriba, entre `span.x` y `span.y` (en X).
func _add_step_moss(span: Vector2, high: float) -> void:
	var p := _pyramid
	var riser := p.nose_z(high)
	var depth := minf(p.tier_inset * p.stair_rise() / p.tier_height * 0.7, 0.3)
	var length := minf(_rng.randf_range(STEP_MOSS_LENGTH.x, STEP_MOSS_LENGTH.y),
			absf(span.y - span.x))
	var start := _rng.randf_range(minf(span.x, span.y), maxf(span.x, span.y) - length)
	var y := high + 0.015
	_mesh.plate(Vector3(start, y, riser), Vector3(start + length, y, riser),
			Vector3(start + length, y, riser + depth), Vector3(start, y, riser + depth),
			p.moss_color.lerp(p.moss_color.darkened(0.2), _rng.randf()), Vector3(start, y - 1.0, riser))


## Lo que remata una balaustrada: al pie, la cabeza de serpiente emplumada
## en que termina (la nuca, a la altura del fondo de la pila); arriba, un
## poste al borde de la plataforma.
func _build_posts(side: float) -> void:
	var p := _pyramid
	var x := side * (p.stair_width + p.balustrade_width) * 0.5
	SerpentHead.new(_mesh, Vector3(x, 0.0, p.basin_back()), p.serpent_head_length,
			p.carving_color, p.joint_color, p.gold_color, p.ember_color).build()
	var top := p.platform_y()
	_mesh.block(Transform3D(Basis.IDENTITY, Vector3(x, top + 0.45, p.nose_z(top) - 0.55)),
			Vector3(p.balustrade_width + 0.3, 1.1, 1.2), p.stone_color)
