class_name CollectionLines
extends RefCounted
## Las piezas de texto del detalle de la Colección que arma CollectionEntries:
## estadísticas con número grande, notas sueltas, contadores con singular y
## plural correctos, y la línea de «cómo se consigue». Solo da forma a los
## datos; cómo se dibujan lo decide CollectionDetail.
##
## Es estático y nunca va en una escena: edita los textos aquí.

## Edita aquí: contadores. Cada par es singular y plural; %d es el número.
const ITEM_COUNT_ONE := "Recogido %d vez"
const ITEM_COUNT_MANY := "Recogido %d veces"
const KILLS_ONE := "%d abatido"
const KILLS_MANY := "%d abatidos"
const RUNS_ONE := "%d incursión"
const RUNS_MANY := "%d incursiones"
const WINS_ONE := "%d victoria"
const WINS_MANY := "%d victorias"

## Edita aquí: «cómo se consigue». Cada %s o %d se llena con el dato.
const HOW_RAIDER_FREE := "Disponible desde el inicio."
const HOW_RAIDER_COST := "Se desbloquea por %d esquirlas en la selección."
const HOW_WEAPON_START := "Arma inicial de %s."
const HOW_WEAPON_CARDS := "Sale en las cartas al subir de nivel."
const HOW_EVOLUTION := "Sube %s al nivel %d."
const HOW_ITEM := "Sale de los cofres."
const HOW_TOME := "Sale en las cartas al subir de nivel."
const HOW_MAP_FIRST := "Es la primera etapa de cada incursión."
const HOW_MAP_NEXT := "Se llega al superar %s."
## Separador entre los nombres de una lista («Rook, Fuego y Ninja»).
const LIST_SEPARATOR := ", "
const LIST_LAST := " y "


## Una estadística con número grande: `value` ya formateado («+8%», «40»),
## `text` es su nombre y `stat` elige el icono.
static func stat(stat_id: String, value: String, text: String) -> Dictionary:
	return {"stat": stat_id, "value": value, "text": text}


## Una nota a todo el ancho (sin número grande); `stat` vacío = sin icono.
static func note(stat_id: String, text: String) -> Dictionary:
	return {"stat": stat_id, "value": "", "text": text}


## Un contador con singular o plural según `count` (el 0 va en plural).
static func counter(count: int, one: String, many: String) -> Dictionary:
	return {"value": count, "format": one if count == 1 else many}


## El texto de un contador ya armado («Recogido 1 vez»).
static func counter_text(entry_counter: Dictionary) -> String:
	return String(entry_counter.format) % int(entry_counter.value)


## Valor de un efecto del catálogo ({stat, amount}) como se lee en pantalla:
## con signo y con % en los stats de porcentaje (Tome.PERCENT_STATS).
static func effect_value(stat_id: String, amount: float) -> String:
	var prefix := "+" if amount >= 0.0 else "-"
	var unit := "%" if Tome.PERCENT_STATS.has(stat_id) else ""
	return "%s%d%s" % [prefix, absi(roundi(amount)), unit]


## Las estadísticas de una fila con `effects` (objetos y tomos), hasta 2, con
## el valor de su primera potencia.
static func effect_stats(row: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for stat_id: String in StatIcons.main_stats(row.get("effects", []), 2):
		var amount := 0.0
		for effect: Variant in row.get("effects", []):
			if effect is Dictionary and String((effect as Dictionary).get("stat", "")) == stat_id:
				amount = float((effect as Dictionary).get("amount", 0.0))
				break
		out.append(stat(stat_id, effect_value(stat_id, amount), StatIcons.label(stat_id)))
	return out


## «Cómo se consigue» de un raider.
static func how_raider(row: Dictionary) -> String:
	var hint := String(row.get("unlock_hint", ""))
	if not String(row.get("unlock_boss", "")).is_empty() and not hint.is_empty():
		return hint
	var cost := int(row.get("unlock_cost", 0))
	return HOW_RAIDER_COST % cost if cost > 0 else HOW_RAIDER_FREE


## «Cómo se consigue» de un arma: los raiders que la llevan de inicio, o las
## cartas de subida de nivel.
static func how_weapon(weapon: Dictionary) -> String:
	var node_name := String(weapon.get("node_name", ""))
	var owners: Array[String] = []
	for row: Dictionary in CharacterCatalog.CHARACTER_LIBRARY:
		if String(row.get("weapon_node_name", "")) == node_name:
			owners.append(String(row.display_name))
	return HOW_WEAPON_START % join_names(owners) if not owners.is_empty() \
			else HOW_WEAPON_CARDS


## «Rook», «Rook y Fuego», «Rook, Fuego y Ninja».
static func join_names(names: Array[String]) -> String:
	if names.size() <= 1:
		return "" if names.is_empty() else names[0]
	return LIST_SEPARATOR.join(names.slice(0, names.size() - 1)) + LIST_LAST + names[-1]
