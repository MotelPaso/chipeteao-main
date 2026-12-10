extends RefCounted
## La acequia que baja por el medio de la escalera de una StepPyramid: nace en
## una pila al pie del pedestal del ídolo, cruza la plataforma entre dos
## bordillos, baja por la escalera en una rampa lisa (los peldaños quedan a
## los lados), cae al final por un chorro y llena una pila cuadrada al pie,
## que se mete bajo los primeros peldaños. Sus caras de agua piden el papel de
## acequia (TempleKit.ROLE_CANAL): agua en la arena verde, lava en el infierno.
## Lo crea PyramidStair con .new(); los anchos y altos son exports de la
## pirámide. Nada de esto choca.

## Metros que la superficie de la acequia queda sobre el rincón de los peldaños.
const BED_LIFT: float = 0.03
## Metros que la superficie de una pila queda bajo su borde.
const SURFACE_DROP: float = 0.1
## Metros que los bordes de las pilas bajan bajo su piso.
const RIM_SINK: float = 0.3
## Grosor del borde de la pila del pie, en metros.
const BASIN_RIM: float = 0.3
## Pila del pedestal: cuánto más ancha que los bordillos por lado, su fondo y
## el grosor y el alto de su borde, en metros.
const FONT_EXTRA: float = 0.35
const FONT_DEPTH: float = 1.4
const FONT_RIM: float = 0.25
const FONT_RIM_HEIGHT: float = 0.4
## Postes donde la rampa deja la plataforma: ancho extra hacia afuera, alto y fondo, en metros.
const NEWEL := Vector3(0.2, 1.1, 0.7)
## Postes de las esquinas de adelante de la pila del pie: lado y alto, en metros.
const BASIN_POST := Vector2(0.42, 0.75)

var _pyramid: StepPyramid
var _mesh: LowPolyMesh


## `pyramid` da las medidas y los colores; `mesh` recibe las caras. No usa
## azar: la acequia es la misma con cualquier semilla.
func _init(pyramid: StepPyramid, mesh: LowPolyMesh) -> void:
	_pyramid = pyramid
	_mesh = mesh


func build() -> void:
	var font_front := _build_font()
	_build_channel(font_front)
	for side: float in [-1.0, 1.0]:
		_build_flat_curb(side, font_front)
		_build_sloped_curb(side)
		_build_newel(side)
	_build_basin()


## Alto del rincón de los peldaños (donde la contrahuella toca la huella de
## abajo) en la Z local `z`: por esa línea va el fondo de la rampa.
func _bed_y(z: float) -> float:
	return (_pyramid.nose_z(0.0) - z) * _pyramid.stair_slope()


## Z local donde la rampa deja la plataforma.
func _ramp_top() -> float:
	return _pyramid.nose_z(_pyramid.platform_y())


## La pila al pie del pedestal, contra su cara de adelante, con una muesca en
## el borde de adelante por donde sale la acequia. Devuelve la Z de esa muesca.
func _build_font() -> float:
	var p := _pyramid
	var y := p.platform_y()
	var back := p.pedestal_size * 0.5
	var half := p.curb_reach() + FONT_EXTRA
	var front := back + FONT_DEPTH
	var tall := FONT_RIM_HEIGHT + RIM_SINK
	var middle_y := y + FONT_RIM_HEIGHT - tall * 0.5
	for side: float in [-1.0, 1.0]:
		_mesh.block(Transform3D(Basis.IDENTITY, Vector3(side * (half - FONT_RIM * 0.5), middle_y,
				(back + front) * 0.5)), Vector3(FONT_RIM, tall, FONT_DEPTH), p.carving_color)
		var reach := half - p.canal_width * 0.5
		_mesh.block(Transform3D(Basis.IDENTITY, Vector3(side * (half - reach * 0.5), middle_y,
				front - FONT_RIM * 0.5)), Vector3(reach, tall, FONT_RIM), p.carving_color)
	var inner := half - FONT_RIM
	var level := y + FONT_RIM_HEIGHT - SURFACE_DROP
	var lip := front - FONT_RIM
	_mesh.role = TempleKit.ROLE_CANAL
	_mesh.plate(Vector3(-inner, level, back), Vector3(inner, level, back),
			Vector3(inner, level, lip), Vector3(-inner, level, lip), p.joint_color,
			Vector3(0.0, level - 1.0, (back + lip) * 0.5))
	_fall(lip, level, y + BED_LIFT)
	_mesh.role = TempleKit.ROLE_PLAIN
	return lip


## La superficie de la acequia: el tramo plano de la plataforma y la rampa
## que baja hasta la pila del pie, donde cae en un chorro.
func _build_channel(start: float) -> void:
	var p := _pyramid
	var half := p.canal_width * 0.5
	var flat := p.platform_y() + BED_LIFT
	var top := _ramp_top()
	var foot := p.basin_back()
	var foot_y := _bed_y(foot) + BED_LIFT
	_mesh.role = TempleKit.ROLE_CANAL
	_mesh.plate(Vector3(-half, flat, start), Vector3(half, flat, start), Vector3(half, flat, top),
			Vector3(-half, flat, top), p.joint_color, Vector3(0.0, flat - 1.0, (start + top) * 0.5))
	_mesh.plate(Vector3(-half, flat, top), Vector3(half, flat, top), Vector3(half, foot_y, foot),
			Vector3(-half, foot_y, foot), p.joint_color, Vector3(0.0, -100.0, (top + foot) * 0.5))
	_fall(foot + 0.02, foot_y, p.basin_rim_height - SURFACE_DROP)
	_mesh.role = TempleKit.ROLE_PLAIN


## Un chorro: una cara vertical del ancho de la acequia en la Z `z`, de `high`
## a `low`, que mira a la plaza.
func _fall(z: float, high: float, low: float) -> void:
	var half := _pyramid.canal_width * 0.5
	_mesh.plate(Vector3(-half, low, z), Vector3(half, low, z), Vector3(half, high, z),
			Vector3(-half, high, z), _pyramid.joint_color, Vector3(0.0, (low + high) * 0.5, z - 1.0))


## El bordillo del lado `side` sobre la plataforma, de la pila del pedestal
## hasta donde empieza la rampa.
func _build_flat_curb(side: float, start: float) -> void:
	var p := _pyramid
	var top := _ramp_top()
	var low := p.platform_y() - 0.6
	var high := p.platform_y() + p.curb_height
	_mesh.block(Transform3D(Basis.IDENTITY, Vector3(side * (p.canal_width * 0.5 + p.curb_width * 0.5),
			(low + high) * 0.5, (start + top) * 0.5)), Vector3(p.curb_width, high - low, top - start),
			p.carving_color)


## El bordillo del lado `side` a lo largo de la rampa: una losa inclinada que
## sube `curb_height` sobre las puntas de los peldaños, con el canto de abajo
## metido en los cuerpos. Tapa los extremos de los peldaños de ese lado.
func _build_sloped_curb(side: float) -> void:
	var p := _pyramid
	var top := _ramp_top()
	var foot := p.basin_back()
	var rise := p.stair_rise() + p.curb_height
	var drop := p.tier_height + p.stair_slope() * (p.stair_lead + StepPyramid.BLOCK_EMBED) + 0.3
	var corners := PackedVector3Array()
	for x: float in [side * p.canal_width * 0.5, side * p.curb_reach()]:
		corners.append(Vector3(x, _bed_y(foot) - drop, foot))
		corners.append(Vector3(x, _bed_y(foot) + rise, foot))
		corners.append(Vector3(x, _bed_y(top) + rise, top))
		corners.append(Vector3(x, _bed_y(top) - drop, top))
	var inside := Vector3.ZERO
	for corner: Vector3 in corners:
		inside += corner / float(corners.size())
	# 0-3: la cara que da a la acequia; 4-7: la que da a los peldaños. La de abajo no se ve.
	_mesh.plate(corners[0], corners[1], corners[2], corners[3], p.stone_color, inside)
	_mesh.plate(corners[4], corners[5], corners[6], corners[7], p.stone_color, inside)
	_mesh.plate(corners[1], corners[2], corners[6], corners[5], p.carving_color, inside)
	_mesh.plate(corners[0], corners[1], corners[5], corners[4], p.carving_color, inside)
	_mesh.plate(corners[3], corners[2], corners[6], corners[7], p.carving_color, inside)


## El poste donde el bordillo deja la plataforma y empieza a bajar, con una
## tapa de oro. Tapa el escalón entre el bordillo plano y el inclinado.
func _build_newel(side: float) -> void:
	var p := _pyramid
	var width := p.curb_width + NEWEL.x
	var x := side * (p.canal_width * 0.5 + width * 0.5)
	var low := p.platform_y() - 0.2
	var at := Vector3(x, low + NEWEL.y * 0.5, _ramp_top())
	_mesh.block(Transform3D(Basis.IDENTITY, at), Vector3(width, NEWEL.y, NEWEL.z), p.stone_color)
	_mesh.role = TempleKit.ROLE_GOLD
	_mesh.block(Transform3D(Basis.IDENTITY, at + Vector3.UP * (NEWEL.y * 0.5 + 0.05)),
			Vector3(width + 0.08, 0.1, NEWEL.z + 0.08), p.gold_color)
	_mesh.role = TempleKit.ROLE_PLAIN


## La pila cuadrada del pie: dos bordes a los costados y uno adelante (atrás
## la cierran los peldaños cortados), la superficie un poco más baja que el
## borde y un poste con tapa de oro en cada esquina de adelante.
func _build_basin() -> void:
	var p := _pyramid
	var back := p.basin_back()
	var size := p.basin_size
	var half := size * 0.5
	var tall := p.basin_rim_height + RIM_SINK
	var middle_y := p.basin_rim_height - tall * 0.5
	var stone := p.carving_color.lerp(p.stone_color, 0.4)
	for side: float in [-1.0, 1.0]:
		_mesh.block(Transform3D(Basis.IDENTITY, Vector3(side * (half - BASIN_RIM * 0.5), middle_y,
				back + half)), Vector3(BASIN_RIM, tall, size), stone)
	_mesh.block(Transform3D(Basis.IDENTITY, Vector3(0.0, middle_y, back + size - BASIN_RIM * 0.5)),
			Vector3(size - BASIN_RIM * 2.0, tall, BASIN_RIM), stone)
	var inner := half - BASIN_RIM
	var lip := back + size - BASIN_RIM
	var level := p.basin_rim_height - SURFACE_DROP
	_mesh.role = TempleKit.ROLE_CANAL
	_mesh.plate(Vector3(-inner, level, back), Vector3(inner, level, back), Vector3(inner, level, lip),
			Vector3(-inner, level, lip), p.joint_color, Vector3(0.0, level - 1.0, (back + lip) * 0.5))
	_mesh.role = TempleKit.ROLE_PLAIN
	for side: float in [-1.0, 1.0]:
		var post := Vector3(side * (half - BASIN_RIM * 0.5), BASIN_POST.y * 0.5 - 0.1,
				back + size - BASIN_RIM * 0.5)
		_mesh.block(Transform3D(Basis.IDENTITY, post), Vector3(BASIN_POST.x, BASIN_POST.y,
				BASIN_POST.x), p.carving_color)
		_mesh.role = TempleKit.ROLE_GOLD
		_mesh.block(Transform3D(Basis.IDENTITY, post + Vector3.UP * (BASIN_POST.y * 0.5 + 0.04)),
				Vector3(BASIN_POST.x + 0.06, 0.08, BASIN_POST.x + 0.06), p.gold_color)
		_mesh.role = TempleKit.ROLE_PLAIN
