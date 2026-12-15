class_name PlayerTag
extends Label3D
## Chapa «J2» que flota sobre cada raider en co-op (Player.tscn > PlayerTag),
## en el color de su jugador y con contorno de tinta: los compañeros se
## distinguen por el número, no solo por el color (daltonismo). Es la misma
## chapa del HUD, del minimapa y del mapa de Tab. En solitario no se muestra.
## Tamaño de letra, contorno y escala son propiedades de este Label3D en
## Player.tscn; la altura y cuándo se esconde, los exports de abajo.

@export_group("Chapa")
## Altura sobre los pies del raider, en metros.
@export var height: float = 2.2
## Se esconde mientras el raider está caído: su cartel de rescate ocupa ese
## lugar y ya dice quién es.
@export var hide_when_downed: bool = true

var _body: Node3D = null


func _ready() -> void:
	visible = false
	set_process(false)
	_setup.call_deferred()


func _process(_delta: float) -> void:
	visible = not _body.is_in_group(&"downed_players")


## Después de que el spawner fija player_index y Coop ya sabe cuántos juegan.
func _setup() -> void:
	_body = get_parent() as Node3D
	if _body == null or not Coop.is_coop():
		return
	var slot := int(_body.get("player_index"))
	text = UiTheme.PLAYER_TAG % (slot + 1)
	font = UiTheme.display_font()
	modulate = MapDraw.player_color(slot)
	outline_modulate = UiTheme.INK
	position = Vector3(0.0, height, 0.0)
	# En la capa visual del cuerpo propio: la cámara en primera persona de su
	# dueño la oculta junto con el cuerpo.
	var rig := _body.get_node_or_null(^"CameraRig")
	if rig != null and rig.has_method(&"rig_visual_layer"):
		layers = int(rig.call(&"rig_visual_layer"))
	visible = true
	set_process(hide_when_downed)
