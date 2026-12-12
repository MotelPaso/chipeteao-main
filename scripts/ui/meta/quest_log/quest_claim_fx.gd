class_name QuestClaimFx
extends Control
## Capa de efectos del Registro de misiones (%ClaimFx en QuestLog.tscn, encima
## de todo y sin tomar el mouse): al reclamar, las esquirlas salen de la
## recompensa de cada tarjeta y vuelan en arco al contador de arriba. Rápido y
## con ease-out: arrancan de golpe y frenan al llegar.
## El registro llama fly() y recibe el aviso de la primera llegada (ahí cuenta
## el saldo); el aspecto y los tiempos viven aquí.

## Icono de cada esquirla que vuela.
const SHARD_ICON: Texture2D = preload("res://assets/ui/icons/shard.svg")

@export_group("Esquirlas")
## Esquirlas que salen de cada tarjeta reclamada.
@export var shards_per_origin: int = 5
## Tope de esquirlas en el aire a la vez (Reclamar todo con muchas tarjetas).
@export var max_shards: int = 18
## Lado de cada esquirla al salir, en píxeles.
@export var shard_size: float = 34.0
## Escala de la esquirla al llegar al contador (se achica al entrar).
@export var arrive_scale: float = 0.6
## Cuánto se abre el arco hacia un lado, en píxeles (al azar hasta este valor).
@export var arc_spread: float = 120.0
## Cuánto se eleva el arco sobre la línea recta, en píxeles.
@export var arc_lift: float = 60.0

@export_group("Tiempos")
## Segundos que tarda cada esquirla en llegar.
@export var flight_time: float = 0.42
## Segundos entre la salida de una esquirla y la siguiente.
@export var stagger: float = 0.035
## Segundos de espera antes de la primera salida (deja ver el sello).
@export var start_delay: float = 0.08


## Lanza esquirlas desde cada punto de `origins` (pantalla) hasta el centro de
## `target`. Llama `on_first_arrival` cuando llega la primera. Devuelve los
## segundos hasta que llega la última.
func fly(origins: Array[Vector2], target: Control, on_first_arrival: Callable) -> float:
	if origins.is_empty() or target == null:
		on_first_arrival.call()
		return 0.0
	var goal := target.get_global_rect().get_center() - global_position
	var total := mini(origins.size() * shards_per_origin, max_shards)
	for i in total:
		var start := origins[i % origins.size()] - global_position
		var delay := start_delay + stagger * i
		_launch(start, goal, delay, on_first_arrival if i == 0 else Callable())
	return start_delay + stagger * (total - 1) + flight_time


func _launch(start: Vector2, goal: Vector2, delay: float, on_arrive: Callable) -> void:
	var shard := TextureRect.new()
	shard.texture = SHARD_ICON
	shard.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shard.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shard.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shard.size = Vector2.ONE * shard_size
	shard.pivot_offset = shard.size * 0.5
	shard.modulate.a = 0.0
	add_child(shard)
	# Punto de control del arco: a un lado y por encima de la línea recta.
	var control := (start + goal) * 0.5 \
			+ Vector2(randf_range(-arc_spread, arc_spread), -arc_lift)
	_place(0.0, shard, start, control, goal)
	var tween := create_tween()
	tween.set_ignore_time_scale(true)
	tween.tween_interval(delay)
	tween.tween_property(shard, "modulate:a", 1.0, 0.0)
	tween.parallel().tween_method(_place.bind(shard, start, control, goal), 0.0, 1.0,
			flight_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(shard, "scale", Vector2.ONE * arrive_scale,
			flight_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if on_arrive.is_valid():
		tween.tween_callback(on_arrive)
	tween.tween_callback(shard.queue_free)


## Pone `shard` en el punto `t` (0 a 1) de la curva de start a goal.
func _place(t: float, shard: Control, start: Vector2, control: Vector2, goal: Vector2) -> void:
	var a := start.lerp(control, t)
	var b := control.lerp(goal, t)
	shard.position = a.lerp(b, t) - shard.size * 0.5
