class_name BossTripLook
extends RefCounted
## Lo que BossTripProbe mide del ASPECTO de la arena de un viaje sin vuelta
## mientras arde: si el infierno del jefe quema todo lo que tiene que quemar,
## cómo queda su cielo en cada paso y si los braseros se encienden cuando el
## jefe aterriza. Solo observa.
## Imprime:
##   Probe trip hell:     en el primer frame de la pelea, el barrido del
##                        infierno del bosque (ReliefHellSweep) sobre la arena,
##                        con la misma regla: unburnt tiene que dar 0
##   Probe trip braziers: en el primer frame de la pelea, cuántos braseros
##                        tiene la arena, cuántos ardían al llegar el equipo a
##                        ella (none si un salto se comió el acto de la plaza
##                        entero) y cuántos arden ya
##   Probe sky (tag=reborn, tag=charred): el sol y el ambiente de la arena unos
##                        segundos después de que empieza la segunda vida (el
##                        infierno ya en su paleta del renacer) y de que queda
##                        carbonizado (los imprime StageBossProbe)

## Grupo de los braseros de una arena.
const BRAZIER_GROUP: StringName = TempleBrazier.GROUP
## Segundos antes de leer el cielo: tras empezar la segunda vida y tras
## quedar carbonizado (el tinte tarda en entrar).
const REBORN_SKY_DELAY: float = 3.0
const CHARRED_SKY_DELAY: float = 2.0

var _tree: SceneTree = null
var _stage_probe: StageBossProbe = null
## -1 hasta que el equipo llega a la plaza; después, los braseros que ya ardían.
var _lit_at_arrival: int = -1
var _fight_reported: bool = false
var _hell_state: String = ""
## En qué anda el jefe de etapa ("" sin jefe): de "ashes" a pelear es la segunda vida.
var _boss_state: String = ""
## Las lecturas de cielo pendientes: {left (segundos), tag}.
var _sky_reports: Array[Dictionary] = []


func _init(tree: SceneTree, stage_probe: StageBossProbe) -> void:
	_tree = tree
	_stage_probe = stage_probe


## Un viaje nuevo: nada medido todavía.
func reset() -> void:
	_lit_at_arrival = -1
	_fight_reported = false
	_hell_state = ""
	_boss_state = ""
	_sky_reports.clear()


## Un frame de física con el equipo en la arena del jefe. `act` es el paso de
## la cinemática del viaje ("" si no hay ninguna en curso).
func tick(delta: float, act: String) -> void:
	if act == "plaza" and _lit_at_arrival < 0:
		_lit_at_arrival = _lit_count()
	if act.is_empty() and not _fight_reported and _fighting():
		_fight_reported = true
		_report_fight()
	_tick_hell_state()
	_tick_boss_state()
	for index: int in range(_sky_reports.size() - 1, -1, -1):
		var report := _sky_reports[index]
		report["left"] = float(report["left"]) - delta
		if float(report["left"]) <= 0.0:
			_sky_reports.remove_at(index)
			_stage_probe.print_sky(String(report["tag"]))


# --- privados ---------------------------------------------------------------------

## El primer frame de la pelea: el barrido del infierno y los braseros.
func _report_fight() -> void:
	var arena := RunRoot.stage_parent(_tree) as Node3D
	var terrain := Terrain.find(_tree)
	if arena != null and terrain != null:
		ReliefHellSweep.run(_tree, arena, terrain, "Probe trip hell")
	var at_arrival := str(_lit_at_arrival) if _lit_at_arrival >= 0 else "none"
	print("Probe trip braziers: total=%d lit_at_arrival=%s lit_at_fight=%d" % [
			_tree.get_node_count_in_group(BRAZIER_GROUP), at_arrival, _lit_count()])


## Cuando el infierno queda carbonizado, la lectura de cielo queda pendiente.
func _tick_hell_state() -> void:
	var state := ""
	for node: Node in _tree.get_nodes_in_group(&"stage_transformation"):
		if node.has_method(&"state_name"):
			state = String(node.call(&"state_name"))
	if state == _hell_state:
		return
	_hell_state = state
	if state == "charred":
		_sky_reports.append({"left": CHARRED_SKY_DELAY, "tag": "charred"})


## Cuando empieza la segunda vida (de cenizas a pelear), la lectura de cielo
## del renacer queda pendiente: el infierno ya pasó a su paleta azul.
func _tick_boss_state() -> void:
	var boss := _tree.get_first_node_in_group(BossSchedule.STAGE_BOSS_GROUP)
	var state := String(boss.call(&"fight_state")) \
			if boss != null and boss.has_method(&"fight_state") else ""
	if state == _boss_state:
		return
	if _boss_state == "ashes" and state in ["flight", "move"]:
		_sky_reports.append({"left": REBORN_SKY_DELAY, "tag": "reborn"})
	_boss_state = state


func _lit_count() -> int:
	var lit := 0
	for node: Node in _tree.get_nodes_in_group(BRAZIER_GROUP):
		if node.has_method(&"is_lit") and bool(node.call(&"is_lit")):
			lit += 1
	return lit


## True con el jefe de etapa ya peleando (volando o moviéndose).
func _fighting() -> bool:
	var boss := _tree.get_first_node_in_group(BossSchedule.STAGE_BOSS_GROUP)
	return boss != null and boss.has_method(&"fight_state") \
			and String(boss.call(&"fight_state")) in ["flight", "move"]
