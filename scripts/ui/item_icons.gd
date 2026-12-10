class_name ItemIcons
extends RefCounted
## Icono de un objeto o de un tomo del catálogo, para la Colección y el HUD.
## Orden: el dibujo propio del objeto (GameIcons: assets/icons/items/<id>.png);
## si no hay, el `icon` de su fila del catálogo; si no, el SVG de su `kind`
## (imán, veneno, arañas…) en assets/ui/icons/items/; y si no, el icono de la
## estadística que sube (StatIcons). Nunca falla: sin nada de eso devuelve el
## icono de respaldo de StatIcons.
##
## Es estático y nunca va en una escena: edita los valores aquí.

## Carpeta de los SVG de los objetos especiales.
const ICON_DIR := "res://assets/ui/icons/items/"
## Edita aquí: `kind` de ItemCatalog -> archivo dentro de ICON_DIR.
const KIND_FILES: Dictionary[String, String] = {
	"magnet": "kind_magnet.svg",
	"poison_on_hit": "kind_poison_on_hit.svg",
	"spiders": "kind_spiders.svg",
	"saiyan": "kind_saiyan.svg",
	"demonic_boost": "kind_demonic_boost.svg",
	"charge_boost": "kind_charge_boost.svg",
	"portal_recharge": "kind_portal_recharge.svg",
}


## El icono de esa fila de ItemCatalog o de Tome.TOME_LIBRARY.
static func texture(row: Dictionary) -> Texture2D:
	var drawn := GameIcons.item(String(row.get("id", "")))
	if drawn != null:
		return drawn
	# Un `icon` en la fila (ruta res:// del SVG) va antes que el del `kind`.
	var icon_path := String(row.get("icon", ""))
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path, "Texture2D"):
		return load(icon_path) as Texture2D
	var kind := String(row.get("kind", ""))
	if KIND_FILES.has(kind):
		var own := StatIcons.load_cached(ICON_DIR + KIND_FILES[kind])
		if own != null:
			return own
	var stats := StatIcons.main_stats(row.get("effects", []), 1)
	return StatIcons.texture(stats[0] if not stats.is_empty() else "")

