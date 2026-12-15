class_name Earthquake
extends RefCounted
## El terremoto: toda la imagen del mundo se mueve (QuakeScreen) y el HUD
## tiembla aparte; el suelo arrastra a cada raider hacia un lado que va
## cambiando (tiene que caminar en contra) y su cuerpo se bambolea. Cada pocos
## segundos llega un sacudón: la pantalla salta, cada raider sale despedido
## a un lado con un saltito y queda tambaleando (más lento) un momento, se
## abre una grieta bajo sus pies y los enemigos cercanos también tropiezan.
## Empieza y termina suave (earthquake_ramp_seconds). Los números son exports
## del nodo Weather (grupo «Terremoto»); este ayudante solo los lee.

## Id de la fuerza y del freno sobre el raider (Player.set_external_flow).
const FLOW_ID: StringName = &"quake"

var _host: WeatherDirector
## RNG propio: el ritmo de los sacudones no gasta dados del RNG de la partida.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _screen: QuakeScreen = null
var _time: float = 0.0
var _shake_left: float = 0.0
var _dust_left: float = 0.0
var _jolt_left: float = 0.0
## 0-1: cuánto queda del último sacudón (decae con earthquake_jolt_decay).
var _jolt: float = 0.0
var _color: Color = Color.WHITE


func _init(host: WeatherDirector) -> void:
	_host = host


func start(dust_color: Color) -> void:
	_rng.seed = randi()
	_color = dust_color
	_screen = QuakeScreen.spawn(_host)
	# El primer sacudón llega pronto, cuando el temblor ya se siente.
	_jolt_left = _host.earthquake_ramp_seconds + _rng.randf_range(0.3, 1.0)


## Un frame. `time_left` (segundos que le quedan al clima) da el final suave.
func tick(delta: float, time_left: float) -> void:
	_time += delta
	var envelope := _envelope(time_left)
	_jolt = maxf(_jolt - _host.earthquake_jolt_decay * delta, 0.0)
	_tick_jolts(delta, envelope)
	_tick_camera(delta, envelope)
	_tick_screen(envelope)
	_tick_raiders(envelope)
	_tick_dust(delta)


## Lo deja todo quieto: pantalla, HUD, fuerzas y bamboleo.
func stop() -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.queue_free()
	_screen = null
	_host.get_tree().call_group("hud", "set_quake_offset", Vector2.ZERO)
	for body: Node3D in _host.get_tree().get_nodes_in_group(&"player"):
		if body.has_method("clear_external_flow"):
			body.call("clear_external_flow", FLOW_ID)
		var rig := body.get("seal_rig") as SealRig
		if rig != null:
			rig.set_weather_pose(Vector2.ZERO, 0.0)


## 0-1: sube en earthquake_ramp_seconds al empezar y baja igual al terminar.
func _envelope(time_left: float) -> float:
	var ramp := maxf(_host.earthquake_ramp_seconds, 0.01)
	var rise := clampf(_time / ramp, 0.0, 1.0)
	var fall := clampf(time_left / ramp, 0.0, 1.0)
	return smoothstep(0.0, 1.0, minf(rise, fall))


func _tick_camera(delta: float, envelope: float) -> void:
	_shake_left -= delta
	if _shake_left > 0.0:
		return
	_shake_left = _host.earthquake_shake_interval
	Juice.shake(_host.earthquake_shake_strength * envelope)


## La imagen del mundo y el HUD: dos senos desfasados dan un vaivén que no se
## repite a la vista; el sacudón lo multiplica.
func _tick_screen(envelope: float) -> void:
	var boost := envelope * (1.0 + _jolt * _host.earthquake_jolt_screen)
	var phase := _time * _host.earthquake_screen_hz * TAU
	var wave := Vector2(sin(phase) * 0.6 + sin(phase * 2.3 + 1.1) * 0.4,
			cos(phase * 1.3) * 0.6 + sin(phase * 3.1 + 0.4) * 0.4)
	var shift := wave * _host.earthquake_screen_shift * boost
	var tilt := sin(phase * 0.7 + 0.5) * deg_to_rad(_host.earthquake_screen_tilt_deg) * boost
	if _screen != null and is_instance_valid(_screen):
		_screen.set_motion(shift, tilt, _jolt * envelope)
	var hud_phase := _time * _host.earthquake_hud_hz * TAU
	_host.get_tree().call_group("hud", "set_quake_offset", Vector2(
			sin(hud_phase), cos(hud_phase * 1.3)) * _host.earthquake_hud_amplitude * boost)


## El suelo arrastra a cada raider hacia un rumbo que gira despacio, y su
## cuerpo se bambolea (más fuerte justo después de un sacudón).
func _tick_raiders(envelope: float) -> void:
	var index := 0
	for body: Node3D in _host.get_tree().get_nodes_in_group(&"player"):
		index += 1
		var offset := float(index) * 2.1
		var heading := _time * _host.earthquake_sway_turn + offset
		var pulse := 0.6 + 0.4 * sin(_time * 3.1 + offset)
		var sway := Vector3(cos(heading), 0.0, sin(heading)) \
				* _host.earthquake_sway_speed * pulse * envelope
		if body.has_method("set_external_flow"):
			body.call("set_external_flow", FLOW_ID, sway)
		var rig := body.get("seal_rig") as SealRig
		if rig != null:
			var amount := deg_to_rad(_host.earthquake_wobble_deg) * envelope * (1.0 + _jolt)
			rig.set_weather_pose(Vector2(sin(_time * 7.3 + offset),
					sin(_time * 5.9 + offset * 1.7)) * amount, 0.0)


func _tick_jolts(delta: float, envelope: float) -> void:
	_jolt_left -= delta
	if _jolt_left > 0.0:
		return
	_jolt_left = _rng.randf_range(_host.earthquake_jolt_min_interval,
			_host.earthquake_jolt_max_interval)
	if envelope < 0.5:
		return
	_jolt = 1.0
	Juice.shake(_host.earthquake_jolt_shake, 0.6)
	var raiders := _host.get_tree().get_nodes_in_group(&"player")
	for node: Node in raiders:
		var body := node as Node3D
		if body != null:
			_jolt_raider(body)
	_jolt_enemies(raiders)


## Sacudón a un raider: sale despedido a un lado, queda tambaleando (más
## lento) y se abre una grieta bajo sus pies.
func _jolt_raider(body: Node3D) -> void:
	var angle := _rng.randf() * TAU
	var from := body.global_position - Vector3(cos(angle), 0.0, sin(angle))
	var knockback := body.get_node_or_null(^"Knockback") as PlayerKnockback
	if knockback != null:
		knockback.launch_from(from, _host.earthquake_jolt_push, _host.earthquake_jolt_hop)
	if body.has_method("set_external_slow"):
		body.call("set_external_slow", FLOW_ID, _host.earthquake_jolt_slow,
				_host.earthquake_jolt_slow_seconds)
	Telegraph.spawn_disc(_host, body.global_position, _host.earthquake_crack_radius,
			_host.earthquake_crack_time, _color)
	Juice.burst(body.global_position, _color, _host.earthquake_dust_count * 2)


## Los enemigos cerca de algún raider también tropiezan: un empujón al azar y
## un frenazo corto (los jefes no se inmutan).
func _jolt_enemies(raiders: Array[Node]) -> void:
	var radius_sq := _host.earthquake_enemy_radius * _host.earthquake_enemy_radius
	for node: Node in _host.get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyBase
		if enemy == null or enemy.is_in_group(&"boss") or not enemy.can_process():
			continue
		if not _near_any(enemy.global_position, raiders, radius_sq):
			continue
		var angle := _rng.randf() * TAU
		enemy.apply_hit_impact(Vector3(cos(angle), 0.0, sin(angle)) * _host.earthquake_enemy_push,
				_host.earthquake_jolt_slow, _host.earthquake_jolt_slow_seconds)


func _tick_dust(delta: float) -> void:
	_dust_left -= delta
	if _dust_left > 0.0:
		return
	_dust_left = _host.earthquake_dust_interval
	for body: Node in _host.get_tree().get_nodes_in_group(&"player"):
		var raider := body as Node3D
		if raider != null:
			Juice.burst(raider.global_position, _color, _host.earthquake_dust_count)


static func _near_any(at: Vector3, bodies: Array[Node], radius_sq: float) -> bool:
	for node: Node in bodies:
		var body := node as Node3D
		if body != null and WeatherDirector._flat_distance_sq(body.global_position, at) <= radius_sq:
			return true
	return false
