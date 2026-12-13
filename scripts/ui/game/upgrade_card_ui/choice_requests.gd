class_name ChoiceRequests
extends RefCounted
## Pedidos de elección armada (open_choice) del selector de cartas: quién los
## paga y cómo se pagan sin pasar por las cartas. Los usa UpgradeCardUI cuando
## un altar se libera con su elección abierta o en cola (settle_choice).


## true si `request` lo paga `source` (el objeto de su callback on_pick).
static func pays_to(request: Dictionary, source: Object) -> bool:
	var callback: Callable = request.get("on_pick", Callable())
	return callback.is_valid() and callback.get_object() == source


## Saca de `queue` los pedidos que paga `source` y los devuelve en orden.
static func take_from(queue: Array[Dictionary], source: Object) -> Array[Dictionary]:
	var taken: Array[Dictionary] = []
	for i in range(queue.size() - 1, -1, -1):
		if pays_to(queue[i], source):
			taken.push_front(queue[i])
			queue.remove_at(i)
	return taken


## Paga la opción `index` de `request` sin mostrar cartas.
static func pay(request: Dictionary, index: int) -> void:
	var options: Array = request.get("options", [])
	var callback: Callable = request.get("on_pick", Callable())
	if index < options.size() and callback.is_valid():
		callback.call(options[index])
