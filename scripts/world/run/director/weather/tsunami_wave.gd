class_name TsunamiWave
extends RefCounted
## La ola del tsunami: un muro de agua (TsunamiWater) con enemigos surfeando
## en su cara, que llega desde un lado y gira para perseguir al jugador. Al
## alcanzarlo lo ARRASTRA sobre el agua, sin control e invulnerable, y
## tsunami_pass_distance metros después CHOCA: todo sale volando, el jugador
## (sin daño, invulnerable hasta aterrizar), los enemigos de la ola y los
## sueltos que estén cerca (EnemyToss), que reciben un golpe al caer. Retumba al acercarse y barre a los
## enemigos sueltos que encuentra, que van empujados delante del agua. Los
## cuerpos de la ola viajan apagados (sin IA ni colisión) pegados al
## terreno, así ninguno queda en el aire; solo su dibujo sube para formar la
## cresta. Los números son exports del nodo Weather (grupo «Tsunami»); este
## ayudante solo los lee.

## Enemigos que se crean por frame: cuarenta en un solo frame dan un tirón.
const SPAWN_PER_FRAME: int = 6
## Intentos por enemigo de encontrarle un hueco caminable en la ola.
const SLOT_TRIES: int = 4
## Parte del camino hasta el jugador en que la ola deja de sumar enemigos,
## para que ninguno nazca encima de él.
const SPAWN_UNTIL: float = 0.5
## Id de la corriente que arrastra al raider (Player.set_external_flow).
const FLOW_ID: StringName = &"tsunami"
## Motivo con que apaga a los enemigos que lleva la ola (EnemyBase.add_hold).
const HOLD: StringName = &"tsunami"

var _host: WeatherDirector
var _layout: StageLayout
## Cada jinete: {"enemy", "lateral", "row", "offset", "phase"}.
var _riders: Array[Dictionary] = []
var _dir: Vector2 = Vector2.ZERO
var _side: Vector2 = Vector2.ZERO
var _front: Vector2 = Vector2.ZERO
var _traveled: float = 0.0
var _travel: float = 0.0
var _time: float = 0.0
var _to_spawn: int = 0
var _foam_left: float = 0.0
var _color: Color = Color.WHITE
var _hit: Array[Node3D] = []
## El jugador al que persigue la ola; deja de girar cuando lo arrolla.
var _target: Node3D = null
## El agua que se ve; null cuando ya se hundió.
var _water: TsunamiWater = null
## Raiders que la ola arrastra: cuerpo -> segundos que lleva arrastrado.
var _carried: Dictionary = {}
## Enemigos lanzados por el choque, y raiders invulnerables hasta aterrizar.
var _toss: EnemyToss = null
var _air_guard: AirborneGuard = AirborneGuard.new()
var _sweep_left: float = 0.0
## True desde que soltó a sus enemigos: el agua ya no avanza (se hunde sola).
var _finished: bool = false
var _rumble_left: float = 0.0


func _init(host: WeatherDirector, layout: StageLayout) -> void:
	_host = host
	_layout = layout
	_toss = EnemyToss.new(layout)


## Arma la ola: viene desde `angle` (radianes, visto desde `target`), lo
## persigue y lleva `count` enemigos.
func start(target: Node3D, angle: float, count: int, color: Color) -> void:
	var out := Vector2(cos(angle), sin(angle))
	_target = target
	_dir = -out
	_side = Vector2(-_dir.y, _dir.x)
	var origin := target.global_position if target != null else Vector3.ZERO
	_front = Vector2(origin.x, origin.z) + out * _host.tsunami_start_distance
	_travel = _host.tsunami_max_travel
	_to_spawn = count
	_color = color
	var rows := maxi(_host.tsunami_rows, 1)
	_water = TsunamiWater.spawn(_host, _host.tsunami_width,
			float(rows - 1) * _host.tsunami_row_gap, _host.tsunami_crest_high)
	_place_water()


func is_done() -> bool:
	return _finished and _carried.is_empty() and _toss.is_empty() and _air_guard.is_empty()


func tick(delta: float) -> void:
	_carry_raiders(delta)
	_toss.tick(delta)
	_air_guard.tick(delta)
	# Sin enemigos (tope de vivos, sin huecos caminables) el agua igual llega.
	if _finished:
		return
	_spawn_some()
	_time += delta
	_steer(delta)
	var step := _host.tsunami_speed * delta
	_front += _dir * step
	_traveled += step
	_move_riders()
	_place_water()
	_hit_raiders()
	_sweep_enemies(delta)
	_rumble(delta)
	_foam(delta)
	if _traveled >= _travel:
		_crash()


## Corta todo de golpe (fin del clima o de la etapa): suelta a los enemigos y
## a los raiders arrastrados donde estén, sin lanzar ni dañar a nadie, y
## hunde el agua.
func dispose() -> void:
	release_all()
	for body: Variant in _carried.keys():
		if is_instance_valid(body) and (body as Node).has_method("clear_external_flow"):
			(body as Node).call("clear_external_flow", FLOW_ID)
	_carried.clear()
	_toss.land_all_now()


## La ola choca: el raider arrastrado sale volando hacia adelante
## (invulnerable hasta aterrizar), y los enemigos de la ola y los sueltos
## cerca del frente salen despedidos en parábola.
func _crash() -> void:
	var forward := Vector3(_dir.x, 0.0, _dir.y)
	for body: Variant in _carried.keys():
		if not is_instance_valid(body) or not (body as Node).is_inside_tree():
			continue
		var raider := body as Node3D
		raider.call("clear_external_flow", FLOW_ID)
		var knockback := raider.get_node_or_null(^"Knockback") as PlayerKnockback
		if knockback != null:
			# Hacia adelante, pero hacia donde haya suelo (nunca al vacío).
			var from := Vector2(raider.global_position.x, raider.global_position.z)
			var out := AirborneGuard.safe_direction(_layout, from, _dir)
			raider.set("velocity", Vector3.ZERO)
			knockback.launch_from(raider.global_position - Vector3(out.x, 0.0, out.y),
					_host.tsunami_push_speed, _host.tsunami_push_lift)
		_air_guard.add(raider)
	_carried.clear()
	var tossed := 0
	for rider: Dictionary in _riders:
		var enemy := _enemy_of(rider)
		if enemy == null or not enemy.is_inside_tree():
			continue
		# Pasa al lanzamiento, que lo despierta al caer: la ola lo suelta.
		_toss_enemy(enemy, float(rider.get("lift", 0.0)))
		enemy.remove_hold(HOLD)
		tossed += 1
	_riders.clear()
	var radius_sq := _host.tsunami_crash_radius * _host.tsunami_crash_radius
	var loose := 0
	for node: Node in _host.get_tree().get_nodes_in_group(&"enemies"):
		if loose >= _host.tsunami_crash_max_loose:
			break
		var enemy := node as EnemyBase
		if enemy == null or not enemy.can_process() or enemy.is_in_group(&"boss"):
			continue
		var rel := Vector2(enemy.global_position.x, enemy.global_position.z) - _front
		if rel.length_squared() > radius_sq:
			continue
		_toss_enemy(enemy, 0.0)
		loose += 1
	# Salpicón a lo ancho del frente.
	for i in 7:
		var lateral := (float(i) / 6.0 - 0.5) * _host.tsunami_width
		var xz := _front + _side * lateral
		Juice.burst(Vector3(xz.x, _layout.terrain_height(xz) + 1.5, xz.y), _color,
				_host.tsunami_splash_count)
	Juice.shake(_host.tsunami_crash_shake, 0.6)
	# Línea para el soak: prueba que la ola chocó y lanzó todo.
	print("Tsunami: crashed, tossed %d riders + %d loose enemies" % [tossed, loose])
	release_all()


func _toss_enemy(enemy: EnemyBase, start_lift: float) -> void:
	var direction := _dir.rotated(randf_range(-0.6, 0.6))
	_toss.toss(enemy, direction, randf_range(_host.tsunami_crash_min, _host.tsunami_crash_max),
			_host.tsunami_crash_time, _host.tsunami_crash_apex, _host.tsunami_crash_enemy_damage,
			start_lift)


## Gira la ola hacia su jugador, con tope de giro por segundo.
func _steer(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var to_target := Vector2(_target.global_position.x, _target.global_position.z) - _front
	if to_target.length_squared() < 0.01:
		return
	var turn := clampf(_dir.angle_to(to_target), -_host.tsunami_turn_speed * delta,
			_host.tsunami_turn_speed * delta)
	_dir = _dir.rotated(turn)
	_side = Vector2(-_dir.y, _dir.x)


## Suelta a todos donde estén: el dibujo vuelve a su sitio y despiertan.
## El agua sigue de largo y se hunde.
func release_all() -> void:
	for rider: Dictionary in _riders:
		var enemy := _enemy_of(rider)
		if enemy != null:
			enemy.set_visual_lift(0.0)
			enemy.remove_hold(HOLD)
	_riders.clear()
	_to_spawn = 0
	_finished = true
	if _water != null and is_instance_valid(_water):
		_water.sink(_host.tsunami_speed)
	_water = null


## El agua va con el borde de adelante, a la altura del suelo bajo él.
func _place_water() -> void:
	if _water == null or not is_instance_valid(_water):
		return
	_water.follow(_front, _dir, _layout.terrain_height(_front))


func _spawn_some() -> void:
	if _to_spawn <= 0:
		return
	if _traveled > _host.tsunami_start_distance * SPAWN_UNTIL:
		_to_spawn = 0
		return
	var spawner := _host.get_tree().get_first_node_in_group(&"enemy_spawner") as EnemySpawner
	if spawner == null:
		_to_spawn = 0
		return
	var rows := maxi(_host.tsunami_rows, 1)
	var points: Array[Vector3] = []
	var slots: Array[Vector2] = []
	var wanted := mini(_to_spawn, SPAWN_PER_FRAME)
	for i in wanted * SLOT_TRIES:
		if points.size() >= wanted:
			break
		var slot := Vector2(randf_range(-0.5, 0.5) * _host.tsunami_width, randi() % rows)
		var pos := _slot_xz(slot)
		if _layout.walkable(Vector3(pos.x, 0.0, pos.y)):
			points.append(Vector3(pos.x, 0.0, pos.y))
			slots.append(slot)
	var made := spawner.spawn_bodies_at(points, true)
	_to_spawn -= made.size()
	for i in made.size():
		var enemy := made[i]
		var ground := _layout.terrain_height(Vector2(enemy.global_position.x, enemy.global_position.z))
		enemy.add_hold(HOLD)
		_riders.append({
			"enemy": enemy, "lateral": slots[i].x, "row": int(slots[i].y),
			"offset": enemy.global_position.y - ground, "phase": randf() * TAU,
		})
	# Tope de vivos alcanzado: la ola sale con los que ya lleva.
	if made.size() < points.size():
		_to_spawn = 0


## Punto XZ de un hueco de la ola: `slot.x` metros al costado y la fila
## `slot.y` (0 = la de adelante) hacia atrás.
func _slot_xz(slot: Vector2) -> Vector2:
	return _front + _side * slot.x - _dir * (slot.y * _host.tsunami_row_gap)


func _move_riders() -> void:
	var rows := maxi(_host.tsunami_rows, 1)
	for i in range(_riders.size() - 1, -1, -1):
		var rider := _riders[i]
		var enemy := _enemy_of(rider)
		if enemy == null or not enemy.is_inside_tree():
			_riders.remove_at(i)
			continue
		var xz := _slot_xz(Vector2(float(rider["lateral"]), float(rider["row"])))
		var y := _layout.terrain_height(xz) + float(rider["offset"])
		enemy.global_position = Vector3(xz.x, y, xz.y)
		enemy.look_at(enemy.global_position + Vector3(_dir.x, 0.0, _dir.y), Vector3.UP)
		# Las filas de atrás van más alto: así se ve la cresta de la ola.
		var row_t := float(rider["row"]) / float(maxi(rows - 1, 1))
		var bob := sin(_time * _host.tsunami_bob_speed + float(rider["phase"])) * _host.tsunami_bob
		var lift := lerpf(_host.tsunami_crest_low, _host.tsunami_crest_high, row_t) + bob
		rider["lift"] = lift
		enemy.set_visual_lift(lift)


func _hit_raiders() -> void:
	for body: Node3D in _host.get_tree().get_nodes_in_group(&"player"):
		if _hit.has(body) or not is_instance_valid(body):
			continue
		var rel := Vector2(body.global_position.x, body.global_position.z) - _front
		var ahead := rel.dot(_dir)
		var across := absf(rel.dot(_side))
		if ahead > 0.6 or ahead < -_host.tsunami_row_gap * _host.tsunami_rows \
				or across > _host.tsunami_width * 0.5:
			continue
		_hit.append(body)
		# Arrolló a su jugador: deja de perseguir y sigue derecho un tramo.
		if body == _target:
			_target = null
			_travel = minf(_travel, _traveled + _host.tsunami_pass_distance)
		# Te atrapa: vas arrastrado sobre el agua hasta que la ola choca.
		_carried[body] = 0.0
		Juice.shake(_host.tsunami_hit_shake)
		Juice.burst(body.global_position + Vector3.UP, _color, _host.tsunami_splash_count)


## La ola arrastra a los raiders atrapados pegados a su frente, sobre el
## agua (tsunami_carry_height), sin control e INVULNERABLES, hasta que choca
## (o se cumple tsunami_carry_max).
func _carry_raiders(delta: float) -> void:
	if _carried.is_empty():
		return
	var forward := Vector3(_dir.x, 0.0, _dir.y)
	for body: Variant in _carried.keys():
		if not is_instance_valid(body) or not (body as Node).is_in_group(&"player"):
			_carried.erase(body)
			continue
		var time := float(_carried[body]) + delta
		var raider := body as Node3D
		if time >= _host.tsunami_carry_max or _finished:
			_carried.erase(body)
			raider.call("clear_external_flow", FLOW_ID)
			continue
		_carried[body] = time
		# Va con la ola y se corrige hacia el frente (un poco por delante).
		var rel := Vector2(raider.global_position.x, raider.global_position.z) - _front
		var behind := rel.dot(_dir) - 0.8
		var push := forward * (_host.tsunami_speed - behind * 4.0)
		var ground := _layout.terrain_height(Vector2(raider.global_position.x,
				raider.global_position.z))
		var rise := (ground + _host.tsunami_carry_height - raider.global_position.y) * 6.0
		raider.call("set_external_flow", FLOW_ID, push, _host.tsunami_carry_grip, true)
		raider.call("set_external_lift", FLOW_ID, clampf(rise, -12.0, 12.0))
		var health := Health.find_in(raider)
		if health != null:
			health.guard_for(AirborneGuard.RENEW_SECONDS)


## Los enemigos sueltos que la ola encuentra van empujados delante del agua
## (cada tsunami_sweep_interval, así no recorre la horda en cada frame).
func _sweep_enemies(delta: float) -> void:
	_sweep_left -= delta
	if _sweep_left > 0.0:
		return
	_sweep_left = _host.tsunami_sweep_interval
	var push := Vector3(_dir.x, 0.0, _dir.y) * _host.tsunami_sweep_push
	var depth := _host.tsunami_row_gap * float(maxi(_host.tsunami_rows, 1))
	for node: Node in _host.get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyBase
		if enemy == null or not enemy.can_process() or enemy.is_in_group(&"boss"):
			continue
		var rel := Vector2(enemy.global_position.x, enemy.global_position.z) - _front
		var ahead := rel.dot(_dir)
		if ahead > 1.5 or ahead < -depth or absf(rel.dot(_side)) > _host.tsunami_width * 0.5:
			continue
		enemy.apply_hit_impact(push, 0.5, _host.tsunami_sweep_interval * 2.0)


## Retumbo: la cámara tiembla más cuanto más cerca está el agua del raider
## más cercano, para que la ola se sienta venir antes de verla.
func _rumble(delta: float) -> void:
	_rumble_left -= delta
	if _rumble_left > 0.0:
		return
	_rumble_left = _host.tsunami_rumble_interval
	var nearest := INF
	for node: Node in _host.get_tree().get_nodes_in_group(&"player"):
		var body := node as Node3D
		if body != null:
			nearest = minf(nearest, (Vector2(body.global_position.x, body.global_position.z)
					- _front).length())
	if nearest >= _host.tsunami_rumble_range:
		return
	Juice.shake(_host.tsunami_rumble_strength * (1.0 - nearest / _host.tsunami_rumble_range),
			_host.tsunami_rumble_interval * 1.5)


## Espuma: chispas del color de la ola sobre jinetes al azar.
func _foam(delta: float) -> void:
	_foam_left -= delta
	if _foam_left > 0.0 or _riders.is_empty():
		return
	_foam_left = _host.tsunami_foam_interval
	var enemy := _enemy_of(_riders[randi() % _riders.size()])
	if enemy != null:
		Juice.burst(enemy.global_position + Vector3.UP * _host.tsunami_crest_high,
				_color, _host.tsunami_foam_count)


## El enemigo del jinete, o null si ya murió: un arma puede matarlo en
## plena ola, y convertir un objeto liberado con `as` es un error.
func _enemy_of(rider: Dictionary) -> EnemyBase:
	var enemy: Variant = rider["enemy"]
	if not is_instance_valid(enemy):
		return null
	return enemy as EnemyBase
