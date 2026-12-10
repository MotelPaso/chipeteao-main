class_name HellSkyColors
extends Resource
## Un cielo completo para un paso del infierno (HellLook): los cuatro colores
## del cielo de arriba abajo, el sol, la luz ambiente y la niebla. Es lo mismo
## que HellSky.Palette, pero como recurso: se edita en el Inspector.

@export_group("Cielo")
## Color del cielo en lo alto.
@export var sky_top: Color = Color(0.2, 0.03, 0.03)
## Color del cielo en el horizonte.
@export var sky_horizon: Color = Color(0.92, 0.38, 0.1)
## Color del suelo del cielo en el horizonte.
@export var ground_horizon: Color = Color(0.55, 0.16, 0.05)
## Color del suelo del cielo hacia abajo.
@export var ground_bottom: Color = Color(0.1, 0.03, 0.02)

@export_group("Luz")
## Color del sol.
@export var sun_color: Color = Color(1.0, 0.5, 0.25)
## Energía del sol.
@export var sun_energy: float = 1.0
## Color de la luz ambiente.
@export var ambient_color: Color = Color(0.85, 0.36, 0.22)
## Energía de la luz ambiente.
@export var ambient_energy: float = 0.7

@export_group("Niebla")
## Color de la niebla.
@export var fog_color: Color = Color(0.5, 0.16, 0.06)
## Densidad de la niebla.
@export var fog_density: float = 0.011


## Este cielo, como lo escribe HellSky.
func palette() -> HellSky.Palette:
	return HellSky.Palette.make(sky_top, sky_horizon, ground_horizon, ground_bottom,
			sun_color, sun_energy, ambient_color, ambient_energy, fog_color, fog_density)
