class_name MythosCinematicCamera
extends Camera3D
## La cámara de la cinemática de Mythos (nodo Camera de MythosCinematic.tscn).
## La cinemática le dice dónde aterriza el jefe, de qué lado está la party y
## el radio del anillo de fuego (frame) y después, en cada frame, cuánto
## avanzó la calma y dónde va el fénix (shoot). Con eso arma cinco planos:
##   COMETA  a ras de suelo, junto al anillo: lo ve bajar del cielo con un
##           teleobjetivo que se abre, hasta que le pasa por al lado
##   ANILLO  una grúa alta: el anillo de fuego entero alrededor de la party
##   PASADA  desde el suelo, bajo su vuelta: a media vuelta el fénix le pasa
##           por encima a la cámara
##   CIELO   a ras de suelo, mirando hacia arriba: el ascenso, la picada y
##           el golpe contra el suelo
##   HÉROE   a ras de suelo, girando despacio a su alrededor y acercándose,
##           mirándolo desde abajo
## Al fijar el encuadre prueba varios lados y se queda con el que tiene
## menos árboles, rocas y lomas entre la cámara y el jefe: mide el PASILLO
## que va de la cámara a lo que mira, a la altura de los troncos (la copa de
## un árbol tapa aunque su tronco quede al costado). También tiembla cuando
## la cinemática se lo pide (shake).
## En una arena con PERCHA (set_stage: el ídolo del templo) el cometa se filma
## desde el CAMINO DE LLEGADA de la arena (la cámara vuela sobre la jungla
## hasta la plaza), el cielo y el héroe miran la percha, y se suma un plano:
##   PLANEO  a ras de suelo del lado del equipo: lo ve bajar de la percha
##           hacia la cámara y quedar donde pelea
## En los últimos segundos puede volver a la cámara del raider (return_to):
## la pelea empieza sin corte.

enum Shot { COMET, RING, SKY, HERO, GLIDE, FLYBY }

## Lugares que prueban, de a uno, los planos a ras de suelo buscando uno sin
## árboles delante: metros hacia un costado (x) y metros hacia atrás (y).
const OPEN_SPOT_STEPS: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(8.0, 0.0),
		Vector2(-8.0, 0.0), Vector2(0.0, 8.0), Vector2(8.0, 8.0), Vector2(-8.0, 8.0),
		Vector2(0.0, -8.0), Vector2(8.0, -8.0), Vector2(-8.0, -8.0), Vector2(16.0, 0.0),
		Vector2(-16.0, 0.0), Vector2(16.0, 8.0), Vector2(-16.0, 8.0), Vector2(16.0, -8.0),
		Vector2(-16.0, -8.0), Vector2(0.0, 16.0), Vector2(8.0, 16.0), Vector2(-8.0, 16.0),
		Vector2(24.0, 0.0), Vector2(-24.0, 0.0), Vector2(24.0, 8.0), Vector2(-24.0, 8.0)]
@export_group("Plano del cometa")
## Fracción de la calma (0-1) hasta la que dura (un poco después de que entra al anillo: ahí le pasa por al lado).
@export_range(0.0, 1.0) var comet_shot_until: float = 0.249
## Dónde se para la cámara sobre la recta por la que baja, pasado el anillo, en veces el radio del anillo.
@export var comet_ahead: float = 0.75
## Metros hacia afuera del anillo.
@export var comet_outside: float = 5.0
## Altura de la cámara, en metros sobre el punto de llegada.
@export var comet_eye_height: float = 2.6
## Campo de visión al empezar, en grados (cerrado: lo trae de lejos).
@export var comet_fov_start: float = 34.0
## Campo de visión cuando le pasa por al lado, en grados.
@export var comet_fov_end: float = 68.0

@export_group("Plano del anillo")
## Fracción de la calma (0-1) hasta la que dura.
@export_range(0.0, 1.0) var ring_shot_until: float = 0.4751
## Distancia de la cámara al punto de llegada, en veces el radio del anillo.
@export var ring_back: float = 1.35
## Altura de la cámara, en veces el radio del anillo.
@export var ring_eye_height: float = 0.8
## Cuánto se corre la mirada desde el centro del anillo hacia la cámara, en veces el radio (así entra el anillo entero).
@export var ring_look_shift: float = 0.25
## Grados que la cámara gira alrededor del punto de llegada durante el plano.
@export var ring_orbit_degrees: float = 16.0
## Cuánto se va la mirada detrás del fénix (0 = fija en el centro del anillo, 1 = lo sigue del todo).
@export_range(0.0, 1.0) var ring_follow: float = 0.25
## Campo de visión, en grados.
@export var ring_fov: float = 62.0

@export_group("Plano de la pasada")
## Fracción de la calma (0-1) en que empieza: el fénix le pasa por encima a la cámara a media vuelta. Dura hasta que termina la vuelta.
@export_range(0.0, 1.0) var flyby_from: float = 0.3438
## Fracción de la calma (0-1) que el fénix tarda en llegar hasta donde lo espera la cámara.
@export_range(0.0, 0.2) var flyby_lead: float = 0.009
## Metros que la cámara se corre hacia adentro del anillo desde donde pasa el fénix.
@export var flyby_inside: float = 14.0
## Altura de la cámara, en metros sobre el suelo.
@export var flyby_eye_height: float = 1.6
## Campo de visión, en grados (abierto: le pasa cerca).
@export var flyby_fov: float = 78.0

@export_group("Plano del cielo")
## Segundos después del golpe contra el suelo en que corta al plano héroe (cuando la onda de fuego ya le pasó a esa cámara).
@export var sky_after_impact: float = 0.63
## Distancia al punto de llegada, en veces el radio del anillo (menos de 1 = desde adentro del anillo, que si no tapa el golpe).
@export var sky_back: float = 0.8
## Metros que la cámara se corre hacia un lado.
@export var sky_side: float = 7.0
## Altura de la cámara, en metros sobre el punto de llegada (por encima de la onda de fuego del golpe).
@export var sky_eye_height: float = 3.0
## Metros mínimos entre la cámara y el muro del anillo de fuego.
@export var sky_wall_clearance: float = 9.0
## Altura mínima a la que mira, en metros sobre el punto de llegada (así el golpe no queda en el borde de abajo).
@export var sky_min_look: float = 5.0
## Campo de visión con el fénix cerca del suelo, en grados.
@export var sky_fov: float = 60.0
## Campo de visión con el fénix en lo alto, en grados (cerrado: se lo ve abrir las alas).
@export var sky_fov_high: float = 18.0
## Altura del fénix, en metros, a la que el plano queda cerrado del todo.
@export var sky_zoom_height: float = 52.0

@export_group("Plano héroe")
## Distancia al jefe al empezar el plano héroe, en metros.
@export var hero_distance_start: float = 16.0
## Distancia al jefe al terminar el plano héroe, en metros.
@export var hero_distance_end: float = 10.5
## Altura de la cámara en el plano héroe, en metros sobre el suelo (baja: lo mira desde abajo).
@export var hero_height: float = 1.8
## Grados que la cámara gira alrededor del jefe durante el plano héroe.
@export var hero_orbit_degrees: float = 44.0
## Grados que el plano héroe se corre hacia un costado de la party (así los raiders no quedan entre la cámara y el jefe).
@export var hero_side_degrees: float = 34.0
## Parte de la altura del jefe a la que mira la cámara en el plano héroe (menos de 1 = el jefe queda arriba en pantalla y deja lugar al cartel).
@export_range(0.2, 1.0) var hero_look_fraction: float = 0.68
## Campo de visión al empezar el plano héroe, en grados.
@export var camera_fov: float = 60.0
## Campo de visión al final del plano héroe, en grados (más cerrado = más imponente).
@export var hero_fov: float = 44.0

@export_group("Vista despejada")
## Grados hacia cada lado que prueba, de a uno, buscando un lado sin árboles en medio.
@export var clear_angles: Array[float] = [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 120.0, -120.0]
## Capas de física que tapan la vista (1 = suelo y escenografía).
@export_flags_3d_physics var clear_mask: int = 1
## Largo del pasillo sin árboles que buscan delante el plano del cometa y el del cielo, en metros.
@export var open_spot_reach: float = 26.0
## Ancho de los pasillos que se miden, en metros (la copa de un árbol es más ancha que su tronco).
@export var open_spot_width: float = 10.0

@export_group("Lente")
## Rapidez con que la mirada alcanza al fénix en los planos que lo siguen (por segundo).
@export var track_speed: float = 12.0
## Metros mínimos entre la cámara y el suelo.
@export var ground_clearance: float = 1.4

@export_group("Templo (con percha)")
## Metros por delante sobre el camino de llegada a los que mira la cámara que vuela.
@export var flight_look_ahead: float = 26.0
## Parte del plano del cometa (0-1) desde la que la cámara que vuela gira hacia el fénix.
@export_range(0.0, 1.0) var flight_turn_from: float = 0.35
## Campo de visión de la cámara que vuela, en grados.
@export var flight_fov: float = 66.0
## Metros desde el pie de la percha hacia el equipo, hacia un costado y sobre el suelo del plano del cielo.
@export var perch_sky_back: float = 46.0
@export var perch_sky_side: float = 7.0
@export var perch_sky_height: float = 3.0
## Metros detrás de donde pelea (del lado del equipo) y sobre el suelo del plano del planeo.
@export var glide_eye_back: float = 9.0
@export var glide_eye_height: float = 1.5
## Campo de visión del plano del planeo cuando el fénix ya llegó, en grados.
@export var glide_fov: float = 66.0
## Alto de cuadro, en metros, que el plano mantiene alrededor del fénix mientras viene: la apertura se va abriendo a medida que se acerca, así no se achica a lo lejos (menos = más grande).
@export var glide_frame_metres: float = 11.0
## Campo de visión más cerrado de ese plano, en grados (con el fénix lejos).
@export var glide_fov_far: float = 9.0

var _boss_point: Vector3 = Vector3.ZERO
var _away: Vector3 = Vector3.BACK
var _radius: float = 30.0
## Avance de la calma (0-1) en que termina el plano del cielo.
var _sky_shot_until: float = 0.7
## Dónde se paran el plano del cometa y el del cielo: un lugar sin troncos delante.
var _comet_from: Vector3 = Vector3.ZERO
var _sky_from: Vector3 = Vector3.ZERO
## Hacia qué costado de la party se corre el plano héroe (1 o -1).
var _hero_turn: float = 1.0
## Plano en curso (un valor de Shot; -1 antes del primero).
var _shot: int = -1
## Adónde mira ahora y adónde quiere mirar.
var _look: Vector3 = Vector3.ZERO
var _aim: Vector3 = Vector3.ZERO
var _shake_strength: float = 0.0
var _shake_left: float = 0.0
var _shake_total: float = 1.0
## Azar propio: el temblor no toca el RNG de la partida.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## La percha de la arena (INF: sin percha), donde pelea y el camino de llegada.
var _perch: Vector3 = Vector3.INF
var _body: Vector3 = Vector3.ZERO
var _flight: Path3D = null
## Avance de la calma (0-1) en que empieza el planeo (más de 1: sin planeo).
var _glide_from: float = 2.0
## Dónde se para la cámara de la pasada (INF: sin pasada).
var _flyby_eye: Vector3 = Vector3.INF


## Una arena con percha: el fénix golpea `perch`, pelea en `body`, la cámara
## del cometa vuela por `flight` (null: sin camino) y desde `glide_from` (0-1)
## lo filma planear. Se llama antes de frame(); Vector3.INF en `perch` la saca.
func set_stage(perch: Vector3, body: Vector3, flight: Path3D, glide_from: float) -> void:
	_perch = perch
	_body = body
	_flight = flight
	_glide_from = glide_from if perch.is_finite() else 2.0


## Fija el encuadre: `boss_point` es donde aterriza el jefe, `away` la
## dirección desde ahí hacia la party y `ring_radius` el radio del anillo de
## fuego, en metros. `impact_progress` es el avance de la calma (0-1) en que
## golpea el suelo y `calm_seconds` lo que dura la calma.
func frame(boss_point: Vector3, away: Vector3, ring_radius: float, impact_progress: float,
		calm_seconds: float) -> void:
	_boss_point = boss_point
	_radius = ring_radius
	_sky_shot_until = minf(impact_progress + sky_after_impact / maxf(calm_seconds, 0.01), 0.97)
	_hero_turn = _freer_turn(away)
	if _perch.is_finite():
		# Los planos de una percha están armados para su arena: no buscan lado.
		_away = away
		_sky_from = Vector3(_perch.x, _boss_point.y, _perch.z) + away * perch_sky_back \
				+ Vector3.UP.cross(away) * perch_sky_side + Vector3.UP * perch_sky_height
		_comet_from = _sky_from
	else:
		_away = MythosCameraClearance.clearest_side(self, away, clear_angles, _eyes, _boss_point,
				open_spot_width, clear_mask)
		# El cometa llega de frente y pasa hacia el lado del anillo.
		_comet_from = _spot(_comet_eye(_away), [-_away, Vector3.UP.cross(_away)], INF)
		# El plano del cielo se queda adentro del anillo de fuego, lejos de su muro.
		_sky_from = _spot(_sky_eye(_away), [-_away], _radius - sky_wall_clearance)
	_shot = -1
	_flyby_eye = Vector3.INF
	fov = camera_fov
	_shake_left = 0.0
	h_offset = 0.0
	v_offset = 0.0


## El fénix va a pasar por `spot` (un punto de su vuelta) en el plano de la
## pasada: la cámara lo espera ahí abajo, corrida hacia adentro del anillo. Se
## llama después de frame().
func set_flyby_spot(spot: Vector3) -> void:
	var inward := _boss_point - spot
	inward.y = 0.0
	var eye := spot + inward.normalized() * flyby_inside if inward.length_squared() > 0.01 \
			else spot
	var terrain := Terrain.find(get_tree())
	var floor_y := terrain.height_at(eye.x, eye.z) if terrain != null else _boss_point.y
	_flyby_eye = Vector3(eye.x, floor_y + flyby_eye_height, eye.z)


## Lleva la cámara hacia `target` (la del raider): con `weight` en 0 queda
## donde la puso el plano y en 1, igual que ella. Se llama después de shoot().
func return_to(target: Camera3D, weight: float) -> void:
	if target == null or weight <= 0.0:
		return
	var eased := smoothstep(0.0, 1.0, clampf(weight, 0.0, 1.0))
	global_transform = global_transform.interpolate_with(target.global_transform, eased)
	fov = lerpf(fov, target.fov, eased)
	h_offset *= 1.0 - eased
	v_offset *= 1.0 - eased


## El lado desde el que filma (a ras de suelo, desde el jefe): el más despejado.
func side() -> Vector3:
	return _away


## Hacia dónde queda el centro del plano héroe, desde el jefe: hacia ahí mira
## Mythos cuando sale de la columna de fuego.
func hero_side() -> Vector3:
	return _away.rotated(Vector3.UP, deg_to_rad(_hero_turn * hero_side_degrees))


## El plano en curso (un valor de Shot; -1 antes del primero).
func shot_index() -> int:
	return _shot


## Tiembla con `strength` (metros de pantalla) durante `seconds`.
func shake(strength: float, seconds: float) -> void:
	_shake_strength = strength
	_shake_total = maxf(seconds, 0.01)
	_shake_left = _shake_total


## Coloca la cámara para el avance `progress` (0-1) de la calma. `bird` es
## dónde va el fénix y `body_height` la altura de su cuerpo sobre el suelo,
## ahora. Devuelve el punto al que mira.
func shoot(progress: float, bird: Vector3, body_height: float, delta: float) -> Vector3:
	var shot := _shot_at(progress)
	var cut := shot != _shot
	_shot = shot
	var from := _boss_point
	match shot:
		Shot.COMET:
			from = _shoot_flight(progress, bird) if _flight != null \
					else _shoot_comet(progress, bird)
		Shot.RING:
			from = _shoot_ring(progress, bird)
		Shot.SKY:
			from = _shoot_sky(bird)
		Shot.GLIDE:
			from = _shoot_glide(bird)
		Shot.FLYBY:
			from = _shoot_flyby(bird)
		_:
			from = _shoot_hero(progress, body_height)
	# Los planos que siguen al fénix lo alcanzan de a poco; un corte, de golpe.
	var follows := shot == Shot.COMET or shot == Shot.SKY or shot == Shot.GLIDE \
			or shot == Shot.FLYBY
	if cut or not follows or delta <= 0.0:
		_look = _aim
	else:
		_look = _look.lerp(_aim, Juice.damp(track_speed, delta))
	var terrain := Terrain.find(get_tree())
	if terrain != null:
		from.y = maxf(from.y, terrain.height_at(from.x, from.z) + ground_clearance)
	look_at_from_position(from, _look)
	_shake_left = maxf(_shake_left - delta, 0.0)
	var jolt := _shake_strength * _shake_left / _shake_total
	h_offset = _rng.randf_range(-jolt, jolt)
	v_offset = _rng.randf_range(-jolt, jolt)
	return _look


# --- planos -----------------------------------------------------------------------

func _shot_at(progress: float) -> Shot:
	if progress >= _glide_from:
		return Shot.GLIDE
	if progress < comet_shot_until:
		return Shot.COMET
	if progress < ring_shot_until:
		return Shot.FLYBY if progress >= flyby_from and _flyby_eye.is_finite() else Shot.RING
	if progress < _sky_shot_until:
		return Shot.SKY
	return Shot.HERO


## Lo sigue mientras baja; el teleobjetivo se abre a medida que se acerca.
func _shoot_comet(progress: float, bird: Vector3) -> Vector3:
	var u := progress / maxf(comet_shot_until, 0.01)
	fov = lerpf(comet_fov_start, comet_fov_end, smoothstep(0.3, 1.0, u))
	_aim = bird
	return _comet_from


## Grúa alta que gira apenas: mira al centro del anillo y un poco al fénix.
func _shoot_ring(progress: float, bird: Vector3) -> Vector3:
	var u := _span(progress, comet_shot_until, ring_shot_until)
	fov = ring_fov
	_aim = (_boss_point + _away * (_radius * ring_look_shift)).lerp(bird, ring_follow)
	var angle := deg_to_rad(lerpf(-0.5, 0.5, u) * ring_orbit_degrees)
	return _boss_point + _away.rotated(Vector3.UP, angle) * (_radius * ring_back) \
			+ Vector3.UP * (_radius * ring_eye_height)


## Desde abajo y desde afuera del anillo: lo sigue al cielo, cerrando el
## plano a medida que sube, y de vuelta al suelo (o a la percha).
func _shoot_sky(bird: Vector3) -> Vector3:
	var center := _hero_center()
	var high := (bird.y - center.y) / maxf(sky_zoom_height, 0.01)
	fov = lerpf(sky_fov, sky_fov_high, smoothstep(0.25, 1.0, high))
	_aim = bird
	_aim.y = maxf(_aim.y, center.y + sky_min_look)
	return _sky_from


## La cámara vuela por el camino de llegada de la arena (frenando al final) y
## gira de mirar adelante a mirar al fénix que baja.
func _shoot_flight(progress: float, bird: Vector3) -> Vector3:
	var u := clampf(progress / maxf(comet_shot_until, 0.01), 0.0, 1.0)
	var curve := _flight.curve
	var length := curve.get_baked_length()
	var along := (1.0 - (1.0 - u) * (1.0 - u)) * length
	var to_world := _flight.global_transform
	var eye := to_world * curve.sample_baked(along, true)
	var ahead := to_world * curve.sample_baked(minf(along + flight_look_ahead, length), true)
	if along + flight_look_ahead > length:
		var tail := to_world * curve.sample_baked(maxf(length - 1.0, 0.0), true)
		ahead = eye + (to_world * curve.sample_baked(length, true) - tail).normalized() \
				* flight_look_ahead
	fov = flight_fov
	_aim = ahead.lerp(bird, smoothstep(flight_turn_from, 1.0, u))
	return eye


## Desde el suelo, bajo su vuelta: lo ve venir, pasarle por encima y alejarse.
func _shoot_flyby(bird: Vector3) -> Vector3:
	fov = flyby_fov
	_aim = bird
	return _flyby_eye


## Del lado del equipo, a ras de suelo: lo ve bajar de la percha y aterrizar.
func _shoot_glide(bird: Vector3) -> Vector3:
	var eye := _body + _away * glide_eye_back + Vector3.UP * glide_eye_height
	var reach := maxf(eye.distance_to(bird), 0.1)
	fov = clampf(rad_to_deg(2.0 * atan(glide_frame_metres * 0.5 / reach)), glide_fov_far,
			glide_fov)
	_aim = bird
	return eye


## A ras de suelo, girando despacio y acercándose.
func _shoot_hero(progress: float, body_height: float) -> Vector3:
	var u := _span(progress, _sky_shot_until, 1.0)
	fov = lerpf(camera_fov, hero_fov, smoothstep(0.0, 1.0, u))
	_aim = _hero_center() + Vector3.UP * clampf(body_height, 3.0, 40.0) * hero_look_fraction
	return _hero_eye(_away, u)


## Dónde se para la cámara en cada plano si filma desde el lado `side`.
func _comet_eye(side: Vector3) -> Vector3:
	return _boss_point - Vector3.UP.cross(side) * (_radius + comet_outside) \
			+ side * (_radius * comet_ahead) + Vector3.UP * comet_eye_height


func _sky_eye(side: Vector3) -> Vector3:
	return _boss_point + side * (_radius * sky_back) + Vector3.UP.cross(side) * sky_side \
			+ Vector3.UP * sky_eye_height


func _hero_eye(side: Vector3, u: float) -> Vector3:
	var angle := deg_to_rad(_hero_turn
			* (hero_side_degrees + lerpf(-0.5, 0.5, u) * hero_orbit_degrees))
	return _hero_center() + side.rotated(Vector3.UP, angle) \
			* lerpf(hero_distance_start, hero_distance_end, u) + Vector3.UP * hero_height


## Alrededor de qué gira el plano héroe y qué mira el del cielo: la percha o
## el punto de llegada.
func _hero_center() -> Vector3:
	return _perch if _perch.is_finite() else _boss_point


## De los dos costados de la party, el que deja el plano héroe más lejos de
## los raiders (1 o -1).
func _freer_turn(away: Vector3) -> float:
	var best := 1.0
	var best_room := -1.0
	for turn: float in [1.0, -1.0]:
		_hero_turn = turn
		var eye := _hero_eye(away, 0.5)
		var room := 1000.0
		for group: StringName in [&"player", &"downed_players"]:
			for node: Node in get_tree().get_nodes_in_group(group):
				var body := node as Node3D
				if body != null:
					room = minf(room, body.global_position.distance_to(eye))
		if room > best_room:
			best_room = room
			best = turn
	return best


# --- vista despejada --------------------------------------------------------------

## El lugar más despejado alrededor de `base` (MythosCameraClearance.open_spot)
## para mirar hacia `views`, a no más de `max_distance` metros del jefe.
func _spot(base: Vector3, views: Array[Vector3], max_distance: float) -> Vector3:
	return MythosCameraClearance.open_spot(self, base, views, max_distance, _boss_point,
			OPEN_SPOT_STEPS, open_spot_reach, open_spot_width, clear_mask, ground_clearance)


## Los puntos desde donde la cámara mira al jefe si se para del lado `side`:
## el del plano del cielo y tres del giro del plano héroe.
func _eyes(side: Vector3) -> Array[Vector3]:
	return [_sky_eye(side), _hero_eye(side, 0.0), _hero_eye(side, 0.5), _hero_eye(side, 1.0)]


func _span(value: float, from: float, to: float) -> float:
	return clampf((value - from) / maxf(to - from, 0.0001), 0.0, 1.0)
