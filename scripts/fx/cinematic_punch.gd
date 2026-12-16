class_name CinematicPunch
extends CanvasLayer
## EL GOLPE de una cinemática de jefe sobre la imagen entera (CinematicPunch.tscn,
## el hijo Punch de LobsterEntrance.tscn y de MythosCinematic.tscn). La
## cinemática dice QUÉ pasó y con cuánta fuerza; cómo se ve vive aquí y en
## cinematic_punch.gdshader:
##   hit(fuerza, punto)        un golpe: la imagen se sacude hacia ese punto y,
##                             si es fuerte, queda un par de cuadros a dos tintas
##   shockwave(fuerza, punto)  una onda de choque que cruza la pantalla
##   set_rush(cuánto)          líneas de velocidad mientras algo va rápido
##   set_dread(cuánto)         los bordes se oscurecen mientras algo acecha
## Nada corre solo: la cinemática llama a tick() en cada frame, así la pausa
## lo detiene todo junto. Va en la capa 7 (UiLayers): sobre el mundo y bajo el
## cartel, que no se deforma.

@export_group("Cuadro de impacto")
## Fuerza de golpe (0-1) desde la que la imagen queda a dos tintas.
@export_range(0.0, 1.0) var impact_from: float = 0.7
## Segundos que la imagen queda a dos tintas (un par de cuadros).
@export var impact_hold_seconds: float = 0.05
## Segundos que tarda después en volver a sus colores.
@export var impact_fade_seconds: float = 0.09
## Segundos mínimos entre dos cuadros de impacto: sin esto, golpes seguidos harían parpadear la pantalla.
@export var impact_cooldown: float = 0.45
## Tinta clara y tinta oscura del cuadro de impacto.
@export var impact_light_color: Color = Color(1.0, 1.0, 1.0)
@export var impact_dark_color: Color = Color(0.03, 0.06, 0.16)

@export_group("Sacudida de la imagen")
## Segundos que tarda en asentarse el desenfoque radial de un golpe.
@export var blur_seconds: float = 0.3
## Segundos que tardan en volver a juntarse los colores.
@export var aberration_seconds: float = 0.5
## Líneas de velocidad que suma un golpe de fuerza 1 (0-1) y segundos que tardan en irse.
@export_range(0.0, 1.0) var hit_lines: float = 0.75
@export var hit_lines_seconds: float = 0.35

@export_group("Onda de choque")
## Segundos que tarda la onda en cruzar la pantalla.
@export var ring_seconds: float = 0.75
## Radio que alcanza, en altos de pantalla.
@export var ring_reach: float = 1.6
## Ancho del frente de la onda, en altos de pantalla.
@export_range(0.01, 0.5) var ring_width: float = 0.09

@export_group("Velocidad y tensión")
## Color de las líneas de velocidad.
@export var lines_color: Color = Color(1.0, 1.0, 1.0)
## Rapidez con que las líneas de velocidad sostenidas llegan a lo pedido (por segundo).
@export var rush_speed: float = 9.0
## Color al que se van los bordes con la tensión.
@export var dread_color: Color = Color(0.0, 0.02, 0.07)
## Rapidez con que los bordes se oscurecen o se aclaran (por segundo).
@export var dread_speed: float = 2.5

## Fuerzas de ahora (0-1) de cada cosa.
var _impact: float = 0.0
var _impact_hold: float = 0.0
var _impact_wait: float = 0.0
var _blur: float = 0.0
var _aberration: float = 0.0
var _burst_lines: float = 0.0
var _rush: float = 0.0
var _rush_wanted: float = 0.0
var _dread: float = 0.0
var _dread_wanted: float = 0.0
## Segundos que lleva la onda en curso (< 0 = no hay) y su fuerza.
var _ring_clock: float = -1.0
var _ring_strength: float = 0.0
var _clock: float = 0.0

@onready var _screen: ColorRect = $Screen
@onready var _material: ShaderMaterial = $Screen.material as ShaderMaterial


func _ready() -> void:
	_material.set_shader_parameter(&"impact_light", impact_light_color)
	_material.set_shader_parameter(&"impact_dark", impact_dark_color)
	_material.set_shader_parameter(&"lines_color", lines_color)
	_material.set_shader_parameter(&"vignette_color", dread_color)
	_material.set_shader_parameter(&"ring_width", ring_width)
	clear()


## Dónde cae en la pantalla (0-1 en cada eje) el punto `world` del mundo visto
## por `camera`: el centro de un golpe o de una onda.
static func screen_point(camera: Camera3D, world: Vector3) -> Vector2:
	if camera == null or camera.is_position_behind(world):
		return Vector2(0.5, 0.5)
	var size := camera.get_viewport().get_visible_rect().size
	var at := camera.unproject_position(world)
	return Vector2(clampf(at.x / maxf(size.x, 1.0), 0.0, 1.0),
			clampf(at.y / maxf(size.y, 1.0), 0.0, 1.0))


## Un golpe de fuerza `strength` (0-1) centrado en `at` (0-1 en cada eje).
func hit(strength: float, at: Vector2 = Vector2(0.5, 0.5)) -> void:
	var force := clampf(strength, 0.0, 1.0)
	if force <= 0.0:
		return
	_material.set_shader_parameter(&"focus", at)
	_blur = maxf(_blur, force)
	_aberration = maxf(_aberration, force)
	_burst_lines = maxf(_burst_lines, force * hit_lines)
	if force >= impact_from and _impact_wait <= 0.0:
		_impact = 1.0
		_impact_hold = impact_hold_seconds
		_impact_wait = impact_cooldown


## Una onda de choque de fuerza `strength` (0-1) que sale de `at`.
func shockwave(strength: float, at: Vector2 = Vector2(0.5, 0.5)) -> void:
	_ring_strength = clampf(strength, 0.0, 1.0)
	if _ring_strength <= 0.0:
		return
	_material.set_shader_parameter(&"focus", at)
	_ring_clock = 0.0


## Líneas de velocidad sostenidas (0 = ninguna): quedan hasta que se pida otra cosa.
func set_rush(amount: float) -> void:
	_rush_wanted = clampf(amount, 0.0, 1.0)


## Bordes oscuros sostenidos (0 = ninguno): quedan hasta que se pida otra cosa.
func set_dread(amount: float) -> void:
	_dread_wanted = clampf(amount, 0.0, 1.0)


## Un frame: todo se asienta hacia lo pedido. `delta` son segundos de cinemática.
func tick(delta: float) -> void:
	_clock += delta
	_impact_wait = maxf(_impact_wait - delta, 0.0)
	if _impact_hold > 0.0:
		_impact_hold -= delta
	else:
		_impact = move_toward(_impact, 0.0, delta / maxf(impact_fade_seconds, 0.001))
	_blur = move_toward(_blur, 0.0, delta / maxf(blur_seconds, 0.001))
	_aberration = move_toward(_aberration, 0.0, delta / maxf(aberration_seconds, 0.001))
	_burst_lines = move_toward(_burst_lines, 0.0, delta / maxf(hit_lines_seconds, 0.001))
	_rush = move_toward(_rush, _rush_wanted, delta * rush_speed)
	_dread = move_toward(_dread, _dread_wanted, delta * dread_speed)
	if _ring_clock >= 0.0:
		_ring_clock += delta
		if _ring_clock >= ring_seconds:
			_ring_clock = -1.0
	_write()


## Apaga todo ya (la cinemática terminó o la partida se va).
func clear() -> void:
	_impact = 0.0
	_impact_hold = 0.0
	_impact_wait = 0.0
	_blur = 0.0
	_aberration = 0.0
	_burst_lines = 0.0
	_rush = 0.0
	_rush_wanted = 0.0
	_dread = 0.0
	_dread_wanted = 0.0
	_ring_clock = -1.0
	_write()


# --- privados ---------------------------------------------------------------------

## Escribe las fuerzas de ahora en el sombreador. Sin nada que mostrar el
## nodo se esconde: así no se copia la pantalla de más.
func _write() -> void:
	var lines := maxf(_rush, _burst_lines)
	var ring := _ring_clock >= 0.0
	_screen.visible = _impact > 0.0 or _blur > 0.0 or _aberration > 0.0 or lines > 0.0 \
			or _dread > 0.0 or ring
	if not _screen.visible:
		return
	_material.set_shader_parameter(&"linear_screen", get_viewport().use_hdr_2d)
	_material.set_shader_parameter(&"clock", _clock)
	_material.set_shader_parameter(&"impact", _impact)
	# El golpe entra de una y se asienta frenando.
	_material.set_shader_parameter(&"zoom_blur", _blur * _blur)
	_material.set_shader_parameter(&"aberration", _aberration * _aberration)
	_material.set_shader_parameter(&"lines", lines)
	_material.set_shader_parameter(&"vignette", _dread)
	if ring:
		var along := _ring_clock / maxf(ring_seconds, 0.001)
		# La onda sale rápido y frena; se apaga mientras se abre.
		var eased := 1.0 - (1.0 - along) * (1.0 - along)
		_material.set_shader_parameter(&"ring_radius", eased * ring_reach)
		_material.set_shader_parameter(&"ring_strength", _ring_strength * (1.0 - along))
	else:
		_material.set_shader_parameter(&"ring_radius", -1.0)
		_material.set_shader_parameter(&"ring_strength", 0.0)
