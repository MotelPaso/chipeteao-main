class_name QuestTypes
extends RefCounted
## Tipo de cada misión (bajas, jefes, altares…) para el Registro de misiones:
## su pestaña, su título y su icono, más el icono propio de cada misión. El
## tipo sale del contador `stat` de la fila de QuestCatalog, así el catálogo no
## necesita un campo nuevo. Un contador que no está en ninguna lista cae en el
## tipo de respaldo (FALLBACK_TYPE).
##
## Es estático y nunca va en una escena: edita los valores aquí.

## Carpeta de los SVG.
const ICON_DIR := "res://assets/ui/icons/quests/"
## Tipo de una misión cuyo contador no aparece en STATS ni en PREFIXES.
const FALLBACK_TYPE := "runs"
## Edita aquí: los tipos en el orden en que salen en el registro. `title` es
## el título del grupo (GLOSARIO) e `icon` un archivo dentro de ICON_DIR.
const TYPES: Array[Dictionary] = [
	{"id": "kills", "title": "Bajas", "icon": "quest_kills.svg"},
	{"id": "bosses", "title": "Jefes", "icon": "quest_bosses.svg"},
	{"id": "shrines", "title": "Altares", "icon": "quest_shrines.svg"},
	{"id": "chests", "title": "Cofres", "icon": "quest_chests.svg"},
	{"id": "characters", "title": "Personajes", "icon": "quest_characters.svg"},
	{"id": "maps", "title": "Mapas", "icon": "quest_maps.svg"},
	{"id": "laps", "title": "Vueltas", "icon": "quest_laps.svg"},
	{"id": "evolutions", "title": "Evoluciones", "icon": "quest_evolutions.svg"},
	{"id": "runs", "title": "Incursiones", "icon": "quest_runs.svg"},
]
## Edita aquí: icono propio de cada misión (id de QuestCatalog -> archivo
## dentro de ICON_DIR), para que dos misiones de la misma pestaña no muestren
## el mismo dibujo. Una misión que no está aquí usa el icono de su tipo.
const QUEST_ICONS: Dictionary[String, String] = {
	"kills_100": "quest_kills.svg",
	"kills_500": "quest_kills_crossed.svg",
	"kills_2000": "quest_kills_skull.svg",
	"kills_5000": "quest_kills_meteor.svg",
	"fenwraith_5": "quest_ghost.svg",
	"bosses_1": "quest_bosses.svg",
	"bosses_5": "quest_bosses_crowns.svg",
	"bosses_15": "quest_bosses_broken.svg",
	"secret_coffer_mimic": "quest_mimic.svg",
	"secret_grubthing": "quest_worm.svg",
	"shrines_3": "quest_shrines.svg",
	"shrines_10": "quest_shrines_many.svg",
	"chests_3": "quest_chests.svg",
	"chests_10": "quest_chest_open.svg",
	"rook_win": "quest_characters.svg",
	"dunes_run_1": "quest_dunes.svg",
	"dunes_runs_3": "quest_cactus.svg",
	"fen_run_1": "quest_swamp.svg",
	"fen_win_1": "quest_boot.svg",
	"tier2_win": "quest_laps.svg",
	"tier3_win": "quest_laps_star.svg",
	"evolve_1": "quest_evolutions.svg",
	"evolve_4": "quest_evolutions_many.svg",
	"runs_3": "quest_runs.svg",
	"runs_10": "quest_footprints.svg",
	"runs_25": "quest_chain.svg",
	"survive_5": "quest_hourglass.svg",
	"survive_10": "quest_clock.svg",
	"survive_15": "quest_shield.svg",
	"level_10": "quest_level_up.svg",
	"level_20": "quest_level_star.svg",
	"level_30": "quest_level_gem.svg",
	"wins_1": "quest_sunrise.svg",
	"wins_3": "quest_trophy.svg",
	"daily_1": "quest_calendar.svg",
	"daily_7": "quest_candle.svg",
	"endless_20": "quest_moon.svg",
	"endless_25": "quest_stars.svg",
	"relic_1": "quest_relic.svg",
}
## Edita aquí: contador exacto de SaveData -> id de tipo.
const STATS: Dictionary[String, String] = {
	"total_kills": "kills",
	"bosses_killed": "bosses",
	"shrines_used": "shrines",
	"chests_opened": "chests",
	"evolutions_total": "evolutions",
	"any_t2_win": "laps",
	"any_t3_win": "laps",
}
## Edita aquí: prefijo de contador -> id de tipo, para los contadores que
## llevan un id de otro catálogo en el nombre (ver quest_catalog.gd). Se
## prueban en este orden, después de STATS.
const PREFIXES: Array[Array] = [
	["kills_", "kills"],
	["slain_", "bosses"],
	["runs_as_", "characters"],
	["wins_as_", "characters"],
	["runs_on_", "maps"],
	["victories_", "maps"],
	["evo_", "evolutions"],
]

## Texturas ya cargadas, por nombre de archivo.
static var _cache: Dictionary[String, Texture2D] = {}


## Id del tipo de una misión según su contador `stat`.
static func type_of(stat: String) -> String:
	if STATS.has(stat):
		return STATS[stat]
	for pair: Array in PREFIXES:
		if stat.begins_with(String(pair[0])):
			return String(pair[1])
	return FALLBACK_TYPE


## Ids de todos los tipos, en el orden del registro.
static func ids() -> Array[String]:
	var all: Array[String] = []
	for row: Dictionary in TYPES:
		all.append(String(row.id))
	return all


## Título de grupo de ese tipo, o el propio id si no tiene fila.
static func title(type_id: String) -> String:
	return String(_row(type_id).get("title", type_id))


## Icono de ese tipo; null si el tipo no tiene fila o falta el archivo.
static func texture(type_id: String) -> Texture2D:
	return _load(String(_row(type_id).get("icon", "")))


## Icono propio de la misión `quest` (fila de QuestCatalog), o el de su tipo
## si no tiene uno en QUEST_ICONS.
static func quest_texture(quest: Dictionary) -> Texture2D:
	var own := _load(QUEST_ICONS.get(String(quest.get("id", "")), ""))
	return own if own != null else texture(type_of(String(quest.get("stat", ""))))


static func _load(file_name: String) -> Texture2D:
	if file_name.is_empty():
		return null
	if _cache.has(file_name):
		return _cache[file_name]
	var path := ICON_DIR + file_name
	var icon: Texture2D = null
	if ResourceLoader.exists(path, "Texture2D"):
		icon = load(path) as Texture2D
	_cache[file_name] = icon
	return icon


static func _row(type_id: String) -> Dictionary:
	for row: Dictionary in TYPES:
		if String(row.id) == type_id:
			return row
	return {}
