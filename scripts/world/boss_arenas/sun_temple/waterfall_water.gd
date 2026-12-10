extends RefCounted
## El AGUA de la cascada del Templo del sol (ver JungleWaterfall): la cinta de
## la cortina (un arroyo sobre la roca del labio que llega al borde y cae en
## curva hasta la poza), el disco de la poza y las partículas de neblina y de
## espuma. Las mallas llevan lo que lee temple_waterfall.gdshader: UV en metros
## y en COLOR la espuma extra (r) y los bordes de la cortina (a). Los valores
## son exports de JungleWaterfall; ninguna escena usa este script.

# --- edita aquí ---------------------------------------------------------------------
## Filas del arroyo sobre la muesca y de la caída, y columnas de borde a borde.
const STREAM_ROWS: int = 4
const FALL_ROWS: int = 12
const ACROSS: int = 8
## Metros que el agua corre por encima del labio (la roca no la toca).
const FILM: float = 0.15
## Metros que la cortina se mete bajo el agua de la poza.
const PLUNGE: float = 0.3
## Ancho del arroyo y de la cortina arriba y abajo, en fracciones de fall_width.
const STREAM_WIDTH: Vector2 = Vector2(0.7, 0.85)
const FALL_WIDTH: Vector2 = Vector2(0.85, 1.15)
## Metros desde el labio, y antes de la poza, en que la cortina lleva espuma
## extra; y la espuma de base del resto.
const LIP_FROTH: float = 1.5
const BASE_FROTH: float = 3.0
const FROTH_MIN: float = 0.12
const STREAM_FROTH: float = 0.08
## Metros que tarda en aparecer el arroyo desde su comienzo.
const SPRING_FADE: float = 1.5
## Anillos de la poza (fracciones del radio) y lados de cada anillo.
const POOL_RINGS: Array[float] = [0.0, 0.3, 0.6, 0.85, 1.0]
const POOL_SIDES: int = 28
## Cuánto más ancho que la poza es su disco de agua (el borde queda bajo las rocas).
const POOL_SPILL: float = 1.04
## Neblina: vida en segundos, radio de cada bola en metros, dónde nace respecto
## de donde cae el agua, la caja en que nace (medio lado en metros; z en
## anchos de cortina), su velocidad de salida y su escala (mínima y máxima) y
## cuánto sube sola, en metros por segundo al cuadrado.
const MIST_LIFETIME: float = 4.5
const MIST_RADIUS: float = 1.0
const MIST_OFFSET: Vector3 = Vector3(1.6, 0.6, 0.0)
const MIST_BOX: Vector3 = Vector3(2.0, 0.6, 0.6)
const MIST_SPEED: Vector2 = Vector2(0.5, 1.4)
const MIST_SCALE: Vector2 = Vector2(0.9, 2.0)
const MIST_RISE: float = 0.25
## Espuma: vida en segundos, radio de cada gota en metros, la caja en que nace
## (medio lado en metros; z en anchos de cortina), su velocidad de salida y su
## escala (mínima y máxima).
const SPRAY_LIFETIME: float = 1.0
const DROP_RADIUS: float = 0.14
const SPRAY_BOX: Vector3 = Vector3(0.8, 0.05, 0.5)
const SPRAY_SPEED: Vector2 = Vector2(2.5, 5.5)
const SPRAY_SCALE: Vector2 = Vector2(0.6, 1.5)
# ------------------------------------------------------------------------------------


## La cinta de la cortina: el arroyo corre sobre la roca del labio, llega al
## borde y cae en curva (cada vez más lejos, como un chorro) hasta meterse en
## la poza; al caer se abomba hacia afuera en el centro y se ensancha un poco.
static func fall_mesh(fall: JungleWaterfall) -> ArrayMesh:
	var lip := fall.lip_point() + Vector3.UP * FILM
	var drop := maxf(lip.y - (fall.water_level() - PLUNGE), 0.5)
	var bend := fall.fall_reach / sqrt(drop)
	var spine := PackedVector3Array()
	var halves := PackedFloat32Array()
	var froth := PackedFloat32Array()
	for step in STREAM_ROWS:
		var t := float(step) / float(STREAM_ROWS)
		spine.append(lip + Vector3.LEFT * fall.stream_length * (1.0 - t))
		halves.append(fall.fall_width * 0.5 * lerpf(STREAM_WIDTH.x, STREAM_WIDTH.y, t))
		froth.append(STREAM_FROTH)
	for step in FALL_ROWS + 1:
		var t := float(step) / float(FALL_ROWS)
		# Más filas cerca del labio, donde la curva es más cerrada.
		var down := drop * t * t
		spine.append(lip + Vector3(bend * sqrt(down), -down, 0.0))
		halves.append(fall.fall_width * 0.5 * lerpf(FALL_WIDTH.x, FALL_WIDTH.y, t))
		froth.append(clampf(maxf(1.0 - down / LIP_FROTH, (down - drop + BASE_FROTH) / BASE_FROTH),
				FROTH_MIN, 1.0))
	return _ribbon(spine, halves, froth, fall.fall_bow)


## El disco de la poza al nivel del agua, un poco más ancho que la poza (el
## borde queda bajo las rocas). UV en metros desde donde cae la cortina;
## COLOR.r va de 0 en el centro a 1 en la orilla.
static func pool_mesh(fall: JungleWaterfall) -> ArrayMesh:
	var center := Vector3(fall.pool_center.x, fall.water_level(), fall.pool_center.z)
	var landing := fall.landing_point()
	var radius := fall.pool_radius * POOL_SPILL
	var points := PackedVector3Array([center])
	for ring in range(1, POOL_RINGS.size()):
		for side in POOL_SIDES:
			var angle := TAU * (float(side) + 0.5 * float(ring % 2)) / float(POOL_SIDES)
			points.append(center + Vector3(cos(angle), 0.0, sin(angle)) * radius * POOL_RINGS[ring])
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	for point: Vector3 in points:
		normals.append(Vector3.UP)
		uvs.append(Vector2(point.x - landing.x, point.z - landing.z))
		var shore := Vector2(point.x - center.x, point.z - center.z).length() \
				/ maxf(fall.pool_radius, 0.1)
		colors.append(Color(minf(shore, 1.0), 0.0, 0.0, 1.0))
	var corners := PackedInt32Array()
	for side in POOL_SIDES:
		corners.append_array(PackedInt32Array([0, 1 + side, 1 + (side + 1) % POOL_SIDES]))
	for ring in range(1, POOL_RINGS.size() - 1):
		var inner := 1 + (ring - 1) * POOL_SIDES
		var outer := inner + POOL_SIDES
		for side in POOL_SIDES:
			var next := (side + 1) % POOL_SIDES
			corners.append_array(PackedInt32Array([inner + side, outer + side, outer + next,
					inner + side, outer + next, inner + next]))
	return _mesh(points, normals, uvs, colors, corners)


## El material de una partícula: sin luz, transparente y teñido por la
## transparencia que la partícula lleva en su rampa de color.
static func particle_paint(color: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.albedo_color = color
	return paint


## La neblina al pie de la caída: bolas grandes y muy transparentes que
## aparecen, suben despacio abriéndose hacia la plaza y se desvanecen.
static func mist(fall: JungleWaterfall, paint: StandardMaterial3D) -> CPUParticles3D:
	var puffs := CPUParticles3D.new()
	puffs.name = "Mist"
	puffs.amount = maxi(fall.mist_count, 1)
	puffs.lifetime = MIST_LIFETIME
	puffs.preprocess = MIST_LIFETIME
	puffs.mesh = _sphere(MIST_RADIUS, 8, 4, paint)
	puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	puffs.emission_box_extents = Vector3(MIST_BOX.x, MIST_BOX.y, fall.fall_width * MIST_BOX.z)
	puffs.direction = Vector3(1.0, 0.35, 0.0)
	puffs.spread = 30.0
	puffs.gravity = Vector3.UP * MIST_RISE
	puffs.initial_velocity_min = MIST_SPEED.x
	puffs.initial_velocity_max = MIST_SPEED.y
	puffs.scale_amount_min = MIST_SCALE.x
	puffs.scale_amount_max = MIST_SCALE.y
	puffs.color_ramp = _fade(PackedFloat32Array([0.0, 0.3, 1.0]),
			PackedFloat32Array([0.0, 1.0, 0.0]))
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puffs.position = fall.landing_point() + MIST_OFFSET
	return puffs


## La espuma donde cae el agua: gotas que saltan a lo largo de la línea donde
## la cortina toca la poza y vuelven a caer.
static func spray(fall: JungleWaterfall, paint: StandardMaterial3D) -> CPUParticles3D:
	var drops := CPUParticles3D.new()
	drops.name = "Spray"
	drops.amount = maxi(fall.foam_count, 1)
	drops.lifetime = SPRAY_LIFETIME
	drops.preprocess = SPRAY_LIFETIME
	drops.mesh = _sphere(DROP_RADIUS, 6, 3, paint)
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drops.emission_box_extents = Vector3(SPRAY_BOX.x, SPRAY_BOX.y, fall.fall_width * SPRAY_BOX.z)
	drops.direction = Vector3(0.35, 1.0, 0.0)
	drops.spread = 35.0
	drops.gravity = Vector3(0.0, -9.8, 0.0)
	drops.initial_velocity_min = SPRAY_SPEED.x
	drops.initial_velocity_max = SPRAY_SPEED.y
	drops.scale_amount_min = SPRAY_SCALE.x
	drops.scale_amount_max = SPRAY_SCALE.y
	drops.color_ramp = _fade(PackedFloat32Array([0.0, 0.08, 0.75, 1.0]),
			PackedFloat32Array([0.4, 1.0, 1.0, 0.0]))
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.position = fall.landing_point() + Vector3.UP * 0.05
	return drops


# --- privados ---------------------------------------------------------------------

## Una cinta que sigue la línea `spine`, de medio ancho `halves[i]`, abombada
## `bow` metros hacia afuera en el centro donde cae (en el arroyo, plana).
static func _ribbon(spine: PackedVector3Array, halves: PackedFloat32Array,
		froth: PackedFloat32Array, bow: float) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var run := 0.0
	for row in spine.size():
		if row > 0:
			run += spine[row].distance_to(spine[row - 1])
		var tangent := (spine[mini(row + 1, spine.size() - 1)]
				- spine[maxi(row - 1, 0)]).normalized()
		# Hacia afuera de la cinta: arriba en el arroyo, hacia la plaza al caer.
		var out := Vector3(-tangent.y, tangent.x, 0.0)
		var falling := clampf(-tangent.y, 0.0, 1.0)
		var half := maxf(halves[row], 0.1)
		var spring := clampf(run / SPRING_FADE, 0.0, 1.0)
		for column in ACROSS + 1:
			var u := lerpf(-1.0, 1.0, float(column) / float(ACROSS))
			var bulge := bow * falling * (1.0 - u * u)
			points.append(spine[row] + Vector3.BACK * u * half + out * bulge)
			normals.append((out + Vector3.BACK * 2.0 * bow * falling * u / half).normalized())
			uvs.append(Vector2((u + 1.0) * half, run))
			colors.append(Color(froth[row], 0.0, 0.0, (1.0 - absf(u)) * spring))
	var corners := PackedInt32Array()
	var width := ACROSS + 1
	for row in spine.size() - 1:
		for column in ACROSS:
			var at := row * width + column
			corners.append_array(PackedInt32Array([at, at + 1, at + width + 1,
					at, at + width + 1, at + width]))
	return _mesh(points, normals, uvs, colors, corners)


## La malla de `points` con sus normales, UV y colores, y los triángulos
## `corners` (de a tres índices), cada uno dado vuelta si hace falta para que
## su cara de frente mire hacia sus normales.
static func _mesh(points: PackedVector3Array, normals: PackedVector3Array,
		uvs: PackedVector2Array, colors: PackedColorArray, corners: PackedInt32Array) -> ArrayMesh:
	var order := PackedInt32Array()
	for start in range(0, corners.size() - 2, 3):
		var a := corners[start]
		var b := corners[start + 1]
		var c := corners[start + 2]
		var facing := normals[a] + normals[b] + normals[c]
		# Godot dibuja de frente la cara horaria: vista de frente, cross(b - a, c - a) mira atrás.
		if (points[b] - points[a]).cross(points[c] - points[a]).dot(facing) > 0.0:
			order.append_array(PackedInt32Array([a, c, b]))
		else:
			order.append_array(PackedInt32Array([a, b, c]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Una esfera de pocas caras para una partícula (teselado explícito).
static func _sphere(radius: float, segments: int, rings: int,
		paint: StandardMaterial3D) -> SphereMesh:
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = segments
	ball.rings = rings
	ball.material = paint
	return ball


## Una rampa blanca cuya transparencia pasa por `alphas` en los momentos
## `offsets` de la vida de la partícula (0-1).
static func _fade(offsets: PackedFloat32Array, alphas: PackedFloat32Array) -> Gradient:
	var colors := PackedColorArray()
	for alpha: float in alphas:
		colors.append(Color(1.0, 1.0, 1.0, alpha))
	var ramp := Gradient.new()
	ramp.offsets = offsets
	ramp.colors = colors
	return ramp
