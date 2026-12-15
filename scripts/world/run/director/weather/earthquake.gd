class_name Earthquake
extends RefCounted
## El terremoto: el suelo se abre en GRIETAS. Cada pocos segundos, cerca de
## cada raider en pie, se marca en el suelo una línea (TelegraphLane) y al
## rato se abre ahí una grieta (QuakeFissure) que daña a quien tenga los pies
## dentro, raiders y enemigos; queda abierta unos segundos y sigue dañando a
## quien la pise. Se esquiva saliendo de la línea o saltándola (en el aire no
## daña), y la horda que viene detrás cae en ella.
## La interfaz no se mueve: al abrirse las grietas solo tiembla un poco la
## cámara 3D, y mientras dura el cuerpo del raider se bambolea y se levanta
## polvo. Empieza y termina suave (earthquake_ramp_seconds). Los números son
## exports del nodo Weather (grupo «Terremoto»); este ayudante solo los lee.

var _host: WeatherDirector
## RNG propio: el ritmo y el trazado de las grietas no gastan dados del RNG
## de la partida.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _time: float = 0.0
var _dust_left: float = 0.0
var _wave_left: float = 0.0
## 0-1: bamboleo extra de cuando se abre una grieta (decae con earthquake_jolt_decay).
var _jolt: float = 0.0
var _color: Color = Color.WHITE
## Grietas marcadas que todavía no se abren: {"from", "to", "left", "lane"}.
var _pending: Array[Dictionary] = []
## Grietas abiertas que siguen dañando: {"left", "tick", "fissure"}.
var _open: Array[Dictionary] = []
## True desde stop(): lo que llegue después (un daño que terminó la partida
## a mitad de una tanda) ya no abre nada.
var _stopped: bool = false
## Para la línea de log al terminar: grietas abiertas y golpes repartidos.
var _cracks_opened: int = 0
var _raider_hits: int = 0
var _enemy_hits: int = 0


func _init(host: WeatherDirector) -> void:
	_host = host


func start(dust_color: Color) -> void:
	_rng.seed = randi()
	_color = dust_color
	# La primera tanda llega cuando el temblor ya se siente.
	_wave_left = _host.earthquake_ramp_seconds + _rng.randf_range(0.3, 1.0)


## Un frame. `time_left` (segundos que le quedan al clima) da el final suave.
func tick(delta: float, time_left: float) -> void:
	_time += delta
	var envelope := _envelope(time_left)
	_jolt = maxf(_jolt - _host.earthquake_jolt_decay * delta, 0.0)
	_tick_waves(delta, envelope)
	_tick_pending(delta)
	_tick_open(delta)
	_tick_raiders(envelope)
	_tick_dust(delta)


## Lo deja todo quieto: borra los avisos, cierra las grietas y quita el bamboleo.
func stop() -> void:
	_stopped = true
	print("Earthquake: cracks=%d raider_hits=%d enemy_hits=%d" % [_cracks_opened,
			_raider_hits, _enemy_hits])
	# Sin tipo hasta comprobarlo: el carril o la grieta pueden haberse ido con
	# el mapa (cambio de etapa), y un objeto liberado no se puede convertir.
	for crack: Dictionary in _pending:
		var lane: Variant = crack.get("lane")
		if is_instance_valid(lane):
			(lane as TelegraphLane).dismiss()
	_pending.clear()
	for crack: Dictionary in _open:
		var fissure: Variant = crack.get("fissure")
		if is_instance_valid(fissure):
			(fissure as QuakeFissure).close_now()
	_open.clear()
	for body: Node3D in _host.get_tree().get_nodes_in_group(&"player"):
		var rig := body.get("seal_rig") as SealRig
		if rig != null:
			rig.set_weather_pose(Vector2.ZERO, 0.0)


## 0-1: sube en earthquake_ramp_seconds al empezar y baja igual al terminar.
func _envelope(time_left: float) -> float:
	var ramp := maxf(_host.earthquake_ramp_seconds, 0.01)
	var rise := clampf(_time / ramp, 0.0, 1.0)
	var fall := clampf(time_left / ramp, 0.0, 1.0)
	return smoothstep(0.0, 1.0, minf(rise, fall))


## Una tanda: una grieta marcada cerca de cada raider en pie. Mientras el
## temblor sube o se apaga no hay tandas nuevas.
func _tick_waves(delta: float, envelope: float) -> void:
	_wave_left -= delta
	if _wave_left > 0.0:
		return
	_wave_left = _rng.randf_range(_host.earthquake_crack_min_interval,
			_host.earthquake_crack_max_interval)
	if envelope < 0.5:
		return
	var raiders := Coop.alive_players(_host.get_tree())
	for raider: Node3D in raiders:
		_mark_crack(raider)
	if not raiders.is_empty():
		Sfx.play(_host.earthquake_crack_warn_sfx)


## Marca en el suelo una grieta que cruza cerca de `raider`, con rumbo al azar.
func _mark_crack(raider: Node3D) -> void:
	var angle := _rng.randf() * TAU
	var along := Vector3(cos(angle), 0.0, sin(angle))
	var side := Vector3(-along.z, 0.0, along.x)
	var length := _rng.randf_range(_host.earthquake_crack_length_min,
			_host.earthquake_crack_length_max)
	var offset := _rng.randf_range(-_host.earthquake_crack_offset, _host.earthquake_crack_offset)
	var center := raider.global_position + side * offset
	var from := center - along * length * 0.5
	var to := center + along * length * 0.5
	var warn := maxf(_host.earthquake_crack_warn_seconds, 0.05)
	var lane := TelegraphLane.spawn(Pools.TELEGRAPH_LANE_SCENE, from, to,
			_host.earthquake_crack_width, warn, _host.earthquake_crack_warn_color)
	_pending.append({"from": from, "to": to, "left": warn, "lane": lane})


## Abre las grietas cuyo aviso terminó. Se juntan primero y se abren después:
## el daño puede terminar la partida y vaciar estas listas (stop).
func _tick_pending(delta: float) -> void:
	var due: Array[Dictionary] = []
	for index: int in range(_pending.size() - 1, -1, -1):
		var crack := _pending[index]
		crack["left"] = float(crack["left"]) - delta
		if float(crack["left"]) <= 0.0:
			_pending.remove_at(index)
			due.append(crack)
	if due.is_empty():
		return
	_jolt = 1.0
	Juice.shake(_host.earthquake_crack_shake, 0.4)
	Sfx.play(_host.earthquake_crack_open_sfx)
	for crack: Dictionary in due:
		if _stopped:
			return
		_open_crack(crack["from"], crack["to"])


func _open_crack(from: Vector3, to: Vector3) -> void:
	var seconds := maxf(_host.earthquake_crack_open_seconds, 0.1)
	var fissure := QuakeFissure.spawn(_host, from, to, _host.earthquake_crack_width,
			seconds, _host.earthquake_crack_glow_color)
	_open.append({"left": seconds, "tick": _host.earthquake_crack_tick, "fissure": fissure})
	_cracks_opened += 1
	var puffs := maxi(_host.earthquake_crack_dust_puffs, 0)
	for index: int in puffs:
		var at := from.lerp(to, (float(index) + 0.5) / float(puffs))
		Juice.burst(at + Vector3.UP * 0.3, _color, _host.earthquake_dust_count)
	_hit(fissure, _host.earthquake_crack_damage)


## Las grietas abiertas dañan cada earthquake_crack_tick a quien las pisa y
## dejan de dañar pasados earthquake_crack_open_seconds (el dibujo se cierra
## solo). Una que se fue con el mapa (cambio de etapa) sale de la cuenta.
func _tick_open(delta: float) -> void:
	var due: Array[QuakeFissure] = []
	for index: int in range(_open.size() - 1, -1, -1):
		var crack := _open[index]
		var fissure: Variant = crack.get("fissure")
		crack["left"] = float(crack["left"]) - delta
		crack["tick"] = float(crack["tick"]) - delta
		if not is_instance_valid(fissure) or float(crack["left"]) <= 0.0:
			_open.remove_at(index)
			continue
		if float(crack["tick"]) <= 0.0:
			crack["tick"] = float(crack["tick"]) + maxf(_host.earthquake_crack_tick, 0.05)
			due.append(fissure as QuakeFissure)
	var damage := _host.earthquake_crack_dps * maxf(_host.earthquake_crack_tick, 0.05)
	for fissure: QuakeFissure in due:
		if _stopped:
			return
		if is_instance_valid(fissure):
			_hit(fissure, damage)


## Daña a quien tenga los pies dentro de `fissure`: a los raiders en el suelo
## (saltándola no daña) y a los enemigos, que reciben earthquake_crack_enemy_scale
## veces más. Los jefes no se inmutan.
func _hit(fissure: QuakeFissure, damage: float) -> void:
	var amount := damage * (1.0 + RunState.run_time / 60.0
			* _host.earthquake_crack_damage_per_minute)
	var tree := _host.get_tree()
	for raider: Node3D in Coop.alive_players(tree):
		var body := raider as CharacterBody3D
		if body != null and not body.is_on_floor():
			continue
		if not fissure.covers(raider.global_position, 0.0):
			continue
		var health := Health.find_in(raider)
		if health != null and not health.is_dead:
			health.take_damage(amount)
			_raider_hits += 1
	for node: Node in tree.get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyBase
		if enemy == null or not enemy.is_inside_tree() or enemy.is_in_group(&"boss"):
			continue
		if not fissure.covers(enemy.global_position, enemy.hit_radius()):
			continue
		var enemy_health := Health.find_in(enemy)
		if enemy_health != null and not enemy_health.is_dead:
			enemy_health.take_damage(amount * _host.earthquake_crack_enemy_scale)
			_enemy_hits += 1


## El cuerpo de cada raider se bambolea, más fuerte justo cuando se abren grietas.
func _tick_raiders(envelope: float) -> void:
	var index := 0
	for body: Node3D in _host.get_tree().get_nodes_in_group(&"player"):
		index += 1
		var offset := float(index) * 2.1
		var rig := body.get("seal_rig") as SealRig
		if rig != null:
			var amount := deg_to_rad(_host.earthquake_wobble_deg) * envelope * (1.0 + _jolt)
			rig.set_weather_pose(Vector2(sin(_time * 7.3 + offset),
					sin(_time * 5.9 + offset * 1.7)) * amount, 0.0)


func _tick_dust(delta: float) -> void:
	_dust_left -= delta
	if _dust_left > 0.0:
		return
	_dust_left = _host.earthquake_dust_interval
	for body: Node in _host.get_tree().get_nodes_in_group(&"player"):
		var raider := body as Node3D
		if raider != null:
			Juice.burst(raider.global_position, _color, _host.earthquake_dust_count)
