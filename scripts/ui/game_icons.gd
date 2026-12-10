class_name GameIcons
extends RefCounted
## Íconos dibujados de armas, evoluciones y objetos (PNG de 512x512), por id,
## para todos los lugares que los muestran: Colección, cartas de subida de
## nivel, franjas del HUD y mapa de Tab. Se buscan por convención:
##   assets/icons/weapons/<id_del_arma>.png
##   assets/icons/evolutions/<id_del_arma_base>.png
##   assets/icons/items/<id_del_objeto>.png
## Para sumar un ícono basta dejar el PNG con su id en la carpeta (mipmaps
## activados en su .import). Lo que no tiene ícono muestra el escudo de
## reserva (FALLBACK_PATH), nunca la sigla.
##
## Es estático y nunca va en una escena: edita los valores aquí.

## Carpeta raíz de los íconos por id.
const ICON_ROOT := "res://assets/icons/"
## Bibliotecas: subcarpetas de ICON_ROOT.
const WEAPONS := "weapons"
const EVOLUTIONS := "evolutions"
const ITEMS := "items"
## Edita aquí: ícono de reserva para lo que todavía no tiene dibujo propio.
const FALLBACK_PATH := "res://assets/icons/fallback.png"


## Ruta del ícono de `id` en esa biblioteca, o "" si no existe.
## ResourceLoader.exists con el tipo también sirve en una build exportada.
static func path(library: String, id: String) -> String:
	if library.is_empty() or id.is_empty():
		return ""
	var file := "%s%s/%s.png" % [ICON_ROOT, library, id]
	return file if ResourceLoader.exists(file, "Texture2D") else ""


## Ícono de `id` en esa biblioteca, o null si no tiene.
static func texture(library: String, id: String) -> Texture2D:
	var file := path(library, id)
	return StatIcons.load_cached(file) if not file.is_empty() else null


## Ícono de `id` en esa biblioteca o, si no tiene, el escudo de reserva.
static func texture_or_fallback(library: String, id: String) -> Texture2D:
	var icon := texture(library, id)
	return icon if icon != null else fallback()


## El escudo de reserva.
static func fallback() -> Texture2D:
	return StatIcons.load_cached(FALLBACK_PATH)


## Ícono del arma con ese id (WeaponCatalog), o el de reserva.
static func weapon(weapon_id: String) -> Texture2D:
	return texture_or_fallback(WEAPONS, weapon_id)


## Ícono de la evolución del arma con ese id, o el del arma base.
static func evolution(weapon_id: String) -> Texture2D:
	var icon := texture(EVOLUTIONS, weapon_id)
	return icon if icon != null else weapon(weapon_id)


## Ícono del objeto con ese id (ItemCatalog), o null si no tiene PNG propio.
static func item(item_id: String) -> Texture2D:
	return texture(ITEMS, item_id)
