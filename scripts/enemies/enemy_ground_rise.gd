class_name EnemyGroundRise
extends RefCounted
## Entrada saliendo de la tierra (los spawns normales: anillo, hordas y
## oleadas). El cuerpo ya está en su sitio, apagado (sin proceso ni
## colisión), mientras su dibujo sube desde `depth` metros bajo el suelo con
## un pequeño rebote; al salir, el dibujo queda en su sitio y el cuerpo
## despierta. Levanta tierra al empezar. Los valores los pone el enemigo
## (EnemyBase, grupo «Salida de la tierra»).


static func play(enemy: Node3D, visual: Node3D, depth: float, seconds: float,
		dirt_color: Color, dirt_count: int) -> void:
	if visual == null or depth <= 0.0 or seconds <= 0.0:
		return
	var rest := visual.position
	visual.position = rest + Vector3.DOWN * depth
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	if dirt_count > 0:
		Juice.burst(enemy.global_position + Vector3.UP * 0.2, dirt_color, dirt_count)
	# Tween del árbol, no del nodo: un tween del enemigo apagado no corre.
	var tween := enemy.get_tree().create_tween()
	tween.tween_property(visual, "position", rest, seconds) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Referencia débil: el enemigo puede liberarse mientras sube.
	var enemy_ref: WeakRef = weakref(enemy)
	tween.tween_callback(func() -> void:
		var body := enemy_ref.get_ref() as Node
		if body != null:
			body.process_mode = Node.PROCESS_MODE_INHERIT)
