class_name MythosSunbeam
extends MythosMove
## Rayo solar (segunda fase): se planta, abre las alas y dispara haces de fuego
## que barren la arena girando con él, como las agujas de un reloj. Primero un
## hilo fino marca por dónde sale cada haz; después los haces barren y queman
## una vez a quien toquen en el suelo. Se esquiva SALTANDO el haz cuando pasa
## o poniendo una cobertura en medio: el haz termina donde choca. A mitad del
## barrido se detiene un instante y vuelve en sentido contrario. Con
## agresividad sale un haz más y barre más rápido. Dispara y vuelve en un
## pulso de la canción.

enum Step { WARN, SWEEP, TURN, REST }

## Capa de colisión del mundo (suelo, coberturas, muro del claro).
const WORLD_MASK: int = 1

@export_group("Rayo")
## Segundos de aviso antes de disparar, con agresividad 0 (se estira hasta el pulso siguiente de la canción).
@export var windup: float = 1.3
## Multiplicador del aviso con agresividad 1.
@export var windup_at_full_aggression: float = 0.8
## Haces con agresividad 0, repartidos parejos alrededor de él.
@export var beams: int = 2
## Haces extra con agresividad 1.
@export var extra_beams_at_full_aggression: int = 1
## Grados que barre cada haz en total.
@export var sweep_degrees: float = 420.0
## Segundos que dura el barrido, con agresividad 0.
@export var sweep_seconds: float = 5.6
## Multiplicador de esa duración con agresividad 1.
@export var sweep_at_full_aggression: float = 0.8
## Fracción del barrido (0-1) en la que se detiene y cambia de sentido (0 = no cambia).
@export_range(0.0, 1.0) var reverse_at: float = 0.55
## Segundos que se detiene antes de cambiar de sentido (se estira hasta el pulso siguiente de la canción).
@export var reverse_pause: float = 0.45
## Ancho de cada haz, en metros.
@export var beam_width: float = 2.6
## Largo de cada haz, en metros (termina antes si choca con algo).
@export var beam_length: float = 62.0
## Altura del haz sobre el suelo, en metros.
@export var beam_height: float = 1.0
## Metros desde él en los que el haz todavía no quema (pegado a él no llega).
@export var inner_gap: float = 2.5
## Daño de cada haz al pasar (valor base).
@export var damage: float = 34.0
## Metros sobre el suelo desde los que un raider en el aire ya no es alcanzado (se salta).
@export var height_window: float = 0.9
## Segundos hasta que un haz puede volver a quemar al mismo raider.
@export var rehit_seconds: float = 0.8
## Segundos quieto después del barrido.
@export var recover: float = 0.6
## Cuánto se enciende la bola de luz de su pecho mientras dispara (0-1; alto encandila).
@export_range(0.0, 1.0) var nova_charge: float = 0.4
## Sonido del aviso (fila de Sfx.SOUND_LIBRARY).
@export var charge_sfx: StringName = &"sunbeam_charge"
## Sonido al disparar y al volver (fila de Sfx.SOUND_LIBRARY).
@export var fire_sfx: StringName = &"sunbeam_fire"

var _step: Step = Step.WARN
var _timer: float = 0.0
var _warn_total: float = 0.0
var _count: int = 2
var _angle: float = 0.0
var _turned: float = 0.0
var _speed: float = 60.0
var _sign: float = 1.0
var _reversed: bool = false
var _views: Array[SunBeam] = []
## Segundos que le quedan a cada raider (por id) sin que un haz lo pueda quemar.
var _rehit: Dictionary[int, float] = {}


func scale_damage(multiplier: float) -> void:
	damage *= multiplier


func begin(target: Node3D) -> void:
	_step = Step.WARN
	_warn_total = on_beat(windup * aggression_lerp(1.0, windup_at_full_aggression))
	_timer = _warn_total
	_count = maxi(aggression_count(beams, extra_beams_at_full_aggression), 1)
	_speed = sweep_degrees / maxf(sweep_seconds * aggression_lerp(1.0, sweep_at_full_aggression),
			0.1)
	_sign = 1.0 if randf() < 0.5 else -1.0
	_turned = 0.0
	_reversed = false
	_rehit.clear()
	# El primer haz sale a un costado del raider: tiene que saltarlo, no ya quemado.
	var to_target := target.global_position - boss.global_position
	_angle = atan2(to_target.z, to_target.x) - deg_to_rad(40.0) * _sign
	_free_views()
	for index: int in _count:
		var view := SunBeam.make()
		boss.add_child(view)
		_views.append(view)
	boss.rig.set_pose(MythosRig.Pose.REAR)
	boss.rig.gesture(&"screech")
	boss.rig.set_nova(0.0)
	Sfx.play(charge_sfx)


func tick(delta: float) -> bool:
	_timer -= delta
	for id: int in _rehit.keys():
		_rehit[id] = float(_rehit[id]) - delta
	match _step:
		Step.WARN:
			var charge := 1.0 - clampf(_timer / maxf(_warn_total, 0.01), 0.0, 1.0)
			boss.rig.set_nova(charge * nova_charge)
			boss.feel.dread(charge * 0.7)
			_draw(0.35 + 0.35 * charge + 0.2 * sin(charge * 40.0), true)
			if _timer <= 0.0:
				_fire()
		Step.SWEEP:
			var step := _speed * delta
			_turned += step
			_angle += deg_to_rad(step) * _sign
			boss.feel.dread(0.55)
			_draw(1.0, false)
			_burn()
			if not _reversed and reverse_at > 0.0 and _turned >= sweep_degrees * reverse_at:
				_reversed = true
				_step = Step.TURN
				_timer = on_beat(reverse_pause)
			elif _turned >= sweep_degrees:
				_finish()
		Step.TURN:
			_draw(0.45 + 0.25 * sin(_timer * 50.0), false)
			if _timer <= 0.0:
				_sign = -_sign
				_step = Step.SWEEP
				mark_strike()
				boss.rig.gesture(&"flap")
				Sfx.play(fire_sfx)
		Step.REST:
			return _timer <= 0.0
	return false


func cancel() -> void:
	_free_views()
	boss.rig.set_nova(-1.0)
	boss.face_along(Vector3.ZERO)
	boss.rig.set_pose(boss.rest_pose())


# --- privados ---------------------------------------------------------------------

func _fire() -> void:
	_step = Step.SWEEP
	mark_strike()
	boss.rig.set_nova(nova_charge)
	boss.rig.gesture(&"roar")
	boss.feel.shock(MythosFeel.Shock.HEAVY, boss.global_position)
	Sfx.play(fire_sfx)


func _finish() -> void:
	_free_views()
	_step = Step.REST
	_timer = recover
	boss.rig.set_nova(-1.0)
	boss.face_along(Vector3.ZERO)
	boss.rig.set_pose(boss.rest_pose())


func _free_views() -> void:
	for view: SunBeam in _views:
		if is_instance_valid(view):
			view.queue_free()
	_views.clear()


## Rumbo del haz `index` ahora.
func _heading(index: int) -> Vector3:
	var angle := _angle + TAU * float(index) / float(_count)
	return Vector3(cos(angle), 0.0, sin(angle))


## Metros que alcanza un haz desde `from` hacia `heading`: hasta lo primero
## del mundo que lo frena (una cobertura, el muro del claro), sin contar a
## los raiders ni a él.
func _reach(from: Vector3, heading: Vector3, excluded: Array[RID]) -> float:
	var query := PhysicsRayQueryParameters3D.create(from, from + heading * beam_length,
			WORLD_MASK, excluded)
	var hit := boss.get_world_3d().direct_space_state.intersect_ray(query)
	return from.distance_to(hit["position"] as Vector3) if not hit.is_empty() else beam_length


func _excluded() -> Array[RID]:
	var out: Array[RID] = [boss.get_rid()]
	for group: StringName in [&"player", &"downed_players"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			var body := node as CollisionObject3D
			if body != null:
				out.append(body.get_rid())
	return out


## Dibuja los haces (o sus hilos de aviso) y hace que él mire por el primero.
func _draw(power: float, warning: bool) -> void:
	var floor_at := boss.floor_point(boss.global_position)
	var from := floor_at + Vector3.UP * beam_height
	var excluded := _excluded()
	boss.face_along(_heading(0))
	for index: int in _views.size():
		var heading := _heading(index)
		_views[index].aim(from, heading, _reach(from, heading, excluded), beam_width,
				floor_at.y, power, warning)


## Quema una vez a cada raider en el suelo que algún haz toca ahora.
func _burn() -> void:
	var floor_at := boss.floor_point(boss.global_position)
	var from := floor_at + Vector3.UP * beam_height
	var excluded := _excluded()
	var touch := beam_width * 0.5 + BulletField.RAIDER_RADIUS
	for raider: Node3D in Coop.alive_players(get_tree()):
		var id := raider.get_instance_id()
		if float(_rehit.get(id, 0.0)) > 0.0:
			continue
		var offset := raider.global_position - floor_at
		if offset.y > height_window:
			continue
		offset.y = 0.0
		for index: int in _count:
			var heading := _heading(index)
			var along := offset.dot(heading)
			if along < inner_gap or along > _reach(from, heading, excluded):
				continue
			if absf(offset.x * heading.z - offset.z * heading.x) > touch:
				continue
			var health := Health.find_in(raider)
			if health != null and not health.is_dead:
				health.take_damage(damage, false, boss)
				_rehit[id] = rehit_seconds
			break
