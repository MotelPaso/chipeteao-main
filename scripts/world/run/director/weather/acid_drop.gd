class_name AcidDrop
extends Node3D
## Gota de ácido que cae del cielo durante el aviso de la lluvia radiactiva:
## baja casi en vertical y toca el suelo justo cuando el aviso termina. Solo
## es visual: la salpicadura, el daño y el charco los pone WeatherDirector.
## Se crea con AcidDrop.spawn() y se borra sola al llegar al suelo.
## No va en ninguna escena: edita los valores aquí.

## Edita aquí: cómo se ve la gota al caer.
## Altura (metros) desde la que cae.
const START_HEIGHT: float = 22.0
## Radio (metros) de la gota; se estira hacia abajo al caer.
const DROP_RADIUS: float = 0.45
## Cuánto se estira la gota a lo alto (1 = redonda).
const DROP_STRETCH: float = 2.4
## Color de la gota y brillo (energía de emisión).
const DROP_COLOR: Color = Color(0.55, 1.0, 0.3)
const DROP_GLOW: float = 2.5


## Lanza una gota que llega a `at` en `seconds` segundos.
static func spawn(host: Node, at: Vector3, seconds: float) -> void:
	if host == null or not host.is_inside_tree() or seconds <= 0.0:
		return
	var parent := host.get_tree().current_scene
	if parent == null:
		parent = host
	var drop := AcidDrop.new()
	parent.add_child(drop)
	drop._fall(at, seconds)


func _fall(target: Vector3, seconds: float) -> void:
	global_position = target + Vector3.UP * START_HEIGHT
	var mesh := SphereMesh.new()
	mesh.radius = DROP_RADIUS
	mesh.height = DROP_RADIUS * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var material := StandardMaterial3D.new()
	material.albedo_color = DROP_COLOR
	material.emission_enabled = true
	material.emission = DROP_COLOR
	material.emission_energy_multiplier = DROP_GLOW
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.material_override = material
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.scale = Vector3(1.0, DROP_STRETCH, 1.0)
	add_child(body)
	var tween := create_tween()
	tween.tween_property(self, "global_position", target, seconds) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)
