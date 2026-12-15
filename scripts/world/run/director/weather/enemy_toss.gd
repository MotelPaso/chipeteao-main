class_name EnemyToss
extends RefCounted
## Lanza enemigos por el aire en parábola (el choque del tsunami). El cuerpo
## viaja apagado pegado al terreno hasta donde cae, y solo su dibujo sube y
## baja (EnemyBase.set_visual_lift), así ningún cuerpo queda en el aire para
## el detector del harness. Al caer despierta (si nadie más lo tiene apagado)
## y recibe un golpe. Quien lanza llama a toss() y tick() cada frame.

## Motivo con que apaga a los enemigos en vuelo (EnemyBase.add_hold).
const HOLD: StringName = &"toss"

var _layout: StageLayout
## Cada vuelo: {"enemy", "from", "to", "t", "time", "apex", "start_lift",
## "offset", "damage"}.
var _flights: Array[Dictionary] = []


func _init(layout: StageLayout) -> void:
	_layout = layout


func is_empty() -> bool:
	return _flights.is_empty()


## Lanza `enemy` hacia `direction` (XZ, normalizado) a `reach` metros (o
## menos, si ahí no hay suelo caminable), en `seconds`, subiendo `apex`
## metros. Al caer pierde `damage_fraction` de su vida máxima.
func toss(enemy: EnemyBase, direction: Vector2, reach: float, seconds: float, apex: float,
		damage_fraction: float, start_lift: float = 0.0) -> void:
	if enemy == null or not enemy.is_inside_tree():
		return
	var from := Vector2(enemy.global_position.x, enemy.global_position.z)
	var to := from
	for fraction: float in [1.0, 0.75, 0.5, 0.25]:
		var spot := from + direction * reach * fraction
		if _layout.walkable_xz(spot):
			to = spot
			break
	var ground := _layout.terrain_height(from)
	enemy.add_hold(HOLD)
	_flights.append({
		"enemy": enemy, "from": from, "to": to, "t": 0.0, "time": maxf(seconds, 0.05),
		"apex": apex, "start_lift": start_lift,
		"offset": maxf(enemy.global_position.y - ground, 0.0), "damage": damage_fraction,
	})


func tick(delta: float) -> void:
	for i in range(_flights.size() - 1, -1, -1):
		var flight := _flights[i]
		var enemy := _enemy_of(flight)
		if enemy == null:
			_flights.remove_at(i)
			continue
		flight["t"] = float(flight["t"]) + delta
		var f := clampf(float(flight["t"]) / float(flight["time"]), 0.0, 1.0)
		var xz: Vector2 = (flight["from"] as Vector2).lerp(flight["to"], f)
		enemy.global_position = Vector3(xz.x, _layout.terrain_height(xz) + float(flight["offset"]),
				xz.y)
		enemy.set_visual_lift(float(flight["start_lift"]) * (1.0 - f)
				+ float(flight["apex"]) * 4.0 * f * (1.0 - f))
		enemy.rotate_y(9.0 * delta)
		if f >= 1.0:
			_flights.remove_at(i)
			_land(enemy, float(flight["damage"]), true)


## Todos caen ya donde iban, sin golpe ni efectos (el clima se cortó).
func land_all_now() -> void:
	for flight: Dictionary in _flights:
		var enemy := _enemy_of(flight)
		if enemy == null:
			continue
		if enemy.is_inside_tree():
			var xz: Vector2 = flight["to"]
			enemy.global_position = Vector3(xz.x,
					_layout.terrain_height(xz) + float(flight["offset"]), xz.y)
		_land(enemy, 0.0, false)
	_flights.clear()


static func _land(enemy: EnemyBase, damage_fraction: float, feedback: bool) -> void:
	enemy.set_visual_lift(0.0)
	enemy.remove_hold(HOLD)
	if not feedback:
		return
	var health := Health.find_in(enemy)
	if health != null and not health.is_dead and damage_fraction > 0.0:
		health.take_damage(health.max_hp * damage_fraction)
	Juice.burst(enemy.global_position, Color(0.75, 0.9, 1.0), 6)


static func _enemy_of(entry: Dictionary) -> EnemyBase:
	var enemy: Variant = entry["enemy"]
	if not is_instance_valid(enemy):
		return null
	return enemy as EnemyBase
