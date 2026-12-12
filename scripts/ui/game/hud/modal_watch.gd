class_name ModalWatch
extends Node
## Avisa cuando se abre o se cierra una capa modal sobre la partida (la carta
## de subida de nivel, la pausa, la pantalla de fin, la tienda, la ruleta: las
## del contrato BlockingUi). El HUD se oculta mientras haya una, para que no
## compita con ella. Procesa siempre: esas capas pausan el árbol, y un nodo
## pausado no vería abrirse ninguna.

## Cambió si hay una capa modal abierta.
signal changed(open: bool)

var _open: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	var open := BlockingUi.any_open(get_tree())
	if open != _open:
		_open = open
		changed.emit(open)


## ¿Hay una capa modal abierta ahora?
func is_open() -> bool:
	return _open
