class_name PyramidStair
extends RefCounted
## Arma la escalera de una StepPyramid: los peldaños desde el suelo hasta la
## plataforma de arriba (dos piedras por peldaño, alguna gastada o con musgo),
## las dos balaustradas inclinadas con su franja rojo fuego y los postes del
## pie (con un sol tallado al frente) y de arriba. Lo crea StepPyramid con
## .new(); los valores que se ajustan son exports de ella, que esta clase lee
## de la pirámide que recibe. Nada de esto choca.

## Metros que el primer peldaño baja bajo el suelo.
const FIRST_STEP_SINK: float = 0.4
## Probabilidad de que una piedra de peldaño esté gastada y hundida (0-1).
const WORN_CHANCE: float = 0.07
## Poste del pie de cada balaustrada: ancho extra sobre la balaustrada, alto y fondo, en metros.
const FOOT_POST := Vector3(0.4, 2.0, 1.5)
## Metros que el poste del pie baja bajo el suelo.
const FOOT_POST_SINK: float = 0.6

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


## Los peldaños: cada uno es una losa de un peldaño de alto que va de su punta
## hasta la cara del cuerpo que tiene detrás, así no queda hueco debajo.
func _build_steps() -> void:
	var p := _pyramid
	var top := p.platform_y()
	var steps := maxi(roundi(top / p.step_rise), 1)
	var rise := top / float(steps)
	var half_width := p.stair_width * 0.5
	for step in steps:
		var low := -FIRST_STEP_SINK if step == 0 else rise * float(step)
		var high := rise * float(step + 1)
		var front := p.nose_z(rise * float(step))
		var tier := clampi(int(rise * (float(step) + 0.5) / p.tier_height), 0, p.tiers() - 1)
		var back := p.tier_half(tier)
		var split := _rng.randf_range(-half_width, half_width) * 0.3
		for piece: Vector2 in [Vector2(-half_width, split), Vector2(split, half_width)]:
			var sunk := 0.0
			var color := p.terrace_color.lerp(p.stone_color, _rng.randf_range(0.0, 0.4))
			if _rng.randf() < WORN_CHANCE:
				sunk = rise * 0.3
				color = color.darkened(0.12)
			elif _rng.randf() < p.mossy_block_chance * 0.6:
				color = color.lerp(p.moss_color, 0.35)
			var size := Vector3(piece.y - piece.x, high - sunk - low, front - back)
			var center := Vector3((piece.x + piece.y) * 0.5, low + size.y * 0.5, (front + back) * 0.5)
			_mesh.block(Transform3D(Basis.IDENTITY, center), size, color)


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


## Los postes de una balaustrada: uno grande al pie, con un sol tallado al
## frente y una tapa, y otro más bajo al borde de la plataforma.
func _build_posts(side: float) -> void:
	var p := _pyramid
	var x := side * (p.stair_width + p.balustrade_width) * 0.5
	var foot_z := p.nose_z(0.0) - 0.15
	var size := Vector3(p.balustrade_width + FOOT_POST.x, FOOT_POST.y, FOOT_POST.z)
	var post_top := size.y - FOOT_POST_SINK
	_mesh.block(Transform3D(Basis.IDENTITY, Vector3(x, post_top - size.y * 0.5, foot_z)), size,
			p.stone_color)
	_mesh.block(Transform3D(Basis.IDENTITY, Vector3(x, post_top + 0.06, foot_z)),
			Vector3(size.x + 0.2, 0.24, size.z + 0.2), p.carving_color)
	TempleCarving.sun_disc(_mesh, Vector3(x, post_top * 0.5, foot_z + size.z * 0.5 - 0.02),
			Vector3.BACK, Vector3.UP, 0.38, 0.12, p.carving_color, p.gold_color, p.ember_color)
	var top := p.platform_y()
	_mesh.block(Transform3D(Basis.IDENTITY, Vector3(x, top + 0.45, p.nose_z(top) - 0.55)),
			Vector3(p.balustrade_width + 0.3, 1.1, 1.2), p.stone_color)
