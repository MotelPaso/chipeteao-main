class_name AcidPool
extends Node3D
## Charco ácido del pool que deja la lluvia radiactiva: un disco verde que
## corroe a los raiders (el daño crece mientras sigan dentro: corrosión) y
## los frena, y también corroe y frena a los enemigos que lo pisan (llevar a
## la horda por los charcos es la jugada). Se desvanece solo.
##
## A diferencia de BloodPoolFx (solo visual: blood_vial.gd maneja su daño),
## este maneja su propio tick. No hay un arma detrás: el clima lo suelta y se
## olvida, y un charco que necesitara un ticker externo obligaría al director
## a llevar una lista que se filtraría al cambiar de etapa.
##
## A los enemigos les pone veneno por un % de su vida (así el ácido sirve en
## toda la partida) y los frena; nunca a los jefes.

## El disco se construye con radio 1 y se escala, así una malla sirve para
## todos los tamaños de charco.
const BASE_RADIUS: float = 1.0

# Radio, duración y daño por segundo no están aquí: llegan en play() desde el
# nodo Weather (WeatherDirector: acid_pool_radius, acid_pool_lifetime,
# acid_pool_damage_per_second), en scenes/world/RunSystems.tscn > WorldDirector > Weather.

@export_group("Daño")
## Segundos entre aplicaciones de daño; por frame, los números de daño taparían la barra de vida.
@export var tick_interval: float = 0.5
## Corrosión: cuánto sube el daño a un raider por cada golpe seguido dentro del ácido (0.35 = +35 %).
@export var corrosion_per_tick: float = 0.35
## Tope de esa subida (2.0 = hasta el triple de daño).
@export var corrosion_max: float = 2.0
## Segundos fuera del ácido tras los que la corrosión vuelve a cero.
@export var corrosion_memory: float = 1.2
## Velocidad de un raider dentro del charco (0.65 = 65 %).
@export var player_slow: float = 0.65

@export_group("Daño a enemigos")
## Veneno por segundo a un enemigo dentro, como fracción de su vida máxima (0.06 = 6 % por segundo).
@export var enemy_hp_fraction_per_second: float = 0.06
## Mínimo de ese veneno por segundo, para los enemigos con poca vida.
@export var enemy_min_damage_per_second: float = 4.0
## Segundos que dura el veneno después de salir del charco.
@export var enemy_poison_seconds: float = 1.5
## Velocidad de un enemigo dentro del charco (0.55 = 55 %).
@export var enemy_slow: float = 0.55

@export_group("Aspecto")
## Color del disco ácido (lima tóxico: tiene que leerse sobre el pasto).
@export var disc_color: Color = Color(0.78, 1.0, 0.12)
## Opacidad del disco mientras está activo (0-1).
@export var disc_alpha: float = 0.7
## Color del borde oscuro que recorta el charco del suelo.
@export var rim_color: Color = Color(0.12, 0.3, 0.02)
## Opacidad de ese borde (0-1).
@export var rim_alpha: float = 0.75
## Ancho del borde, relativo al radio del charco (0.12 = 12 % más ancho).
@export var rim_width: float = 0.12
## Segundos que tarda el disco en desvanecerse al expirar.
@export var fade_time: float = 0.35

## Corrosión de cada raider, compartida por todos los charcos (pisar de un
## charco a otro no la reinicia): id de instancia -> {"stacks", "last"}.
static var _corrosion: Dictionary = {}

## Radio de daño y daño por segundo de este charco, fijados por play().
var _radius: float = 0.0
var _damage_per_second: float = 0.0
var _left: float = 0.0
var _tick_left: float = 0.0
var _disc: MeshInstance3D = null
var _material: StandardMaterial3D = null
var _rim_material: StandardMaterial3D = null
var _fade: Tween = null
## True entre el inicio del desvanecido y la liberación al pool, así una
## segunda expiración no encola otra liberación para un nodo que quizá ya se
## volvió a adquirir.
var _expiring: bool = false


func _ready() -> void:
	# En grupo para que el director cuente los charcos vivos contra su tope y
	# separe los nuevos, sin guardar una lista que un cambio de etapa dejaría
	# con nodos liberados.
	add_to_group(&"acid_pools")
	_build_visual()
	set_physics_process(false)


## Contrato del pool: charco nuevo en cada adquisición.
func pool_reset() -> void:
	if not is_in_group(&"acid_pools"):
		add_to_group(&"acid_pools")
	_kill_fade()
	_expiring = false
	_left = 0.0
	_tick_left = 0.0
	scale = Vector3.ONE
	_show_full()


func _build_visual() -> void:
	# Borde: un disco algo más ancho y oscuro, justo debajo del charco.
	var rim := MeshInstance3D.new()
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = BASE_RADIUS * (1.0 + rim_width)
	rim_mesh.bottom_radius = rim_mesh.top_radius
	rim_mesh.height = 0.06
	rim_mesh.radial_segments = 24
	rim_mesh.rings = 1
	rim.mesh = rim_mesh
	_rim_material = StandardMaterial3D.new()
	_rim_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rim_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rim_material.albedo_color = Color(rim_color, rim_alpha)
	rim.material_override = _rim_material
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.position.y = -0.015
	add_child(rim)
	_disc = MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = BASE_RADIUS
	mesh.bottom_radius = BASE_RADIUS
	mesh.height = 0.08
	# Teselado explícito: una losa de 8 cm no necesita anillos de altura, y 24
	# lados alcanzan para un disco de un par de metros.
	mesh.radial_segments = 24
	mesh.rings = 1
	_disc.mesh = mesh
	# Material por instancia: el desvanecido escribe el alfa, y un recurso
	# compartido desvanecería todos los charcos del mapa a la vez.
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = Color(disc_color, disc_alpha)
	_disc.material_override = _material
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_disc)


## Forma el charco en `center`. `pool_radius` (metros), `seconds` y `dps`
## vienen del nodo Weather (WeatherDirector), donde se ajustan para todos.
func play(center: Vector3, pool_radius: float, seconds: float, dps: float) -> void:
	global_position = center
	_radius = pool_radius
	_damage_per_second = dps
	_left = seconds
	_tick_left = tick_interval
	_expiring = false
	scale = Vector3(pool_radius, 1.0, pool_radius)
	_show_full()
	set_physics_process(true)


## Charco y borde a su opacidad de siempre.
func _show_full() -> void:
	if _material != null:
		_material.albedo_color = Color(disc_color, disc_alpha)
	if _rim_material != null:
		_rim_material.albedo_color = Color(rim_color, rim_alpha)


func _physics_process(delta: float) -> void:
	if _expiring:
		return
	_left -= delta
	if _left <= 0.0:
		_expire()
		return
	_tick_left -= delta
	if _tick_left > 0.0:
		return
	_tick_left = tick_interval
	_burn_raiders()
	_burn_enemies()


## Raiders dentro del charco, de pie o caídos: un cuerpo tirado en ácido
## sigue en ácido, y a un raider caído hay que sacarlo arrastrando.
func _burn_raiders() -> void:
	var amount := _damage_per_second * tick_interval
	var radius_sq := _radius * _radius
	for group: String in ["player", "downed_players"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			var body := node as Node3D
			if body == null or not body.is_inside_tree():
				continue
			var to_body := body.global_position - global_position
			to_body.y = 0.0
			if to_body.length_squared() > radius_sq:
				continue
			var health := Health.find_in(body)
			if health != null and not health.is_dead:
				# Sin atacante: el ácido no tiene a quién devolverle las espinas.
				health.take_damage(amount * (1.0 + _corrode(body)))
			if body.has_method("set_external_slow"):
				body.call("set_external_slow", &"acid", player_slow, tick_interval + 0.15)
			Juice.burst(body.global_position + Vector3.UP * 0.3, disc_color, 3)


## Sube la corrosión de `body` (una vez por intervalo aunque pise dos
## charcos) y devuelve el extra de daño que lleva.
func _corrode(body: Node3D) -> float:
	var key := body.get_instance_id()
	var now := RunState.run_time
	var entry: Dictionary = _corrosion.get(key, {"stacks": 0.0, "last": -INF})
	var since := now - float(entry["last"])
	if since > corrosion_memory + tick_interval:
		entry["stacks"] = 0.0
	var extra := float(entry["stacks"])
	if since >= tick_interval * 0.9:
		entry["stacks"] = minf(extra + corrosion_per_tick, corrosion_max)
		entry["last"] = now
	_corrosion[key] = entry
	return extra


## Enemigos dentro: veneno por un % de su vida y frenazo. Los jefes no.
func _burn_enemies() -> void:
	var radius_sq := _radius * _radius
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyBase
		if enemy == null or not enemy.can_process() or enemy.is_in_group(&"boss"):
			continue
		var to_enemy := enemy.global_position - global_position
		to_enemy.y = 0.0
		if to_enemy.length_squared() > radius_sq:
			continue
		var health := Health.find_in(enemy)
		if health == null or health.is_dead:
			continue
		var dps := maxf(health.max_hp * enemy_hp_fraction_per_second, enemy_min_damage_per_second)
		enemy.apply_poison(dps, enemy_poison_seconds)
		enemy.apply_slow(enemy_slow, tick_interval + 0.2)


func _expire() -> void:
	if _expiring:
		return
	_expiring = true
	set_physics_process(false)
	_fade = create_tween()
	_fade.set_parallel(true)
	_fade.tween_property(_material, "albedo_color", Color(disc_color, 0.0), fade_time)
	_fade.tween_property(_rim_material, "albedo_color", Color(rim_color, 0.0), fade_time)
	_fade.chain().tween_callback(_release)


func _release() -> void:
	Pools.release(self)


func _kill_fade() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = null
