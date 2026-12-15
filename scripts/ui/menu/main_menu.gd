extends Control
## Menú principal, la escena de entrada del juego: cuatro tarjetas grandes
## (Cacería, Misiones, Colección, Armería) más Ajustes y Salir. Solo Cacería
## lleva al selector de personaje; las otras abren su pantalla, que vuelve
## aquí con su botón Volver o con ui_cancel (B / Escape). Tras un rato sin
## tocar nada aparece la pantalla de espera (AttractScreen).
##
## Cada tarjeta (MenuTile.tscn) es dueña de su aspecto y su movimiento; este
## script las conecta, escribe su dato vivo (misiones por reclamar, saldo de
## esquirlas), le pasa a Cacería la foto del raider elegido y cablea el foco
## del control. El foco vuelve a la tarjeta desde
## la que saliste.

@export_group("Textos")
## Dato de la tarjeta Misiones con recompensas esperando (%d = cuántas).
@export var quests_claimable_format: String = "%d por reclamar"
## Versión abajo a la derecha (%s = application/config/version).
@export var version_format: String = "v%s"
## Indicación del botón de aceptar, abajo a la izquierda.
@export var choose_hint: String = "Elegir"

@export_group("Movimiento")
## Retraso (segundos) entre una tarjeta y la siguiente en la entrada.
@export var tile_stagger: float = 0.05
## Escala máxima del golpe del saldo de esquirlas al cambiar.
@export var shards_pop_peak: float = 1.12
## Duración del golpe del saldo de esquirlas, en segundos.
@export var shards_pop_time: float = 0.22

## Nombre de la tarjeta desde la que se salió del menú, para devolverle el
## foco al volver (vive mientras dure la sesión).
static var _last_tile: StringName = &"HuntButton"

@onready var _layout: Control = %Layout
@onready var _hunt: MenuTile = %HuntButton
@onready var _quests: MenuTile = %QuestsButton
@onready var _collection: MenuTile = %CollectionButton
@onready var _armory: MenuTile = %ArmoryButton
@onready var _settings_button: Button = %SettingsButton
@onready var _quit_button: Button = %QuitButton
@onready var _settings_panel: SettingsPanel = %SettingsPanel
@onready var _shards_label: Label = %ShardsLabel
@onready var _version_label: Label = %VersionLabel
@onready var _hints_slot: HBoxContainer = %HintsSlot
@onready var _studio: PortraitStudio = %PortraitStudio
@onready var _attract: AttractScreen = %AttractScreen
@onready var _background: CanvasItem = $Background


func _ready() -> void:
	_hunt.pressed.connect(_open.bind(_hunt, ScenePaths.CHARACTER_SELECT))
	_quests.pressed.connect(_open.bind(_quests, ScenePaths.QUEST_LOG))
	_collection.pressed.connect(_open.bind(_collection, ScenePaths.COLLECTION))
	_armory.pressed.connect(_open.bind(_armory, ScenePaths.RELIC_SHOP))
	UiRoles.secondary(_settings_button)
	UiRoles.secondary(_quit_button)
	_settings_button.pressed.connect(_settings_panel.open)
	_settings_panel.closed.connect(func() -> void: _settings_button.grab_focus())
	_quit_button.pressed.connect(_on_quit_pressed)
	# En el navegador no hay ventana que cerrar; en modo feria nadie debe cerrar el juego.
	_quit_button.visible = not OS.has_feature("web") and not GameConfig.feria_mode
	MenuNav.setup_screen(null, Callable(), _hints_slot, [["ui_accept", choose_hint]])
	_version_label.text = version_format % String(
			ProjectSettings.get_setting("application/config/version", "0.0.0"))
	_refresh_stats()
	_show_hunt_raider()
	_link_focus()
	_attract.watch([_layout, _settings_panel], _background, _studio)
	var remembered := get_node_or_null("%" + String(_last_tile)) as Control
	(remembered if remembered != null else _hunt).grab_focus()
	# Una sola entrada: al volver de una sección entra la pantalla entera; solo
	# al abrir el juego las tarjetas entran una tras otra.
	if not MenuNav.arrive(_layout):
		_play_entrance()


func _open(tile: MenuTile, scene_path: String) -> void:
	if MenuNav.go(_layout, scene_path, MenuNav.Direction.FORWARD):
		_last_tile = tile.name


func _on_quit_pressed() -> void:
	Settings.flush_save()
	get_tree().quit()


## Los datos vivos de las tarjetas: se leen una vez al abrir, porque nada los
## cambia mientras esta pantalla está arriba.
func _refresh_stats() -> void:
	_shards_label.text = UiTheme.SHARDS_BALANCE % SaveData.shards
	var claimable := 0
	for quest: Dictionary in QuestCatalog.QUEST_LIBRARY:
		var quest_id := String(quest.id)
		if SaveData.is_quest_completed(quest_id) and not SaveData.is_quest_claimed(quest_id):
			claimable += 1
	_quests.set_stat(quests_claimable_format % claimable if claimable > 0 else "")
	_armory.set_stat(UiTheme.SHARDS_AMOUNT % SaveData.shards)


## La tarjeta Cacería muestra al raider elegido en esta sesión (al abrir el
## juego, el inicial). Si su modelo no existe, muestra al inicial. La foto la
## saca PortraitStudio al tamaño real del dibujo de la tarjeta, cuando ya
## tiene tamaño y otra vez si la ventana cambia (sizes_changed); una que ya
## estaba en la caché se pone sin fundido.
func _show_hunt_raider() -> void:
	var row := CharacterCatalog.by_id_or_default(GameConfig.selected_character_id)
	var model := String(row.get("model_scene", ""))
	if not model.is_empty() and not ResourceLoader.exists(model, "PackedScene"):
		row = CharacterCatalog.by_id(CharacterCatalog.DEFAULT_ID)
	_studio.sizes_changed.connect(func() -> void:
		var pixels := _hunt.art_pixels()
		var face := _studio.cached(String(row.id), pixels)
		if face != null:
			_hunt.art_texture = face
			return
		_studio.request(row, pixels, func(_id: String, photo: Texture2D) -> void:
			if _hunt.art_texture != null:
				_hunt.art_texture = photo
			else:
				_hunt.set_art(photo)))


## Las tarjetas entran una tras otra, de izquierda a derecha (solo al abrir
## el juego: es un momento que se ve una vez por sesión).
func _play_entrance() -> void:
	var tiles: Array[MenuTile] = [_hunt, _quests, _collection, _armory]
	for i in tiles.size():
		tiles[i].play_entrance(tile_stagger * i)


## Vecinos de foco a mano: las tarjetas en fila (los extremos no dan la
## vuelta), abajo de cualquier tarjeta está Ajustes, y de la fila de abajo se
## sube a la última tarjeta usada.
func _link_focus() -> void:
	var tiles: Array[Control] = [_hunt, _quests, _collection, _armory]
	var below: Control = _settings_button
	for i in tiles.size():
		var tile := tiles[i]
		MenuFocus.wire(tile, SIDE_LEFT, tiles[maxi(i - 1, 0)])
		MenuFocus.wire(tile, SIDE_RIGHT, tiles[mini(i + 1, tiles.size() - 1)])
		MenuFocus.wire(tile, SIDE_TOP, tile)
		MenuFocus.wire(tile, SIDE_BOTTOM, below)
	var last_right: Control = _quit_button if _quit_button.visible else _settings_button
	MenuFocus.wire(_settings_button, SIDE_LEFT, _settings_button)
	MenuFocus.wire(_settings_button, SIDE_RIGHT, last_right)
	MenuFocus.wire(_settings_button, SIDE_TOP, _hunt)
	MenuFocus.wire(_settings_button, SIDE_BOTTOM, _settings_button)
	MenuFocus.wire(_quit_button, SIDE_LEFT, _settings_button)
	MenuFocus.wire(_quit_button, SIDE_RIGHT, _quit_button)
	MenuFocus.wire(_quit_button, SIDE_TOP, _armory)
	MenuFocus.wire(_quit_button, SIDE_BOTTOM, _quit_button)
