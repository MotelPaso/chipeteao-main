class_name JungleWaterfall
extends Node3D
## La CASCADA del Templo del sol en ruinas: un acantilado de rocas apiladas en
## cornisas con musgo y peñascos, una garganta en lo alto entre dos hombros de
## roca de donde nace el arroyo que corre hasta la muesca, una cortina de agua
## que sale de ella y cae en curva, una poza al pie con un borde de rocas
## mojadas, con neblina donde cae el agua y espuma que salta, y un arroyo que
## sale de la poza por una acequia de piedra hacia la plaza y termina en una
## pileta tallada. El nodo mira hacia +X (la plaza): el acantilado queda en
## x < 0 y la poza y el arroyo delante. Todo sale de `shape_seed`: la misma
## semilla da la misma cascada.
##
## Es decorado: nada choca. La roca y las plantas son una malla de color de
## vértice (LowPolyMesh: arde con el infierno de Mythos como el resto de la
## selva) que arma WaterfallCliff; el agua y las partículas las arma
## WaterfallWater (los dos, junto a este archivo); el arroyo, WaterfallBrook
## (en jungle_waterfall/), en su propia malla de piedra. El agua usa
## temple_waterfall.gdshader, que también sabe arder: detrás del frente de
## fuego se vuelve lava, con el frente azul toma los colores «Renacido» y al
## enfriarse queda un hilo gris. Cada malla de agua lleva su propio
## ShaderMaterial, hecho en código (water_materials() los entrega para
## escribirles el frente); la neblina y la espuma leen ese frente en el
## material de la poza y se vuelven humo y salpicaduras de lava.

const JungleParts := preload("res://scripts/world/boss_arenas/sun_temple/jungle_parts.gd")
const WaterfallCliff := preload("res://scripts/world/boss_arenas/sun_temple/waterfall_cliff.gd")
const WaterfallWater := preload("res://scripts/world/boss_arenas/sun_temple/waterfall_water.gd")
const WaterfallBrook := preload(
		"res://scripts/world/boss_arenas/sun_temple/jungle_waterfall/waterfall_brook.gd")
## El shader del agua. Por ruta y no con preload: un Shader guardado en una
## constante de script se libera tarde al cerrar.
const WATER_SHADER_PATH := "res://assets/shaders/temple_waterfall.gdshader"
## X del labio de la muesca, en metros: medio metro detrás de la cara del pie
## del acantilado (la roca del labio asoma hasta ahí).
const LIP_X: float = -0.5
## Dónde se mide el suelo bajo la poza: (fracción del radio, puntos en ese anillo).
const POOL_PROBES: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.5, 8.0), Vector2(0.92, 12.0)]
## Metros que el agua queda sobre el punto más alto del suelo bajo la poza.
const POOL_CLEARANCE: float = 0.05
## Cada cuántos segundos la neblina y la espuma miran el frente de fuego.
const FIRE_CHECK_SECONDS: float = 0.1
## Desde cuánta ceniza (0-1) la cortina enfriada ya no salpica.
const SPRAY_ASH_CUTOFF: float = 0.6

@export_group("Acantilado")
## Ancho del acantilado de lado a lado (eje Z de este nodo), en metros.
@export var cliff_width: float = 40.0
## Alto del acantilado, en metros.
@export var cliff_height: float = 26.0
## Fondo del acantilado hacia atrás (eje -X de este nodo), en metros (más que stream_length).
@export var cliff_depth: float = 16.0
## Pisos de rocas apiladas, de abajo arriba.
@export_range(2, 8) var tiers: int = 6
## Rocas por piso, de lado a lado.
@export_range(2, 12) var blocks_per_tier: int = 7
## Metros que cada piso se corre hacia atrás respecto del de abajo (las cornisas).
@export var tier_step_back: float = 1.0
## Ancho de la muesca de lo alto por donde sale el agua, en metros (más que fall_width).
@export var notch_width: float = 8.0
## Probabilidad de que una roca de un piso tenga una cornisa con musgo que asoma (0-1).
@export_range(0.0, 1.0) var ledge_chance: float = 0.55
## Peñascos sueltos sobre las cornisas.
@export_range(0, 40) var ledge_boulders: int = 12
## Metros que suben sobre la cima los dos hombros de roca a los lados de la garganta.
@export var crown_rise: float = 5.0
## Ancho de cada hombro de roca, en metros.
@export var crown_width: float = 7.0
## Plantas en las cornisas y en la cima (helechos y matas).
@export_range(0, 60) var ledge_plants: int = 30
## Lianas que cuelgan por la cara del acantilado.
@export_range(0, 30) var cliff_vines: int = 12
## Semilla de la forma: la misma semilla da la misma cascada.
@export var shape_seed: int = 0

@export_group("Caída")
## Altura del labio de la muesca de donde cae el agua, en metros (menos que cliff_height).
@export var fall_top: float = 25.0
## Ancho de la cortina de agua, en metros.
@export var fall_width: float = 7.0
## Metros que la cortina se aleja del labio hasta caer en la poza (tiene que caer dentro de la poza).
@export var fall_reach: float = 4.5
## Cuánto se abomba la cortina hacia afuera en el centro, en metros.
@export var fall_bow: float = 0.8
## Largo del arroyo que corre sobre la muesca antes de caer, en metros (desde la garganta).
@export var stream_length: float = 12.0
## Velocidad con que corre la espuma de la cortina, en metros por segundo.
@export var fall_speed: float = 7.0

@export_group("Poza")
## Centro de la poza en el espacio de este nodo, en metros (y = nivel del agua; sube solo si el suelo asoma por encima).
@export var pool_center: Vector3 = Vector3(13.0, 0.05, 0.0)
## Radio de la poza, en metros.
@export var pool_radius: float = 11.0
## Velocidad con que se abren las ondas de la poza, en metros por segundo.
@export var ripple_speed: float = 0.9
## Rocas del borde de la poza.
@export_range(0, 80) var rim_rocks: int = 30
## Radio mínimo de una roca del borde, en metros.
@export var rim_rock_min: float = 0.9
## Radio máximo de una roca del borde, en metros.
@export var rim_rock_max: float = 2.0
## Cuánto asoman las rocas del borde sobre el agua, en metros.
@export var rim_rise: float = 0.6

@export_group("Arroyo")
## X donde termina la pileta del arroyo, en el espacio de este nodo, en metros (con el nodo en x = -86 del mundo, 33 la deja en x = -53).
@export var brook_end: float = 33.0
## Ancho del agua de la acequia, en metros.
@export var brook_width: float = 1.6
## Cuánto va y viene la acequia de lado a lado, en metros.
@export var brook_meander: float = 0.4
## Rocas por metro de arroyo en cada orilla.
@export var brook_bank_rocks: float = 0.7
## Helechos en las orillas del arroyo.
@export_range(0, 40) var brook_plants: int = 8
## Radio del agua de la pileta donde termina el arroyo, en metros.
@export var basin_radius: float = 1.6

@export_group("Neblina y espuma")
## Bolas de neblina a la vez al pie de la caída (0 = sin neblina).
@export_range(0, 80) var mist_count: int = 18
## Gotas de espuma a la vez donde cae el agua (0 = sin espuma).
@export_range(0, 200) var foam_count: int = 40
## Color de la neblina (alfa = cuánto se ve).
@export var mist_color: Color = Color(0.9, 0.97, 1.0, 0.22)
## Color de las gotas de espuma.
@export var spray_color: Color = Color(0.95, 0.99, 1.0, 0.9)
## Color del humo en que se vuelve la neblina cuando el agua arde.
@export var smoke_color: Color = Color(0.2, 0.18, 0.17, 0.32)
## Color de las salpicaduras de lava en que se vuelve la espuma.
@export var spatter_color: Color = Color(1.0, 0.45, 0.1, 1.0)
## Color de las salpicaduras con el fuego azul de la segunda fase.
@export var ascended_spatter_color: Color = Color(0.35, 0.7, 1.0, 1.0)

@export_group("Colores")
## Roca seca del acantilado.
@export var stone_color: Color = Color(0.5, 0.48, 0.43)
## Roca mojada: detrás de la caída, en la roca del labio y en el borde de la poza.
@export var wet_stone_color: Color = Color(0.29, 0.31, 0.3)
## Musgo de las cornisas y de las rocas.
@export var moss_color: Color = Color(0.3, 0.48, 0.17)
## Hojas de las plantas de las cornisas y de las lianas.
@export var leaf_color: Color = Color(0.2, 0.46, 0.13)
## Tallo de las lianas de la cara.
@export var vine_color: Color = Color(0.24, 0.3, 0.14)
## Fondo de la poza, que se ve oscuro a través del agua.
@export var pool_bed_color: Color = Color(0.1, 0.16, 0.15)
## Piedra tallada de la acequia y de la pileta del arroyo.
@export var basin_color: Color = Color(0.68, 0.63, 0.53)
## Franja de oro del borde de la pileta.
@export var gold_color: Color = Color(0.92, 0.72, 0.3)

var _rng := RandomNumberGenerator.new()
var _terrain: Terrain = null
## Nivel del agua de la poza, en el espacio de este nodo.
var _water_y: float = 0.0
var _faces: int = 0
var _fall: MeshInstance3D = null
var _pool: MeshInstance3D = null
var _mist: CPUParticles3D = null
var _spray: CPUParticles3D = null
var _mist_paint: StandardMaterial3D = null
var _spray_paint: StandardMaterial3D = null
var _clock: float = 0.0


func _ready() -> void:
	_rng.seed = shape_seed
	_terrain = JungleParts.terrain_of(self)
	_water_y = _pool_level()
	var rocks := LowPolyMesh.new(shape_seed)
	WaterfallCliff.build(self, rocks, _rng)
	_faces = rocks.face_count()
	var cliff := rocks.instance("Cliff")
	cliff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(cliff)
	var brook := LowPolyMesh.new(shape_seed + 1)
	WaterfallBrook.build(self, brook, _rng)
	if not brook.is_empty():
		_faces += brook.face_count()
		add_child(brook.instance("Brook"))
	TempleKit.dress_stone(self)
	var shader := load(WATER_SHADER_PATH) as Shader
	_fall = _water("Fall", WaterfallWater.fall_mesh(self), shader, false, fall_speed)
	_pool = _water("Pool", WaterfallWater.pool_mesh(self), shader, true, ripple_speed)
	if mist_count > 0:
		_mist_paint = WaterfallWater.particle_paint(mist_color)
		_mist = WaterfallWater.mist(self, _mist_paint)
		add_child(_mist)
	if foam_count > 0:
		_spray_paint = WaterfallWater.particle_paint(spray_color)
		_spray = WaterfallWater.spray(self, _spray_paint)
		add_child(_spray)
	set_process(_mist != null or _spray != null)


func _process(delta: float) -> void:
	_clock += delta
	if _clock < FIRE_CHECK_SECONDS:
		return
	_clock = 0.0
	_follow_fire()


## Los materiales del agua (la cortina y la poza), los que llevan el frente de
## fuego: quien quema la arena les escribe los mismos uniforms que al suelo
## (burn_origin, burn_radius, burn_edge, heat, ash, ascend_origin, ascend_radius).
func water_materials() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for view: MeshInstance3D in [_fall, _pool]:
		if view != null and view.material_override is ShaderMaterial:
			out.append(view.material_override as ShaderMaterial)
	return out


## Nivel del agua de la poza en el espacio de este nodo, en metros (después de _ready).
func water_level() -> float:
	return _water_y


## El labio de la muesca, de donde cae el agua, en el espacio de este nodo.
func lip_point() -> Vector3:
	return Vector3(LIP_X, fall_top, 0.0)


## Donde la cortina toca el agua de la poza, en el espacio de este nodo.
func landing_point() -> Vector3:
	return Vector3(LIP_X + fall_reach, _water_y, 0.0)


## La altura del suelo bajo el punto `local` de este nodo, en su espacio.
func ground_at(local: Vector3) -> float:
	return JungleParts.ground_y(self, _terrain, local)


## Triángulos de la cascada entera: roca, plantas y agua (para medir su costo).
func triangle_count() -> int:
	return _faces


# --- privados ---------------------------------------------------------------------

## El nivel del agua: el de pool_center o, si el suelo bajo la poza asoma más
## arriba, apenas sobre él (así el terreno nunca tapa el agua).
func _pool_level() -> float:
	var level := pool_center.y
	for probe: Vector2 in POOL_PROBES:
		for spoke in int(probe.y):
			var angle := TAU * float(spoke) / probe.y
			var at := pool_center + Vector3(cos(angle), 0.0, sin(angle)) * pool_radius * probe.x
			level = maxf(level, ground_at(at) + POOL_CLEARANCE)
	return level


## Una malla de agua con su propio ShaderMaterial: la cortina y la poza no
## comparten material porque cada una lleva su modo y su velocidad.
func _water(node_name: String, mesh: ArrayMesh, shader: Shader, pool: bool,
		speed: float) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"is_pool", pool)
	material.set_shader_parameter(&"flow_speed", speed)
	var view := MeshInstance3D.new()
	view.name = node_name
	view.mesh = mesh
	view.material_override = material
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	_faces += int(mesh.surface_get_array_index_len(0) / 3.0)
	return view


## La neblina y la espuma siguen al agua: con el frente de fuego encima la
## neblina se vuelve humo y la espuma, salpicaduras de lava (azules con el
## fuego de la segunda fase); al enfriarse la espuma se apaga. El frente se
## lee del material que la poza muestra ahora (quien quema la arena puede
## haberlo cambiado por una copia).
func _follow_fire() -> void:
	if _pool == null:
		return
	var material := _pool.material_override as ShaderMaterial
	if material == null:
		return
	var at := to_global(landing_point())
	var burnt := _front_at(material, at, &"burn_origin", &"burn_radius")
	var ascended := _front_at(material, at, &"ascend_origin", &"ascend_radius")
	var ash := _number(material, &"ash", 0.0)
	if _mist_paint != null:
		_tint(_mist_paint, mist_color.lerp(smoke_color, burnt))
	if _spray_paint != null:
		var spatter := spatter_color.lerp(ascended_spatter_color, ascended).lerp(smoke_color, ash)
		_tint(_spray_paint, spray_color.lerp(spatter, burnt))
		var splashing := burnt < 0.5 or ash < SPRAY_ASH_CUTOFF
		if _spray.emitting != splashing:
			_spray.emitting = splashing


## Le pone `color` a `paint` solo si cambió (cada cambio de material se manda al renderer).
func _tint(paint: StandardMaterial3D, color: Color) -> void:
	if not paint.albedo_color.is_equal_approx(color):
		paint.albedo_color = color


## Cuánto quemó en `at` (mundo) el frente cuyo origen y radio son los
## uniforms `origin_name` y `radius_name` de `material` (0 = nada, 1 = todo).
func _front_at(material: ShaderMaterial, at: Vector3, origin_name: StringName,
		radius_name: StringName) -> float:
	var radius := _number(material, radius_name, 0.0)
	if radius <= 0.0:
		return 0.0
	var value: Variant = material.get_shader_parameter(origin_name)
	var origin: Vector3 = value if value is Vector3 else Vector3.ZERO
	var edge := maxf(_number(material, &"burn_edge", 9.0), 0.01)
	var reach := Vector2(at.x - origin.x, at.z - origin.z).length()
	return 1.0 - smoothstep(radius - edge, radius, reach)


## Un uniform numérico de `material`, o `fallback` si nadie lo escribió.
func _number(material: ShaderMaterial, parameter: StringName, fallback: float) -> float:
	var value: Variant = material.get_shader_parameter(parameter)
	return float(value) if value is float or value is int else fallback
