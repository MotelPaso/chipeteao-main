class_name MythosHarass
extends MythosMove
## Hostigamiento: lo que Mythos hace de fondo entre un ataque y el siguiente.
## Mientras vuela alrededor del raider le escupe, cada tanto, un abanico de
## dardos adonde va a estar: nunca hay un momento muerto. Los dardos se
## saltan y una cobertura los frena. No entra en la rotación (nunca es «el
## ataque» en curso): corre de fondo desde la vida `unlock_life`. Cada
## abanico sale en un pulso de la canción.

@export_group("Hostigamiento")
## Segundos entre un abanico y el siguiente, como mínimo, con agresividad 0 (sale en el pulso siguiente de la canción).
@export var interval: float = 2.4
## Multiplicador de esa espera con agresividad 1.
@export var interval_at_full_aggression: float = 0.6
## Dardos de cada abanico, con agresividad 0.
@export var darts: int = 3
## Dardos extra con agresividad 1.
@export var extra_darts_at_full_aggression: int = 2
## Ancho de cada abanico, en grados.
@export var spread_degrees: float = 24.0
## Metros por segundo de cada dardo.
@export var dart_speed: float = 15.0
## Radio de cada dardo, en metros.
@export var dart_radius: float = 0.34
## Daño de cada dardo (valor base).
@export var dart_damage: float = 10.0
## Metros que recorre cada dardo.
@export var reach: float = 48.0
## Segundos que se adelanta al raider para apuntar.
@export var lead_seconds: float = 0.6
## Tope de ese adelanto, en metros, para un raider a velocidad base.
@export var max_lead: float = 4.5
## Sonido de cada abanico (fila de Sfx.SOUND_LIBRARY).
@export var launch_sfx: StringName = &"dart_volley"

var _left: float = 0.0


func scale_damage(multiplier: float) -> void:
	dart_damage *= multiplier


func reset_cooldown() -> void:
	super()
	_left = interval


## Nunca es el ataque en curso: solo corre de fondo.
func is_ready(_life: int, _distance: float, _grounded: bool) -> bool:
	return false


func tick_always(delta: float, life: int) -> void:
	if life < unlock_life or (retire_life > 0 and life >= retire_life):
		return
	# Solo entre ataques: en medio de uno, el patrón de ese ataque manda.
	if boss.fight_state() != &"flight":
		return
	_left -= delta
	# Cumplida la espera, sale en el primer pulso que llega.
	if _left > 0.0 or on_beat(0.0) > 0.0:
		return
	_left = interval * aggression_lerp(1.0, interval_at_full_aggression)
	var target := _nearest_raider()
	if target == null:
		return
	var origin := boss.floor_point(boss.global_position)
	var aim := MythosBolts.predicted(target, lead_seconds, max_lead) - origin
	aim.y = 0.0
	if aim.length_squared() < 0.01:
		return
	boss.bullets().fan(origin, aim, aggression_count(darts, extra_darts_at_full_aggression),
			deg_to_rad(spread_degrees), dart_speed, dart_damage, dart_radius, reach)
	mark_strike()
	boss.rig.gesture(&"spit")
	Sfx.play(launch_sfx)


func _nearest_raider() -> Node3D:
	var nearest: Node3D = null
	var best := INF
	for raider: Node3D in Coop.alive_players(get_tree()):
		var distance := raider.global_position.distance_squared_to(boss.global_position)
		if distance < best:
			best = distance
			nearest = raider
	return nearest
