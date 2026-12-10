class_name PlazaFloor
extends Node3D
## El piso de la plaza del Templo del sol: una sola malla de losas de piedra
## irregulares, casi cuadradas, con juntas oscuras entre ellas. En el centro,
## un sol de mosaico con su guarda de dientes (PlazaEmblem); a su alrededor
## una acequia redonda, otra cerca del borde y cuatro rectas en las
## diagonales que las unen, todas con bordillo (PlazaCanals). Desde el sol
## salen calles de procesión de losas más claras hacia el norte (la
## pirámide), el sur (la puerta), el este y el oeste, con losas con un sol de
## oro a lo largo y en un anillo. El piso está sano cerca del centro y roto
## hacia el borde: losas partidas, musgo y grupos de losas que faltan, con
## tierra, piedritas y pasto (PlazaPaving, PlazaDetails). El borde es un
## anillo de piedras más oscuras.
##
## Va en el origen y no choca con nada: lo que se pisa es el suelo del
## Terrain, que el piso sigue (si es plano, la capa de juntas es un solo
## disco; sin Terrain, el suelo es la altura 0). Todo queda a 4 cm del suelo
## como mucho: los avisos de ataque de los jefes se dibujan a 4-7 cm y tienen
## que verse encima. Todo se arma en _ready desde `shape_seed`. No proyecta
## sombra (es plano) y arde con el infierno de Mythos: las juntas se llenan
## de lava, las acequias pasan de agua a lava y el oro brilla.

const PlazaCanals := preload("res://scripts/world/boss_arenas/sun_temple/plaza_floor/plaza_canals.gd")
const PlazaDetails := preload("res://scripts/world/boss_arenas/sun_temple/plaza_floor/plaza_details.gd")
const PlazaPaving := preload("res://scripts/world/boss_arenas/sun_temple/plaza_floor/plaza_paving.gd")
const Geo := preload("res://scripts/world/boss_arenas/sun_temple/plaza_floor/plaza_geometry.gd")

## Lados del disco de juntas.
const JOINT_SIDES: int = 56
## Metros entre anillos de la capa de juntas cuando el suelo no es plano.
const JOINT_RING_STEP: float = 3.0
## Diferencia de altura del suelo, en metros, por debajo de la cual se lo toma por plano.
const FLAT_TOLERANCE: float = 0.004
## Largo de cada piedra del anillo del borde, en metros.
const EDGE_STONE_LENGTH: float = 2.2

@export_group("Piso")
## Semilla del piso: la misma semilla da las mismas losas.
@export var shape_seed: int = 0
## Radio del piso, en metros.
@export var radius: float = 51.5
## Ancho del anillo de piedras del borde, en metros.
@export var edge_width: float = 1.1
## Altura media de la cara de las losas sobre el suelo, en metros. Baja: los avisos de ataque (a 4-7 cm) se dibujan encima.
@export var floor_height: float = 0.03
## Cuánto sube o baja cada losa al azar, en metros (con el ladeo, una esquina no pasa de floor_height + 1 cm).
@export var stone_height_jitter: float = 0.004
## Cuánto se ladea cada losa: metros que sube o baja como mucho una esquina.
@export var stone_tilt: float = 0.006

@export_group("Losas")
## Lado mínimo de una losa, en metros.
@export_range(0.5, 5.0, 0.05) var stone_size_min: float = 1.4
## Lado máximo de una losa, en metros.
@export_range(0.5, 5.0, 0.05) var stone_size_max: float = 1.9
## Ancho de la junta entre losas, en metros.
@export var joint_width: float = 0.08
## Cuánto puede meterse cada esquina de una losa, en metros (más = losas más irregulares y juntas más anchas).
@export var irregularity: float = 0.1
## Probabilidad de que una losa tenga musgo (0-1); sube hacia el borde.
@export_range(0.0, 1.0) var mossy_chance: float = 0.1
## Probabilidad de que una losa esté partida (0-1); sube hacia el borde.
@export_range(0.0, 1.0) var cracked_chance: float = 0.12
## Probabilidad de que falte una losa suelta en el borde del piso (0-1); en el centro, ninguna.
@export_range(0.0, 1.0) var missing_chance: float = 0.06
## Manchas de musgo en las juntas (más cerca del borde).
@export_range(0, 400) var moss_patches: int = 160

@export_group("Ruina")
## Radio desde el que el piso empieza a estar roto, en metros: adentro, sano; en el anillo del borde, lo más roto.
@export var ruin_start: float = 14.0
## Grupos de losas vecinas que faltan (con tierra, piedritas y pasto).
@export_range(0, 120) var broken_clusters: int = 34
## Radio mínimo y máximo de un grupo de losas que faltan, en metros (1.3 a 2 m = de 2 a 5 losas).
@export var cluster_radius := Vector2(1.3, 2.0)
## Probabilidad (0-1) de que falte una piedra del bordillo de una acequia en el borde del piso.
@export_range(0.0, 1.0) var curb_missing_chance: float = 0.06

@export_group("Acequias")
## Ancho del agua de cada acequia, en metros.
@export var canal_width: float = 0.9
## Distancia del borde del sol del centro al agua de la acequia redonda de adentro, en metros.
@export var canal_ring_gap: float = 1.0
## Radio del eje de la acequia redonda de afuera, en metros.
@export var outer_canal_radius: float = 46.5
## Ángulos de las acequias rectas, en grados (0 = este, 90 = sur, 270 = norte).
@export var canal_angles: Array[float] = [45.0, 135.0, 225.0, 315.0]
## Cuánto más abajo que la cara media de las losas corre el agua, en metros.
@export var canal_depth: float = 0.01
## Ancho del bordillo a cada lado del agua, en metros.
@export var curb_width: float = 0.22
## Cuánto sobresale el bordillo de la cara media de las losas, en metros (no más de 0.01: el aviso de ataque va a 4 cm).
@export var curb_raise: float = 0.008
## Largo de cada piedra del bordillo, en metros.
@export var curb_length: float = 1.2

@export_group("Sol del centro")
## Radio del sol de mosaico del centro, en metros.
@export var emblem_radius: float = 7.0
## Rayos del sol.
@export_range(4, 32) var emblem_rays: int = 12

@export_group("Calles de procesión")
## Hacia dónde sale cada calle desde el sol, en el plano (X, Z): (0, -1) es el norte (la pirámide), (0, 1) el sur (la puerta).
@export var strip_directions: Array[Vector2] = [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0),
		Vector2(-1, 0)]
## Ancho de cada calle, en metros.
@export var strip_width: float = 6.0
## Cuánto más claras y gastadas son sus losas (0 = como las demás, 1 = del todo).
@export_range(0.0, 1.0) var strip_wear: float = 0.75

@export_group("Losas con sol")
## Metros del centro a la primera losa con sol de cada calle.
@export var glyph_street_start: float = 12.0
## Metros entre una losa con sol y la siguiente a lo largo de cada calle.
@export var glyph_spacing: float = 7.0
## Radio del anillo de losas con sol, en metros.
@export var glyph_ring_radius: float = 40.0
## Losas con sol del anillo (van entre las calles y las acequias rectas).
@export_range(0, 64) var glyph_ring_count: int = 16
## Radio del sol de oro de una losa, hasta la punta de los rayos largos, en metros.
@export var glyph_size: float = 0.5

@export_group("Colores")
## Piedra de las losas.
@export var stone_color: Color = Color(0.62, 0.58, 0.5)
## Piedra gastada de las calles de procesión.
@export var worn_color: Color = Color(0.8, 0.76, 0.66)
## Juntas.
@export var joint_color: Color = Color(0.2, 0.19, 0.17)
## Piedras del anillo del borde.
@export var edge_color: Color = Color(0.5, 0.46, 0.4)
## Musgo.
@export var moss_color: Color = Color(0.3, 0.45, 0.2)
## Tierra de las losas que faltan.
@export var dirt_color: Color = Color(0.32, 0.23, 0.15)
## Pasto que crece donde faltan losas.
@export var grass_color: Color = Color(0.36, 0.55, 0.2)
## Bordillo de las acequias.
@export var curb_color: Color = Color(0.76, 0.72, 0.62)
## Agua de las acequias (el material del templo la pinta de agua o de lava; esto es la base).
@export var canal_color: Color = Color(0.12, 0.3, 0.3)
## Oro del sol del centro y de las losas con sol.
@export var gold_color: Color = Color(0.93, 0.72, 0.28)
## Rojo fuego del sol del centro y de las losas con sol.
@export var ember_color: Color = Color(0.86, 0.34, 0.14)
## Piedra clara del sol del centro.
@export var pale_color: Color = Color(0.82, 0.77, 0.66)

var _rng := RandomNumberGenerator.new()
var _terrain: Terrain = null
var _flat: bool = true
var _triangles: int = 0


func _ready() -> void:
	_rng.seed = shape_seed
	_terrain = Terrain.find(get_tree())
	if _terrain != null:
		_terrain.ensure_built()
	_flat = _ground_is_flat()
	var mesh := LowPolyMesh.new(shape_seed)
	_build_joints(mesh)
	_build_edge(mesh)
	var canals := PlazaCanals.new(self, mesh, _rng)
	PlazaEmblem.new(self, mesh, _rng).build(canals.inner_curb_start())
	canals.build()
	var details := PlazaDetails.new(self, mesh, _rng)
	PlazaPaving.new(self, mesh, _rng, canals, details).build()
	details.moss(canals)
	_triangles = mesh.face_count()
	var view := mesh.instance("Paving")
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	TempleKit.dress_stone(self)


## Triángulos de la malla (para quien mide el costo de la arena).
func triangle_count() -> int:
	return _triangles


## Altura del suelo en el punto local (x, z), relativa al piso (0 sin Terrain).
func ground_at(x: float, z: float) -> float:
	if _terrain == null or not is_inside_tree():
		return 0.0
	var spot := to_global(Vector3(x, 0.0, z))
	return _terrain.height_at(spot.x, spot.z) - global_position.y


## El punto (X, Z) a `reach` metros del centro en el ángulo `theta` (radianes).
static func polar(theta: float, reach: float) -> Vector2:
	return Vector2(cos(theta), sin(theta)) * reach


## Una losa de cuatro esquinas (X, Z) a la altura del piso más `raise`, con su
## propio alto y ladeo al azar (menos en lo gastado: `smooth` de 0 a 1). Sigue
## el suelo en cada esquina.
func stone(mesh: LowPolyMesh, corners: PackedVector2Array, color: Color, raise: float,
		smooth: float = 0.0) -> void:
	var center := Vector2.ZERO
	for corner: Vector2 in corners:
		center += corner * 0.25
	var keep := 1.0 - smooth * 0.6
	var lift := floor_height + raise \
			+ _rng.randf_range(-stone_height_jitter, stone_height_jitter) * keep
	# El ladeo de las dos direcciones juntas no pasa de stone_tilt en ninguna esquina.
	var tilt_x := _rng.randf_range(-stone_tilt, stone_tilt) * keep
	var tilt_z := _rng.randf_range(-1.0, 1.0) * maxf(stone_tilt * keep - absf(tilt_x), 0.0)
	var half := Vector2(0.01, 0.01)
	for corner: Vector2 in corners:
		half = half.max((corner - center).abs())
	var points := PackedVector3Array()
	for corner: Vector2 in corners:
		var lean := (corner - center) / half
		points.append(Vector3(corner.x, ground_at(corner.x, corner.y) + lift + tilt_x * lean.x
				+ tilt_z * lean.y, corner.y))
	mesh.plate(points[0], points[1], points[2], points[3], color, Vector3(center.x, -10.0, center.y))


## Una losa sin alto ni ladeo al azar, a la altura del piso más `raise`: la
## que lleva algo incrustado encima (un sol de oro).
func level_stone(mesh: LowPolyMesh, corners: PackedVector2Array, color: Color, raise: float) -> void:
	var center := Geo.centroid(corners)
	var points := PackedVector3Array()
	for corner: Vector2 in corners:
		points.append(Vector3(corner.x, ground_at(corner.x, corner.y) + floor_height + raise,
				corner.y))
	mesh.plate(points[0], points[1], points[2], points[3], color, Vector3(center.x, -10.0, center.y))


## Una losa con esquinas dadas en (ángulo, radio), con media junta de margen
## alrededor: las del anillo del borde y las del sol del centro.
func polar_stone(mesh: LowPolyMesh, corners: Array[Vector2], color: Color, raise: float) -> void:
	var flat := PackedVector2Array()
	for corner: Vector2 in corners:
		flat.append(polar(corner.x, corner.y))
	stone(mesh, Geo.inset(flat, joint_width * 0.5), color, raise)


## Cuánto pisó la procesión el punto `at` (X, Z): 1 en el medio de una calle,
## 0 fuera de todas. Las calles empiezan en el borde del sol del centro.
func wear(at: Vector2) -> float:
	var worn := 0.0
	var half := strip_width * 0.5
	for direction: Vector2 in strip_directions:
		var axis := direction.normalized()
		if axis.is_zero_approx() or at.dot(axis) < emblem_radius - 0.5:
			continue
		worn = maxf(worn, 1.0 - smoothstep(half * 0.45, half, absf(at.cross(axis))))
	return worn


## Cuánto se arruinó el piso en `at` (X, Z): 0 hasta `ruin_start` metros del
## centro, 1 en el anillo del borde.
func ruin(at: Vector2) -> float:
	return smoothstep(ruin_start, radius - edge_width, at.length())


## Lo más bajo que llega la cara de una losa sobre el suelo: la capa de
## juntas, el musgo de las juntas y la tierra van por debajo, en ese orden.
func stone_floor() -> float:
	return maxf(floor_height - stone_height_jitter - stone_tilt, 0.01)


## True si el suelo bajo el piso tiene la misma altura en todas partes.
func _ground_is_flat() -> bool:
	if _terrain == null:
		return true
	var first := ground_at(0.0, 0.0)
	for ring in 6:
		for index in 12:
			var spot := polar(TAU * float(index) / 12.0, radius * float(ring + 1) / 6.0)
			if absf(ground_at(spot.x, spot.y) - first) > FLAT_TOLERANCE:
				return false
	return true


## La capa oscura de las juntas, bajo las losas: un disco si el suelo es
## plano; si no, anillos que siguen el suelo.
func _build_joints(mesh: LowPolyMesh) -> void:
	mesh.role = TempleKit.ROLE_CHANNEL
	_lay_joints(mesh)
	mesh.role = TempleKit.ROLE_PLAIN


func _lay_joints(mesh: LowPolyMesh) -> void:
	var lift := stone_floor() * 0.5
	var reach := radius + 0.05
	if _flat:
		var y := ground_at(0.0, 0.0) + lift
		var rim := PackedVector3Array()
		for index in JOINT_SIDES:
			var spot := polar(TAU * float(index) / float(JOINT_SIDES), reach)
			rim.append(Vector3(spot.x, y, spot.y))
		mesh.cap(rim, joint_color, Vector3(0.0, y - 1.0, 0.0))
		return
	var rings := ceili(reach / JOINT_RING_STEP)
	var previous := PackedVector3Array()
	for ring in rings + 1:
		var points := PackedVector3Array()
		for index in JOINT_SIDES:
			var spot := polar(TAU * float(index) / float(JOINT_SIDES), reach * float(ring) / float(rings))
			points.append(Vector3(spot.x, ground_at(spot.x, spot.y) + lift, spot.y))
		if ring > 0:
			for index in JOINT_SIDES:
				var next := (index + 1) % JOINT_SIDES
				mesh.plate(previous[index], previous[next], points[next], points[index], joint_color,
						(previous[index] + points[next]) * 0.5 + Vector3.DOWN)
		previous = points


## El anillo de piedras más oscuras del borde del piso, con más musgo que el resto.
func _build_edge(mesh: LowPolyMesh) -> void:
	var inner := radius - edge_width
	var count := maxi(roundi(TAU * (inner + edge_width * 0.5) / EDGE_STONE_LENGTH), 8)
	var sector := TAU / float(count)
	for index in count:
		var from := sector * float(index)
		var color := edge_color.lerp(joint_color, _rng.randf_range(0.0, 0.2))
		if _rng.randf() < mossy_chance * 3.0:
			color = color.lerp(moss_color, _rng.randf_range(0.25, 0.5))
		polar_stone(mesh, [Vector2(from, inner), Vector2(from + sector, inner),
				Vector2(from + sector, radius), Vector2(from, radius)], color, 0.004)
