class_name HellLook
extends Resource
## El infierno PROPIO de una arena: los cielos con que arde, con el fuego de
## la primera fase del jefe, con el de la segunda y ya carbonizada. Una arena
## de jefe lo trae en su export hell_look (BossArena); HellTransformation lo
## usa en lugar de sus cielos, que son los del bosque. Un cielo vacío deja el
## de HellTransformation para ese paso.
## Cómo arden la piedra y la jungla de la arena lo deciden sus materiales
## (para el Templo del sol, assets/materials/temple_stone.tres y temple_jungle.tres).

## Cielo con el infierno a pleno (la primera fase del jefe).
@export var hell: HellSkyColors
## Cielo de la segunda fase del jefe (el fuego azul).
@export var reborn: HellSkyColors
## Cielo con la arena ya carbonizada.
@export var charred: HellSkyColors


## El infierno propio de `arena`, o null si no trae uno.
static func of(arena: Node) -> HellLook:
	if arena == null or not (&"hell_look" in arena):
		return null
	return arena.get(&"hell_look") as HellLook


## El cielo de `colors` si `look` lo trae, o `fallback`.
static func pick(colors: HellSkyColors, fallback: HellSky.Palette) -> HellSky.Palette:
	return colors.palette() if colors != null else fallback
