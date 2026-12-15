class_name TornadoStorm
extends RefCounted
## El tornado: un embudo (TornadoFunnel) que nace cerca de un raider y lo
## persigue despacio (se le puede escapar corriendo). Todo lo que ve dentro
## de tornado_pull_radius lo arrastra en espiral hacia su centro: raiders,
## enemigos y gemas de XP. Lo que llega al centro queda atrapado: sube
## girando por el embudo y, tras unos segundos, sale volando por los aires
## (los enemigos reciben un golpe al caer). Un raider atrapado es
## INVULNERABLE mientras gira y mientras vuela, hasta tocar el suelo
## (AirborneGuard). Al terminar suelta todo lo que lleva y se deshace.
## Los enemigos atrapados viajan apagados (sin IA ni colisión) pegados al
## terreno, como en la ola del tsunami: solo su dibujo sube, así ningún
## cuerpo queda en el aire. Los jefes no se mueven.
## Los números son exports del nodo Weather (grupo «Tornado»).

## Id de la fuerza sobre el raider (Player.set_external_flow).
const FLOW_ID: StringName = &"tornado"
## Motivo con que apaga a los enemigos que lleva (EnemyBase.add_hold).
const HOLD: StringName = &"tornado"
## Cada cuánto (segundos) arrastra a la horda y levanta polvo.
const PULL_INTERVAL: float = 0.1
const DUST_INTERVAL: float = 0.2
const SHAKE_INTERVAL: float = 0.3
## Distancias de aterrizaje que prueba, como fracción de la elegida, hasta
## encontrar suelo caminable.
const LANDING_TRIES: Array[float] = [1.0, 0.75, 0.5, 0.25]
## Rumbos (radianes respecto al deseado) que prueba para rodear obstáculos, y
## cuántos metros adelante mira.
const NAV_OFFSETS: Array[float] = [0.0, 0.45, -0.45, 0.9, -0.9]
const NAV_LOOKAHEAD: float = 3.0

var _host: WeatherDirector
var _layout: StageLayout
## RNG propio: el sorteo de vuelos no gasta dados del RNG de la partida.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _funnel: TornadoFunnel = null
var _center: Vector3 = Vector3.ZERO
var _heading: Vector2 = Vector2.RIGHT
var _target: Node3D = null
var _time: float = 0.0
var _color: Color = Color.WHITE
## Raiders atrapados: cuerpo -> {"angle", "t", "hold"}.
var _held_raiders: Dictionary = {}
## Raiders lanzados hace poco: cuerpo -> segundos sin poder volver a entrar.
var _cooldowns: Dictionary = {}
## Enemigos atrapados: {"enemy", "angle", "t", "hold", "offset", "lift"}.
var _held_enemies: Array[Dictionary] = []
## Enemigos en vuelo: {"enemy", "from", "to", "t", "start_lift", "offset"}.
var _flying: Array[Dictionary] = []
var _pull_left: float = 0.0
var _dust_left: float = 0.0
var _shake_left: float = 0.0
var _ending: bool = false
## Cuentas para la línea "Tornado:" del log (el soak la lee).
var _caught_enemies: int = 0
var _caught_raiders: int = 0
## Raiders lanzados: invulnerables hasta que aterrizan.
var _air_guard: AirborneGuard = AirborneGuard.new()


func _init(host: WeatherDirector, layout: StageLayout) -> void:
	_host = host
	_layout = layout


## Nace cerca de `target`, al que persigue. Devuelve false si no encontró
## suelo donde nacer.
func start(target: Node3D, color: Color) -> bool:
	_rng.seed = randi()
	_target = target
	_color = color
	var origin := target.global_position if target != null else Vector3.ZERO
	var at := _layout.rain_point(origin, _host.tornado_spawn_min_distance,
			_host.tornado_spawn_max_distance)
	if at == Vector3.INF:
		# Anillo tapado: cualquier punto libre lejos de un jugador (nunca falla).
		at = _layout.event_point(_host.tornado_spawn_min_distance,
				_host.tornado_spawn_max_distance)
	if at == Vector3.INF:
		return false
	_center = Vector3(at.x, _layout.terrain_height(Vector2(at.x, at.z)), at.z)
	var to_target := Vector2(origin.x - at.x, origin.z - at.z)
	_heading = to_target.normalized() if to_target.length_squared() > 0.01 else Vector2.RIGHT
	_funnel = TornadoFunnel.spawn(_host, _center, _rng.randi())
	return true


## Un frame. `time_left` (segundos que le quedan al clima): en los últimos
## tornado_fade_time deja de atrapar, suelta lo que lleva y se deshace.
func tick(delta: float, time_left: float) -> void:
	_time += delta
	if not _ending and time_left <= _host.tornado_fade_time:
		_begin_ending()
	if not _ending:
		_move(delta)
	_tick_raiders(delta)
	_air_guard.tick(delta)
	_tick_enemies(delta)
	_tick_flights(delta)
	_tick_gems(delta)
	_tick_feel(delta)


## Fin del clima o de la etapa (o de la partida): suelta todo YA, sin daño
## ni efectos (la arena puede estar yéndose), y el embudo se deshace. El final
## natural ya lanzó todo antes, en _begin_ending.
func stop() -> void:
	print("Tornado: caught %d enemies, %d raiders" % [_caught_enemies, _caught_raiders])
	for body: Variant in _held_raiders.keys():
		_clear_raider(body)
	_held_raiders.clear()
	for held: Dictionary in _held_enemies:
		var enemy := _enemy_of(held)
		if enemy != null:
			_wake(enemy)
	_held_enemies.clear()
	for flight: Dictionary in _flying:
		var enemy := _enemy_of(flight)
		if enemy == null:
			continue
		if enemy.is_inside_tree():
			_place_enemy(enemy, flight["to"], float(flight["offset"]))
		_wake(enemy)
	_flying.clear()
	_begin_ending()


func _begin_ending() -> void:
	if _ending:
		return
	_ending = true
	for body: Variant in _held_raiders.keys():
		if is_instance_valid(body) and (body as Node).is_inside_tree():
			_fling_raider(body)
		else:
			_clear_raider(body)
	_held_raiders.clear()
	for i in range(_held_enemies.size() - 1, -1, -1):
		var enemy := _enemy_of(_held_enemies[i])
		if enemy != null and enemy.is_inside_tree():
			_fling_enemy(_held_enemies[i])
		elif enemy != null:
			_wake(enemy)
	_held_enemies.clear()
	if _funnel != null and is_instance_valid(_funnel):
		_funnel.dissipate(_host.tornado_fade_time)


## --- movimiento --------------------------------------------------------------

## Persigue a su raider con giro limitado y un vaivén propio; si el paso
## siguiente no es caminable, se da vuelta.
func _move(delta: float) -> void:
	# Un raider caído sale del grupo "player": el tornado busca a otro en pie en
	# vez de quedarse girando sobre el cuerpo que los demás quieren reanimar.
	if _target == null or not is_instance_valid(_target) or not _target.is_inside_tree() \
			or not _target.is_in_group(&"player"):
		_target = Coop.random_player(_host.get_tree())
	var wish := _heading
	if _target != null:
		var to_target := Vector2(_target.global_position.x - _center.x,
				_target.global_position.z - _center.z)
		if to_target.length_squared() > 0.01:
			wish = to_target.normalized()
	wish = wish.rotated(sin(_time * 0.7) * _host.tornado_wander)
	var turn := clampf(_heading.angle_to(wish), -_host.tornado_turn_speed * delta,
			_host.tornado_turn_speed * delta)
	_heading = _heading.rotated(turn)
	var here := Vector2(_center.x, _center.z)
	# Lejos de su jugador acelera para alcanzarlo; cerca va a tornado_speed
	# (más lento que correr: se le puede escapar).
	var speed := _host.tornado_speed
	if _target != null and Vector2(_target.global_position.x - here.x,
			_target.global_position.z - here.y).length() > _host.tornado_catchup_distance:
		speed = _host.tornado_catchup_speed
	var step := speed * delta
	# Rodea lo que no es caminable probando rumbos cada vez más abiertos
	# (mira unos metros adelante, no solo el paso de este frame).
	var moved := false
	for offset: float in NAV_OFFSETS:
		var heading := _heading.rotated(offset)
		if _layout.walkable_xz(here + heading * NAV_LOOKAHEAD):
			here += heading * step
			moved = true
			break
	if not moved:
		# Agua, rocas o un muro entre los dos: es un tornado, cruza derecho
		# hacia su jugador (nunca se aleja rodeando).
		var straight := wish if _target == null else Vector2(
				_target.global_position.x - here.x, _target.global_position.z - here.y).normalized()
		_heading = straight
		here += straight * step
	var next := here
	_center = Vector3(next.x, _layout.terrain_height(next), next.y)
	if _funnel != null and is_instance_valid(_funnel):
		_funnel.follow(_center)


## --- raiders -----------------------------------------------------------------

func _tick_raiders(delta: float) -> void:
	for body: Variant in _cooldowns.keys():
		var left := float(_cooldowns[body]) - delta
		if left <= 0.0 or not is_instance_valid(body):
			_cooldowns.erase(body)
		else:
			_cooldowns[body] = left
	for body: Variant in _held_raiders.keys():
		_spin_raider(body, delta)
	if _ending:
		return
	for node: Node in _host.get_tree().get_nodes_in_group(&"player"):
		var body := node as Node3D
		if body == null or _held_raiders.has(body) or _cooldowns.has(body):
			continue
		var offset := Vector2(body.global_position.x - _center.x, body.global_position.z - _center.z)
		var distance := offset.length()
		if distance <= _host.tornado_capture_radius:
			_held_raiders[body] = {"angle": offset.angle(), "t": 0.0,
					"hold": _host.tornado_player_hold}
			_caught_raiders += 1
			Juice.shake(_host.tornado_shake_strength * 2.0, 0.4)
		elif distance <= _host.tornado_pull_radius and body.has_method("set_external_flow"):
			body.call("set_external_flow", FLOW_ID, _pull_vector(offset, distance,
					_host.tornado_pull_speed))


## Atrapado: sube girando alrededor del centro sin control; al acabar su
## tiempo sale volando.
func _spin_raider(body: Variant, delta: float) -> void:
	if not is_instance_valid(body) or not (body as Node).is_in_group(&"player"):
		_held_raiders.erase(body)
		return
	var raider := body as Node3D
	var state: Dictionary = _held_raiders[body]
	state["t"] = float(state["t"]) + delta
	state["angle"] = float(state["angle"]) + _host.tornado_spin_speed * delta
	var t := float(state["t"])
	if t >= float(state["hold"]):
		_held_raiders.erase(body)
		_fling_raider(body)
		return
	var height := minf(t * _host.tornado_rise_speed, _host.tornado_player_height)
	var radius := 1.4 + height * 0.15
	var angle := float(state["angle"])
	var goal := _center + Vector3(cos(angle) * radius, height + 0.5, sin(angle) * radius)
	var step := (goal - raider.global_position) / maxf(delta, 0.001)
	step = step.limit_length(40.0)
	raider.call("set_external_flow", FLOW_ID, Vector3(step.x, 0.0, step.z), 400.0, true)
	raider.call("set_external_lift", FLOW_ID, step.y)
	# Dentro del tornado nada te golpea.
	var health := Health.find_in(raider)
	if health != null:
		health.guard_for(AirborneGuard.RENEW_SECONDS)
	var rig := raider.get("seal_rig") as SealRig
	if rig != null:
		rig.set_weather_pose(Vector2(sin(t * 9.0), cos(t * 7.0)) * 0.35, t * 14.0)


## Sale volando hacia afuera y hacia arriba (con daño solo si tornado_player_damage > 0).
func _fling_raider(body: Variant) -> void:
	_clear_raider(body)
	if not is_instance_valid(body):
		return
	var raider := body as Node3D
	_cooldowns[raider] = _host.tornado_player_cooldown
	var knockback := raider.get_node_or_null(^"Knockback") as PlayerKnockback
	if knockback != null:
		# Hacia afuera del embudo, pero hacia donde haya suelo (nunca al vacío).
		var from := Vector2(raider.global_position.x, raider.global_position.z)
		var out := AirborneGuard.safe_direction(_layout, from,
				from - Vector2(_center.x, _center.z))
		raider.set("velocity", Vector3.ZERO)
		knockback.launch_from(raider.global_position - Vector3(out.x, 0.0, out.y),
				_host.tornado_player_fling_speed, _host.tornado_player_fling_lift)
	# Invulnerable hasta aterrizar (el daño del lanzamiento, si lo hay, entra
	# antes de la protección: con tornado_player_damage en 0 no hay ninguno).
	var health := Health.find_in(raider)
	if health != null and not health.is_dead and _host.tornado_player_damage > 0.0:
		health.take_damage(_host.tornado_player_damage)
	_air_guard.add(raider)
	Juice.burst(raider.global_position, _color, _host.tornado_dust_count * 2)
	Juice.shake(_host.tornado_shake_strength * 2.5, 0.5)


func _clear_raider(body: Variant) -> void:
	if not is_instance_valid(body):
		return
	var raider := body as Node
	if raider.has_method("clear_external_flow"):
		raider.call("clear_external_flow", FLOW_ID)
	var rig := raider.get("seal_rig") as SealRig
	if rig != null:
		rig.set_weather_pose(Vector2.ZERO, 0.0)


## --- enemigos ----------------------------------------------------------------

func _tick_enemies(delta: float) -> void:
	for i in range(_held_enemies.size() - 1, -1, -1):
		var held := _held_enemies[i]
		var enemy := _enemy_of(held)
		if enemy == null or Health.find_in(enemy) == null or Health.find_in(enemy).is_dead:
			_held_enemies.remove_at(i)
			if enemy != null:
				_wake(enemy)
			continue
		held["t"] = float(held["t"]) + delta
		var t := float(held["t"])
		var lift := minf(t * _host.tornado_rise_speed * 1.6, _host.tornado_enemy_height)
		held["lift"] = lift
		held["angle"] = float(held["angle"]) + _host.tornado_spin_speed * delta \
				* (1.3 - 0.5 * lift / maxf(_host.tornado_enemy_height, 0.1))
		var angle := float(held["angle"])
		var radius := 1.2 + lift * 0.4
		_place_enemy(enemy, Vector2(_center.x + cos(angle) * radius,
				_center.z + sin(angle) * radius), float(held["offset"]))
		enemy.set_visual_lift(lift)
		enemy.rotate_y(_host.tornado_spin_speed * 3.0 * delta)
		if t >= float(held["hold"]):
			_held_enemies.remove_at(i)
			_fling_enemy(held)
	_pull_left -= delta
	if _ending or _pull_left > 0.0:
		return
	_pull_left = PULL_INTERVAL
	_pull_enemies()


## Arrastra en espiral a los enemigos cercanos y atrapa a los que llegan al
## centro, hasta tornado_max_captured a la vez.
func _pull_enemies() -> void:
	var pull_sq := _host.tornado_pull_radius * _host.tornado_pull_radius
	for node: Node in _host.get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyBase
		if enemy == null or not enemy.can_process() or _immovable(enemy):
			continue
		var offset := Vector2(enemy.global_position.x - _center.x,
				enemy.global_position.z - _center.z)
		var distance_sq := offset.length_squared()
		if distance_sq > pull_sq:
			continue
		var distance := sqrt(distance_sq)
		if distance <= _host.tornado_capture_radius \
				and _held_enemies.size() + _flying.size() < _host.tornado_max_captured:
			_capture_enemy(enemy, offset)
			continue
		enemy.apply_hit_impact(_pull_vector(offset, distance, _host.tornado_enemy_pull), 1.0, 0.0)


func _capture_enemy(enemy: EnemyBase, offset: Vector2) -> void:
	var ground := _layout.terrain_height(Vector2(enemy.global_position.x, enemy.global_position.z))
	enemy.add_hold(HOLD)
	_caught_enemies += 1
	_held_enemies.append({
		"enemy": enemy, "angle": offset.angle(), "t": 0.0, "lift": 0.0,
		"hold": _rng.randf_range(_host.tornado_enemy_hold_min, _host.tornado_enemy_hold_max),
		"offset": maxf(enemy.global_position.y - ground, 0.0),
	})


## Sale despedido hacia afuera: elige dónde cae (en suelo caminable) y vuela
## en parábola hasta allí.
func _fling_enemy(held: Dictionary) -> void:
	var enemy := _enemy_of(held)
	if enemy == null:
		return
	var from := Vector2(enemy.global_position.x, enemy.global_position.z)
	var out := from - Vector2(_center.x, _center.z)
	out = out.normalized() if out.length_squared() > 0.01 else Vector2.RIGHT.rotated(_rng.randf() * TAU)
	var reach := _rng.randf_range(_host.tornado_fling_min, _host.tornado_fling_max)
	var to := from
	for fraction: float in LANDING_TRIES:
		var spot := from + out * reach * fraction
		if _layout.walkable_xz(spot):
			to = spot
			break
	_flying.append({
		"enemy": enemy, "from": from, "to": to, "t": 0.0,
		"start_lift": float(held.get("lift", 0.0)), "offset": float(held["offset"]),
	})


func _tick_flights(delta: float) -> void:
	for i in range(_flying.size() - 1, -1, -1):
		var flight := _flying[i]
		var enemy := _enemy_of(flight)
		if enemy == null:
			_flying.remove_at(i)
			continue
		flight["t"] = float(flight["t"]) + delta
		var f := clampf(float(flight["t"]) / maxf(_host.tornado_fling_time, 0.05), 0.0, 1.0)
		var xz: Vector2 = (flight["from"] as Vector2).lerp(flight["to"], f)
		_place_enemy(enemy, xz, float(flight["offset"]))
		var lift := float(flight["start_lift"]) * (1.0 - f) \
				+ _host.tornado_fling_apex * 4.0 * f * (1.0 - f)
		enemy.set_visual_lift(lift)
		enemy.rotate_y(_host.tornado_spin_speed * 2.0 * delta)
		if f >= 1.0:
			_flying.remove_at(i)
			_land(enemy)


## Aterriza: despierta, se lleva el golpe de la caída y levanta polvo.
func _land(enemy: EnemyBase) -> void:
	_wake(enemy)
	var health := Health.find_in(enemy)
	if health != null and not health.is_dead:
		health.take_damage(health.max_hp * _host.tornado_enemy_fall_damage)
	Juice.burst(enemy.global_position, _color, _host.tornado_dust_count)


func _wake(enemy: EnemyBase) -> void:
	enemy.set_visual_lift(0.0)
	enemy.remove_hold(HOLD)


## El cuerpo en `xz`, a ras del terreno más su altura de siempre.
func _place_enemy(enemy: EnemyBase, xz: Vector2, offset: float) -> void:
	enemy.global_position = Vector3(xz.x, _layout.terrain_height(xz) + offset, xz.y)


## Jefes, siervos poseídos y enterrados no se mueven.
static func _immovable(enemy: EnemyBase) -> bool:
	return enemy.is_in_group(&"boss") or enemy.is_in_group(EnemyBase.POSSESSED_GROUP) \
			or enemy.is_in_group(&"burrowed")


## --- gemas y sensación -------------------------------------------------------

## Las gemas en el suelo giran alrededor del tornado y se acercan a su base:
## el tornado se las lleva consigo mientras se mueve.
func _tick_gems(delta: float) -> void:
	if _ending:
		return
	var pull_sq := _host.tornado_pull_radius * _host.tornado_pull_radius
	for node: Node in _host.get_tree().get_nodes_in_group(XpGem.LIVE_GROUP):
		var gem := node as XpGem
		if gem == null or not _gem_on_ground(gem):
			continue
		var offset := Vector2(gem.global_position.x - _center.x, gem.global_position.z - _center.z)
		if offset.length_squared() > pull_sq:
			continue
		var old_ground := _layout.terrain_height(Vector2(gem.global_position.x, gem.global_position.z))
		var radius := maxf(offset.length() - _host.tornado_enemy_pull * delta, 1.2)
		offset = offset.normalized().rotated(_host.tornado_gem_spin * delta) * radius
		var xz := Vector2(_center.x, _center.z) + offset
		gem.global_position = Vector3(xz.x,
				_layout.terrain_height(xz) + gem.global_position.y - old_ground, xz.y)


## La gema está quieta en el suelo (ni volando hacia un raider ni recogida).
static func _gem_on_ground(gem: XpGem) -> bool:
	if gem.has_method(&"can_merge"):
		return bool(gem.call(&"can_merge"))
	return not bool(gem.get(&"_homing")) and not bool(gem.get(&"_collected"))


## Polvo en la base y temblor de cámara según lo cerca que esté el raider más
## cercano.
func _tick_feel(delta: float) -> void:
	_dust_left -= delta
	if _dust_left <= 0.0 and not _ending:
		_dust_left = DUST_INTERVAL
		var angle := _rng.randf() * TAU
		Juice.burst(_center + Vector3(cos(angle) * 2.5, 0.3, sin(angle) * 2.5), _color,
				_host.tornado_dust_count)
	_shake_left -= delta
	if _shake_left > 0.0:
		return
	_shake_left = SHAKE_INTERVAL
	var nearest := INF
	for node: Node in _host.get_tree().get_nodes_in_group(&"player"):
		var body := node as Node3D
		if body != null:
			nearest = minf(nearest, sqrt(WeatherDirector._flat_distance_sq(body.global_position,
					_center)))
	if nearest < _host.tornado_shake_range:
		Juice.shake(_host.tornado_shake_strength * (1.0 - nearest / _host.tornado_shake_range),
				SHAKE_INTERVAL * 1.5)


## Arrastre en espiral: hacia el centro y de costado, más fuerte cuanto más
## cerca (en m/s).
func _pull_vector(offset: Vector2, distance: float, strength: float) -> Vector3:
	if distance < 0.01:
		return Vector3.ZERO
	var inward := -offset / distance
	var side := Vector2(-inward.y, inward.x)
	# En el borde del arrastre tira al 30 %; en el centro, con todo.
	var k := 1.0 - clampf(distance / maxf(_host.tornado_pull_radius, 0.1), 0.0, 1.0) * 0.7
	var pull := (inward + side * 0.7) * strength * k
	return Vector3(pull.x, 0.0, pull.y)


## El enemigo de una entrada, o null si ya no existe.
static func _enemy_of(entry: Dictionary) -> EnemyBase:
	var enemy: Variant = entry["enemy"]
	if not is_instance_valid(enemy):
		return null
	return enemy as EnemyBase
