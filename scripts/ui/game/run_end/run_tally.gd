class_name RunTally
extends Node
## Cuenta, por jugador, lo que la pantalla de fin muestra en sus columnas:
## daño de armas, bajas y jefes derribados. Es el nodo RunEndScreen.tscn >
## RunTally y vive toda la partida (la escena de la partida no se recarga
## entre etapas). Solo escucha: no cambia nada del juego.
##
## Oye PartyPower.weapon_damage_dealt, así que cuenta lo que pasa por las armas:
## el golpe que deja un cuerpo sin vida es la baja de quien lo dio. El veneno,
## las espinas y los siervos no pasan por ahí; por eso en solo la pantalla usa
## los totales de la partida (RunState.kills y el contador de jefes) y estas
## cuentas solo reparten las columnas del co-op.

## Contador meta de jefes derribados (SaveData); la pantalla resta el valor
## del comienzo de la partida para saber cuántos cayeron en esta.
const BOSSES_STAT := "bosses_killed"
## Grupo de los jefes de etapa (lobster_body.gd, mythos_body.gd).
const BOSS_GROUP := &"boss"
## Cuántos jugadores puede haber como máximo (Coop).
const MAX_PLAYERS := 4

var _damage: Array[float] = []
var _kills: Array[int] = []
var _bosses: Array[int] = []
var _bosses_at_start: int = 0
var _source: PartyPower = null


func _ready() -> void:
	_damage.resize(MAX_PLAYERS)
	_damage.fill(0.0)
	_kills.resize(MAX_PLAYERS)
	_kills.fill(0)
	_bosses.resize(MAX_PLAYERS)
	_bosses.fill(0)
	_bosses_at_start = SaveData.stat(BOSSES_STAT)
	# PartyPower es hermano en RunSystems.tscn: se busca cuando ya está listo.
	_connect_source.call_deferred()


## Daño de armas del jugador `slot` en esta partida.
func damage(slot: int) -> float:
	return _damage[slot] if slot >= 0 and slot < MAX_PLAYERS else 0.0


## Bajas (golpes finales de arma) del jugador `slot`.
func kills(slot: int) -> int:
	return _kills[slot] if slot >= 0 and slot < MAX_PLAYERS else 0


## Jefes a los que el jugador `slot` dio el golpe final.
func bosses(slot: int) -> int:
	return _bosses[slot] if slot >= 0 and slot < MAX_PLAYERS else 0


## Jefes derribados en toda la partida, por cualquier medio.
func bosses_total() -> int:
	return maxi(SaveData.stat(BOSSES_STAT) - _bosses_at_start, 0)


func _connect_source() -> void:
	_source = PartyPower.find(get_tree())
	if _source == null:
		return  # una escena de prueba sin PartyPower: las columnas quedan en cero
	_source.weapon_damage_dealt.connect(_on_weapon_damage_dealt)


func _on_weapon_damage_dealt(weapon: WeaponBase, target: Node3D, amount: float) -> void:
	if weapon == null or not is_instance_valid(weapon):
		return
	var slot := _slot_of(weapon.carrier_player())
	if slot < 0:
		return
	_damage[slot] += amount
	if target == null or not is_instance_valid(target):
		return
	# El embudo solo avisa golpes que quitaron vida: si el cuerpo quedó muerto,
	# este fue el golpe final (solo uno puede quitar la última vida).
	var health := Health.find_in(target)
	if health == null or not health.is_dead:
		return
	_kills[slot] += 1
	if target.is_in_group(BOSS_GROUP) or target is BossBase:
		_bosses[slot] += 1


func _slot_of(player: Node) -> int:
	if player == null or not is_instance_valid(player):
		return -1
	var index: Variant = player.get("player_index")
	return clampi(int(index), 0, MAX_PLAYERS - 1) if index != null else 0
