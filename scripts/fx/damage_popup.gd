class_name DamagePopup
extends Label3D
## Texto de combate flotante del pool (números de daño, "!" de esquiva): sube
## mientras se desvanece y vuelve solo a Pools. Todo su aspecto (colores,
## tamaños de letra, texto de esquiva y movimiento) vive aquí y se edita en
## DamagePopup.tscn; Health solo dice qué pasó con show_hit() y add_hit().
## En co-op los golpes seguidos a un mismo cuerpo se suman en un solo número
## (merge_window), para que no se apilen en columnas sobre el personaje. Es
## solo lo que se ve: el daño real no cambia.

## Qué le pasó al cuerpo: un golpe normal, un crítico o una esquiva.
enum Kind { DAMAGE, CRIT, DODGE }

@export_group("Colores")
## Color del número de un golpe normal.
@export var damage_color: Color = Color(1.0, 0.85, 0.25)
## Color del número de un golpe crítico.
@export var crit_color: Color = Color(1.0, 0.3, 0.15)
## Color del texto de esquiva.
@export var dodge_color: Color = Color(0.5, 0.88, 1.0)
## Color del contorno (su grosor es outline_size); se desvanece junto con el relleno.
@export var outline_color: Color = Color(0.0, 0.0, 0.0, 1.0)

@export_group("Tamaños de letra")
## Tamaño de letra del número de un golpe normal, en píxeles.
@export var damage_font_size: int = 64
## Tamaño de letra del número de un golpe crítico, en píxeles.
@export var crit_font_size: int = 88
## Tamaño de letra del texto de esquiva, en píxeles.
@export var dodge_font_size: int = 64

@export_group("Textos")
## Texto que aparece cuando el jugador esquiva un golpe entero.
@export var dodge_text: String = "!"

@export_group("Movimiento")
## Altura sobre el origen del cuerpo donde aparece el número, en metros.
@export var spawn_lift: float = 2.0
## Desvío horizontal al azar, en metros, para que los números seguidos no se tapen.
@export var spawn_jitter: float = 0.3
## Metros que sube el número.
@export var rise_height: float = 1.2
## Segundos que tarda en subir.
@export var rise_time: float = 0.6
## Segundos que espera antes de empezar a desvanecerse.
@export var fade_delay: float = 0.25
## Segundos que tarda en desvanecerse.
@export var fade_time: float = 0.35

@export_group("Suma de golpes")
## Segundos desde el número anterior en los que un golpe nuevo al mismo cuerpo
## se suma a ese número en vez de sacar otro. 0 = nunca se suman.
@export var merge_window: float = 0.35
## Si los golpes también se suman en solitario (en co-op siempre).
@export var merge_in_solo: bool = false

var _tween: Tween = null
## Cuerpo (su Health) dueño del número en vuelo; 0 sin dueño.
var _source_id: int = 0
## Total que muestra el número, si es crítico y cuándo empezó (ms).
var _total: float = 0.0
var _crit: bool = false
var _shown_ms: int = 0
## Desvío horizontal del número en vuelo, para que la suma no salte de lado.
var _jitter: Vector3 = Vector3.ZERO


## Contrato del pool: nada del vuelo anterior. show_hit() fija texto, tamaño
## y color; aquí vuelve lo que tocó el desvanecido. Los exports no se tocan:
## vienen de DamagePopup.tscn.
func pool_reset() -> void:
	_kill_tween()
	modulate = Color.WHITE
	outline_modulate = outline_color
	scale = Vector3.ONE
	rotation = Vector3.ZERO
	_source_id = 0


## Muestra lo que le pasó al cuerpo que está en `body_position`: el número de
## `amount` (golpe normal o crítico) o el texto de esquiva. El nodo vuelve
## solo al pool al terminar.
## `source` es quien lo pide (el Health del cuerpo): con él, add_hit() sabe
## si un golpe siguiente es del mismo cuerpo.
func show_hit(kind: Kind, body_position: Vector3, amount: float = 0.0,
		source: Object = null) -> void:
	_jitter = _roll_jitter()
	_source_id = source.get_instance_id() if source != null else 0
	_total = amount
	_crit = kind == Kind.CRIT
	_shown_ms = Time.get_ticks_msec()
	var at := body_position + _jitter
	match kind:
		Kind.DODGE:
			_play(dodge_text, dodge_font_size, dodge_color, at)
		Kind.CRIT:
			_play(str(roundi(amount)), crit_font_size, crit_color, at)
		_:
			_play(str(roundi(amount)), damage_font_size, damage_color, at)


## Suma un golpe de `source` a este número si sigue en vuelo, es de ese mismo
## cuerpo y llegó dentro de merge_window; el número vuelve a empezar su vuelo
## con el total (crítico si alguno lo fue). Devuelve false si no se sumó, y
## entonces quien llama saca un número nuevo.
func add_hit(source: Object, kind: Kind, body_position: Vector3, amount: float) -> bool:
	if kind == Kind.DODGE or source == null or merge_window <= 0.0:
		return false
	if not (Coop.is_coop() or merge_in_solo):
		return false
	# Un número que el pool ya soltó (oculto o fuera del árbol) no se reusa.
	if not visible or not is_inside_tree():
		return false
	if _source_id != source.get_instance_id() or _tween == null or not _tween.is_valid():
		return false
	if float(Time.get_ticks_msec() - _shown_ms) > merge_window * 1000.0:
		return false
	# Las mismas dos tiradas que un número nuevo: el RNG global sigue igual.
	_roll_jitter()
	_total += amount
	_crit = _crit or kind == Kind.CRIT
	_shown_ms = Time.get_ticks_msec()
	var at := body_position + _jitter
	if _crit:
		_play(str(roundi(_total)), crit_font_size, crit_color, at)
	else:
		_play(str(roundi(_total)), damage_font_size, damage_color, at)
	return true


## Dos tiradas del RNG global, primero X y después Z: los soaks con semilla
## dependen de este orden.
func _roll_jitter() -> Vector3:
	var x := randf_range(-spawn_jitter, spawn_jitter)
	var z := randf_range(-spawn_jitter, spawn_jitter)
	return Vector3(x, spawn_lift, z)


func _play(popup_text: String, popup_font_size: int, color: Color, at: Vector3) -> void:
	text = popup_text
	font_size = popup_font_size
	modulate = color
	outline_modulate = outline_color
	global_position = at
	_kill_tween()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "position:y", position.y + rise_height, rise_time)
	_tween.tween_property(self, "modulate:a", 0.0, fade_time).set_delay(fade_delay)
	# El contorno se desvanece con el relleno; si no, su silueta negra queda
	# flotando hasta el final del tween.
	_tween.tween_property(self, "outline_modulate:a", 0.0, fade_time).set_delay(fade_delay)
	_tween.chain().tween_callback(_on_popup_done)


func _on_popup_done() -> void:
	Pools.release(self)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
