class_name MythosSkipHold
extends RefCounted
## MANTENER PARA SALTAR una cinemática de jefe (la usan MythosCinematic,
## MythosJourney y LobsterEntrance): cualquier raider mantiene su acción de saltar el tiempo
## pedido. Quien ya la venía manteniendo al empezar (cargando un altar,
## reanimando) primero tiene que soltarla: así nadie salta por accidente.

var _held: float = 0.0
var _armed: bool = false


## Empieza de cero (un acto nuevo).
func reset() -> void:
	_held = 0.0
	_armed = false


## Un frame: true cuando alguien mantuvo `action` (nombre base, sin slot)
## `hold_seconds` segundos seguidos.
func tick(delta: float, action: StringName, hold_seconds: float) -> bool:
	var pressed := false
	for slot: int in maxi(Coop.player_count, 1):
		if Input.is_action_pressed(Coop.action(slot, action)):
			pressed = true
	if not _armed:
		_armed = not pressed
		pressed = false
	_held = _held + delta if pressed else 0.0
	return _held >= hold_seconds


## Cuánto lleva mantenida (0-1 de `hold_seconds`): lo dibuja el cartel.
func fraction(hold_seconds: float) -> float:
	return _held / maxf(hold_seconds, 0.01)
