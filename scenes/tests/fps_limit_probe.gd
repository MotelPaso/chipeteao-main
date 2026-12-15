extends Node
## Prueba del límite de FPS de Ajustes: elige cada límite como lo hace el
## panel (Settings.set_max_fps), deja correr el juego y compara lo que muestra
## la insignia de FPS del HUD (FpsBadge) con lo esperado. Necesita ventana
## (sin ella el límite no se aplica a propósito; ver FrameLimit).
##   godot res://scenes/tests/FpsLimitProbe.tscn                  (con VSync)
##   godot --disable-vsync res://scenes/tests/FpsLimitProbe.tscn  (sin VSync)
## Con VSync el monitor ya limita: se espera el más bajo de los dos. Sin VSync
## se espera el límite mismo (así se mide 144 en un monitor de 60 Hz). En
## macOS con Metal, apagar VSync con la ventana abierta no rige: por eso el
## modo sin VSync se pide al arrancar. También revisa el panel y que el
## ajuste sobreviva a guardar y cargar (SaveData).

const BADGE_SCRIPT := preload("res://scripts/ui/game/hud/fps_badge.gd")
const PANEL_SCENE: PackedScene = preload("res://scenes/ui/SettingsPanel.tscn")
## Límites a medir, en FPS.
const LIMITS: Array[int] = [30, 60, 144]
## Segundos de espera antes de leer la insignia (Engine promedia por segundo).
const SETTLE_SECONDS := 2.5
## Tolerancia de la medida. El limitador de Godot duerme en pasos del sistema
## y queda por debajo del límite, más cuanto más alto (en macOS, entre 4 y 9 %
## a 144): por debajo se acepta una parte del valor esperado; por encima solo
## unos FPS, porque pasarse sí sería un límite que no se aplica.
const TOLERANCE_UNDER_SHARE := 0.1
const TOLERANCE_OVER := 3

var _fails: int = 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		print("FpsLimitProbe: needs a window, skipped")
		get_tree().quit()
		return
	SaveData.show_fps = true
	var badge := Label.new()
	badge.set_script(BADGE_SCRIPT)
	add_child(badge)
	var vsync := not OS.get_cmdline_args().has("--disable-vsync") and FrameLimit.vsync_on()
	for limit: int in LIMITS:
		await _measure(badge, limit, vsync)
	await _check_panel_and_save()
	print("FpsLimitProbe: %d fails" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _measure(badge: Label, limit: int, vsync: bool) -> void:
	Settings.set_max_fps(limit)
	await get_tree().create_timer(SETTLE_SECONDS).timeout
	var shown := int(badge.text.get_slice(" ", 0))
	var expected := FrameLimit.effective(limit) if vsync else limit
	var under := maxi(TOLERANCE_OVER, roundi(expected * TOLERANCE_UNDER_SHARE))
	var ok := shown >= expected - under and shown <= expected + TOLERANCE_OVER \
			and Engine.max_fps == limit
	if not ok:
		_fails += 1
	print("FpsLimit: limit=%d vsync=%s monitor_hz=%d badge=\"%s\" expected=%d %s" % [
			limit, vsync, FrameLimit.monitor_hz(), badge.text, expected,
			"ok" if ok else "FAIL"])


## El panel muestra encendida la opción guardada, al elegir otra cambia el
## límite al instante, y el valor sobrevive a guardar y volver a cargar.
func _check_panel_and_save() -> void:
	var panel := PANEL_SCENE.instantiate() as SettingsPanel
	add_child(panel)
	Settings.set_max_fps(60)
	panel.open()
	await get_tree().process_frame
	var row := panel.get_node("%FpsLimitRow") as FpsLimitRow
	var lit := row.buttons[row.options.find(60)]
	_expect(lit.button_pressed, "panel shows the saved limit lit")
	row.buttons[row.options.find(0)].button_pressed = true
	_expect(Engine.max_fps == 0 and SaveData.max_fps == 0, "panel applies Sin límite at once")
	panel.close()
	Settings.flush_save()
	SaveData.max_fps = 240
	SaveData.load_from_disk()
	_expect(SaveData.max_fps == 0, "max_fps survives save and load")
	Settings.set_max_fps(SaveData.DEFAULT_MAX_FPS)
	Settings.flush_save()


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("FpsLimit: %s %s" % [what, "ok" if ok else "FAIL"])
