class_name MythosStagger
extends Node
## Lo que le pasa a Mythos cuando el equipo le rompe la guardia (nodo Stagger
## de Mythos.tscn). Dos cosas, las dos son el PREMIO de una mecánica:
##   GOLPE SOLAR (strike)  lo que cargan las plumas solares: un rayo dorado le
##       corta el ataque en curso, barre todos sus proyectiles y le saca una
##       parte de la vida de esta fase
##   ATURDIMIENTO (stun)   el Rito del sol cumplido: además cae al suelo unos
##       segundos, sin atacar, y cada golpe del equipo le vale más
## Ese daño de premio no cuenta como daño del equipo al calcular la vida de
## la fase siguiente (Mythos lo pregunta con is_bonus_damage).

@export_group("Golpe solar")
## Parte de la vida máxima de esta fase que le saca el golpe solar (0-1).
@export_range(0.0, 1.0) var strike_share: float = 0.07
## Segundos que tarda en volver a atacar después del golpe.
@export var strike_pause: float = 1.8
## Radio del rayo dorado que le cae encima, en metros, y segundos que tarda en apagarse.
@export var strike_radius: float = 3.2
@export var strike_seconds: float = 0.8
## Aviso del HUD.
@export var strike_text: String = "¡Golpe solar!"
## Sonido del golpe (fila de Sfx.SOUND_LIBRARY).
@export var strike_sfx: StringName = &"solar_strike"

@export_group("Aturdimiento")
## Cuántas veces vale cada golpe del equipo mientras está aturdido (1 = igual que siempre).
@export var stun_damage_factor: float = 2.0
## Aviso del HUD.
@export var stun_text: String = "¡La guardia de Mythos se rompió! Pégale ahora"
## Sonido al caer aturdido (fila de Sfx.SOUND_LIBRARY).
@export var stun_sfx: StringName = &"rite_break"
## Segundos entre un sacudón y el siguiente mientras está aturdido.
@export var stun_shake_every: float = 0.9
## Radio de la aureola que le da vueltas sobre la cabeza, y metros sobre el pico a los que va.
@export var halo_radius: float = 2.3
@export var halo_lift: float = 1.3

var _boss: Mythos = null
var _stun_left: float = 0.0
var _shake_left: float = 0.0
## True mientras este nodo le está haciendo daño de premio.
var _dealing: bool = false
var _halo: SunMark = null


func _ready() -> void:
	_boss = get_parent() as Mythos


## True mientras está aturdido en el suelo.
func is_stunned() -> bool:
	return _stun_left > 0.0


## True si el daño que está recibiendo ahora es de premio (no del equipo).
func is_bonus_damage() -> bool:
	return _dealing


## Un frame de pelea. Devuelve true mientras está aturdido (no pelea).
func tick(delta: float) -> bool:
	if _stun_left <= 0.0:
		return false
	_stun_left -= delta
	_shake_left -= delta
	if _shake_left <= 0.0:
		_shake_left = stun_shake_every
		_boss.rig.gesture(&"shake")
	if is_instance_valid(_halo):
		_halo.global_position = _boss.rig.beak_point() + Vector3.UP * halo_lift
	if _stun_left <= 0.0:
		_drop_halo()
		_boss.recover_from_stun()
	return _stun_left > 0.0


## El golpe solar: corta su ataque, barre sus proyectiles y le saca vida.
func strike() -> void:
	if _boss == null or not _boss.is_fighting():
		return
	_boss.interrupt(strike_pause)
	var at := _boss.floor_point(_boss.global_position)
	SunMark.strike(_boss, at, strike_radius, strike_seconds)
	_boss.rig.gesture(&"stagger")
	_boss.feel.shock(MythosFeel.Shock.HEAVY, at)
	Sfx.play(strike_sfx)
	get_tree().call_group("boss_ui", "announce", strike_text)
	var health := Health.find_in(_boss)
	if health != null and not health.is_dead:
		_dealing = true
		health.take_damage(health.max_hp * strike_share)
		_dealing = false
	# Línea de log para los soaks.
	print("%s solar strike: share=%.2f at %.1fs" % [_boss.boss_title, strike_share,
			RunState.stage_time])


## El aturdimiento: el golpe solar y además `seconds` en el suelo, sin atacar.
func stun(seconds: float) -> void:
	if _boss == null or not _boss.is_fighting():
		return
	strike()
	if not _boss.is_fighting():
		# El golpe terminó esta vida: ya no hay a quién aturdir.
		return
	_stun_left = seconds
	_shake_left = stun_shake_every
	_boss.fall_stunned()
	_drop_halo()
	_halo = SunMark.halo(self, halo_radius)
	_halo.global_position = _boss.rig.beak_point() + Vector3.UP * halo_lift
	Sfx.play(stun_sfx)
	get_tree().call_group("boss_ui", "announce", stun_text)
	print("%s stunned: seconds=%.1f at %.1fs" % [_boss.boss_title, seconds, RunState.stage_time])


## Se acaba lo que estuviera pasando (Mythos cae en cenizas o muere).
func cancel() -> void:
	_stun_left = 0.0
	_drop_halo()


## Un golpe del equipo de `amount` mientras está aturdido: le suma lo que
## falta para que valga stun_damage_factor veces.
func echo(amount: float) -> void:
	if _dealing or _stun_left <= 0.0 or stun_damage_factor <= 1.0:
		return
	var health := Health.find_in(_boss)
	if health == null or health.is_dead:
		return
	_dealing = true
	health.take_damage(amount * (stun_damage_factor - 1.0))
	_dealing = false


# --- privados ---------------------------------------------------------------------

func _drop_halo() -> void:
	if is_instance_valid(_halo):
		_halo.dismiss()
	_halo = null
