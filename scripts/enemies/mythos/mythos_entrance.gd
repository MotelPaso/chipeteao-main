class_name MythosEntrance
extends Node3D
## La entrada de Mythos (nodo Entrance de MythosCinematic.tscn): lo que el
## fénix HACE durante la calma. La cinemática le pasa en cada frame cuánto
## avanzó la calma (advance) y este nodo mueve el modelo (MythosRig.fly_at)
## y dispara cada momento a su tiempo:
##   COMETA   cae del cielo en picada y queda rasante, con su estela
##   ANILLO   da una vuelta alrededor de la party y deja un anillo de fuego;
##            a media vuelta pasa rasante sobre la cámara
##   ASCENSO  sube en espiral y abre las alas en lo alto, con un fogonazo
##   PICADA   cae a plomo y golpea el suelo: ondas de fuego y escombros
##   COLUMNA  una columna de fuego lo tapa; sale de ella abriendo las alas
##   GRITO    grita de frente a la cámara
## Con la canción de la primera fase puesta, los momentos fuertes caen sobre
## sus golpes (uno cada 2 s desde el segundo 1,24 de una calma de 15,24 s).
## El recorrido lo calcula MythosEntrancePath y el anillo lo dibuja el nodo
## Ring (MythosFireRing). Nada de aquí hace daño ni toca a nadie: la onda del
## golpe solo saca de la vista a la horda congelada (MythosHordeVeil), que
## vuelve al terminar la calma.
## Los tiempos son fracciones de la calma (0-1) y van en el orden de arriba.
## Si la arena tiene una PERCHA (el ídolo del templo), el anillo gira
## alrededor del centro de la arena, golpea la percha, se queda arriba hasta el
## grito y al final PLANEA hasta donde pelea (MythosEntrancePerch). Los efectos
## del golpe los arma MythosEntranceFx y la lista de momentos la lleva
## MythosEntranceBeats. En cada momento fuerte pide además un golpe en la
## imagen entera (hit_requested) y líneas de velocidad (rush_requested): cómo
## se ven lo decide el nodo Punch de la cinemática.

## Pide un temblor de cámara: `strength` en metros de pantalla, durante `seconds`.
signal shake_requested(strength: float, seconds: float)
## Pide un destello a pantalla completa de opacidad `alpha` (0-1).
signal flash_requested(alpha: float)
## Pide un golpe en la imagen entera de fuerza `strength` (0-1) y una onda de
## choque de fuerza `wave` (0-1) desde donde va el fénix.
signal hit_requested(strength: float, wave: float)
## Pide líneas de velocidad sostenidas (0-1): el fénix va rápido.
signal rush_requested(amount: float)

## Los braseros de la arena (grupo TempleBrazier.GROUP) se encienden cuando
## la onda del golpe los alcanza. Una arena sin braseros no tiene ninguno.
const BRAZIER_GROUP: StringName = TempleBrazier.GROUP

@export_group("Cometa")
## Fracción de la calma (0-1) en que termina de bajar y entra al anillo.
@export_range(0.0, 1.0) var comet_until: float = 0.2126
## Metros que recorre, a ras de suelo, desde donde aparece hasta el anillo.
@export var comet_distance: float = 210.0
## Altura en metros a la que aparece.
@export var comet_height: float = 100.0
## Curva de la bajada (1 = pareja; más alto = cae rápido al principio y después va rasante).
@export var comet_drop_curve: float = 2.2
## Altura del vuelo rasante, en metros sobre el punto de llegada (por encima de árboles y rocas).
@export var low_height: float = 12.0
## Fracción de la calma (0-1) en que sale de la picada y abre las alas.
@export_range(0.0, 1.0) var level_fraction: float = 0.11
## Grito lejano con que empieza (fila de Sfx.SOUND_LIBRARY).
@export var omen_sfx: StringName = &"phoenix_call"
## Sonido al abrir las alas (fila de Sfx.SOUND_LIBRARY).
@export var level_sfx: StringName = &"phoenix_dive"
## Metros detrás del fénix desde los que sale su estela.
@export var trail_back: float = 4.5

@export_group("Anillo de fuego")
## Fracción de la calma (0-1) en que termina la vuelta.
@export_range(0.0, 1.0) var ring_until: float = 0.4751
## Radio del anillo, en metros.
@export var ring_radius: float = 34.0
## Metros mínimos entre el anillo y la party: si la party está lejos, el anillo se agranda.
@export var ring_party_margin: float = 9.0
## Vueltas que da.
@export var ring_laps: float = 1.0
## Grados que se ladea por cada radián por segundo que gira.
@export var bank_per_turn_rate: float = 22.0
## Tope de ese ladeo, en grados.
@export var bank_max_degrees: float = 60.0
## Graznido al empezar la vuelta (fila de Sfx.SOUND_LIBRARY).
@export var ring_sfx: StringName = &"phoenix_caw"
## Fracción de la calma (0-1) en que pasa rasante junto a la cámara, a media vuelta.
@export_range(0.0, 1.0) var flyby_fraction: float = 0.3438
## Sonido de esa pasada (fila de Sfx.SOUND_LIBRARY).
@export var flyby_sfx: StringName = &"strafe_pass"
## Temblor de cámara de esa pasada, en metros de pantalla.
@export var flyby_shake: float = 0.35

@export_group("Ascenso y picada")
## Fracción de la calma (0-1) en que llega a lo alto y abre las alas.
@export_range(0.0, 1.0) var apex_fraction: float = 0.6063
## Altura en metros a la que llega.
@export var apex_height: float = 58.0
## Vueltas que da mientras sube.
@export var climb_turns: float = 0.75
## Parte del ascenso (0-1) desde la que se va enderezando hacia la cámara.
@export_range(0.0, 1.0) var settle_from: float = 0.6
## Inclinación con que queda en lo alto, en grados (casi vertical, alas abiertas).
@export var apex_pitch_degrees: float = 70.0
## Radio del fogonazo de lo alto, en unidades del modelo.
@export var apex_flash_radius: float = 9.0
## Segundos que dura ese fogonazo.
@export var apex_flash_seconds: float = 0.5
## Temblor de cámara de ese momento, en metros de pantalla.
@export var apex_shake: float = 0.2
## Aletazo al empezar a subir (fila de Sfx.SOUND_LIBRARY).
@export var climb_sfx: StringName = &"phoenix_flap"
## Grito de lo alto (fila de Sfx.SOUND_LIBRARY).
@export var apex_sfx: StringName = &"phoenix_ascend"
## Fracción de la calma (0-1) en que se deja caer.
@export_range(0.0, 1.0) var plunge_fraction: float = 0.69
## Inclinación en la caída, en grados (negativo = pico abajo).
@export var plunge_pitch_degrees: float = -85.0
## Parte de la caída (0-1) que tarda en clavarse de pico.
@export_range(0.05, 1.0) var tip_over: float = 0.35
## Silbido de la caída (fila de Sfx.SOUND_LIBRARY).
@export var plunge_sfx: StringName = &"phoenix_dive"

@export_group("Impacto")
## Fracción de la calma (0-1) en que golpea el suelo. Desde ahí el bosque empieza a arder.
@export_range(0.0, 1.0) var impact_fraction: float = 0.7375
## Radio del fogonazo del golpe, en unidades del modelo.
@export var impact_flash_radius: float = 14.0
## Segundos que dura ese fogonazo.
@export var impact_flash_seconds: float = 0.9
## Opacidad del destello a pantalla completa del golpe (0-1).
@export_range(0.0, 1.0) var impact_flash_alpha: float = 0.55
## Temblor de cámara del golpe, en metros de pantalla.
@export var impact_shake: float = 0.8
## Segundos que dura ese temblor.
@export var impact_shake_seconds: float = 1.2
## Sonido del golpe (fila de Sfx.SOUND_LIBRARY).
@export var impact_sfx: StringName = &"fireball_blast"
## Golpe grave que suena debajo (fila de Sfx.SOUND_LIBRARY).
@export var impact_boom_sfx: StringName = &"boss_boom"
## Escena de las ondas de fuego que salen del golpe (FireWave). Vacío = sin ondas.
@export var wave_scene: PackedScene = preload("res://scenes/fx/FireWave.tscn")
## Ondas que salen, una tras otra (la cámara corta al plano héroe cuando la última ya le pasó).
@export var waves: int = 1
## Segundos entre una onda y la siguiente.
@export var wave_interval: float = 0.18
## Radio en metros con que nace cada onda.
@export var wave_start_radius: float = 3.0
## Radio en metros hasta el que llega.
@export var wave_radius: float = 70.0
## Metros por segundo a los que se abre.
@export var wave_speed: float = 40.0

@export_group("Columna de fuego")
## Escena de la columna que sube del golpe (un FireTornado que no daña). Vacío = sin columna.
@export var pillar_scene: PackedScene = preload("res://scenes/fx/FireTornado.tscn")
## Radio de la columna, en metros.
@export var pillar_radius: float = 3.6
## Segundos que tarda en formarse.
@export var pillar_form_seconds: float = 0.25
## Fracción de la calma (0-1) en que se yergue dentro de la columna.
@export_range(0.0, 1.0) var rear_fraction: float = 0.78
## Fracción de la calma (0-1) en que despega dentro de la columna.
@export_range(0.0, 1.0) var rise_fraction: float = 0.82
## Fracción de la calma (0-1) en que abre las alas y la columna se deshace.
@export_range(0.0, 1.0) var reveal_fraction: float = 0.8688
## Radio del fogonazo al abrir las alas, en unidades del modelo.
@export var reveal_flash_radius: float = 10.0
## Segundos que dura ese fogonazo.
@export var reveal_flash_seconds: float = 0.6
## Temblor de cámara de ese momento, en metros de pantalla.
@export var reveal_shake: float = 0.3
## Aletazo al abrir las alas (fila de Sfx.SOUND_LIBRARY).
@export var reveal_sfx: StringName = &"phoenix_flap"

@export_group("Grito")
## Fracción de la calma (0-1) en que grita de frente a la cámara.
@export_range(0.0, 1.0) var roar_fraction: float = 0.8755
## Su grito (fila de Sfx.SOUND_LIBRARY).
@export var roar_sfx: StringName = &"phoenix_screech"
## Temblor de cámara del grito, en metros de pantalla.
@export var roar_shake: float = 0.3

@export_group("Golpes en la imagen")
## Líneas de velocidad (0-1) mientras baja como cometa.
@export_range(0.0, 1.0) var comet_rush: float = 0.3
## Líneas de velocidad (0-1) mientras da la vuelta del anillo.
@export_range(0.0, 1.0) var ring_rush: float = 0.5
## Líneas de velocidad (0-1) mientras cae en picada.
@export_range(0.0, 1.0) var plunge_rush: float = 0.9
## Fuerza (0-1) con que sacude la imagen al entrar al anillo.
@export_range(0.0, 1.0) var ring_hit: float = 0.35
## Fuerza (0-1) con que sacude la imagen la pasada rasante.
@export_range(0.0, 1.0) var flyby_hit: float = 0.55
## Fuerza (0-1) con que sacude la imagen el fogonazo de lo alto.
@export_range(0.0, 1.0) var apex_hit: float = 0.6
## Fuerza (0-1) con que sacude la imagen el golpe contra el suelo: la más fuerte.
@export_range(0.0, 1.0) var impact_hit: float = 1.0
## Fuerza (0-1) con que sacude la imagen al abrir las alas.
@export_range(0.0, 1.0) var reveal_hit: float = 0.8
## Fuerza (0-1) de la onda de choque del grito.
@export_range(0.0, 1.0) var roar_wave: float = 0.9

@export_group("Percha")
## Fracción de la calma (0-1) en que deja la percha y planea hasta donde pelea (solo con percha).
@export_range(0.0, 1.0) var glide_fraction: float = 0.9285
## Metros que sube el arco del planeo sobre la recta de la percha a la pelea.
@export var glide_arc: float = 7.0
## Curva de la bajada del cometa con percha: más baja que la de siempre, para que pase alto sobre la jungla y caiga en picada al anillo.
@export var perch_comet_drop_curve: float = 0.5

var _boss: Mythos = null
var _path: MythosEntrancePath = MythosEntrancePath.new()
## Donde golpea: donde pelea, o la percha de la arena.
var _center: Vector3 = Vector3.ZERO
var _seconds: float = 8.0
var _live: bool = false
## True desde que golpea el suelo: ahí deja el recorrido y vuelve a sus poses.
var _grounded: bool = false
var _bird: Vector3 = Vector3.ZERO
var _beats: MythosEntranceBeats = MythosEntranceBeats.new()
var _veil: MythosHordeVeil = MythosHordeVeil.new()
var _perch: MythosEntrancePerch = MythosEntrancePerch.new()

@onready var _ring: MythosFireRing = $Ring
@onready var _trail: CPUParticles3D = $CometTrail
@onready var _debris: CPUParticles3D = $Debris


# --- lo que pide la cinemática ----------------------------------------------------

## Radio del anillo para una party que está a `party_distance` metros del
## punto de llegada: nunca le pasa por encima.
func ring_radius_for(party_distance: float) -> float:
	return maxf(ring_radius, party_distance + ring_party_margin)


## Empieza la entrada: el anillo gira alrededor de `center`, la cámara lo
## filma desde el lado `toward`, el anillo tiene `radius` metros y la calma
## dura `calm_seconds`. Golpea en `perch` (Vector3.INF: donde pelea, en
## `center`) y desde una percha planea hasta su cuerpo.
func begin(boss: Mythos, center: Vector3, toward: Vector3, radius: float,
		calm_seconds: float, perch: Vector3 = Vector3.INF) -> void:
	_boss = boss
	_seconds = maxf(calm_seconds, 0.01)
	_live = true
	_grounded = false
	var rig := boss.rig
	_perch.setup(rig, perch if perch.is_finite() else boss.global_position, boss.global_position,
			glide_fraction, glide_arc)
	_center = _perch.landing() if perch.is_finite() else center
	_path.setup(self, center, toward, radius, _seconds, rig.perch_height * rig.body_scale,
			_center)
	_ring.lay(center, radius, toward)
	_plan_beats()
	rig.set_pose(MythosRig.Pose.DIVE)
	_trail.global_position = _path.point_at(0.0)
	_trail.restart()
	_trail.emitting = true
	advance(0.0)


## Un frame de la entrada con la calma en `progress` (0-1).
func advance(progress: float) -> void:
	if not _live:
		return
	_beats.run_until(progress)
	if _grounded:
		var since := (progress - impact_fraction) * _seconds
		_bird = _perch.advance(progress, _boss.rig.body_height()) if _perch.is_active() \
				else _center + Vector3.UP * _boss.rig.body_height()
		_ring.fade_out(since)
		# La onda del golpe se lleva de la vista a la horda que alcanza.
		_veil.sweep(get_tree(), _center, wave_start_radius + wave_speed * since, _boss)
		return
	var at := _path.sample(progress)
	_bird = at.point
	_boss.rig.fly_at(at.point, at.yaw, at.pitch, at.roll)
	_trail.global_position = at.point - _forward(at) * trail_back
	var lap := maxf(ring_until - comet_until, 0.001) / maxf(ring_laps, 0.01)
	_ring.draw((progress - comet_until) / lap, lap * _seconds)


## Dónde va a estar el fénix, en el mundo, con la calma en `progress` (0-1),
## mientras vuela (la cámara de la pasada se para ahí). Vale desde begin().
func path_point(progress: float) -> Vector3:
	return _path.point_at(progress)


## Dónde está el fénix ahora, en el mundo (lo que sigue la cámara).
func bird_point() -> Vector3:
	return _bird


## Corta la entrada (la calma terminó, alguien la saltó o la arena se va) y
## apaga lo que quede encendido. Se puede llamar siempre.
func stop() -> void:
	if not _live:
		return
	_live = false
	_trail.emitting = false
	_ring.clear()
	_veil.lift()
	_perch.stop()
	for child: Node in get_children():
		if child.is_inside_tree() and child.has_method(&"dissipate"):
			child.call(&"dissipate")


# --- momentos ---------------------------------------------------------------------

## Arma la lista de momentos, en orden.
func _plan_beats() -> void:
	_beats.clear()
	_beats.add(0.0, _on_omen)
	_beats.add(level_fraction, _on_level)
	_beats.add(comet_until, _on_ring_entered)
	_beats.add(flyby_fraction, _on_flyby)
	_beats.add(ring_until, _on_climb)
	_beats.add(apex_fraction, _on_apex)
	_beats.add(plunge_fraction, _on_plunge)
	_beats.add(impact_fraction, _on_impact)
	for index: int in range(1, waves):
		_beats.add(impact_fraction + wave_interval * float(index) / _seconds, _send_wave)
	_beats.add(rear_fraction, _on_rear)
	_beats.add(rise_fraction, _on_rise)
	_beats.add(reveal_fraction, _on_reveal)
	_beats.add(roar_fraction, _on_roar)
	_beats.arrange()


func _on_omen() -> void:
	Sfx.play(omen_sfx)
	rush_requested.emit(comet_rush)


## Sale de la picada: abre las alas y sigue rasante.
func _on_level() -> void:
	_boss.rig.set_pose(MythosRig.Pose.GLIDE)
	Sfx.play(level_sfx)


func _on_ring_entered() -> void:
	Sfx.play(ring_sfx)
	rush_requested.emit(ring_rush)
	hit_requested.emit(ring_hit, 0.0)


## Pasa rasante junto a la cámara, a media vuelta.
func _on_flyby() -> void:
	Sfx.play(flyby_sfx)
	shake_requested.emit(flyby_shake, 0.6)
	hit_requested.emit(flyby_hit, 0.0)


func _on_climb() -> void:
	_boss.rig.gesture(&"flap")
	Sfx.play(climb_sfx)
	rush_requested.emit(0.0)


## En lo alto: alas abiertas y un fogonazo, como un segundo sol.
func _on_apex() -> void:
	var rig := _boss.rig
	rig.set_pose(MythosRig.Pose.CAST)
	rig.pop_nova(apex_flash_radius, apex_flash_seconds)
	rig.burst()
	Sfx.play(apex_sfx)
	shake_requested.emit(apex_shake, apex_flash_seconds)
	hit_requested.emit(apex_hit, apex_hit)


func _on_plunge() -> void:
	_boss.rig.set_pose(MythosRig.Pose.DIVE)
	Sfx.play(plunge_sfx)
	rush_requested.emit(plunge_rush)


## Golpea el suelo: deja el recorrido, y salen el fogonazo, los escombros, la
## primera onda y la columna.
func _on_impact() -> void:
	_grounded = true
	_trail.emitting = false
	var rig := _boss.rig
	rig.stop_flying()
	_perch.land()
	rig.set_trail(false)
	rig.burst()
	rig.pop_nova(impact_flash_radius, impact_flash_seconds)
	_debris.global_position = _center
	_debris.restart()
	_debris.emitting = true
	if waves > 0:
		_send_wave()
	MythosEntranceFx.raise_pillar(self, _center,
			(reveal_fraction - impact_fraction) * _seconds - pillar_form_seconds)
	MythosEntranceFx.light_braziers(get_tree(), _center, wave_start_radius, wave_speed)
	Sfx.play(impact_sfx)
	Sfx.play(impact_boom_sfx)
	rush_requested.emit(0.0)
	hit_requested.emit(impact_hit, impact_hit)
	shake_requested.emit(impact_shake, impact_shake_seconds)
	flash_requested.emit(impact_flash_alpha)


func _on_rear() -> void:
	_boss.rig.set_pose(MythosRig.Pose.REAR)


func _on_rise() -> void:
	_boss.rig.set_pose(MythosRig.Pose.WINDUP)


## Abre las alas de golpe y la columna se deshace a su alrededor.
func _on_reveal() -> void:
	var rig := _boss.rig
	rig.set_pose(MythosRig.Pose.CAST)
	rig.gesture(&"flap")
	rig.burst()
	rig.pop_nova(reveal_flash_radius, reveal_flash_seconds)
	Sfx.play(reveal_sfx)
	shake_requested.emit(reveal_shake, reveal_flash_seconds)
	hit_requested.emit(reveal_hit, 0.0)


func _on_roar() -> void:
	_boss.rig.gesture(&"roar")
	Sfx.play(roar_sfx)
	shake_requested.emit(roar_shake, 1.0)
	hit_requested.emit(0.0, roar_wave)


# --- efectos ----------------------------------------------------------------------

## Hacia dónde apunta el pico en la muestra `at` del recorrido.
func _forward(at: MythosEntrancePath.Sample) -> Vector3:
	var pitch := deg_to_rad(at.pitch)
	return Vector3(-sin(at.yaw) * cos(pitch), sin(pitch), -cos(at.yaw) * cos(pitch))


## Enciende ya los braseros de la arena (la cinemática se saltó antes del golpe).
func light_braziers_now() -> void:
	MythosEntranceFx.light_braziers_now(get_tree())


## Una onda de fuego que no daña, desde el punto del golpe.
func _send_wave() -> void:
	MythosEntranceFx.send_wave(self, _center)
