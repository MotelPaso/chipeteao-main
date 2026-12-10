class_name BodyBounds
extends RefCounted
## Mide el cuerpo 3D que un SealRig tiene armado, para que una cámara lo
## encuadre mida lo que mida su modelo. Lo comparten el retrato del detalle
## (CharacterPortrait), las caras de las cartas (PortraitStudio) y las fotos
## de los enemigos (EnemyStage).
## Es estático y nunca va en una escena.


## Caja que envuelve el cuerpo de `rig`, en el espacio de `pivot`. Una malla
## rígida aporta su caja; una malla con esqueleto aporta las articulaciones de
## su pose actual a las que está atada su piel (su caja propia está en la pose
## y la escala de exportación, no donde se dibuja), con `skin_padding` de
## holgura (fracción de su alto) por el grosor del cuerpo. Los huesos que no
## mueven ninguna malla visible (raíces corridas, ayudantes de efectos) no
## cuentan. Un cuerpo anterior que sigue en el árbol hasta el final del frame
## (SealRig lo libera diferido) no se cuenta. Sin mallas devuelve una caja
## vacía. EnemyStage lo usa también con el nodo Visual de un enemigo.
static func of(rig: Node3D, pivot: Node3D, skin_padding: float) -> AABB:
	var boxes: Array[AABB] = []
	# Huesos atados a una piel visible, por esqueleto.
	var bound: Dictionary[Skeleton3D, PackedInt32Array] = {}
	var to_pivot := pivot.global_transform.affine_inverse()
	for node: Node in rig.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree() or _is_leaving(mesh, rig):
			continue
		var skeleton := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
		if mesh.skin == null or skeleton == null:
			boxes.append((to_pivot * mesh.global_transform) * mesh.get_aabb())
		else:
			bound[skeleton] = _bound_bones(mesh.skin, skeleton,
					bound.get(skeleton, PackedInt32Array()))
	for skeleton: Skeleton3D in bound:
		var joints := _joint_bounds(skeleton, to_pivot * skeleton.global_transform,
				bound[skeleton])
		boxes.append(joints.grow(joints.size.y * skin_padding))
	if boxes.is_empty():
		return AABB()
	var bounds := boxes[0]
	for box: AABB in boxes:
		bounds = bounds.merge(box)
	return bounds


## Suma a `bones` los huesos de `skeleton` a los que está atada `skin`.
static func _bound_bones(skin: Skin, skeleton: Skeleton3D,
		bones: PackedInt32Array) -> PackedInt32Array:
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(i))
		if bone >= 0 and not bones.has(bone):
			bones.append(bone)
	return bones


## Caja de esas articulaciones del esqueleto en su pose actual (todas, si la
## lista viene vacía).
static func _joint_bounds(skeleton: Skeleton3D, to_pivot: Transform3D,
		bones: PackedInt32Array) -> AABB:
	if bones.is_empty():
		bones = PackedInt32Array(range(skeleton.get_bone_count()))
	var bounds := AABB()
	for i in bones.size():
		var joint := to_pivot * skeleton.get_bone_global_pose(bones[i]).origin
		bounds = AABB(joint, Vector3.ZERO) if i == 0 else bounds.expand(joint)
	return bounds


static func _is_leaving(node: Node, rig: Node) -> bool:
	var current := node
	while current != null and current != rig:
		if current.is_queued_for_deletion():
			return true
		current = current.get_parent()
	return false
