extends RefCounted
## Lo CAÍDO del cerco de un TempleRuins: los derrumbes entre tramos (el muro
## roto hasta poco más arriba de las gradas, con bloques encima) y los trechos
## caídos dentro de un tramo (sin sus escalones de arriba, con sus sillares
## tirados encima y un lienzo de muro entero tumbado contra lo que quedó). Lo
## crea TempleRuins con .new(); las medidas y colores son exports de él, que
## esta clase lee de las ruinas que recibe.

const RuinMasonry := preload(
		"res://scripts/world/boss_arenas/sun_temple/temple_ruins/ruin_masonry.gd")

# --- edita aquí ---------------------------------------------------------------------
## Metros que la primera hilada baja bajo el suelo.
const GROUND_SINK: float = 0.4
## Cuánto queda en pie de un derrumbe sobre wall_base, en metros (mínimo, máximo).
const STUB_RISE: Vector2 = Vector2(0.2, 0.5)
## Sillares sueltos de un trecho caído (largo mínimo y máximo, en metros).
const FALLEN_BLOCK: Vector2 = Vector2(0.5, 1.2)
## Lienzo de muro tumbado en un trecho caído: largo, alto y grueso en metros, y
## cuánto se ladea (mínimo, máximo), en radianes.
const TOPPLED_SIZE: Vector3 = Vector3(2.8, 1.3, 0.7)
const TOPPLED_LEAN: Vector2 = Vector2(0.35, 0.6)
# ------------------------------------------------------------------------------------

var _ruins: TempleRuins
var _rng: RandomNumberGenerator
## Los derrumbes: (desde, hasta, alto de lo que quedó en pie), radianes y metros.
var _breaches: Array[Vector3] = []


## `ruins` da las medidas y los colores; `rng` es el generador de las ruinas.
func _init(ruins: TempleRuins, rng: RandomNumberGenerator) -> void:
	_ruins = ruins
	_rng = rng


## Los derrumbes armados hasta ahora: (desde, hasta, alto).
func breaches() -> Array[Vector3]:
	return _breaches


## Un derrumbe entre dos tramos (`angles`, radianes): lo que queda del muro en
## todo su fondo, apenas sobre las gradas, y un montón de bloques encima.
func breach(angles: Vector2) -> void:
	var r := _ruins
	var theta := (angles.x + angles.y) * 0.5
	var mesh := r.mesh_at(theta)
	var radii := Vector2(r.inner_radius + TempleRuins.COPING_PROUD, r.outer_radius)
	var ground := r.ground_y(TempleRuins.polar(theta, (radii.x + radii.y) * 0.5))
	var stub := ground + r.wall_base + _rng.randf_range(STUB_RISE.x, STUB_RISE.y)
	_breaches.append(Vector3(angles.x, angles.y, stub))
	if not r.kept_clear(angles, radii):
		var bottom := ground - GROUND_SINK
		RuinMasonry.back(r, mesh, angles, radii.x, Vector2(bottom, stub))
		if r.wall_base > r.course_height:
			RuinMasonry.course(r, _rng, mesh, angles, radii, Vector2(bottom, ground + r.wall_base),
					1, false)
			bottom = ground + r.wall_base
		var courses := maxi(roundi((stub - bottom) / r.course_height), 1)
		var course := (stub - bottom) / float(courses)
		for row in courses:
			RuinMasonry.course(r, _rng, mesh, angles, radii, Vector2(bottom + course * float(row),
					bottom + course * float(row + 1)), row, false)
	var middle := (r.inner_radius + r.outer_radius) * 0.5
	for _piece in roundi((angles.y - angles.x) * middle * r.rubble_per_meter):
		var spot := TempleRuins.polar(_rng.randf_range(angles.x, angles.y),
				_rng.randf_range(r.inner_radius + 0.9, r.outer_radius - 0.4))
		if r.in_keep_clear(spot):
			continue
		spot.y = stub
		rubble(mesh, _rng, spot, Vector2(0.4, 1.3), r.stone_color, r.stone_dark_color)


## Un trecho caído dentro de un tramo (`angles`): sillares sueltos sobre lo
## que quedó en pie y un lienzo de muro entero tumbado contra el escalón de
## atrás, ladeado hacia la plaza.
func fallen(angles: Vector2) -> void:
	var r := _ruins
	var theta := (angles.x + angles.y) * 0.5
	var mesh := r.mesh_at(theta)
	var middle := (r.inner_radius + r.outer_radius) * 0.5
	var ground := r.ground_y(TempleRuins.polar(theta, middle))
	var rest := ground + r.wall_base + r.step_heights[0] * 0.55
	for _piece in roundi((angles.y - angles.x) * middle * r.rubble_per_meter):
		var spot := TempleRuins.polar(_rng.randf_range(angles.x, angles.y),
				_rng.randf_range(r.inner_radius + 0.5, r.outer_radius - 0.4))
		if r.in_keep_clear(spot):
			continue
		spot.y = rest + _rng.randf_range(-0.1, 0.3)
		rubble(mesh, _rng, spot, FALLEN_BLOCK, r.stone_color, r.stone_dark_color)
	var spot := TempleRuins.polar(theta, r.inner_radius + r.step_width() * 1.2)
	if r.in_keep_clear(spot):
		return
	var out := TempleRuins.polar(theta, 1.0)
	var along := Vector3(cos(theta), 0.0, sin(theta))
	# Tumbado hacia la plaza: gira alrededor de su largo, con la cara de arriba hacia atrás.
	var turn := Basis(along, -_rng.randf_range(TOPPLED_LEAN.x, TOPPLED_LEAN.y)) \
			* Basis(Vector3.UP, _rng.randf_range(-0.15, 0.15)) * Basis(out, Vector3.UP, along)
	mesh.block(Transform3D(turn, spot + Vector3.UP * (rest + TOPPLED_SIZE.y * 0.3)),
			Vector3(TOPPLED_SIZE.z, TOPPLED_SIZE.y, TOPPLED_SIZE.x),
			r.stone_color.lerp(r.carving_color, 0.3))


## Un bloque caído apoyado en `at`: de `size_range` metros de largo, girado y
## medio hundido, de un tono entre `stone` y `dark`.
static func rubble(mesh: LowPolyMesh, rng: RandomNumberGenerator, at: Vector3,
		size_range: Vector2, stone: Color, dark: Color) -> void:
	var size := Vector3(rng.randf_range(size_range.x, size_range.y),
			rng.randf_range(size_range.x, size_range.y) * 0.6,
			rng.randf_range(size_range.x, size_range.y) * 0.75)
	var turn := Basis(Vector3.UP, rng.randf() * TAU) \
			* Basis(Vector3.RIGHT, rng.randf_range(-0.45, 0.45))
	mesh.block(Transform3D(turn, at + Vector3.UP * size.y * 0.25), size,
			stone.lerp(dark, rng.randf_range(0.2, 0.7)))
