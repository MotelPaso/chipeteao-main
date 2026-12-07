class_name TempleBrazier
extends Node3D
## Un brasero ceremonial del Templo del sol: un pedestal de piedra tallada con
## un sol en cada cara y, arriba, un cuenco ancho de bronce con su cama de
## carbón. Empieza APAGADO: ignite() lo enciende (con o sin espera) y
## light_now() lo deja encendido al instante, para cuando se salta la
## cinemática.
##
## La piedra y el bronce son un LowPolyMesh (arden con el infierno de Mythos).
## El fuego son dos CPUParticles3D de esferitas (llamas y chispas) con un
## material sin sombreado que suma su color, más una luz que sube de a poco y
## el brillo de las brasas. Todo se arma en _ready desde `shape_seed`; no
## choca con nada.
##
## La espera y la subida de la luz corren en un Tween de este nodo: el menú de
## pausa las detiene, y mientras un WorldFreeze tenga desactivado al brasero
## no avanzan (ni se mueven las llamas). Para que se encienda durante una
## cinemática que congela el mundo, quien lo enciende lo deja vivo con
## WorldFreeze.keep() o WorldFreeze.exempt().

## Grupo de los braseros de una arena: la cinemática de su jefe los enciende
## cuando él aterriza (MythosEntrance) y el harness los cuenta.
const GROUP: StringName = &"arena_brazier"
## Tope de llamas y de chispas: con más, el brasero pasa a ser un incendio caro.
const MAX_PARTICLES: int = 40
## Segundos que vive una llama y una chispa.
const FLAME_LIFETIME: float = 0.8
const SPARK_LIFETIME: float = 1.6
## Lados del cuenco.
const BOWL_SIDES: int = 10
## Alto del capitel del pedestal, en metros.
const CAPITAL_HEIGHT: float = 0.3

@export_group("Forma")
## Semilla de la forma: la misma semilla da el mismo brasero.
@export var shape_seed: int = 0
## Alto del pedestal de piedra, en metros (el cuenco va encima).
@export var pedestal_height: float = 2.4
## Ancho del fuste del pedestal, en metros.
@export var pedestal_width: float = 0.8
## Radio del borde del cuenco, en metros.
@export var bowl_radius: float = 0.95
## Hondo del cuenco, en metros.
@export var bowl_depth: float = 0.55

@export_group("Fuego")
## Llamas a la vez (hasta 40).
@export_range(1, 40) var flame_amount: int = 26
## Chispas a la vez (hasta 40; 0 = sin chispas).
@export_range(0, 40) var spark_amount: int = 12
## Cuánto suben las llamas sobre las brasas, en metros.
@export var flame_height: float = 2.3
## Color de las llamas.
@export var flame_color: Color = Color(1.0, 0.52, 0.14)
## Color del corazón de las llamas (el de cada llama recién nacida).
@export var flame_core_color: Color = Color(1.0, 0.86, 0.45)
## Color de las chispas.
@export var spark_color: Color = Color(1.0, 0.72, 0.3)

@export_group("Luz")
## Color de la luz del fuego.
@export var light_color: Color = Color(1.0, 0.62, 0.3)
## Energía de la luz con el fuego ya encendido.
@export var light_energy: float = 2.8
## Alcance de la luz, en metros.
@export var light_range: float = 9.0
## Fogonazo del encendido: cuántas veces light_energy alcanza la luz justo al
## prender (1 = sin fogonazo), y en cuántos segundos llega a ese punto.
@export var ignite_flare: float = 3.0
@export var flare_seconds: float = 0.15
## Segundos que tarda la luz en bajar del fogonazo a su energía (o en subir a
## ella, sin fogonazo).
@export var fade_in_time: float = 0.8
## Cuánto parpadea la luz encendida (0 = fija, 0.2 = un 20 % arriba y abajo).
@export_range(0.0, 0.5) var flicker: float = 0.12

@export_group("Sonido")
## Fila de Sfx que suena al encenderse (vacío = sin sonido).
@export var ignite_sfx: StringName = &"fireball_blast"
## Ajuste del volumen de ese sonido, en dB (varios braseros juntos suenan fuerte).
@export var ignite_volume_db: float = -6.0

@export_group("Colores")
## Piedra del pedestal.
@export var stone_color: Color = Color(0.62, 0.57, 0.48)
## Relieves, zócalo y capitel del pedestal.
@export var carving_color: Color = Color(0.72, 0.66, 0.55)
## Bronce del cuenco.
@export var bronze_color: Color = Color(0.56, 0.36, 0.18)
## Oro de la franja del cuenco y de los centros de los soles.
@export var gold_color: Color = Color(0.95, 0.74, 0.28)
## Rojo fuego de los rayos de los soles.
@export var ember_color: Color = Color(0.92, 0.36, 0.14)
## Carbón del fondo del cuenco (lo que se ve apagado).
@export var coal_color: Color = Color(0.12, 0.09, 0.08)

var _lit: bool = false
## Cuánto de su energía tiene la luz: sube de 0 a 1 al encenderse.
var _glow: float = 0.0
var _time: float = 0.0
## Un ignite() o light_now() pedido antes de que el brasero estuviera armado.
var _pending_delay: float = -1.0
var _pending_instant: bool = false
var _tween: Tween = null
var _light: OmniLight3D = null
var _flames: CPUParticles3D = null
var _sparks: CPUParticles3D = null
var _embers: MeshInstance3D = null


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	set_process(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	var stone := LowPolyMesh.new(shape_seed)
	var embers := LowPolyMesh.new(shape_seed + 1)
	_build_pedestal(stone)
	var fire_y := _build_bowl(stone, embers, rng)
	add_child(stone.instance("Stone"))
	TempleKit.dress_stone(self)
	_embers = embers.instance("Embers")
	_embers.material_override = ShrineKit.glow_material()
	_embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_embers.visible = false
	add_child(_embers)
	_build_fire(fire_y)
	if _pending_instant:
		light_now()
	elif _pending_delay >= 0.0:
		ignite(_pending_delay)


func _process(delta: float) -> void:
	_time += delta
	var wave := sin(_time * 11.0) * 0.6 + sin(_time * 17.3 + 1.7) * 0.4
	_light.light_energy = light_energy * _glow * (1.0 + flicker * wave)


## Enciende el brasero dentro de `delay` segundos de juego (0 = en el próximo
## cuadro): suena el encendido, arrancan las llamas, la luz da su fogonazo
## (ignite_flare) y en fade_in_time segundos queda en su energía. Encendido,
## no hace nada; si ya estaba por encenderse, vuelve a contar desde ahora.
func ignite(delay: float = 0.0) -> void:
	if _lit:
		return
	if not is_node_ready():
		_pending_delay = maxf(delay, 0.0)
		return
	_kill_tween()
	_tween = create_tween()
	if delay > 0.0:
		_tween.tween_interval(delay)
	_tween.tween_callback(_start_fire.bind(true))
	var flare := maxf(ignite_flare, 1.0)
	if flare > 1.0:
		_tween.tween_method(_set_glow, 0.0, flare, maxf(flare_seconds, 0.01))
	_tween.tween_method(_set_glow, flare if flare > 1.0 else 0.0, 1.0, maxf(fade_in_time, 0.01))


## True si ya está encendido (la espera de ignite() no cuenta).
func is_lit() -> bool:
	return _lit


## Lo deja encendido del todo al instante, con las llamas ya altas, sin
## sonido ni espera: para cuando se salta la cinemática.
func light_now() -> void:
	if not is_node_ready():
		_pending_instant = true
		return
	_kill_tween()
	if not _lit:
		_flames.preprocess = FLAME_LIFETIME
		if _sparks != null:
			_sparks.preprocess = SPARK_LIFETIME
		_start_fire(false)
	_set_glow(1.0)


## Arranca las llamas, las chispas y las brasas; `with_sound` decide si suena.
func _start_fire(with_sound: bool) -> void:
	_lit = true
	_flames.emitting = true
	if _sparks != null:
		_sparks.emitting = true
	_embers.visible = true
	_light.visible = true
	set_process(flicker > 0.0)
	if with_sound and ignite_sfx != &"":
		Sfx.play(ignite_sfx, ignite_volume_db)


## La luz sube con el fuego: `value` va de 0 (recién encendido) a 1.
func _set_glow(value: float) -> void:
	_glow = value
	_light.light_energy = light_energy * _glow


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


## El pedestal: un zócalo de dos escalones, el fuste con un sol en cada cara y
## el capitel abierto hacia arriba con una franja de oro.
func _build_pedestal(mesh: LowPolyMesh) -> void:
	var half := pedestal_width * 0.5
	var base_top := ShrineKit.plinth(mesh, Vector3.ZERO, (half + 0.3) * sqrt(2.0), 2, 0.2, 0.86, 4,
			stone_color, carving_color, PI * 0.25)
	var shaft := maxf(pedestal_height - base_top - CAPITAL_HEIGHT, 0.4)
	TempleCarving.frustum(mesh, Vector3(0.0, base_top - 0.02, 0.0), shaft + 0.04,
			Vector2(half, half), Vector2(half, half) * 0.86, stone_color, stone_color)
	var face := lerpf(half, half * 0.86, 0.55)
	for normal: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]:
		TempleCarving.sun_disc(mesh, normal * (face - 0.01) + Vector3.UP * (base_top + shaft * 0.55),
				normal, Vector3.UP, half * 0.55, 0.07, carving_color, gold_color, ember_color)
	var capital := base_top + shaft
	TempleCarving.frustum(mesh, Vector3(0.0, capital, 0.0), CAPITAL_HEIGHT,
			Vector2(half, half) * 0.95, Vector2(half, half) * 1.3, carving_color, carving_color)
	TempleCarving.frustum(mesh, Vector3(0.0, capital + CAPITAL_HEIGHT * 0.3, 0.0), 0.08,
			Vector2.ONE * half * 1.16, Vector2.ONE * half * 1.16, gold_color, gold_color)


## El cuenco de bronce sobre el capitel: cuello, panza, borde con una franja
## de oro, la pared de adentro y la cama de carbón. Las brasas que brillan van
## a `embers`, escondidas hasta encender. Devuelve la altura del fuego.
func _build_bowl(mesh: LowPolyMesh, embers: LowPolyMesh, rng: RandomNumberGenerator) -> float:
	var foot := Vector3(0.0, pedestal_height - 0.05, 0.0)
	var rim_y := pedestal_height + bowl_depth
	var neck := mesh.ring(foot, bowl_radius * 0.34, BOWL_SIDES)
	var belly := mesh.ring(foot + Vector3.UP * bowl_depth * 0.4, bowl_radius * 0.7, BOWL_SIDES)
	var band := mesh.ring(Vector3(0.0, rim_y - 0.14, 0.0), bowl_radius * 0.97, BOWL_SIDES)
	var rim := mesh.ring(Vector3(0.0, rim_y, 0.0), bowl_radius, BOWL_SIDES)
	mesh.band(neck, belly, bronze_color.darkened(0.1))
	mesh.band(belly, band, bronze_color)
	mesh.band(band, rim, gold_color)
	ShrineKit.annulus(mesh, Vector3(0.0, rim_y, 0.0), bowl_radius * 0.86, bowl_radius,
			BOWL_SIDES, bronze_color.lightened(0.1))
	var bed_y := rim_y - bowl_depth * 0.55
	var bed := mesh.ring(Vector3(0.0, bed_y, 0.0), bowl_radius * 0.68, BOWL_SIDES)
	var lip := mesh.ring(Vector3(0.0, rim_y, 0.0), bowl_radius * 0.86, BOWL_SIDES)
	ShrineKit.inner_wall(mesh, bed, lip, bronze_color.darkened(0.35))
	var below := Vector3(0.0, bed_y - 1.0, 0.0)
	mesh.cap(bed, coal_color, below)
	# Las brasas: un disco y unos carbones encendidos, apenas sobre la cama.
	embers.cap(embers.ring(Vector3(0.0, bed_y + 0.02, 0.0), bowl_radius * 0.64, BOWL_SIDES),
			flame_color.darkened(0.25), below)
	for _lump in 4:
		var angle := rng.randf() * TAU
		var reach := rng.randf_range(0.0, bowl_radius * 0.4)
		embers.blob(Vector3(cos(angle) * reach, bed_y + 0.06, sin(angle) * reach),
				Vector3(0.16, 0.08, 0.14) * bowl_radius / 0.95, flame_core_color, 5, 3, 0.15)
	return bed_y + 0.12


## Las llamas y las chispas, quietas hasta encender, y la luz apagada.
func _build_fire(fire_y: float) -> void:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.vertex_color_use_as_albedo = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flames = _particles("Flames", fire_y, clampi(flame_amount, 1, MAX_PARTICLES), FLAME_LIFETIME,
			_sphere(bowl_radius * 0.26, bowl_radius * 0.62, look))
	_flames.emission_sphere_radius = bowl_radius * 0.42
	_flames.spread = 12.0
	_flames.gravity = Vector3(0.0, flame_height * 1.6, 0.0)
	_flames.initial_velocity_min = flame_height * 0.35
	_flames.initial_velocity_max = flame_height * 0.7
	_flames.scale_amount_min = 0.8
	_flames.scale_amount_max = 1.25
	_flames.scale_amount_curve = _curve([Vector2(0.0, 0.7), Vector2(0.25, 1.0), Vector2(1.0, 0.1)])
	var fade := flame_color.darkened(0.45)
	_flames.color_ramp = _ramp(PackedFloat32Array([0.0, 0.3, 0.7, 1.0]), PackedColorArray([
			Color(flame_core_color, 0.95), Color(flame_color, 0.9), Color(fade, 0.5),
			Color(fade, 0.0)]))
	if spark_amount > 0:
		_sparks = _particles("Sparks", fire_y + 0.1, clampi(spark_amount, 1, MAX_PARTICLES),
				SPARK_LIFETIME, _sphere(0.045, 0.09, look))
		_sparks.emission_sphere_radius = bowl_radius * 0.35
		_sparks.spread = 28.0
		_sparks.gravity = Vector3(0.0, 0.8, 0.0)
		_sparks.initial_velocity_min = flame_height * 0.9
		_sparks.initial_velocity_max = flame_height * 1.8
		_sparks.damping_min = 0.4
		_sparks.damping_max = 0.9
		_sparks.scale_amount_curve = _curve([Vector2(0.0, 1.0), Vector2(1.0, 0.0)])
		_sparks.color_ramp = _ramp(PackedFloat32Array([0.0, 0.6, 1.0]), PackedColorArray([
				Color(spark_color, 1.0), Color(spark_color, 0.8), Color(fade, 0.0)]))
	_light = OmniLight3D.new()
	_light.name = "Light"
	_light.light_color = light_color
	_light.light_energy = 0.0
	_light.omni_range = light_range
	_light.shadow_enabled = false
	_light.visible = false
	_light.position = Vector3(0.0, fire_y + flame_height * 0.4, 0.0)
	add_child(_light)


## Un emisor de esferitas que suben, apagado, colgado a la altura `y`.
func _particles(node_name: String, y: float, count: int, lifetime: float,
		draw: Mesh) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.name = node_name
	particles.emitting = false
	particles.amount = count
	particles.lifetime = lifetime
	particles.lifetime_randomness = 0.3
	particles.mesh = draw
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.direction = Vector3.UP
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.position = Vector3(0.0, y, 0.0)
	add_child(particles)
	return particles


## Una esferita de pocas caras (6 × 3) para las partículas.
func _sphere(radius: float, height: float, look: Material) -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = height
	sphere.radial_segments = 6
	sphere.rings = 3
	sphere.material = look
	return sphere


func _curve(points: Array[Vector2]) -> Curve:
	var curve := Curve.new()
	for point: Vector2 in points:
		curve.add_point(point)
	return curve


func _ramp(offsets: PackedFloat32Array, colors: PackedColorArray) -> Gradient:
	var ramp := Gradient.new()
	ramp.offsets = offsets
	ramp.colors = colors
	return ramp
