class_name MythosCameraClearance
extends RefCounted
## La VISTA DESPEJADA de la cámara de llegada de Mythos (la usa
## MythosCinematicCamera al fijar su encuadre): de varios lados o lugares, el
## que tiene menos troncos, rocas y lomas en el pasillo que va de la cámara a
## lo que mira (MythosSightline). Mide con la física del mundo: tiene que
## correr ANTES de congelarlo, porque congelada la escenografía sale de la
## física y nada la toca.


## De los lados `angles` (grados alrededor de `away`), el que tiene menos
## estorbo entre los ojos que da `eyes_for(lado)` y `target` (a igualdad, el
## primero de la lista).
static func clearest_side(camera: Camera3D, away: Vector3, angles: Array[float],
		eyes_for: Callable, target: Vector3, width: float, mask: int) -> Vector3:
	var space := camera.get_world_3d().direct_space_state
	var terrain := Terrain.find(camera.get_tree())
	var best := away
	var best_crowd := 1000.0
	for degrees: float in angles:
		var side := away.rotated(Vector3.UP, deg_to_rad(degrees))
		var crowd := 0.0
		for eye: Vector3 in eyes_for.call(side):
			var ground := terrain.height_at(eye.x, eye.z) if terrain != null else eye.y
			crowd += MythosSightline.crowd_between(camera.get_tree(), space, eye, target,
					ground, width, mask)
		if crowd < best_crowd:
			best_crowd = crowd
			best = side
		if crowd <= 0.0:
			break
	return best


## De los lugares `steps` alrededor de `base` (metros hacia un costado y hacia
## atrás de la primera dirección de `views`), el que tiene menos estorbo en los
## pasillos que salen hacia cada dirección de `views` (a igualdad, el primero),
## sin alejarse más de `max_distance` metros de `center` en planta.
static func open_spot(camera: Camera3D, base: Vector3, views: Array[Vector3],
		max_distance: float, center: Vector3, steps: Array[Vector2], reach: float, width: float,
		mask: int, clearance: float) -> Vector3:
	var space := camera.get_world_3d().direct_space_state
	var terrain := Terrain.find(camera.get_tree())
	var sideways := Vector3.UP.cross(views[0]).normalized()
	var best := base
	var best_crowd := 1000.0
	for step: Vector2 in steps:
		var eye := base + sideways * step.x - views[0] * step.y
		if Vector2(eye.x - center.x, eye.z - center.z).length() > max_distance:
			continue
		var ground := terrain.height_at(eye.x, eye.z) if terrain != null else center.y
		eye.y = maxf(eye.y, ground + clearance)
		var crowd := 0.0
		for view: Vector3 in views:
			crowd += MythosSightline.crowd(space, eye, view, ground, reach, width, mask)
		if crowd < best_crowd:
			best_crowd = crowd
			best = eye
		if crowd <= 0.0:
			break
	return best
