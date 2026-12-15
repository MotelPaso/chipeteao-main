class_name MythosRite
extends MythosMove
## Rito del sol: el momento de la pelea en que el equipo tiene algo que HACER.
## Mythos vuela al centro, se alza, se vuelve intocable y empieza a cargar una
## supernova. En la plaza aparecen unos SELLOS dorados: un raider en pie que se
## queda adentro de uno lo va llenando hasta encenderlo. Si el equipo enciende
## todos antes de que termine la carga, el rito se rompe: Mythos cae aturdido
## (MythosStagger.stun) y no hay supernova. Si no, la supernova estalla y le
## pega a cada raider en pie más fuerte cuantos más sellos quedaron apagados.
## Mientras carga le lanza abanicos de dardos a quien corre de un sello a otro.
## Con más raiders hay más sellos; con agresividad carga más rápido. La
## supernova estalla en un pulso de la canción (en un compás si llega pronto)
## y cada abanico de dardos sale en un pulso.

enum Step { GATHER, CHARGE, REST }

@export_group("Rito")
## Segundos que tarda en volar al centro y alzarse.
@export var gather_seconds: float = 0.9
## Segundos de carga de la supernova, con agresividad 0 (se estira hasta el pulso siguiente de la canción, ver downbeat_slack).
@export var charge_seconds: float = 11.0
## Multiplicador de la carga con agresividad 1 (nunca carga menos que esto).
@export var charge_at_full_aggression: float = 0.8
## Metros que se alza mientras carga.
@export var lift_metres: float = 3.4
## Segundos quieto después de una supernova.
@export var recover: float = 0.8
## Segundos que queda aturdido si el equipo rompe el rito.
@export var stun_seconds: float = 5.5
## Segundos de más que puede esperar la supernova para estallar en el primer pulso de un compás (si no, estalla en el pulso siguiente).
@export var downbeat_slack: float = 0.5
## Aviso del HUD al empezar (el %d son los sellos).
@export var announce_text: String = "¡Rito del sol! Enciende los %d sellos: Mythos es intocable"
## Aviso del HUD cada vez que se enciende un sello (los dos %d son los que van y los que hay).
@export var seal_text: String = "Sello %d/%d"
## Aviso del HUD cuando estalla la supernova.
@export var nova_text: String = "¡Supernova!"
## Sonido de la carga, de un sello que se enciende y del estallido (filas de Sfx.SOUND_LIBRARY).
@export var charge_sfx: StringName = &"rite_charge"
@export var seal_sfx: StringName = &"sun_seal"
@export var nova_sfx: StringName = &"phoenix_nova"

@export_group("Sellos")
## Sellos con un raider solo.
@export var seals: int = 3
## Sellos extra por cada raider además del primero.
@export var extra_seals_per_player: int = 1
## Radio de cada sello, en metros.
@export var seal_radius: float = 2.6
## Segundos que un raider tiene que quedarse adentro para encenderlo.
@export var seal_seconds: float = 1.1
## Cuánto se vacía por segundo un sello a medio llenar cuando nadie lo pisa (0-1).
@export var seal_decay: float = 0.4
## Metros de un sello a su raider, como mínimo y como máximo.
@export var seal_distance_min: float = 8.0
@export var seal_distance_max: float = 13.0
## Metros que separan como mínimo a dos sellos.
@export var seal_spacing: float = 8.0

@export_group("Supernova")
## Daño a cada raider en pie con todos los sellos apagados (valor base); baja con cada sello encendido.
@export var nova_damage: float = 80.0
## Parte de ese daño que queda como mínimo mientras haya algún sello apagado (0-1).
@export_range(0.0, 1.0) var nova_floor: float = 0.35
## Radio de la bola de fuego con que se ve el estallido, en metros.
@export var burst_radius: float = 18.0

@export_group("Dardos mientras carga")
## Segundos entre un abanico y el siguiente, como mínimo (se estira hasta el pulso siguiente de la canción; 0 = no lanza dardos).
@export var dart_interval: float = 1.4
## Dardos de cada abanico.
@export var darts: int = 3
## Ancho de cada abanico, en grados.
@export var dart_spread_degrees: float = 26.0
## Metros por segundo, radio en metros, daño (valor base) y metros que recorre cada dardo.
@export var dart_speed: float = 14.0
@export var dart_radius: float = 0.34
@export var dart_damage: float = 10.0
@export var dart_reach: float = 48.0

var _step: Step = Step.GATHER
var _timer: float = 0.0
var _charge_total: float = 0.0
var _dart_left: float = 0.0
var _from: Vector3 = Vector3.ZERO
var _center: Vector3 = Vector3.ZERO
var _marks: Array[SunMark] = []
var _progress := PackedFloat32Array()
var _lit: int = 0
var _shielded: bool = false


func scale_damage(multiplier: float) -> void:
	nova_damage *= multiplier
	dart_damage *= multiplier


func begin(target: Node3D) -> void:
	_step = Step.GATHER
	_timer = gather_seconds
	_from = boss.global_position
	_center = boss.safe_point(boss.fight_center(target.global_position))
	# La supernova estalla a tiempo: la carga se estira hasta ese pulso.
	_charge_total = on_downbeat(gather_seconds
			+ charge_seconds * aggression_lerp(1.0, charge_at_full_aggression),
			downbeat_slack) - gather_seconds
	_lit = 0
	_place_seals()
	_shield(true)
	boss.rig.set_pose(MythosRig.Pose.NOVA)
	boss.rig.gesture(&"screech")
	boss.rig.set_nova(0.0)
	Sfx.play(charge_sfx)
	get_tree().call_group("boss_ui", "announce", announce_text % _marks.size())
	# Línea de log para los soaks.
	print("%s rite: seals=%d charge=%.2fs at %.1fs" % [boss.boss_title, _marks.size(),
			_charge_total, RunState.stage_time])


func tick(delta: float) -> bool:
	_timer -= delta
	match _step:
		Step.GATHER:
			var t := 1.0 - clampf(_timer / maxf(gather_seconds, 0.01), 0.0, 1.0)
			boss.glide_to(_from.lerp(_center, t * t * (3.0 - 2.0 * t)))
			boss.rig.lift = lift_metres * t
			if _timer <= 0.0:
				_step = Step.CHARGE
				# Lo que se pasó este frame ya corre: la supernova no se atrasa.
				_timer += _charge_total
				_dart_left = on_beat(dart_interval)
		Step.CHARGE:
			var charge := 1.0 - clampf(_timer / maxf(_charge_total, 0.01), 0.0, 1.0)
			boss.rig.set_nova(charge)
			boss.rig.lift = lift_metres
			boss.feel.dread(0.3 + 0.6 * charge)
			_tick_seals(delta, charge)
			if _lit >= _marks.size():
				_break()
				return true
			_tick_darts(delta)
			if _timer <= 0.0:
				_detonate()
		Step.REST:
			return _timer <= 0.0
	return false


func cancel() -> void:
	_dismiss_seals()
	_shield(false)
	boss.rig.set_nova(-1.0)
	boss.rig.set_pose(boss.rest_pose())


# --- privados ---------------------------------------------------------------------

## Intocable mientras carga: los golpes del equipo no le entran.
func _shield(on: bool) -> void:
	if on == _shielded:
		return
	_shielded = on
	var health := Health.find_in(boss)
	if health != null:
		health.invulnerable = on


## Los sellos: repartidos alrededor de los raiders en pie, separados entre sí.
func _place_seals() -> void:
	_dismiss_seals()
	var raiders := Coop.alive_players(get_tree())
	if raiders.is_empty():
		return
	var count := seals + extra_seals_per_player * maxi(Coop.player_count - 1, 0)
	var start := randf() * TAU
	var spots: Array[Vector3] = []
	for index: int in maxi(count, 1):
		var anchor := raiders[index % raiders.size()].global_position
		var at := anchor
		for attempt: int in 6:
			var angle := start + TAU * float(index) / float(maxi(count, 1)) + float(attempt) * 0.9
			at = boss.safe_point(anchor + Vector3(cos(angle), 0.0, sin(angle))
					* randf_range(seal_distance_min, seal_distance_max))
			if _clear_of(spots, at):
				break
		spots.append(at)
		_marks.append(SunMark.seal(self, at, seal_radius))
		_progress.append(0.0)


func _clear_of(spots: Array[Vector3], at: Vector3) -> bool:
	for spot: Vector3 in spots:
		if spot.distance_to(at) < seal_spacing:
			return false
	return true


## Cada sello se llena mientras un raider en pie lo pisa y se vacía despacio si no.
func _tick_seals(delta: float, urgency: float) -> void:
	var raiders := Coop.alive_players(get_tree())
	for index: int in _marks.size():
		if _progress[index] >= 1.0:
			continue
		var mark := _marks[index]
		var inside := false
		for raider: Node3D in raiders:
			var offset := raider.global_position - mark.global_position
			offset.y = 0.0
			if offset.length_squared() <= seal_radius * seal_radius:
				inside = true
				break
		if inside:
			_progress[index] += delta / maxf(seal_seconds, 0.05)
		else:
			_progress[index] = maxf(_progress[index] - seal_decay * delta, 0.0)
		mark.fill(_progress[index], urgency)
		if _progress[index] >= 1.0:
			mark.light()
			_lit += 1
			Sfx.play(seal_sfx)
			if _lit < _marks.size():
				get_tree().call_group("boss_ui", "announce", seal_text % [_lit, _marks.size()])


func _tick_darts(delta: float) -> void:
	if dart_interval <= 0.0:
		return
	_dart_left -= delta
	if _dart_left > 0.0:
		return
	_dart_left = on_beat(dart_interval)
	mark_strike()
	var origin := boss.floor_point(boss.global_position)
	for raider: Node3D in Coop.alive_players(get_tree()):
		var aim := MythosBolts.predicted(raider, 0.6, 4.5) - origin
		aim.y = 0.0
		if aim.length_squared() > 0.01:
			boss.bullets().fan(origin, aim, darts, deg_to_rad(dart_spread_degrees), dart_speed,
					dart_damage, dart_radius, dart_reach)


## El equipo encendió todos los sellos: el rito se rompe y Mythos cae aturdido.
func _break() -> void:
	print("%s rite: result=broken lit=%d/%d at %.1fs" % [boss.boss_title, _lit, _marks.size(),
			RunState.stage_time])
	_dismiss_seals()
	_shield(false)
	boss.rig.set_nova(-1.0)
	boss.stagger.stun(stun_seconds)


## Se acabó el tiempo: la supernova le pega a cada raider en pie, más fuerte
## cuantos más sellos quedaron apagados. No se salta ni se esquiva.
func _detonate() -> void:
	mark_strike()
	var total := maxi(_marks.size(), 1)
	var share := maxf(float(total - _lit) / float(total), nova_floor)
	for raider: Node3D in Coop.alive_players(get_tree()):
		var health := Health.find_in(raider)
		if health != null and not health.is_dead:
			health.take_damage(nova_damage * share, false, boss)
	print("%s rite: result=nova lit=%d/%d damage_share=%.2f at %.1fs" % [boss.boss_title, _lit,
			_marks.size(), share, RunState.stage_time])
	_dismiss_seals()
	_shield(false)
	boss.rig.set_nova(-1.0)
	boss.rig.gesture(&"slam")
	boss.blast(boss.floor_point(boss.global_position), burst_radius)
	boss.feel.shock(MythosFeel.Shock.CATACLYSM, boss.global_position)
	boss.screen_flash()
	Sfx.play(nova_sfx)
	get_tree().call_group("boss_ui", "announce", nova_text)
	boss.rig.set_pose(boss.rest_pose())
	_step = Step.REST
	_timer = recover


func _dismiss_seals() -> void:
	for mark: SunMark in _marks:
		if is_instance_valid(mark):
			mark.dismiss()
	_marks.clear()
	_progress.clear()
