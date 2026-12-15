class_name HordeShadows
extends MultiMeshInstance3D
## Sombras redondas de la horda: un disco oscuro bajo los pies de cada enemigo
## que no proyecta la sombra del sol (EnemyBase.sun_shadow apagado: la horda
## común). Una sola MultiMesh para todos, que se dibuja con una llamada por
## vista; la sombra del sol de cada cuerpo, en cambio, se redibujaba en cada
## corte de sombra de cada vista (con 240 enemigos y 4 jugadores eran unas
## 8000 llamadas por frame). EnemySpawner la crea como hija
## (scenes/systems/HordeShadows.tscn) y se actualiza en cada tick de física,
## después de que los enemigos se movieron.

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

@export_group("Capacidad")
## Discos que caben a la vez: el tope de la horda (max_active del spawner) más los de las oleadas.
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
	var quad := QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Y
	quad.size = Vector2.ONE
	quad.material = material
	var discs := MultiMesh.new()
	discs.transform_format = MultiMesh.TRANSFORM_3D
	discs.mesh = quad
	discs.instance_count = max_shadows
	discs.visible_instance_count = 0
	multimesh = discs


func _physics_process(_delta: float) -> void:
	var count := 0
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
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
		if count >= max_shadows:
			break
	multimesh.visible_instance_count = count
