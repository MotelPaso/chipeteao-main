class_name AirborneGuard
extends RefCounted
## Protege a raiders lanzados por un clima (el tornado, el choque del tsunami)
## hasta que vuelven a tocar el suelo: nada les hace daño mientras vuelan.
## Quien lanza llama a add() y tick() cada frame; la protección es
## Health.guard_for, que caduca sola si este ayudante deja de renovarla.
## No va en ninguna escena: edita los valores aquí.

## Edita aquí: segundos mínimos de protección (el despegue tarda en dejar el
## suelo) y máximos (por si nunca aterriza bien).
const MIN_SECONDS: float = 0.4
const MAX_SECONDS: float = 6.0
## Segundos que dura cada renovación de Health.guard_for.
const RENEW_SECONDS: float = 0.25

## Metros a los que safe_direction comprueba que haya suelo caminable en la
## dirección del lanzamiento (un lanzamiento fuerte vuela unos 40 m).
const LANDING_CHECKS: Array[float] = [8.0, 16.0, 24.0, 32.0, 40.0]
## Cuánto gira (radianes) cada intento de safe_direction.
const DIRECTION_STEP: float = 0.5

## cuerpo -> segundos que lleva protegido.
var _bodies: Dictionary = {}


func add(body: Node3D) -> void:
	if is_instance_valid(body):
		_bodies[body] = 0.0


func is_empty() -> bool:
	return _bodies.is_empty()


func tick(delta: float) -> void:
	for body: Variant in _bodies.keys():
		if not is_instance_valid(body) or not (body as Node).is_inside_tree():
			_bodies.erase(body)
			continue
		var raider := body as Node3D
		var time := float(_bodies[body]) + delta
		_bodies[body] = time
		var landed := time >= MIN_SECONDS and raider is CharacterBody3D \
				and (raider as CharacterBody3D).is_on_floor()
		if landed or time >= MAX_SECONDS:
			_bodies.erase(body)
			continue
		var health := Health.find_in(raider)
		if health != null:
			health.guard_for(RENEW_SECONDS)


## Dirección (XZ, normalizada) en la que lanzar algo desde `from` para que
## caiga en suelo firme: `preferred` si a lo largo de LANDING_CHECKS todo es
## caminable; si no, la más parecida que lo sea, y si ninguna lo es del todo,
## la que tenga más suelo. Así un lanzamiento fuerte no tira a nadie al vacío.
static func safe_direction(layout: StageLayout, from: Vector2, preferred: Vector2) -> Vector2:
	var base := preferred.normalized() if preferred.length_squared() > 0.0001 else Vector2.RIGHT
	if layout == null:
		return base
	var best := base
	var best_score := -1
	for i in int(TAU / DIRECTION_STEP) + 1:
		# 0, +1, -1, +2, -2... pasos alrededor de la preferida.
		var turn := DIRECTION_STEP * float((i + 1) / 2) * (1.0 if i % 2 == 1 else -1.0)
		var direction := base.rotated(turn)
		var score := 0
		for distance: float in LANDING_CHECKS:
			if layout.walkable_xz(from + direction * distance):
				score += 1
		if score == LANDING_CHECKS.size():
			return direction
		if score > best_score:
			best_score = score
			best = direction
	return best

