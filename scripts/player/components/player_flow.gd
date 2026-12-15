class_name PlayerFlow
extends RefCounted
## Fuerzas externas sobre un raider, por id de quien las pone (los climas:
## "quake", "tsunami", "tornado", "acid"). Player las suma a su movimiento:
## empuje horizontal (m/s que se suman a la velocidad deseada), toma de
## control (sin input mientras dure), velocidad vertical fija (el tornado lo
## sube) y factores de velocidad con reloj (el ácido frena). Todo caduca
## solo: la fuente lo vuelve a poner cada frame mientras dure, así un clima
## cortado de golpe (cambio de etapa, viaje a la arena de un jefe) nunca deja
## al raider empujado. Player las borra todas al caer.
## Aquí no hay valores para editar: los pone cada clima (nodo Weather).

## Segundos que dura un empuje o una elevación si nadie la renueva.
const DEFAULT_TTL: float = 0.2

## id -> {"push": Vector3, "grip": float, "control": bool, "left": float}
var _pushes: Dictionary = {}
## id -> {"value": velocidad vertical (m/s), "left": float}
var _lifts: Dictionary = {}
## id -> {"factor": float, "left": float}
var _speed_factors: Dictionary = {}


## Empuje horizontal de `id`. `grip` (m/s²) es la aceleración mínima con que
## el cuerpo alcanza la velocidad pedida (0 = la normal del raider);
## `takes_control` anula el input mientras esté puesto.
func set_push(id: StringName, push: Vector3, grip: float = 0.0,
		takes_control: bool = false, ttl: float = DEFAULT_TTL) -> void:
	push.y = 0.0
	_pushes[id] = {"push": push, "grip": grip, "control": takes_control, "left": ttl}


## Velocidad vertical que `id` impone cada frame (reemplaza a la gravedad).
func set_lift(id: StringName, vertical_speed: float, ttl: float = DEFAULT_TTL) -> void:
	_lifts[id] = {"value": vertical_speed, "left": ttl}


## Multiplica la velocidad de caminar por `factor` durante `seconds`.
## Volver a pedirlo renueva el reloj.
func set_speed_factor(id: StringName, factor: float, seconds: float) -> void:
	_speed_factors[id] = {"factor": factor, "left": seconds}


## Quita el empuje, la elevación y el factor de velocidad de `id`.
func clear(id: StringName) -> void:
	_pushes.erase(id)
	_lifts.erase(id)
	_speed_factors.erase(id)


func clear_all() -> void:
	_pushes.clear()
	_lifts.clear()
	_speed_factors.clear()


func tick(delta: float) -> void:
	for table: Dictionary in [_pushes, _lifts, _speed_factors]:
		if table.is_empty():
			continue
		for id: StringName in table.keys():
			var entry: Dictionary = table[id]
			entry["left"] = float(entry["left"]) - delta
			if float(entry["left"]) <= 0.0:
				table.erase(id)


func push() -> Vector3:
	var total := Vector3.ZERO
	for entry: Dictionary in _pushes.values():
		total += entry["push"]
	return total


func grip() -> float:
	var best := 0.0
	for entry: Dictionary in _pushes.values():
		best = maxf(best, float(entry["grip"]))
	return best


func takes_control() -> bool:
	for entry: Dictionary in _pushes.values():
		if bool(entry["control"]):
			return true
	return false


func has_lift() -> bool:
	return not _lifts.is_empty()


## La elevación más fuerte hacia arriba (o la menos negativa).
func lift() -> float:
	var best := -INF
	for entry: Dictionary in _lifts.values():
		best = maxf(best, float(entry["value"]))
	return best


func speed_factor() -> float:
	var factor := 1.0
	for entry: Dictionary in _speed_factors.values():
		factor *= float(entry["factor"])
	return factor
