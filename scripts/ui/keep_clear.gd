class_name KeepClear
extends Node
## Achica su Control padre, desde su esquina inferior izquierda, para que su
## borde derecho no llegue a los nodos de `beside`. Sirve para el muelle de
## equipo del HUD en solitario con el texto grande para TV (GameConfig.ui_scale):
## el lienzo lógico se angosta y el muelle chocaría con el aviso de botín y los
## potenciadores del centro. Si hay espacio, no hace nada: a escala 1 queda igual.

## Nodos que el padre no debe tocar (hermanos suyos, del mismo lienzo).
@export var beside: Array[NodePath] = []
## Aire mínimo entre el borde derecho del padre y esos nodos, en píxeles.
@export var gap: float = 12.0

var _target: Control = null
var _others: Array[Control] = []
## Un ajuste ya pedido para el final del cuadro: varios avisos juntos = uno.
var _queued: bool = false


func _ready() -> void:
	_target = get_parent() as Control
	if _target == null:
		return
	for path: NodePath in beside:
		var other := get_node_or_null(path) as Control
		if other != null:
			_others.append(other)
			other.item_rect_changed.connect(_queue_fit)
	_target.item_rect_changed.connect(_queue_fit)
	get_viewport().size_changed.connect(_queue_fit)
	_queue_fit()


func _queue_fit() -> void:
	if _queued:
		return
	_queued = true
	_fit.call_deferred()


func _fit() -> void:
	_queued = false
	if not is_instance_valid(_target) or _target.size.x <= 0.0:
		return
	var room := INF
	for other: Control in _others:
		if is_instance_valid(other):
			room = minf(room, other.position.x - gap - _target.position.x)
	var shrink := clampf(room / _target.size.x, 0.5, 1.0)
	var pivot := Vector2(0.0, _target.size.y)
	if not _target.pivot_offset.is_equal_approx(pivot):
		_target.pivot_offset = pivot
	if not _target.scale.is_equal_approx(Vector2.ONE * shrink):
		_target.scale = Vector2.ONE * shrink
