class_name FitToView
extends Node
## Achica su Control padre, parejo y centrado, cuando su contenido no cabe en
## la pantalla: pasa con el texto grande para TV (GameConfig.ui_scale), que
## deja un lienzo lógico más chico (1024x576 con 1.25). Si el contenido cabe,
## no hace nada, así que a escala 1 la pantalla queda igual que siempre.
## Va como hijo del nodo a ajustar (Layout del selector, Center de Ajustes y
## del fin de partida). Nunca agranda.

## Aire que se deja a cada lado al achicar, en píxeles del lienzo.
@export var margin: float = 8.0

var _target: Control = null
## Un ajuste ya pedido para el final del cuadro: varios avisos juntos = uno.
var _queued: bool = false


func _ready() -> void:
	_target = get_parent() as Control
	if _target == null:
		return
	_target.resized.connect(_queue_fit)
	_target.minimum_size_changed.connect(_queue_fit)
	get_viewport().size_changed.connect(_queue_fit)
	_queue_fit()


func _queue_fit() -> void:
	if _queued:
		return
	_queued = true
	_fit.call_deferred()


func _fit() -> void:
	_queued = false
	if not is_instance_valid(_target) or not _target.is_inside_tree():
		return
	var full := _target.get_viewport_rect().size
	var need := _target.size.max(_target.get_combined_minimum_size())
	# Cabe (o es de pantalla completa y mide lo mismo que ella): nada que hacer.
	if need.x <= full.x + 0.5 and need.y <= full.y + 0.5:
		_apply(Vector2.ONE, _target.pivot_offset)
		return
	var view := full - Vector2.ONE * margin * 2.0
	var shrink := minf(view.x / need.x, view.y / need.y)
	# El pivote que deja el rectángulo achicado justo en el centro de la vista.
	var centered := (full - need * shrink) * 0.5
	_apply(Vector2.ONE * shrink, (centered - _target.position) / (1.0 - shrink))


## Escribe solo lo que cambió: así un ajuste nunca dispara otro igual.
func _apply(scale: Vector2, pivot: Vector2) -> void:
	if not _target.pivot_offset.is_equal_approx(pivot):
		_target.pivot_offset = pivot
	if not _target.scale.is_equal_approx(scale):
		_target.scale = scale
