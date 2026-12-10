class_name SunGrid
extends Node3D
## El tablero del Juicio solar de Mythos: una sola lámina sobre el suelo de la
## arena, partida en casillas como un damero, que no daña a nadie (a quién
## quema lo decide MythosJudgement con is_marked). warn() llena de fuego las
## casillas marcadas mientras carga el aviso y erupt() las hace estallar; las
## brasas que deja se apagan solas. Sus colores están en su shader.
## Ninguna escena usa este script: se crea con SunGrid.make().

# --- Edita aquí ---------------------------------------------------------------
## Shader del tablero.
const SHADER_PATH := "res://assets/shaders/sun_grid.gdshader"
## Metros sobre el suelo a los que va la lámina (encima de las losas).
const LIFT: float = 0.08
## Segundos que dura el destello de un estallido y los que duran sus brasas.
const FLASH_SECONDS: float = 0.45
const SCORCH_SECONDS: float = 2.6
# -------------------------------------------------------------------------------

var _material: ShaderMaterial = null
var _center: Vector3 = Vector3.ZERO
var _cell: float = 12.0
var _turn: float = 0.0
var _reach: float = 50.0
var _flash: float = 0.0
var _scorch: float = 0.0
var _leaving: bool = false


## Un tablero nuevo, apagado: quien lo pide lo cuelga donde quiera.
static func make() -> SunGrid:
	var grid := SunGrid.new()
	grid.name = "SunGrid"
	grid.top_level = true
	return grid


func _ready() -> void:
	var shader := load(SHADER_PATH) as Shader
	if shader == null:
		push_warning("SunGrid: missing shader %s" % SHADER_PATH)
		return
	_material = ShaderMaterial.new()
	_material.shader = shader
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE
	var view := MeshInstance3D.new()
	view.name = "Sheet"
	view.mesh = sheet
	view.material_override = _material
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	visible = false


func _process(delta: float) -> void:
	if _material == null:
		return
	_flash = maxf(_flash - delta / FLASH_SECONDS, 0.0)
	_scorch = maxf(_scorch - delta / SCORCH_SECONDS, 0.0)
	_material.set_shader_parameter(&"flash", _flash)
	_material.set_shader_parameter(&"scorch", _scorch)
	if _leaving and _flash <= 0.0 and _scorch <= 0.0:
		queue_free()


## Tiende el tablero: centrado en `center` (a ras de suelo), hasta `reach`
## metros, con casillas de `cell` metros de lado, girado `turn` radianes.
func lay(center: Vector3, reach: float, cell: float, turn: float) -> void:
	_center = center
	_reach = reach
	_cell = maxf(cell, 1.0)
	_turn = turn
	if _material == null:
		return
	global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(reach * 2.0, 1.0, reach * 2.0)),
			center + Vector3.UP * LIFT)
	# La lámina mide 1 x 1 y se estira: el shader recibe las medidas en metros.
	_material.set_shader_parameter(&"cell_size", _cell / (reach * 2.0))
	_material.set_shader_parameter(&"reach", 0.5)
	_material.set_shader_parameter(&"rim_width", 0.4 / (reach * 2.0))
	_material.set_shader_parameter(&"turn", turn)
	_material.set_shader_parameter(&"fill", 0.0)
	visible = true


## Marca las casillas `set_index` (0 las pares, 1 las impares) con el aviso
## cargado hasta `fill` (0-1).
func warn(set_index: int, fill: float) -> void:
	if _material == null:
		return
	_material.set_shader_parameter(&"marked", float(set_index))
	_material.set_shader_parameter(&"fill", clampf(fill, 0.0, 1.0))


## Las casillas `set_index` estallan: el aviso se apaga, queda el destello y sus brasas.
func erupt(set_index: int) -> void:
	_flash = 1.0
	_scorch = 1.0
	if _material == null:
		return
	_material.set_shader_parameter(&"burst_set", float(set_index))
	_material.set_shader_parameter(&"fill", 0.0)


## A qué grupo de casillas pertenece `point`: 0 las pares, 1 las impares.
func set_of(point: Vector3) -> int:
	var cell := _cell_of(point)
	return posmod(cell.x + cell.y, 2)


## True si `point` cae dentro del tablero, en una casilla del grupo `set_index`.
func is_marked(point: Vector3, set_index: int) -> bool:
	var offset := point - _center
	offset.y = 0.0
	return offset.length() <= _reach and set_of(point) == set_index


## Los centros (a ras de suelo) de las `count` casillas del grupo `set_index`
## más cercanas a `near`: ahí se ven las columnas de fuego del estallido.
func nearest_cells(set_index: int, near: Vector3, count: int) -> Array[Vector3]:
	var found: Array[Vector3] = []
	var home := _cell_of(near)
	for dx: int in range(-2, 3):
		for dz: int in range(-2, 3):
			var cell := home + Vector2i(dx, dz)
			if posmod(cell.x + cell.y, 2) != set_index:
				continue
			var local := (Vector2(cell) + Vector2(0.5, 0.5)) * _cell
			var world := _center + Vector3(local.x, 0.0, local.y).rotated(Vector3.UP, -_turn)
			if world.distance_to(_center) <= _reach:
				found.append(world)
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(near) < b.distance_squared_to(near))
	found.resize(mini(found.size(), count))
	return found


## Se va: lo que quede brillando termina de apagarse y se libera solo.
func dismiss() -> void:
	_leaving = true
	if _material != null:
		_material.set_shader_parameter(&"fill", 0.0)


# --- privados ---------------------------------------------------------------------

## La casilla (columna, fila) en que cae `point`: las mismas cuentas del shader.
func _cell_of(point: Vector3) -> Vector2i:
	var offset := point - _center
	var local := Vector3(offset.x, 0.0, offset.z).rotated(Vector3.UP, _turn)
	return Vector2i(floori(local.x / _cell), floori(local.z / _cell))
