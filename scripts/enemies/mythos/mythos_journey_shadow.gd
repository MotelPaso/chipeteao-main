class_name MythosJourneyShadow
extends RefCounted
## LA SOMBRA Y LA SILUETA del fénix en el acto del bosque (las usa
## MythosJourneyForest): dos mallas planas con la forma de un fénix de alas
## abiertas. Una no se ve y solo echa sombra (la del sol del mapa, sobre el
## suelo); la otra es la silueta oscura que cruza el cielo delante del sol,
## siempre de frente a quien la mira desde el equipo. Dónde va cada una lo
## decide el acto en cada frame (place).

var _caster: MeshInstance3D = null
var _silhouette: MeshInstance3D = null


## Arma las dos mallas como hijas de `parent`: de `wingspan` metros de
## envergadura, y la que se ve, de color `color`.
func build(parent: Node3D, wingspan: float, color: Color) -> void:
	var mesh := _make_mesh(wingspan)
	_caster = MeshInstance3D.new()
	_caster.name = "ShadowCaster"
	_caster.mesh = mesh
	_caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	parent.add_child(_caster)
	_silhouette = MeshInstance3D.new()
	_silhouette.name = "Silhouette"
	_silhouette.mesh = mesh
	_silhouette.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.disable_fog = true
	ink.albedo_color = color
	_silhouette.material_override = ink
	parent.add_child(_silhouette)


## True si las mallas existen (entre build y forget).
func is_built() -> bool:
	return _caster != null and is_instance_valid(_caster)


## Un frame: la que echa la sombra va en `caster_at`, volando hacia `heading`;
## la que se ve va en `silhouette_at`, con su plano de cara a `viewer` y la
## cabeza hacia `across`.
func place(caster_at: Vector3, heading: Vector3, silhouette_at: Vector3, viewer: Vector3,
		across: Vector3) -> void:
	if not is_built():
		return
	_caster.global_position = caster_at
	_caster.global_basis = Basis.looking_at(heading, Vector3.UP)
	var facing := (viewer - silhouette_at).normalized()
	var head := across - facing * across.dot(facing)
	head = head.normalized() if head.length_squared() > 0.001 else across
	_silhouette.global_transform = Transform3D(Basis(head.cross(facing), facing, -head),
			silhouette_at)


## Dónde está la silueta que se ve (INF si no hay).
func silhouette_point() -> Vector3:
	return _silhouette.global_position if is_built() else Vector3.INF


## Olvida las mallas (quien las colgó ya las liberó).
func forget() -> void:
	_caster = null
	_silhouette = null


## La silueta de un fénix con las alas abiertas, plana. Mira hacia -Z: el
## cuerpo, dos alas en flecha con plumas en la punta y la cola.
func _make_mesh(wingspan: float) -> ArrayMesh:
	var half := wingspan * 0.5
	var outline := PackedVector2Array([
		Vector2(0.0, -0.36), Vector2(0.05, -0.2), Vector2(0.1, -0.05),
		Vector2(0.55, -0.16), Vector2(1.0, -0.02), Vector2(0.86, 0.04), Vector2(0.92, 0.1),
		Vector2(0.74, 0.12), Vector2(0.78, 0.2), Vector2(0.5, 0.16), Vector2(0.12, 0.12),
		Vector2(0.16, 0.5), Vector2(0.05, 0.42), Vector2(0.0, 0.56)])
	var points := PackedVector2Array()
	for point: Vector2 in outline:
		points.append(point * half)
	for index in range(outline.size() - 2, 0, -1):
		points.append(Vector2(-outline[index].x, outline[index].y) * half)
	var triangles := Geometry2D.triangulate_polygon(points)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in triangles:
		tool.add_vertex(Vector3(points[index].x, 0.0, points[index].y))
	return tool.commit()
