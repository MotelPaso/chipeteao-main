extends Node
## Autoload "GameConfig": la configuración elegida fuera de una partida que
## debe sobrevivir a cambios de escena y a RunState.reset(); vive aparte de
## RunState para que reiniciar una partida nunca la borre. No se guarda a
## disco: los valores por defecto rigen en cada apertura de la app.

## Id de CharacterCatalog con que aparece la próxima partida. Lo pone la
## pantalla de selección; un soak sin ventana usa el valor por defecto.
var selected_character_id: String = CharacterCatalog.DEFAULT_ID

## Id de MapCatalog del mapa que se juega AHORA. Lo escribe RunRoot en cada
## cambio de etapa; lo leen el registro meta y la pantalla final. No es una
## elección: una partida recorre toda la lista de mapas.
var selected_map_id: String = MapCatalog.DEFAULT_ID

## Id de MapCatalog del bioma de la etapa 1. Siempre el de por defecto en
## juego normal y en la diaria (toda partida abre en el bosque); el harness
## de soak lo apunta a un bioma para que BONK_ARENA siga significando
## "prueba este mapa", y empezar más adelante solo llega antes a la vuelta 1.
var start_map_id: String = MapCatalog.DEFAULT_ID

## --- Modo feria ----------------------------------------------------------
## Variable de entorno que enciende el modo feria (la pone demo-feria.bat).
const FERIA_ENV: String = "BONK_FERIA"
## True con BONK_FERIA=1: pantalla completa siempre, sin botones que cierren
## el juego, sin Cacería diaria y la partida termina en victoria al superar
## la primera etapa. Sin la variable el juego no cambia en nada.
var feria_mode: bool = OS.get_environment(FERIA_ENV) == "1"

## --- Texto grande para TV --------------------------------------------------
## Variable de entorno con la escala de toda la interfaz (se pone al abrir el
## juego, como BONK_FERIA): BONK_UI_SCALE=1.25 agranda textos, botones y HUD
## un 25 %. No se guarda ni tiene opción en Ajustes.
const UI_SCALE_ENV: String = "BONK_UI_SCALE"
## Escalas aceptadas (edita aquí). Otro valor, o ninguno, deja 1.0.
const UI_SCALES: Array[float] = [1.0, 1.25]
## En co-op la franja compartida y los bloques de cada jugador no caben en el
## lienzo de 1024 de ancho que deja 1.25, así que la partida co-op se juega a
## 1.0 y la escala vuelve al salir (SplitScreen). true la aplica también ahí.
const UI_SCALE_IN_COOP: bool = false
## Escala de la interfaz en esta apertura (la aplica SettingsApply).
var ui_scale: float = _read_ui_scale()

## --- Cursor libre ----------------------------------------------------------
## Variable de entorno de las corridas que nadie juega (un soak con ventana,
## una filmación de tools/filmar_cinematica.sh).
const FREE_MOUSE_ENV: String = "BONK_FREE_MOUSE"
## True con BONK_FREE_MOUSE=1: la partida nunca captura el cursor. Capturarlo
## lo encierra en la ventana y lo recentra aunque la ventana esté oculta, y en
## esas corridas el mouse es de quien está usando el computador.
var free_mouse: bool = OS.get_environment(FREE_MOUSE_ENV) == "1"

## --- Cacería diaria -------------------------------------------------------
## True mientras la partida próxima/actual es el desafío diario con semilla:
## personaje y mapa fijos para todos ese día, RNG determinista (RunState
## siembra el flujo global y el scatter adopta daily_seed) y un puntaje
## guardado bajo daily_date. Lo apaga un Empezar normal; Reintentar lo deja.
var daily_mode: bool = false
## Semilla derivada de la fecha de hoy; también la del scatter y del RNG global.
var daily_seed: int = 0
## "AAAA-MM-DD" para la que se lanzó la diaria (nombra el contador del mejor
## puntaje).
var daily_date: String = ""
## Puntaje de la última diaria terminada (lo escribe RunManager; lo lee la
## pantalla final).
var last_daily_score: int = 0


## Una sola fórmula determinista para que toda diaria sea comparable: cada
## baja vale 1, cada nivel 25 y cada segundo sobrevivido 1.
static func daily_score(kills: int, level: int, run_seconds: float) -> int:
	return kills + level * 25 + int(run_seconds)


## Captura el cursor para girar la cámara con el mouse. Toda la partida lo
## pide por aquí: con free_mouse no hace nada y el cursor queda libre.
func capture_mouse() -> void:
	if not free_mouse:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


## Lee BONK_UI_SCALE; un valor que no está en UI_SCALES avisa y deja 1.0.
static func _read_ui_scale() -> float:
	var raw := OS.get_environment(UI_SCALE_ENV)
	if raw.is_empty():
		return 1.0
	for scale: float in UI_SCALES:
		if is_equal_approx(raw.to_float(), scale):
			return scale
	push_warning("%s=%s not supported (use one of %s); UI scale stays 1.0" % [
			UI_SCALE_ENV, raw, UI_SCALES])
	return 1.0
