extends RefCounted
## El ARROYO de la cascada del Templo del sol (ver JungleWaterfall): sale de
## la poza por una abertura de su borde de rocas y corre hacia la plaza (+X)
## por una acequia de piedra baja, con su cara de agua (TempleKit.ROLE_CANAL:
## agua en la arena verde, lava en el infierno), piedras de borde, rocas y
## helechos en las orillas, y termina en una pileta tallada de ocho lados. Va
## a la LowPolyMesh que le pasa JungleWaterfall; los valores son exports de
## JungleWaterfall. Ninguna escena usa este script.

const JungleParts := preload("res://scripts/world/boss_arenas/sun_temple/jungle_parts.gd")

# --- edita aquí ---------------------------------------------------------------------
## Metros que la acequia entra bajo el agua de la poza.
const POOL_OVERLAP: float = 0.6
## Metros que el agua de la acequia queda bajo el agua de la poza (así no se pisan).
const BELOW_POOL: float = 0.02
## Largo de cada tramo de la acequia, en metros.
const STRETCH: float = 1.4
## Piedras de borde: ancho, alto sobre el agua y cuánto bajan bajo ella, en metros.
const KERB_WIDTH: float = 0.38
const KERB_RISE: float = 0.2
const KERB_SINK: float = 0.3
## Fondo oscuro bajo el agua de la acequia y de la pileta, en metros.
const BED_DEPTH: float = 0.08
## Pileta: lados, grueso del borde y alto sobre el agua, en metros.
const BASIN_SIDES: int = 8
const BASIN_WALL: float = 0.42
const BASIN_RISE: float = 0.38
## Metros entre la piedra de borde y una roca de la orilla (mínimo, máximo), y
## su radio (mínimo, máximo).
const BANK_GAP: Vector2 = Vector2(0.15, 0.9)
const BANK_RADIUS: Vector2 = Vector2(0.3, 0.75)
# ------------------------------------------------------------------------------------


## Arma el arroyo entero en `mesh`.
static func build(fall: JungleWaterfall, mesh: LowPolyMesh, rng: RandomNumberGenerator) -> void:
	var start := fall.pool_center.x + fall.pool_radius - POOL_OVERLAP
	var basin := fall.brook_end - fall.basin_radius - BASIN_WALL
	if basin - start < STRETCH:
		return
	var level := fall.water_level() - BELOW_POOL
	# Termina en el lado plano de la pileta que mira a la poza.
	var path := _path(fall, rng, start, basin - fall.basin_radius * cos(PI / float(BASIN_SIDES)))
	_channel(fall, mesh, rng, path, level)
	_banks(fall, mesh, rng, path)
	_basin(fall, mesh, rng, Vector3(basin, level, fall.pool_center.z))


## La línea del medio de la acequia, de `start` a `stop` en X, con un vaivén
## suave de lado a lado (brook_meander metros).
static func _path(fall: JungleWaterfall, rng: RandomNumberGenerator, start: float,
		stop: float) -> PackedVector3Array:
	var count := maxi(ceili((stop - start) / STRETCH), 1)
	var phase := rng.randf() * TAU
	var path := PackedVector3Array()
	for index in count + 1:
		var t := float(index) / float(count)
		# Sin vaivén en las puntas: sale derecho de la poza y entra derecho a la pileta.
		var sway := sin(phase + t * TAU * 0.8) * fall.brook_meander * sin(t * PI)
		path.append(Vector3(lerpf(start, stop, t), 0.0, fall.pool_center.z + sway))
	return path


## El agua, su fondo oscuro y las piedras de borde de cada tramo.
static func _channel(fall: JungleWaterfall, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		path: PackedVector3Array, level: float) -> void:
	var half := fall.brook_width * 0.5
	for index in path.size() - 1:
		var a := path[index]
		var b := path[index + 1]
		var across := (b - a).cross(Vector3.UP).normalized()
		var ground := minf(fall.ground_at(a), fall.ground_at(b))
		var water := maxf(level, ground + 0.03)
		var up := Vector3.UP * water
		mesh.role = TempleKit.ROLE_CANAL
		mesh.plate(a + across * half + up, b + across * half + up, b - across * half + up,
				a - across * half + up, fall.wet_stone_color, (a + b) * 0.5 + Vector3.DOWN)
		mesh.role = TempleKit.ROLE_PLAIN
		for side: float in [-1.0, 1.0]:
			var edge := across * side * (half + KERB_WIDTH * 0.5)
			var center := (a + b) * 0.5 + edge + Vector3.UP * (water + (KERB_RISE - KERB_SINK) * 0.5)
			var turn := Basis(Vector3.UP, atan2(-(b - a).z, (b - a).x) + rng.randf_range(-0.04, 0.04))
			var color := fall.basin_color.lerp(fall.wet_stone_color, rng.randf_range(0.2, 0.6))
			if rng.randf() < 0.35:
				color = color.lerp(fall.moss_color, rng.randf_range(0.3, 0.6))
			mesh.block(Transform3D(turn, center + Vector3.UP * rng.randf_range(-0.03, 0.03)),
					Vector3(a.distance_to(b) - 0.06, KERB_RISE + KERB_SINK, KERB_WIDTH), color)


## Rocas mojadas y helechos por las dos orillas.
static func _banks(fall: JungleWaterfall, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		path: PackedVector3Array) -> void:
	var length := path[0].distance_to(path[path.size() - 1])
	var reach := fall.brook_width * 0.5 + KERB_WIDTH
	for side: float in [-1.0, 1.0]:
		for _rock in roundi(length * fall.brook_bank_rocks):
			var at := _along(path, rng.randf())
			var radius := rng.randf_range(BANK_RADIUS.x, BANK_RADIUS.y)
			var spot := at + Vector3.BACK * side * (reach + radius
					+ rng.randf_range(BANK_GAP.x, BANK_GAP.y))
			spot.y = fall.ground_at(spot) + radius * 0.2
			JungleParts.rock(mesh, rng, spot, Vector3(radius, radius * 0.6, radius * 0.85),
					fall.wet_stone_color.lerp(fall.stone_color, rng.randf()), fall.moss_color, 0.2,
					6, 3, 0.2)
	for _plant in fall.brook_plants:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var foot := _along(path, rng.randf()) + Vector3.BACK * side * (reach + rng.randf_range(0.4, 1.6))
		foot.y = fall.ground_at(foot)
		var size := rng.randf_range(0.6, 1.1)
		var tone := fall.leaf_color.lerp(fall.moss_color, rng.randf())
		var turn := rng.randf() * TAU
		for index in 5:
			var angle := turn + TAU * float(index) / 5.0
			JungleParts.frond(mesh, foot, Vector3(cos(angle), 0.0, sin(angle)), size, size * 0.36,
					size * 0.4, tone)


## La pileta donde termina el arroyo: un borde de ocho piedras talladas, con
## la boca hacia la acequia, el agua adentro y una franja de oro en el borde.
static func _basin(fall: JungleWaterfall, mesh: LowPolyMesh, rng: RandomNumberGenerator,
		center: Vector3) -> void:
	var ground := fall.ground_at(center)
	var water := maxf(center.y, ground + 0.03)
	var radius := fall.basin_radius
	var rim := PackedVector3Array()
	for index in BASIN_SIDES:
		var angle := TAU * (float(index) + 0.5) / float(BASIN_SIDES)
		rim.append(Vector3(center.x + cos(angle) * radius, water, center.z + sin(angle) * radius))
	mesh.role = TempleKit.ROLE_CANAL
	mesh.cap(rim, fall.wet_stone_color, Vector3(center.x, water - 1.0, center.z))
	mesh.role = TempleKit.ROLE_PLAIN
	var side_length := 2.0 * (radius + BASIN_WALL * 0.5) * sin(PI / float(BASIN_SIDES))
	for index in BASIN_SIDES:
		var angle := TAU * float(index) / float(BASIN_SIDES)
		# La piedra que mira hacia la poza (-X) falta: por ahí entra el agua.
		if absf(wrapf(angle - PI, -PI, PI)) < 0.01:
			continue
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var at := Vector3(center.x, water + (BASIN_RISE - KERB_SINK) * 0.5, center.z) \
				+ out * (radius + BASIN_WALL * 0.5)
		var color := fall.basin_color.lerp(fall.stone_color, rng.randf_range(0.0, 0.3))
		mesh.block(Transform3D(Basis(Vector3.UP, -angle), at),
				Vector3(BASIN_WALL, BASIN_RISE + KERB_SINK, side_length + 0.02), color)
		mesh.role = TempleKit.ROLE_GOLD
		mesh.block(Transform3D(Basis(Vector3.UP, -angle), at + out * (BASIN_WALL * 0.5 + 0.01)
				+ Vector3.UP * (BASIN_RISE - KERB_SINK) * 0.25),
				Vector3(0.04, 0.07, side_length * 0.7), fall.gold_color)
		mesh.role = TempleKit.ROLE_PLAIN


## El punto de `path` a la fracción `t` (0-1) de su largo, contado por tramos.
static func _along(path: PackedVector3Array, t: float) -> Vector3:
	var spot := t * float(path.size() - 1)
	var index := mini(int(spot), path.size() - 2)
	return path[index].lerp(path[index + 1], spot - float(index))
