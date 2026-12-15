class_name WaterSheet
extends RefCounted
## La lámina de agua quieta de un tramo hondo del cañón (río o lago) para
## ReliefWaters: a qué nivel va y la malla en celdas con su tono. Los
## valores que se editan (colores, celda, espuma, hondo) están en el bloque
## «edita aquí» de relief_waters.gd.


## El nivel del agua de un tramo: apenas sobre el punto más alto de su
## fondo. El fondo se mide en el eje, salvo donde el eje se alza más de
## ISLAND_RISE sobre el medio de un canal lateral (la isla del lago): ahí
## cuenta el canal.
static func surface_level(terrain: Terrain, layout: ReliefLayout, run: Vector2) -> float:
	var level := -INF
	var s := run.x
	while s <= run.y + 0.01:
		var frame := layout.ravine_frame(s)
		var bed := terrain.height_at(frame[0].x, frame[0].y)
		var reach := layout.ravine.half_at(s) - RecipeLake.CHANNEL * 0.5
		if reach > 0.0:
			var side := Vector2(-frame[1].y, frame[1].x) * reach
			var channel := minf(terrain.height_at(frame[0].x + side.x, frame[0].y + side.y),
					terrain.height_at(frame[0].x - side.x, frame[0].y - side.y))
			if bed - channel > ReliefWaters.ISLAND_RISE:
				bed = channel
		level = maxf(level, bed)
		s += 2.0
	return level + ReliefWaters.RIVER_DEPTH


## La lámina de un tramo a `level`: celdas de unos WATER_CELL metros, en
## filas a lo largo del cañón que van de pared a pared. Cada vértice
## lleva su color y el agua lo funde entre vértices: espuma en seco y en los
## vértices con un vecino en seco (la orilla, el pie de las paredes y de la
## isla), si no de WATER_SHALLOW en las paredes a WATER_DEEP en el eje.
static func build(terrain: Terrain, layout: ReliefLayout, run: Vector2,
		level: float) -> ArrayMesh:
	var ravine := layout.ravine
	var widest := 0.0
	var s := run.x
	while s <= run.y + 0.01:
		widest = maxf(widest, ravine.half_at(s) + ReliefWaters.RIVER_MARGIN)
		s += 2.0
	var columns := maxi(2, ceili(widest * 2.0 / ReliefWaters.WATER_CELL))
	var width := columns + 1
	var vertices := PackedVector3Array()
	var dry := PackedByteArray()
	var indices := PackedInt32Array()
	var rows := 0
	s = run.x
	while s <= run.y + 0.01:
		var frame := layout.ravine_frame(s)
		var side := Vector2(-frame[1].y, frame[1].x) \
				* (ravine.half_at(s) + ReliefWaters.RIVER_MARGIN)
		for column in width:
			var at := frame[0] + side * (1.0 - 2.0 * column / columns)
			vertices.append(Vector3(at.x, level, at.y))
			dry.append(1 if level - terrain.height_at(at.x, at.y) < ReliefWaters.FOAM_DEPTH else 0)
		if rows > 0:
			var here := rows * width
			var back := here - width
			for column in columns:
				indices.append_array([back + column, back + column + 1, here + column + 1,
						back + column, here + column + 1, here + column])
		rows += 1
		s += ReliefWaters.WATER_CELL
	var colors := PackedColorArray()
	colors.resize(vertices.size())
	for row in rows:
		for column in width:
			var off_axis := absf(1.0 - 2.0 * column / columns)
			colors[row * width + column] = ReliefWaters.SHORE_FOAM \
					if _near_dry(dry, rows, width, row, column) else _tone(off_axis)
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## True si el vértice (row, column) o alguno de sus ocho vecinos queda en
## seco (menos de FOAM_DEPTH de agua).
static func _near_dry(dry: PackedByteArray, rows: int, width: int, row: int,
		column: int) -> bool:
	for dr in range(-1, 2):
		for dc in range(-1, 2):
			var r := row + dr
			var c := column + dc
			if r >= 0 and r < rows and c >= 0 and c < width and dry[r * width + c] == 1:
				return true
	return false


## El color del agua a `off_axis` del eje (0 en el eje, 1 en la pared).
static func _tone(off_axis: float) -> Color:
	return ReliefWaters.WATER_SHALLOW.lerp(ReliefWaters.WATER_DEEP,
			smoothstep(0.0, 1.0, 1.0 - off_axis))
