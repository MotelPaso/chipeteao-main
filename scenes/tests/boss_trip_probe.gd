class_name BossTripProbe
extends RefCounted
## Lo que ArenaProbe observa de un viaje SIN VUELTA a la arena de un jefe (el
## de Mythos al Templo del sol: su salida lleva a la etapa siguiente). Lo que
## comparte con un viaje que vuelve (un solo mundo, el equipo, el portal) lo
## imprime BossArenaProbe con el prefijo "Probe trip"; aquí va lo propio.
## Solo observa, por grupos y por las señales de BossArenaHost.
## Imprime:
##   Probe calm:        la calma del viaje, de su primer frame (el bosque) al
##                      último (la plaza): las vidas guardadas POR REFERENCIA
##                      en el primero y leídas en cada frame, dentro o fuera
##                      del árbol; una vida nueva cuenta como nacida, salvo la
##                      del jefe (la mide MiniBossCalm)
##   Probe trip frames: los frames de más de 33 ms del viaje y cuántos cayeron
##                      con la pantalla tapada y sin canción
##   Probe stage:       la pantalla y el mundo en el bosque (reason=forest) y
##                      en la plaza (reason=plaza), con el formato de
##                      StageBossProbe
##   Probe trip loot:   al dejar el mapa: gemas y orbes que quedaron en su
##                      suelo (0) y lo que el equipo se llevó
##   Probe trip loot paid: lo que se pagó al terminar la cinemática y cuánta
##                      XP ganó de verdad la party
##   Probe trip field / Probe trip dawn: dónde anduvo el jefe en el campo y
##                      dónde cayeron los círculos de cada Amanecer (los
##                      imprime BossTripField)
##   Probe trip hell / Probe trip braziers / Probe sky (reborn, charred): el
##                      infierno sobre la arena, sus braseros y su cielo (los
##                      imprime BossTripLook)
##   Probe trip credit: al cruzar, las etapas superadas de la partida y los
##                      mapas superados (la muerte del jefe acredita una vez)
##   Probe portal wait: al cruzar, lo que avanzaron los relojes, los enemigos
##                      y los eventos desde la muerte del jefe (todo en cero)
##   Probe trip leftovers: tras el cambio de etapa, lo que sigue vivo o
##                      huérfano del templo, del viaje, de la transformación y
##                      del mapa que se dejó (todo en cero)

## Interruptor del harness: BONK_TRIP_LOOT=<gemas>,<orbes>[,<xp por gema>]
## siembra ese botín alrededor del equipo en el instante en que empieza un
## viaje sin vuelta, para que su reparto se pruebe con algo que repartir.
const LOOT_ENV: String = "BONK_TRIP_LOOT"
## Metros alrededor del raider en que cae ese botín (lejos de su imán).
const LOOT_RING: float = 9.0
## Frames desde que empieza cada paso hasta su línea "Probe stage:".
const STAGE_REPORT_FRAMES: int = 120
## Frames tras el cambio de etapa antes de contar lo que quedó.
const LEFTOVER_FRAMES: int = 6

var _tree: SceneTree = null
var _stage_probe: StageBossProbe = null
var _host: BossArenaHost = null
var _calm: MiniBossCalm = null
var _calm_on: bool = false
## Las líneas de pantalla que faltan: {left (frames), reason}.
var _stage_reports: Array[Dictionary] = []
var _forest_reported: bool = false
var _plaza_reported: bool = false
## XP total de la party al dejar el mapa (después de anotar el botín).
var _xp_at_departure: int = -1
## Desde la muerte del jefe: los relojes, los pulsos del director y el clima.
var _down: bool = false
var _down_at: float = 0.0
var _clocks_at_down: Array[float] = []
var _beats_at_down: int = 0
var _weather_at_down: String = ""
var _weather_changes: int = 0
var _enemies_max: int = 0
## Lo que el viaje tuvo vivo (para contar lo que queda tras el cambio de etapa).
var _tracked: Array = []
var _leftovers_at: int = -1
var _frames: int = 0
## Segundos de juego que lleva el probe (la suma de los delta de física).
var _clock: float = 0.0
## Lo que hace el jefe en el campo durante la pelea (BossTripField).
var _field: BossTripField = null
## Cómo arde la arena: el infierno, los braseros y el cielo (BossTripLook).
var _look: BossTripLook = null


func _init(host_node: Node, stage_probe: StageBossProbe) -> void:
	_tree = host_node.get_tree()
	_stage_probe = stage_probe
	_calm = MiniBossCalm.new(_tree, "Probe calm", "Probe trip frames",
			BossSchedule.STAGE_BOSS_GROUP)
	_field = BossTripField.new(_tree)
	_look = BossTripLook.new(_tree, stage_probe)


## True mientras la calma de un viaje sin vuelta está en curso: StageBossProbe
## no mide entonces su propia calma (esta la cubre entera).
func owns_calm() -> bool:
	return _calm_on or _journey() != null


## Un frame de física del probe.
func tick(delta: float, frames: int) -> void:
	_frames = frames
	_clock += delta
	_bind_once()
	_tick_calm()
	_tick_stage_reports()
	_tick_wait()
	if _host != null and _host.is_one_way() and _host.is_away():
		_field.tick(delta)
		var journey := _journey()
		_look.tick(delta, String(journey.call(&"act_name")) if journey != null else "")
	if _leftovers_at >= 0 and frames >= _leftovers_at:
		_leftovers_at = -1
		_print_leftovers()


## Un frame dibujado (lo llama el _process de ArenaProbe).
func frame() -> void:
	var journey := _journey()
	_calm.frame(journey, _song_playing())


## Cambio de etapa: en unos frames se cuenta lo que quedó del viaje.
func on_stage_changed() -> void:
	if not _tracked.is_empty():
		_leftovers_at = _frames + LEFTOVER_FRAMES


# --- señales del anfitrión -----------------------------------------------------

func _bind_once() -> void:
	if _host != null:
		return
	_host = BossArenaHost.find(_tree)
	if _host == null:
		return
	_host.trip_began.connect(_on_trip_began)
	_host.stage_suspending.connect(_on_stage_suspending)
	_host.arena_entered.connect(_on_arena_entered)
	_host.stage_loot_paid.connect(_on_loot_paid)
	_host.boss_down.connect(_on_boss_down)
	_host.trip_advancing.connect(_on_advancing)
	_host.trip_abandoned.connect(_on_abandoned)


## BONK_TRIP_LOOT: el botín de prueba, con el mapa todavía vivo.
func _on_trip_began() -> void:
	var parts := OS.get_environment(LOOT_ENV).split(",", false)
	if not _host.is_one_way() or parts.size() < 2:
		return
	var lead := Coop.random_player(_tree)
	if lead == null:
		return
	var gems := parts[0].to_int()
	var orbs := parts[1].to_int()
	var value := parts[2].to_int() if parts.size() > 2 else 3
	var total := gems + orbs
	for index: int in total:
		var angle := TAU * float(index) / float(maxi(total, 1))
		var at := lead.global_position + Vector3(cos(angle), 0.6, sin(angle)) * LOOT_RING
		if index < gems:
			var gem := Pools.acquire_scene(Pools.XP_GEM_SCENE) as XpGem
			if gem != null:
				gem.xp_value = value
				gem.global_position = at
		else:
			EnemyLoot.spawn_health_orb(_tree, at)
	print("Probe trip seeded loot: gems=%d orbs=%d value=%d" % [gems, orbs, value])


func _on_stage_suspending(stage: Node3D) -> void:
	if not _host.is_one_way():
		return
	var left := [0, 0]
	for index: int in 2:
		var group: StringName = [XpGem.LIVE_GROUP, HealthOrb.LIVE_GROUP][index]
		for node: Node in _tree.get_nodes_in_group(group):
			if stage.is_ancestor_of(node):
				left[index] += 1
	_xp_at_departure = _total_xp()
	print("Probe trip loot: gems_left=%d orbs_left=%d banked_xp=%d chests_kept=%d" % [
			left[0], left[1], _host.party().banked_xp(), _chests_under(stage)])
	_tracked.append(stage)


func _on_arena_entered(arena: Node3D) -> void:
	if not _host.is_one_way():
		return
	_tracked.append(arena)
	for node: Node in _tree.get_nodes_in_group(BossArenaPortal.GROUP):
		_tracked.append(node)
	var journey := _journey()
	if journey != null:
		_tracked.append(journey)
	_field.reset()
	_look.reset()


func _on_loot_paid(xp: int, heals: int) -> void:
	if not _host.is_one_way():
		return
	var gained := _total_xp() - _xp_at_departure if _xp_at_departure >= 0 else -1
	print("Probe trip loot paid: xp=%d gained=%d heals=%d calm_active=%s" % [xp, gained, heals,
			_journey() != null])


func _on_boss_down() -> void:
	_down = true
	_down_at = _clock
	_clocks_at_down = _clocks()
	var director := _tree.get_first_node_in_group(&"world_director")
	var clock: Dictionary = director.call(&"stage_clock") if director != null \
			and director.has_method(&"stage_clock") else {}
	_beats_at_down = int(clock.get("beats_fired", 0))
	_weather_at_down = String(clock.get("weather_id", ""))
	_weather_changes = 0
	_enemies_max = 0
	for node: Node in _tree.get_nodes_in_group(&"stage_transformation"):
		_tracked.append(node)
	_field.report()


## Un viaje sin vuelta que termina de otra forma (derrota, extracción, cambio
## de etapa forzado): cuántas etapas quedaron acreditadas.
func _on_abandoned(reason: String) -> void:
	if not _host.is_one_way():
		return
	print("Probe trip credit: stages_cleared_total=%d cleared_maps=%s stage_cleared=%s reason=%s" % [
			RunState.stages_cleared_total, ",".join(RunState.cleared_map_ids),
			RunState.stage_cleared, reason])
	for node: Node in _tree.get_nodes_in_group(BossArenaPortal.GROUP):
		_tracked.append(node)


func _on_advancing(_reason: String) -> void:
	for node: Node in _tree.get_nodes_in_group(BossArenaPortal.GROUP):
		_tracked.append(node)
	if not _down:
		return
	var now := _clocks()
	var director := _tree.get_first_node_in_group(&"world_director")
	var clock: Dictionary = director.call(&"stage_clock") if director != null \
			and director.has_method(&"stage_clock") else {}
	var events := int(clock.get("beats_fired", 0)) - _beats_at_down + _weather_changes
	print("Probe trip credit: stages_cleared_total=%d cleared_maps=%s stage_cleared=%s" % [
			RunState.stages_cleared_total, ",".join(RunState.cleared_map_ids),
			RunState.stage_cleared])
	print(("Probe portal wait: waited=%.1fs run_time=%+.1f stage_time=%+.1f pseudo=%.1f"
			+ " endless=%+.1f enemies=%d events=%d") % [_clock - _down_at,
			now[0] - _clocks_at_down[0], now[1] - _clocks_at_down[1], now[2],
			now[3] - _clocks_at_down[3], _enemies_max, events])
	_down = false


# --- la calma del viaje -----------------------------------------------------------

func _tick_calm() -> void:
	var journey := _journey()
	if journey != null and not _calm_on:
		_calm_on = true
		_forest_reported = false
		_plaza_reported = false
		_calm.begin()
	if journey != null:
		_calm.sample(float(journey.call(&"calm_elapsed")))
		var act := String(journey.call(&"act_name"))
		if act == "forest" and not _forest_reported:
			_forest_reported = true
			_stage_reports.append({"left": STAGE_REPORT_FRAMES, "reason": "forest"})
		elif act == "plaza" and not _plaza_reported:
			_plaza_reported = true
			_stage_reports.append({"left": STAGE_REPORT_FRAMES, "reason": "plaza"})
	elif _calm_on:
		_calm_on = false
		_calm.report()


func _tick_stage_reports() -> void:
	for index: int in range(_stage_reports.size() - 1, -1, -1):
		var report := _stage_reports[index]
		report["left"] = int(report["left"]) - 1
		if int(report["left"]) > 0:
			continue
		_stage_reports.remove_at(index)
		# Las líneas de "en plena cinemática" solo valen con el viaje en curso.
		if _journey() != null:
			_stage_probe.print_stage(String(report["reason"]))


# --- la espera del portal -----------------------------------------------------------

func _tick_wait() -> void:
	if not _down:
		return
	var others := 0
	for node: Node in _tree.get_nodes_in_group(&"enemies"):
		if not node.is_in_group(BossSchedule.STAGE_BOSS_GROUP):
			others += 1
	_enemies_max = maxi(_enemies_max, others)
	var director := _tree.get_first_node_in_group(&"world_director")
	if director != null and director.has_method(&"stage_clock"):
		var weather := String((director.call(&"stage_clock") as Dictionary).get("weather_id", ""))
		if weather != _weather_at_down:
			_weather_changes += 1
			_weather_at_down = weather


func _clocks() -> Array[float]:
	return [RunState.run_time, RunState.stage_time, RunState.pseudo_infinite_time,
			RunState.endless_seconds_total]


# --- lo que queda -------------------------------------------------------------

## Tras el cambio de etapa: lo que sigue vivo de lo que tuvo el viaje (el
## mapa que se dejó, el templo, el portal, el viaje y la transformación), y
## cuántos nodos huérfanos son de alguno de ellos.
func _print_leftovers() -> void:
	var alive := 0
	for entry: Variant in _tracked:
		if is_instance_valid(entry):
			alive += 1
	var orphans := 0
	for id: int in Node.get_orphan_node_ids():
		var node := instance_from_id(id) as Node
		if node is BossArena or node is Arena or node is MythosJourney \
				or node is MythosCinematic or node is HellTransformation or node is BossArenaPortal:
			orphans += 1
	print(("Probe trip leftovers: tracked=%d alive=%d boss_arenas=%d cinematics=%d"
			+ " portals=%d transformations=%d orphans=%d") % [_tracked.size(), alive,
			_boss_arena_count(), _tree.get_node_count_in_group(&"boss_cinematic"),
			_tree.get_node_count_in_group(BossArenaPortal.GROUP),
			_tree.get_node_count_in_group(&"stage_transformation"), orphans])
	_tracked.clear()


func _boss_arena_count() -> int:
	var count := 0
	for node: Node in _tree.get_nodes_in_group(&"arena_root"):
		if node is BossArena:
			count += 1
	return count


# --- utilitarios ------------------------------------------------------------------

## El viaje sin vuelta en curso (la cinemática que cuelga del anfitrión), o null.
func _journey() -> Node:
	if _host == null or not _host.is_one_way():
		return null
	for node: Node in _tree.get_nodes_in_group(&"boss_cinematic"):
		if node.get_parent() == _host and node.has_method(&"is_calm_active") \
				and bool(node.call(&"is_calm_active")):
			return node
	return null


func _song_playing() -> bool:
	for node: Node in _tree.get_nodes_in_group(&"boss_music"):
		var player := node as AudioStreamPlayer
		if player != null and player.has_stream_playback():
			return true
	return false


func _chests_under(stage: Node) -> int:
	var chests := 0
	for node: Node in SuspendedStage.descendants(stage):
		if node is Chest and (node as Interactable).available:
			chests += 1
	return chests


## La XP total de la party desde el nivel 1: lo que costaron los niveles
## pasados más lo que lleva el actual.
func _total_xp() -> int:
	var total := RunState.xp
	for level: int in range(1, RunState.level):
		total += int(RunState.call(&"_xp_required", level))
	return total
