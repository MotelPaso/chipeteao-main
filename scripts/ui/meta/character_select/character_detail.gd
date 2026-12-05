class_name CharacterDetail
extends DetailPanel
## Panel de detalle del selector de personaje (CharacterDetail.tscn): el
## raider que el jugador está mirando, con su retrato 3D, nombre, arma,
## pasiva y descripción completas, y su precio si está bloqueado. Las cartas
## de la cuadrícula son compactas; el texto largo vive aquí.
##
## El selector solo pasa la fila del catálogo y si está bloqueada
## (show_character); el panel decide cómo se ve y cómo entra. Cada etiqueta
## guarda su fuente y su color en la escena.

@export_group("Textos")
## Pista de desbloqueo por jefe junto al precio (%s = unlock_hint del catálogo).
@export var hint_format: String = "o %s"

## Id del raider que muestra el panel.
var character_id: String = ""

@onready var _portrait: CharacterPortrait = %Portrait
@onready var _name: Label = %Name
@onready var _weapon: Label = %Weapon
@onready var _passive: Label = %Passive
@onready var _blurb: Label = %Blurb
@onready var _lock_row: VBoxContainer = %LockRow
@onready var _price: Label = %Price
@onready var _hint: Label = %Hint


## Empieza a cargar los cuerpos 3D de esas filas (ver CharacterPortrait).
func preload_rows(rows: Array[Dictionary]) -> void:
	_portrait.preload_rows(rows)


## Muestra la fila `row` del catálogo; `locked` suma el precio en esquirlas y
## la pista del jefe. Si cambió el raider, el contenido entra con un fundido y
## un deslizamiento corto; `animate` apagado lo deja quieto (al abrir).
func show_character(row: Dictionary, locked: bool, animate: bool = true) -> void:
	# Al cerrar la pantalla, la carta con foco lo pierde cuando este panel ya
	# salió del árbol: no queda nada que mostrar.
	if not is_inside_tree():
		return
	var changed := String(row.id) != character_id
	# El primer raider que recibe el panel aparece quieto: lo anima la entrada
	# de la pantalla.
	var first := character_id.is_empty()
	character_id = String(row.id)
	_tint_border(Color(row.tint))
	_name.text = String(row.display_name)
	_weapon.text = String(row.weapon_display_name)
	_passive.text = String(row.passive_description)
	_blurb.text = String(row.get("blurb", ""))
	_lock_row.visible = locked
	if locked:
		_price.text = UiTheme.SHARDS_AMOUNT % int(row.get("unlock_cost", 0))
		var hint := String(row.get("unlock_hint", ""))
		_hint.visible = not hint.is_empty()
		_hint.text = hint_format % hint
	if changed:
		_portrait.show_character(row)
		if animate and not first:
			_play_swap()


## El retrato 3D del panel (para los arneses de prueba).
func portrait() -> CharacterPortrait:
	return _portrait
