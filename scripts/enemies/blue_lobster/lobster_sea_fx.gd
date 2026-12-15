class_name LobsterSeaFx
extends Node
## Lo que se VE de los ataques de mar de la Langosta Azul (Chasquido sónico,
## Remolino, Géiseres) y de lo que el equipo le hace (las minas del
## cementerio que le estallan encima, su caparazón que se agrieta y se rompe).
## Es el nodo SeaFx de BlueLobster.tscn; los golpes de siempre los dibuja el
## nodo Fx (LobsterFx). Los ataques dicen qué pasó y dónde; este nodo decide
## los chorros, las ondas y los salpicones, con sus tamaños y colores.
## Lo cálido es lo que daña o importa sobre el azul del mar; lo dorado es del
## jugador (la mina que estalla contra ella, la grieta de su caparazón).

@export_group("Escenas")
## Chorro de agua de un golpe (WaterBurst, sale de Pools).
@export var burst_scene: PackedScene = preload("res://scenes/fx/WaterBurst.tscn")
## Onda de un golpe en el suelo (ImpactRipple, sale de Pools).
@export var ripple_scene: PackedScene = preload("res://scenes/fx/ImpactRipple.tscn")
## Salpicón de arena y gotas (SplashBurst, sale de Pools).
@export var splash_scene: PackedScene = preload("res://scenes/fx/SplashBurst.tscn")
## El remolino del suelo con su columna de agua (Maelstrom, uno por ataque).
@export var maelstrom_scene: PackedScene = preload("res://scenes/fx/Maelstrom.tscn")

@export_group("Burbujas")
## Shader de sus burbujas (las del Chasquido sónico y del Remolino): sus colores se editan ahí.
@export var bubble_shader: Shader = preload("res://assets/shaders/bubble_field.gdshader")
## Cuánto se bambolea el tamaño de cada burbuja al volar (0 = nada).
@export_range(0.0, 0.5) var bubble_wobble: float = 0.12

@export_group("Chasquido sónico")
## Color de la onda de cada chasquido.
@export var sonic_color: Color = Color(0.86, 0.97, 1.0)
## Radio y alto del chorro de cada chasquido, en metros.
@export var sonic_burst: Vector2 = Vector2(0.45, 1.8)
## Radio de la onda de cada chasquido, en metros.
@export var sonic_ripple: float = 2.4
## Radio y alto del chorro del remate, y radio de su onda, en metros.
@export var sonic_big_burst: Vector2 = Vector2(1.7, 6.5)
@export var sonic_big_ripple: float = 7.5
## Tamaño del salpicón de cada chasquido (1 = el de un géiser).
@export var sonic_splash: float = 0.6
## Tamaño del salpicón del remate.
@export var sonic_big_splash: float = 2.2

@export_group("Géiseres")
## Alto de cada géiser, en metros.
@export var geyser_height: float = 7.5
## Tamaño del salpicón de cada géiser.
@export var geyser_splash: float = 1.0
## Color de la onda de cada géiser.
@export var geyser_color: Color = Color(1.0, 0.5, 0.36)

@export_group("Remolino")
## Radio y alto del chorro del coletazo final, en metros, y tamaño de su salpicón.
@export var slam_burst: Vector2 = Vector2(2.6, 11.0)
@export var slam_splash: float = 2.6
## Color de la onda del coletazo final.
@export var slam_color: Color = Color(1.0, 0.4, 0.42)

@export_group("Minas")
## Radio y alto del chorro de una mina que estalla, en metros.
@export var mine_burst: Vector2 = Vector2(2.4, 12.0)
## Radio de su onda, en metros, y tamaño de su salpicón.
@export var mine_ripple: float = 7.0
@export var mine_splash: float = 2.8
## Color de la onda (dorada: es del jugador).
@export var mine_color: Color = Color(1.0, 0.8, 0.3)

@export_group("Caparazón")
## Color de la onda de una grieta y de la ruptura (dorada: es del jugador).
@export var crack_color: Color = Color(1.0, 0.86, 0.4)
## Radio de la onda de una grieta, en metros.
@export var crack_ripple: float = 4.0
## Tamaño del salpicón de una grieta (1 = el de un géiser).
@export var crack_splash: float = 1.2
## Radio y alto del chorro de la ruptura, en metros, y radio de su onda.
@export var break_burst: Vector2 = Vector2(2.2, 9.0)
@export var break_ripple: float = 10.0
## Tamaño del salpicón de la ruptura.
@export var break_splash: float = 3.0

@onready var _boss: LobsterBody = get_parent() as LobsterBody


## Su campo de burbujas (un BulletField con el aspecto de bubble_shader): lo
## usan el Chasquido sónico y el Remolino.
func bubbles() -> BulletField:
	return BulletField.of(_boss, bubble_shader.resource_path, {&"wobble": bubble_wobble})


## Un chasquido de la pinza en `at` hacia `toward`; con `big`, el remate de
## las dos pinzas alrededor de ella.
func sonic(at: Vector3, _toward: Vector3, big: bool) -> void:
	var spot := _on_floor(at)
	if big:
		_burst(spot, sonic_big_burst)
		_ripple(spot, sonic_big_ripple, sonic_color)
		_splash(spot, sonic_big_splash)
		return
	_burst(spot, sonic_burst)
	_ripple(spot, sonic_ripple, sonic_color)
	_splash(spot, sonic_splash)


## El remolino del suelo: `radius` metros alrededor de `center` durante
## `seconds`, girando hacia un lado. Devuelve el efecto para cortarlo antes.
func maelstrom(center: Vector3, radius: float, seconds: float, clockwise: bool) -> Maelstrom:
	var parent := RunRoot.stage_parent(get_tree())
	if parent == null:
		parent = _boss.get_parent() if _boss != null else null
	return Maelstrom.spawn(maelstrom_scene, parent, _on_floor(center), radius, seconds, clockwise)


## El coletazo con que termina el remolino, de `radius` metros.
func whirl_slam(at: Vector3, radius: float) -> void:
	var spot := _on_floor(at)
	_burst(spot, slam_burst)
	_ripple(spot, radius, slam_color)
	_splash(spot, slam_splash)


## Un géiser que brota en `at`, de `radius` metros.
func geyser(at: Vector3, radius: float) -> void:
	var spot := _on_floor(at)
	_burst(spot, Vector2(radius * 0.6, geyser_height))
	_ripple(spot, radius, geyser_color)
	_splash(spot, geyser_splash)


## Una mina estalla en `at`.
func mine_blast(at: Vector3) -> void:
	var spot := _on_floor(at)
	_burst(spot, mine_burst)
	_ripple(spot, mine_ripple, mine_color)
	_splash(spot, mine_splash)


## Se le abre una grieta al caparazón: un destello dorado bajo ella.
func shell_crack(at: Vector3) -> void:
	var spot := _on_floor(at)
	_ripple(spot, crack_ripple, crack_color)
	_splash(spot, crack_splash)


## El caparazón se rompe del todo: queda panza arriba.
func shell_break(at: Vector3) -> void:
	var spot := _on_floor(at)
	_burst(spot, break_burst)
	_ripple(spot, break_ripple, crack_color)
	_splash(spot, break_splash)


# --- privados ---------------------------------------------------------------------

func _burst(at: Vector3, size: Vector2) -> void:
	WaterBurst.spawn(burst_scene, at, size.x, size.y)


func _ripple(at: Vector3, radius: float, color: Color) -> void:
	ImpactRipple.spawn(ripple_scene, at, radius, color)


func _splash(at: Vector3, size: float) -> void:
	SplashBurst.spawn(splash_scene, at, size)


func _on_floor(point: Vector3) -> Vector3:
	return _boss.floor_point(point) if _boss != null else point
