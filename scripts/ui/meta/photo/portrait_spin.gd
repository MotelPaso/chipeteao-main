class_name PortraitSpin
extends Node
## Giro a mano de un retrato 3D vivo (el del selector y el del detail de la
## Colección): se arrastra con el mouse sobre el retrato o se gira con el
## stick derecho de cualquier mando. Al soltar sigue girando con inercia y se
## frena suave; tras return_delay segundos quieto vuelve solo a su pose de
## frente (rest_angle). El stick izquierdo y la cruceta no se tocan: siguen
## moviendo el foco de los menús.
##
## Va como hijo del retrato. El retrato llama a `bind(control)` con el
## Control que recibe el arrastre, a `reset(angle)` al cambiar de cuerpo, y
## lee `angle` (grados) en su _process para girar su pivote.

## El ángulo cambió (grados): el retrato gira su pivote.
signal angle_changed(degrees: float)

@export_group("Giro")
## Grados que gira el cuerpo por cada píxel de arrastre del mouse.
@export var drag_degrees_per_pixel: float = 0.45
## Velocidad (grados por segundo) con el stick derecho a fondo.
@export var stick_speed: float = 240.0
## Zona muerta del stick derecho (0-1): por debajo no gira.
@export_range(0.0, 0.9) var stick_deadzone: float = 0.25
## Freno de la inercia al soltar: cuánto de la velocidad se pierde por segundo
## (más alto = se detiene antes).
@export var friction: float = 4.5
## Velocidad máxima de la inercia, en grados por segundo.
@export var max_spin_speed: float = 720.0
@export_group("Regreso")
## Segundos quieto tras los que el cuerpo vuelve solo a su pose de frente.
@export var return_delay: float = 3.0
## Rapidez del regreso (más alto = vuelve antes; ~1/segundos del recorrido).
@export var return_speed: float = 3.5

## Ángulo actual del cuerpo, en grados.
var angle: float = 0.0

var _rest: float = 0.0
var _velocity: float = 0.0
var _idle: float = 0.0
var _dragging: bool = false
## Último valor del eje X del stick derecho de cada mando (id -> -1..1).
var _stick_by_device: Dictionary[int, float] = {}


func _ready() -> void:
	# Un mando que se desconecta con el stick inclinado no deja girando el cuerpo.
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _input(event: InputEvent) -> void:
	# El stick se lee de sus eventos: llegan de cualquier mando, y también los
	# que inyecta un harness con Input.parse_input_event.
	var motion := event as InputEventJoypadMotion
	if motion != null and motion.axis == JOY_AXIS_RIGHT_X:
		_stick_by_device[motion.device] = motion.axis_value


func _process(delta: float) -> void:
	var before := angle
	var stick := _stick_x()
	if _dragging:
		# Con el mouse quieto la inercia se apaga: soltar sin moverse no lanza.
		_velocity *= exp(-12.0 * delta)
	elif absf(stick) > 0.0:
		_velocity = stick * stick_speed
		_idle = 0.0
		angle += _velocity * delta
	else:
		_velocity *= exp(-friction * delta)
		if absf(_velocity) < 2.0:
			_velocity = 0.0
		_idle += delta
		angle += _velocity * delta
	if not _dragging and _velocity == 0.0 and _idle >= return_delay:
		# Vuelve por el camino corto hacia la pose de frente, con ease-out.
		var gap := wrapf(_rest - angle, -180.0, 180.0)
		angle += gap * (1.0 - exp(-return_speed * delta))
		if absf(gap) < 0.05:
			angle = _rest
	if not is_equal_approx(angle, before):
		angle_changed.emit(angle)


## Conecta el arrastre del mouse sobre `control` (su mouse_filter debe dejar
## pasar los clics).
func bind(control: Control) -> void:
	control.gui_input.connect(_on_gui_input)


## Pone el cuerpo quieto en su pose de frente `rest_angle` (grados).
func reset(rest_angle: float) -> void:
	_rest = rest_angle
	angle = rest_angle
	_velocity = 0.0
	_idle = 0.0
	_dragging = false
	angle_changed.emit(angle)


## True mientras el cuerpo se mueve (arrastre, stick, inercia o regreso).
func is_moving() -> bool:
	return _dragging or _velocity != 0.0 or not is_equal_approx(angle, _rest)


func _on_gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = button.pressed
		_idle = 0.0
		if button.pressed:
			_velocity = 0.0
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		var step := motion.relative.x * drag_degrees_per_pixel
		angle += step
		# La velocidad del último tramo es la inercia al soltar.
		var dt := maxf(get_process_delta_time(), 1.0 / 240.0)
		_velocity = clampf(step / dt, -max_spin_speed, max_spin_speed)
		_idle = 0.0
		angle_changed.emit(angle)


## Eje X del stick derecho más inclinado entre los mandos, sin zona muerta.
func _stick_x() -> float:
	var best := 0.0
	for x: float in _stick_by_device.values():
		if absf(x) > absf(best):
			best = x
	if absf(best) < stick_deadzone:
		return 0.0
	return signf(best) * (absf(best) - stick_deadzone) / (1.0 - stick_deadzone)


func _on_joy_connection_changed(device: int, _connected: bool) -> void:
	_stick_by_device.erase(device)
