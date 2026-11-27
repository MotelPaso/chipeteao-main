class_name RuinStelae
extends RefCounted
## Las estelas y estatuas rotas del cerco de un TempleRuins: estelas talladas
## con un sol que mira a la plaza (algunas partidas, con el pedazo de arriba
## tirado al lado) y pedestales con lo que queda de un fénix de piedra, las
## garras de oro y las patas quebradas, con una pluma caída al lado. Van sobre
## el escalón de adentro del muro o, si caen en un derrumbe, en el suelo.
## Lo crea TempleRuins con .new(); cuántas, su alto y sus colores son exports
## de él, que esta clase lee de las ruinas que recibe.

## Medio ancho (de costado) y medio fondo de una estela, abajo y en la punta
## de una entera, en metros.
const STELA_BOTTOM := Vector2(0.7, 0.3)
const STELA_TOP := Vector2(0.6, 0.26)
## Alto del zócalo de una estela, en metros.
const STELA_BASE: float = 0.45
## Medio lado y alto del pedestal de una estatua, en metros.
const STATUE_HALF: float = 0.85
const STATUE_BASE: float = 1.0
## Metros al costado donde cae el pedazo roto de una estela o la pluma de una estatua.
const FALLEN_GAP: float = 1.35
## Probabilidad de que una estela tenga una grieta al frente (0-1).
const CRACK_CHANCE: float = 0.6

var _ruins: TempleRuins
var _rng: RandomNumberGenerator
var _tops: Array[Vector3] = []
var _breaches: Array[Vector2] = []


## `ruins` da la cantidad, las medidas y los colores; `rng` es el generador de
## las ruinas, así la misma semilla da las mismas estelas.
func _init(ruins: TempleRuins, rng: RandomNumberGenerator) -> void:
	_ruins = ruins
	_rng = rng


## Planta las estelas, repartidas parejo alrededor del cerco. `tops` son los
## trozos del escalón de adentro (desde, hasta, alto) y `breaches`, los
## derrumbes (desde, hasta), con los ángulos en radianes.
func build(tops: Array[Vector3], breaches: Array[Vector2]) -> void:
	_tops = tops
	_breaches = breaches
	var count := _ruins.stela_count
	for index in count:
		var theta := TAU * (float(index) + 0.5 + _rng.randf_range(-0.2, 0.2)) / float(count)
		var support := _support(theta)
		if support.z < 0.5:
			continue
		if index % 2 == 0:
			_stela(theta, support.x, support.y)
		else:
			_statue(theta, support.x, support.y)


## Dónde apoya algo en el ángulo `theta`: (radio, alto, 1) sobre el escalón de
## adentro o en el suelo de un derrumbe; (0, 0, 0) si ahí no hay muro (una
## abertura o el pie de la pirámide).
func _support(theta: float) -> Vector3:
	var r := _ruins
	for breach: Vector2 in _breaches:
		if theta >= breach.x and theta <= breach.y:
			var radius := r.inner_radius + 1.6
			return Vector3(radius, r.ground_y(TempleRuins.polar(theta, radius)), 1.0)
	for top: Vector3 in _tops:
		if theta >= top.x and theta <= top.y:
			return Vector3(r.inner_radius + r.step_width() * 0.5, top.z, 1.0)
	return Vector3.ZERO


## Un punto a FALLEN_GAP metros al costado de lo que está en `theta` que apoye
## a la misma altura (de un lado o del otro), o Vector3.INF si no hay.
func _beside(theta: float, radius: float, base_y: float) -> Vector3:
	for side: float in [1.0, -1.0]:
		var turn := theta + side * FALLEN_GAP / radius
		var support := _support(turn)
		if support.z > 0.5 and absf(support.y - base_y) < 0.3:
			return TempleRuins.polar(turn, radius) + Vector3.UP * support.y
	return Vector3.INF


## Una estela con un sol tallado que mira a la plaza, sobre su zócalo. Si está
## partida, la punta queda clara (la piedra fresca del corte) y el pedazo de
## arriba, tirado al lado.
func _stela(theta: float, radius: float, base_y: float) -> void:
	var r := _ruins
	var mesh := r.mesh_at(theta)
	var front := -TempleRuins.polar(theta, 1.0)
	var foot := TempleRuins.polar(theta, radius) + Vector3.UP * base_y
	# Girada así, la X del tronco corre a lo largo del cerco y su Z mira a la plaza.
	var yaw := -theta
	TempleCarving.frustum(mesh, foot + Vector3.DOWN * 0.1, STELA_BASE + 0.1,
			STELA_BOTTOM + Vector2(0.18, 0.2), STELA_BOTTOM + Vector2(0.12, 0.15),
			r.stone_dark_color, r.carving_color, yaw)
	var broken := _rng.randf() < r.broken_stela_chance
	var height := r.stela_height * (_rng.randf_range(0.45, 0.7) if broken else 1.0)
	var top_half := STELA_BOTTOM.lerp(STELA_TOP, height / r.stela_height)
	TempleCarving.frustum(mesh, foot + Vector3.UP * (STELA_BASE - 0.02), height, STELA_BOTTOM,
			top_half, r.stone_color, r.carving_color.lightened(0.12) if broken else r.carving_color,
			yaw)
	# Con los rayos, el sol mide 0,63 m de radio: en una estela corta baja para no asomar.
	var sun_y := minf(r.stela_height * 0.62, height - 0.66)
	TempleCarving.sun_disc(mesh, foot + Vector3.UP * (STELA_BASE + sun_y)
			+ front * (_face_depth(sun_y) - 0.01), front, Vector3.UP, 0.42, 0.08, r.carving_color,
			r.gold_color, r.ember_color)
	if _rng.randf() < CRACK_CHANCE:
		_crack(mesh, foot, front, height)
	if broken:
		var spot := _beside(theta, radius, base_y)
		if spot != Vector3.INF:
			var piece := Vector3(clampf((r.stela_height - height) * 0.8, 0.6, 1.6), top_half.y * 2.0,
					top_half.x * 2.0)
			var turn := Basis(Vector3.UP, yaw + _rng.randf_range(-0.35, 0.35))
			mesh.block(Transform3D(turn, spot + Vector3.UP * piece.y * 0.4), piece, r.stone_color)


## Lo hondo de la cara de una estela entera a `y` metros sobre su zócalo.
func _face_depth(y: float) -> float:
	return lerpf(STELA_BOTTOM.y, STELA_TOP.y, clampf(y / _ruins.stela_height, 0.0, 1.0))


## Una grieta que baja por el frente de la estela desde cerca de la punta.
func _crack(mesh: LowPolyMesh, foot: Vector3, front: Vector3, height: float) -> void:
	var along := front.cross(Vector3.UP).normalized()
	var points := PackedVector3Array()
	var offset := _rng.randf_range(-0.3, 0.3)
	for index in 4:
		var y := height - 0.1 - float(index) * minf(height * 0.22, 0.5)
		points.append(foot + Vector3.UP * (STELA_BASE + y) + front * (_face_depth(y) + 0.012)
				+ along * offset)
		offset = clampf(offset + _rng.randf_range(-0.18, 0.18), -0.5, 0.5)
	TempleCarving.strip(mesh, points, front, 0.08, 0.03, _ruins.crack_color)


## Lo que queda de una estatua del fénix: el pedestal con un sol al frente, las
## garras de oro agarradas a su borde, las patas quebradas a media altura y
## una pluma de piedra caída al lado.
func _statue(theta: float, radius: float, base_y: float) -> void:
	var r := _ruins
	var mesh := r.mesh_at(theta)
	var front := -TempleRuins.polar(theta, 1.0)
	var along := Vector3(cos(theta), 0.0, sin(theta))
	var foot := TempleRuins.polar(theta, radius) + Vector3.UP * base_y
	var yaw := -theta
	TempleCarving.frustum(mesh, foot + Vector3.DOWN * 0.1, STATUE_BASE + 0.1,
			Vector2.ONE * STATUE_HALF, Vector2.ONE * STATUE_HALF * 0.92, r.stone_color,
			r.carving_color, yaw)
	TempleCarving.frustum(mesh, foot + Vector3.UP * (STATUE_BASE - 0.05), 0.2,
			Vector2.ONE * (STATUE_HALF + 0.08), Vector2.ONE * (STATUE_HALF + 0.08), r.carving_color,
			r.carving_color, yaw)
	TempleCarving.sun_disc(mesh, foot + Vector3.UP * STATUE_BASE * 0.5
			+ front * (STATUE_HALF * 0.96 - 0.01), front, Vector3.UP, 0.34, 0.08, r.carving_color,
			r.gold_color, r.ember_color)
	var deck := foot + Vector3.UP * (STATUE_BASE + 0.15)
	for side: float in [-1.0, 1.0]:
		var hip := deck + along * side * 0.36
		TempleCarving.tube(mesh, hip + Vector3.DOWN * 0.05,
				hip + Vector3.UP * _rng.randf_range(0.7, 1.5) + front * 0.05, 0.3, 0.26, 6,
				r.stone_color.darkened(0.05))
		for toe: float in [-1.0, 0.0, 1.0]:
			TempleCarving.tube(mesh, hip + front * 0.15 + along * toe * 0.16 + Vector3.UP * 0.12,
					hip + front * 0.8 + along * toe * 0.28 + Vector3.DOWN * 0.1, 0.1, 0.0, 4,
					r.gold_color)
	var spot := _beside(theta, radius, base_y)
	if spot != Vector3.INF:
		var lying := along.rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5))
		TempleCarving.feather(mesh, spot - lying * 0.7 + Vector3.UP * 0.1, lying, Vector3.UP, 1.5,
				0.45, 0.18, r.stone_color, r.gold_color)
