extends CharacterBody3D
## Enemigo mínimo del piso de horda (tools/piso_horda.gd): persigue su punto
## con move_and_slide y nada más. Sin IA, sin separación, sin vida ni
## efectos: lo que cuesta cualquier enemigo que camina con física.

## Punto que persigue (lo mueve piso_horda.gd).
var target: Node3D = null
## Velocidad de persecución, en m/s (la de un zombi).
var speed: float = 5.6
var _gravity: float = 20.0


func _physics_process(delta: float) -> void:
	var to := target.global_position - global_position
	to.y = 0.0
	var length := to.length()
	var flat := to / length * speed if length > 0.5 else Vector3.ZERO
	velocity = Vector3(flat.x, velocity.y - _gravity * delta if not is_on_floor() else 0.0, flat.z)
	move_and_slide()
	if length > 0.01:
		rotation.y = atan2(-to.x, -to.z)
