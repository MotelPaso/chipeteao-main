class_name RadioactiveCore
extends Node3D
## Núcleo radiactivo: el premio de la lluvia radiactiva. Aparece flotando en
## medio de un charco de ácido recién caído; el raider que entra a buscarlo
## (y se come la corrosión) gana por un rato más daño y más velocidad.
## Agarrar otro renueva el premio en vez de sumarlo. Se apaga parpadeando al
## final de su vida. WeatherDirector lo crea con RadioactiveCore.spawn() y le
## pasa el premio (grupo «Lluvia radiactiva» del nodo Weather).
## No va en ninguna escena: edita su aspecto aquí.

## Grupo de los núcleos vivos: el fin de etapa los borra.
const GROUP: StringName = &"radioactive_cores"
## Etiqueta de las ventajas del núcleo (PlayerStats.clear_timed_boons).
const BOON_TAG: String = "radioactive_core"

## Edita aquí: cómo se ve el núcleo.
## Radio (metros) del cristal y altura a la que flota.
const CORE_RADIUS: float = 0.45
const FLOAT_HEIGHT: float = 1.0
## Cuánto sube y baja (metros) y con qué rapidez.
const BOB_AMOUNT: float = 0.2
const BOB_SPEED: float = 3.0
## Vueltas por segundo del cristal.
const SPIN_SPEED: float = 1.5
## Color, brillo y luz del núcleo.
const CORE_COLOR: Color = Color(0.7, 1.0, 0.2)
const CORE_GLOW: float = 5.0
const LIGHT_ENERGY: float = 2.0
const LIGHT_RANGE: float = 5.0
## Segundos finales en los que parpadea antes de apagarse.
const BLINK_TIME: float = 2.0
## Distancia (metros) a la que un raider lo agarra.
const PICK_RADIUS: float = 1.4
## Título del aviso al agarrarlo (texto para el jugador).
const LOOT_TITLE: String = "¡Núcleo radiactivo!"
## Descripción; %d = % de daño, %d = % de velocidad, %d = segundos.
const LOOT_TEXT: String = "+%d%% daño y +%d%% velocidad por %d s"

var _life: float = 0.0
var _time: float = 0.0
var _damage_bonus: float = 0.0
var _speed_bonus: float = 0.0
var _boon_seconds: float = 0.0
var _crystal: MeshInstance3D = null


## Crea un núcleo en `at` que dura `life` segundos y da +`damage_bonus` %
## de daño y +`speed_bonus` % de velocidad por `boon_seconds`.
static func spawn(host: Node, at: Vector3, life: float, damage_bonus: float,
		speed_bonus: float, boon_seconds: float) -> void:
	# Del mapa y no de current_scene (la raíz persistente): se va con la etapa
	# y no queda dibujado en la arena de un jefe.
	var parent := RunRoot.stage_parent(host.get_tree())
	if parent == null:
		parent = host
	var core := RadioactiveCore.new()
	core._life = life
	core._damage_bonus = damage_bonus
	core._speed_bonus = speed_bonus
	core._boon_seconds = boon_seconds
	parent.add_child(core)
	core.global_position = at


func _ready() -> void:
	add_to_group(GROUP)
	var mesh := SphereMesh.new()
	mesh.radius = CORE_RADIUS
	mesh.height = CORE_RADIUS * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var material := StandardMaterial3D.new()
	material.albedo_color = CORE_COLOR
	material.emission_enabled = true
	material.emission = CORE_COLOR
	material.emission_energy_multiplier = CORE_GLOW
	_crystal = MeshInstance3D.new()
	_crystal.mesh = mesh
	_crystal.material_override = material
	_crystal.scale = Vector3(1.0, 1.5, 1.0)
	add_child(_crystal)
	var light := OmniLight3D.new()
	light.light_color = CORE_COLOR
	light.light_energy = LIGHT_ENERGY
	light.omni_range = LIGHT_RANGE
	light.position.y = FLOAT_HEIGHT
	add_child(light)


func _physics_process(delta: float) -> void:
	_time += delta
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	_crystal.position.y = FLOAT_HEIGHT + sin(_time * BOB_SPEED) * BOB_AMOUNT
	_crystal.rotation.y += SPIN_SPEED * TAU * delta
	visible = _life > BLINK_TIME or fmod(_time * 8.0, 2.0) < 1.3
	var pick_sq := PICK_RADIUS * PICK_RADIUS
	for node: Node in get_tree().get_nodes_in_group(&"player"):
		var body := node as Node3D
		if body == null:
			continue
		var offset := body.global_position - global_position
		offset.y = 0.0
		if offset.length_squared() <= pick_sq:
			_grant(body)
			queue_free()
			return


func _grant(body: Node3D) -> void:
	var stats := PlayerStats.find_in(body)
	if stats != null:
		stats.clear_timed_boons(BOON_TAG)
		stats.add_timed_boon("damage", _damage_bonus, _boon_seconds, BOON_TAG)
		stats.add_timed_boon("move_speed", _speed_bonus, _boon_seconds, BOON_TAG)
	var index := int(body.get("player_index")) if body.get("player_index") != null else 0
	get_tree().call_group("hud", "show_loot", LOOT_TITLE,
			LOOT_TEXT % [int(_damage_bonus), int(_speed_bonus), int(_boon_seconds)],
			CORE_COLOR, index)
	Juice.burst(global_position + Vector3.UP * FLOAT_HEIGHT, CORE_COLOR, 16)
	Juice.sparkle(global_position + Vector3.UP * FLOAT_HEIGHT)
	# Línea para el soak: prueba que el premio se entregó.
	print("Radioactive core: p%d at %.1fs" % [index, RunState.run_time])
