class_name HordeShadows
extends MultiMeshInstance3D
## Sombras redondas de la horda: un disco oscuro bajo los pies de cada enemigo
## que no proyecta la sombra del sol (EnemyBase.sun_shadow apagado: la horda
## común). Una sola MultiMesh para todos, que se dibuja con una llamada por
## vista; la sombra del sol, en cambio, cuesta una llamada por cuerpo, por
## corte de sombra y por vista, miles por frame con la horda llena y pantalla
## dividida. EnemySpawner la crea como hija (scenes/systems/HordeShadows.tscn)
## y se actualiza en cada tick de física, después de que los enemigos se movieron.

const SHADER := preload("res://assets/shaders/horde_shadow.gdshader")

@export_group("Aspecto")
## Color del disco; el alfa es su opacidad en el centro (se desvanece hacia el borde).
@export var shadow_color: Color = Color(0.0, 0.0, 0.0, 0.45)
## Fracción del radio que se desvanece hacia el borde (0 = borde duro, 1 = todo difuso).
@export_range(0.0, 1.0) var edge_softness: float = 0.6
## Diámetro del disco en múltiplos del radio de golpe del cuerpo (2 = justo el ancho del cuerpo).
@export var size_per_radius: float = 2.8
## Metros sobre los pies del cuerpo a los que se dibuja el disco.
@export var lift: float = 0.04
## Metros que el disco se acerca a la cámara al dibujarse: en una ladera, el lado de arriba no queda enterrado en el suelo.
@export var view_bias: float = 0.35

@export_group("Capacidad")
## Discos que caben a la vez: el tope de la horda (max_active del spawner) más los de las oleadas. 0 = sin discos.
@export var max_shadows: int = 400


## La escena fija process_physics_priority en 100 (después de los enemigos,
## que van en 0: los discos quedan donde terminó cada cuerpo este tick), la
## sombra apagada y un AABB fijo del tamaño de cualquier arena (la MultiMesh se
## mueve con la horda y así la cámara nunca la recorta).
func _ready() -> void:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"shadow_color", shadow_color)
	material.set_shader_parameter(&"edge_softness", edge_softness)
	material.set_shader_parameter(&"view_bias", view_bias)
	var quad := QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Y
	quad.size = Vector2.ONE
	quad.material = material
	var discs := MultiMesh.new()
	discs.transform_format = MultiMesh.TRANSFORM_3D
	discs.mesh = quad
	discs.instance_count = maxi(max_shadows, 0)
	discs.visible_instance_count = 0
	multimesh = discs
	# Sin capacidad no hay discos que mover.
	set_physics_process(discs.instance_count > 0)


func _physics_process(_delta: float) -> void:
	# La capacidad es la de la MultiMesh: escribir más allá es un error del motor.
	var capacity := multimesh.instance_count
	var count := 0
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		if count >= capacity:
			break
		var enemy := node as EnemyBase
		if enemy == null:
			continue
		var size := enemy.round_shadow_size(size_per_radius)
		if size <= 0.0:
			continue
		multimesh.set_instance_transform(count, Transform3D(
				Basis.from_scale(Vector3(size, 1.0, size)),
				enemy.global_position + Vector3(0.0, lift, 0.0)))
		count += 1
	multimesh.visible_instance_count = count
