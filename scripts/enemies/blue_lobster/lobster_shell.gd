class_name LobsterShell
extends Node
## El caparazón de la Langosta Azul (nodo Shell de BlueLobster.tscn): lo que
## el equipo le rompe con las minas del cementerio (nodo Mines). Cada mina que
## le estalla encima le saca una parte de la vida y le abre una GRIETA (se ve
## dorada en su caparazón). Con todas las grietas el caparazón se ROMPE: queda
## PANZA ARRIBA unos compases, sin atacar, y cada golpe del equipo le vale
## más. Después se da vuelta, el caparazón se endurece de nuevo (sin
## grietas) y bajan minas nuevas.
## Ese daño de premio no cuenta como daño del equipo al recalcular su vida
## (BlueLobster lo pregunta con is_bonus_damage): romperle el caparazón acorta
## la pelea.
## Lleva el contrato de carga que dibuja la barra del jefe (BossChargePips):
## charge_changed(have, need), charge_have(), charge_need() y charge_style().

signal charge_changed(have: int, need: int)

@export_group("Grietas")
## Grietas que hacen falta para romperle el caparazón.
@export var cracks_needed: int = 3
## Grietas de más que hacen falta por cada raider que pase de uno (co-op).
@export var extra_cracks_per_player: int = 0
## Parte de su vida máxima que le saca cada mina que le estalla encima (0-1).
@export_range(0.0, 1.0) var crack_share: float = 0.03
## Aviso del HUD con cada grieta: las que lleva y las que hacen falta.
@export var crack_text: String = "¡Grieta en el caparazón! %d/%d"
## Sonido de cada grieta (fila de Sfx.SOUND_LIBRARY).
@export var crack_sfx: StringName = &"shell_crack"

@export_group("Caparazón roto")
## Parte de su vida máxima que le saca la ruptura (0-1).
@export_range(0.0, 1.0) var break_share: float = 0.05
## Compases de la canción que queda panza arriba.
@export var stun_bars: float = 3.0
## Cuántas veces vale cada golpe del equipo mientras está panza arriba (1 = igual que siempre).
@export var stun_damage_factor: float = 2.0
## Aviso del HUD al romperse.
@export var break_text: String = "¡Caparazón roto! Pégale ahora"
## Sonidos de la ruptura y de cuando se le endurece de nuevo (filas de Sfx.SOUND_LIBRARY).
@export var break_sfx: StringName = &"shell_break"
@export var regrow_sfx: StringName = &"shell_regrow"
## Segundos entre un pataleo y el siguiente mientras está panza arriba.
@export var kick_every: float = 0.8

var _boss: BlueLobster = null
var _cracks: int = 0
var _stun_left: float = 0.0
var _kick_left: float = 0.0
## True mientras este nodo le está haciendo daño de premio.
var _dealing: bool = false
## True cuando ya tiene todas las grietas: se rompe en el próximo tick y no en
## medio del ataque que hizo estallar la mina, que todavía recorre su lista.
var _break_pending: bool = false


func _ready() -> void:
	_boss = get_parent() as BlueLobster


## Grietas que hacen falta, con los raiders de ahora.
func charge_need() -> int:
	var players := Coop.alive_players(get_tree()).size() if is_inside_tree() else 1
	return maxi(cracks_needed + extra_cracks_per_player * maxi(players - 1, 0), 1)


## Grietas que ya tiene.
func charge_have() -> int:
	return _cracks


## Forma de cada marca de la fila de carga (BossChargePips): placas de caparazón.
func charge_style() -> StringName:
	return &"shell"


## True mientras está panza arriba.
func is_stunned() -> bool:
	return _stun_left > 0.0


## True si el daño que está recibiendo ahora es de premio (no del equipo).
func is_bonus_damage() -> bool:
	return _dealing


## Una mina le estalló encima en `at`: vida de premio y una grieta más; con
## todas, se rompe.
func crack(at: Vector3) -> void:
	if _boss == null or not _boss.is_fighting() or is_stunned() or _break_pending:
		return
	_deal(crack_share)
	if not _boss.is_fighting():
		return
	_cracks += 1
	var need := charge_need()
	_boss.rig.set_crack(float(_cracks) / float(need))
	_boss.rig.gesture(&"flinch")
	_boss.sea_fx.shell_crack(at)
	Sfx.play(crack_sfx)
	charge_changed.emit(_cracks, need)
	print("%s shell: cracks=%d/%d at %.1fs" % [_boss.boss_title, _cracks, need,
			RunState.stage_time])
	if _cracks >= need:
		_break_pending = true
	else:
		_boss.get_tree().call_group("boss_ui", "announce", crack_text % [_cracks, need])


## Un frame de pelea. Devuelve true mientras está panza arriba (no pelea).
func tick(delta: float) -> bool:
	if _break_pending:
		_break_pending = false
		_shatter()
	if _stun_left <= 0.0:
		return false
	_stun_left -= delta
	_kick_left -= delta
	if _kick_left <= 0.0:
		_kick_left = kick_every
		_boss.rig.gesture(&"throes")
	if _stun_left <= 0.0:
		_regrow()
	return _stun_left > 0.0


## Un golpe del equipo de `amount` mientras está panza arriba: le suma lo
## que falta para que valga stun_damage_factor veces.
func echo(amount: float) -> void:
	if _dealing or _stun_left <= 0.0 or stun_damage_factor <= 1.0:
		return
	var health := Health.find_in(_boss)
	if health == null or health.is_dead:
		return
	_dealing = true
	health.take_damage(amount * (stun_damage_factor - 1.0))
	_dealing = false


## Se acaba lo que estuviera pasando (la langosta murió).
func cancel() -> void:
	_stun_left = 0.0
	_cracks = 0
	_break_pending = false


# --- privados ---------------------------------------------------------------------

## Se rompe: corta su ataque y queda panza arriba unos compases.
func _shatter() -> void:
	var at := _boss.floor_point(_boss.core_point())
	_deal(break_share)
	if not _boss.is_fighting():
		return
	var per_bar := float(_boss.beat.beats_per_bar()) if _boss.beat != null else 4.0
	_stun_left = _boss.beat.beats(per_bar * stun_bars) if _boss.beat != null else 5.0
	_kick_left = 0.0
	_boss.fall_on_back()
	_boss.sea_fx.shell_break(at)
	_boss.feel.shock(LobsterFeel.Shock.CRUSHING, at)
	Sfx.play(break_sfx)
	_boss.get_tree().call_group("boss_ui", "announce", break_text)
	print("%s stunned: seconds=%.1f at %.1fs" % [_boss.boss_title, _stun_left,
			RunState.stage_time])


## Se da vuelta: el caparazón se endurece y bajan minas nuevas.
func _regrow() -> void:
	_cracks = 0
	_boss.rig.set_crack(0.0)
	charge_changed.emit(0, charge_need())
	Sfx.play(regrow_sfx)
	_boss.get_up()
	if _boss.mines != null:
		_boss.mines.refill()


func _deal(share: float) -> void:
	var health := Health.find_in(_boss)
	if health == null or health.is_dead or share <= 0.0:
		return
	_dealing = true
	health.take_damage(health.max_hp * share)
	_dealing = false
