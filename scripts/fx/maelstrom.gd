class_name Maelstrom
extends Node3D
## El Remolino de la Langosta Azul (scenes/fx/Maelstrom.tscn): el suelo que
## gira en espiral hacia ella (nodo Swirl, maelstrom.gdshader), la columna de
## agua que sube girando en el centro (nodo Spout, maelstrom_spout.gdshader) y
## burbujas que suben dando vueltas (nodo Bubbles). Crece al empezar, dura lo
## que el ataque y se apaga solo. Solo es un efecto: lo que arrastra a los
## raiders y lo que daña lo decide el ataque (LobsterWhirlpool).
## No sale del pool (es uno por ataque): lo crea spawn() y se libera solo.

@export_group("Aspecto")
## Segundos que tarda en aparecer entero.
@export var grow_seconds: float = 0.5
## Segundos que tarda en apagarse al terminar.
@export var fade_seconds: float = 0.6
## Metros que sube la columna del centro.
@export var spout_height: float = 7.5
## Radio de la columna abajo y arriba, en metros.
@export var spout_bottom_radius: float = 0.9
@export var spout_top_radius: float = 2.4
## Fracción del radio del remolino donde nacen las burbujas (0-1).
@export_range(0.1, 1.0) var bubbles_ring: float = 0.75
## Fracción de ese anillo que queda libre en el centro (0-1).
@export_range(0.0, 1.0) var bubbles_inner_ring: float = 0.35
## Metros sobre el suelo a los que va el disco (para no pelear con la arena).
@export var floor_lift: float = 0.06

var _radius: float = 8.0
var _life: float = 1.0
var _elapsed: float = 0.0
var _ending: bool = false
var _end_left: float = 0.0

@onready var _swirl: MeshInstance3D = $Swirl
@onready var _spout: MeshInstance3D = $Spout
@onready var _bubbles: CPUParticles3D = $Bubbles


## Abre un remolino de `radius` metros en `center` (un punto del suelo) que
## dura `seconds` y gira hacia un lado (`clockwise`). Cuelga de `parent`.
static func spawn(scene: PackedScene, parent: Node, center: Vector3, radius: float,
		seconds: float, clockwise: bool) -> Maelstrom:
	if scene == null or parent == null:
		return null
	var fx := scene.instantiate() as Maelstrom
	if fx == null:
		return null
	parent.add_child(fx)
	fx.global_position = center
	fx.open(radius, seconds, clockwise)
	return fx


## Lo pone en marcha (lo llama spawn).
func open(radius: float, seconds: float, clockwise: bool) -> void:
	_radius = maxf(radius, 1.0)
	_life = maxf(seconds, 0.1)
	_elapsed = 0.0
	_swirl.scale = Vector3(_radius, 1.0, _radius)
	_swirl.position.y = floor_lift
	_swirl.set_instance_shader_parameter(&"spin_sign", -1.0 if clockwise else 1.0)
	var cone := _spout.mesh as CylinderMesh
	if cone != null:
		cone = cone.duplicate() as CylinderMesh
		cone.height = spout_height
		cone.bottom_radius = spout_bottom_radius
		cone.top_radius = spout_top_radius
		_spout.mesh = cone
	_spout.position.y = spout_height * 0.5
	_bubbles.emission_ring_radius = _radius * bubbles_ring
	_bubbles.emission_ring_inner_radius = _radius * bubbles_ring * bubbles_inner_ring
	_bubbles.emitting = true
	_apply(0.0)


## El ataque se cortó: se apaga ya, sin esperar a que se cumpla su tiempo.
func close() -> void:
	if _ending:
		return
	_ending = true
	_end_left = fade_seconds
	_bubbles.emitting = false


func _process(delta: float) -> void:
	_elapsed += delta
	if not _ending and _elapsed >= _life:
		close()
	if _ending:
		_end_left -= delta
		_apply(clampf(_end_left / maxf(fade_seconds, 0.01), 0.0, 1.0))
		if _end_left <= 0.0:
			queue_free()
		return
	_apply(clampf(_elapsed / maxf(grow_seconds, 0.01), 0.0, 1.0))


func _apply(amount: float) -> void:
	_swirl.set_instance_shader_parameter(&"presence", amount)
	_spout.set_instance_shader_parameter(&"presence", amount)
	_spout.scale = Vector3(1.0, maxf(amount, 0.05), 1.0)
