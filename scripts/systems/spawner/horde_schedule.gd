class_name HordeSchedule
extends RefCounted
## Hordas y ráfagas de presión. Una horda llega cuando el director del mundo
## la pide (start_now, su ritmo por minuto) o, con timed_hordes del spawner,
## en los horde_minutes de la etapa (RunState.stage_time) y luego cada
## horde_repeat_minutes. Se reparte en horde_waves oleadas alrededor de un
## raider al azar. Las ráfagas de
## presión (oleadas de horda, jauría shiny del WorldDirector) y los puntos de
## lluvia y tsunami del nodo Weather caen encima de la cadencia normal, con
## su propio presupuesto sobre max_active.
## Los valores son exports del spawner (grupos «Hordas», «Oleadas de
## presión» y «Cupo de enemigos» de enemy_spawner.gd); las arenas usan los
## valores del script.
## No procesa solo: EnemySpawner llama tick() desde su _physics_process, así
## que detener al spawner también lo detiene.

## Edita aquí. Radianes que un hueco de ráfaga puede desviarse de su posición
## pareja en el anillo, para que el cerco se vea orgánico y no geométrico.
const BURST_ANGLE_JITTER: float = 0.35

var _spawner: EnemySpawner = null
var _points: SpawnPoints = null
var _hordes_fired: int = 0
var _horde_waves_left: int = 0
var _horde_wave_timer: float = 0.0
var _horde_wave_size: int = 0
## La oleada que se está soltando por tandas (ver horde_spawns_per_tick):
## su centro, los huecos de su anillo y el próximo hueco a llenar.
var _wave_center: Vector3 = Vector3.ZERO
var _wave_slots: int = 0
var _wave_next: int = 0


func _init(spawner: EnemySpawner, points: SpawnPoints) -> void:
	_spawner = spawner
	_points = points


## Avanza la horda en curso o dispara la siguiente cuando vence su minuto.
func tick(delta: float) -> void:
	var spawner := _spawner
	_release_wave_slots()
	if _horde_waves_left > 0:
		_horde_wave_timer -= delta
		if _horde_wave_timer <= 0.0:
			# Primero el ancla: con toda la party derribada no hay a quién
			# rodear, y gastar la oleada igual achicaría una horda anunciada.
			# Se reintenta en el próximo tick.
			var anchor := Coop.random_player(spawner.get_tree())
			if anchor == null:
				return
			_horde_wave_timer = spawner.horde_wave_gap
			_horde_waves_left -= 1
			_begin_wave(anchor.global_position, _horde_wave_size)
		return
	if not spawner.timed_hordes or RunState.stage_time < next_horde_time():
		return
	_hordes_fired += 1
	start_now()


## True mientras una horda todavía está soltando oleadas.
func busy() -> bool:
	return _horde_waves_left > 0


## Arranca una horda ahora: calcula su tamaño, avisa en el HUD y deja sus
## oleadas en cola para tick().
func start_now() -> void:
	var spawner := _spawner
	var size := int((float(spawner.horde_base_size)
			+ spawner.horde_size_per_minute * spawner.run_minutes())
			* (1.0 + RunState.difficulty_bonus)
			* (1.0 + spawner.coop_horde_per_extra_player
					* SpawnScaling.coop_extra_alive(spawner.get_tree()))
			* (spawner.endless_horde_mult if RunState.stage_cleared else 1.0)
			* spawner.spawn_count_multiplier)
	_horde_wave_size = maxi(ceili(float(size) / float(maxi(spawner.horde_waves, 1))), 1)
	_horde_waves_left = spawner.horde_waves
	_horde_wave_timer = 0.0
	spawner.get_tree().call_group("boss_ui", "announce", spawner.horde_warning_text)
	# Se loguea lo que de verdad se pide: redondear hacia arriba el tamaño
	# de oleada puede pasar el `size` crudo hasta en horde_waves - 1, y este
	# log es la única vista de la horda que tienen los soaks.
	print("Horde: %d enemies in %d waves at %.1fs" % [
			_horde_wave_size * spawner.horde_waves, spawner.horde_waves, RunState.stage_time])


## El jefe de etapa pelea solo: corta la horda en curso y da por pasada la
## que venza mientras tanto, para que no llegue de golpe cuando él muera.
## El spawner lo llama en cada tick mientras dura la espera.
func hold() -> void:
	_horde_waves_left = 0
	_wave_next = _wave_slots
	if _spawner.timed_hordes and RunState.stage_time >= next_horde_time():
		_hordes_fired += 1


## Segundo de etapa en que llega la próxima horda.
func next_horde_time() -> float:
	var minutes := _spawner.horde_minutes
	if _hordes_fired < minutes.size():
		return minutes[_hordes_fired] * 60.0
	var last := minutes[minutes.size() - 1] if not minutes.is_empty() else 0.0
	return (last + _spawner.horde_repeat_minutes
			* float(_hordes_fired - minutes.size() + 1)) * 60.0


## Ráfaga de `count` enemigos de la fase actual en la banda
## surge_min_radius-surge_max_radius alrededor de `center`. Ver
## EnemySpawner.spawn_pressure_burst.
## Orden del RNG: por hueco, el desvío de ángulo y luego la banda.
func pressure_burst(center: Vector3, count: int, force_elites: bool, horde: bool) -> int:
	var spawner := _spawner
	if Coop.alive_player_count(spawner.get_tree()) <= 0:
		return 0
	var budget := mini(count, _cap(horde) - spawner.live_enemy_count())
	var spawned := 0
	for i in budget:
		# Huecos parejos en el anillo con desvío, para que rodee sin amontonar.
		var angle := TAU * float(i) / float(budget) \
				+ randf_range(-BURST_ANGLE_JITTER, BURST_ANGLE_JITTER)
		# Un hueco bloqueado gira dentro de la banda de OLEADA, nunca hacia el
		# anillo lejano: un punto junto a un muro debe seguir sintiéndose como
		# "aguanta aquí bajo presión".
		var pos := _points.on_ground(_points.band_position(center,
				spawner.surge_min_radius, spawner.surge_max_radius, angle))
		var enemy := spawner.make_enemy_at(pos, force_elites)
		if enemy != null:
			# Hordas y oleadas salen de la tierra, como los spawns normales.
			enemy.rise_from_ground()
			spawned += 1
	return spawned


## Un enemigo en cada uno de `points`, a ras de suelo. Ver
## EnemySpawner.spawn_at_points.
func spawn_at_points(points: Array[Vector3], horde: bool, from_sky: bool = false) -> int:
	var made := spawn_bodies_at(points, horde)
	if from_sky:
		for enemy: EnemyBase in made:
			enemy.drop_from_sky()
	return made.size()


## Igual que spawn_at_points, pero devuelve los enemigos creados.
func spawn_bodies_at(points: Array[Vector3], horde: bool) -> Array[EnemyBase]:
	var made: Array[EnemyBase] = []
	var budget := _cap(horde) - _spawner.live_enemy_count()
	for point: Vector3 in points:
		if made.size() >= budget:
			break
		var enemy := _spawner.make_enemy_at(_points.on_ground(point))
		if enemy != null:
			made.append(enemy)
	return made


## Arranca una oleada de horda de `count` enemigos alrededor de `center`: su
## anillo se reparte entero ahora (como pressure_burst), pero los cuerpos
## salen por tandas de horde_spawns_per_tick en este tick y los siguientes.
func _begin_wave(center: Vector3, count: int) -> void:
	var spawner := _spawner
	if Coop.alive_player_count(spawner.get_tree()) <= 0:
		return
	_wave_center = center
	_wave_slots = maxi(mini(count, _cap(true) - spawner.live_enemy_count()), 0)
	_wave_next = 0
	_release_wave_slots()


## Suelta la próxima tanda de la oleada en curso. Se corta si la horda llegó
## a su tope entre tanda y tanda (el flujo normal sigue sumando cuerpos).
## Orden del RNG por hueco, como pressure_burst: el desvío de ángulo y luego la banda.
func _release_wave_slots() -> void:
	if _wave_next >= _wave_slots:
		return
	var spawner := _spawner
	var per_tick := spawner.horde_spawns_per_tick
	var last := _wave_slots if per_tick <= 0 else mini(_wave_next + per_tick, _wave_slots)
	var room := _cap(true) - spawner.live_enemy_count()
	while _wave_next < last and room > 0:
		var angle := TAU * float(_wave_next) / float(_wave_slots) \
				+ randf_range(-BURST_ANGLE_JITTER, BURST_ANGLE_JITTER)
		var pos := _points.on_ground(_points.band_position(_wave_center,
				spawner.surge_min_radius, spawner.surge_max_radius, angle))
		var enemy := spawner.make_enemy_at(pos)
		if enemy != null:
			# Las oleadas salen de la tierra, como los spawns normales.
			enemy.rise_from_ground()
			room -= 1
		_wave_next += 1
	if room <= 0:
		_wave_next = _wave_slots


## Tope de vivos de una ráfaga: max_active más horde_overflow si `horde`, o
## pressure_overflow si no.
func _cap(horde: bool) -> int:
	return _spawner.max_active + (
			_spawner.horde_overflow if horde else _spawner.pressure_overflow)
