class_name FrameLimit
extends RefCounted
## Límite de FPS de Ajustes (SaveData.max_fps) y lo que el panel necesita
## saber de VSync. Lo aplica Settings (settings_apply.gd); es estático y nunca
## va en una escena.
## Con VSync encendido (el valor del proyecto) el monitor ya limita los FPS a
## su frecuencia: valen los dos topes a la vez y manda el más bajo, así que
## el límite solo cambia algo por debajo de los Hz del monitor.


## Pone Engine.max_fps (0 = sin límite). Sin ventana no se toca: el harness
## corre con --fixed-fps y su ritmo es el tope del proyecto
## (application/run/max_fps), igual que siempre.
static func apply(fps: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if Engine.max_fps == fps:
		return
	Engine.max_fps = fps
	print("Graphics: max_fps=%d vsync=%s monitor_hz=%d" % [fps, vsync_on(), monitor_hz()])


## True si la ventana sincroniza con el monitor (VSync).
static func vsync_on() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	return DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED


## Frecuencia del monitor donde está la ventana, en Hz redondeados; 0 si el
## sistema no la informa.
static func monitor_hz() -> int:
	if DisplayServer.get_name() == "headless":
		return 0
	return maxi(roundi(DisplayServer.screen_get_refresh_rate(
			DisplayServer.window_get_current_screen())), 0)


## FPS que se ven de verdad con este límite: el más bajo entre el límite y el
## monitor (con VSync). 0 = sin tope conocido.
static func effective(fps: int) -> int:
	var hz := monitor_hz() if vsync_on() else 0
	if fps <= 0:
		return hz
	if hz <= 0:
		return fps
	return mini(fps, hz)
