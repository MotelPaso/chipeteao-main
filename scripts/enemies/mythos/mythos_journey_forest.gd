class_name MythosJourneyForest
extends Node3D
## EL ACTO DEL BOSQUE del viaje de Mythos (nodo Forest de MythosJourney.tscn):
## el rapto en el mapa de la etapa, con el cielo ya rojo del presagio y sin
## canción. MythosJourney le pasa el reloj del acto (advance) y la cámara;
## aquí van los tres planos y lo que pasa en cada uno:
##   SOMBRA   a ras de suelo junto al equipo: la sombra de un fénix enorme
##            cruza el bosque y le pasa por encima (la proyecta el sol del
##            mapa desde una silueta que no se ve: solo echa sombra)
##   COLUMNA  una grúa que sube sobre el equipo: una columna de fuego estalla
##            debajo de cada raider y lo envuelve
##   ARRIBA   desde abajo, mirando las columnas subir al cielo rojo; el fuego
##            tapa la pantalla (lo dibuja el nodo Overlay del viaje)
## Nada de aquí hace daño ni toca a nadie: las columnas son de utilería.

## Los planos, en orden.
enum Shot { SHADOW, COLUMN, RISE }

@export_group("Planos")
## Segundos del acto en que termina el plano de la sombra.
@export var shadow_until: float = 2.4
## Segundos del acto en que empieza el plano de abajo (desde ahí el fuego tapa la pantalla).
@export var rise_from: float = 4.6

@export_group("Sombra")
## Envergadura de la silueta que echa la sombra, en metros.
@export var shadow_wingspan: float = 46.0
## Metros sobre el equipo a los que vuela la silueta.
@export var shadow_altitude: float = 42.0
## Velocidad de la sombra sobre el suelo, en m/s.
@export var shadow_speed: float = 38.0
## Segundos del acto en que la sombra pasa justo sobre el equipo.
@export var shadow_cross_at: float = 1.3
## Sonido cuando la sombra pasa (fila de Sfx.SOUND_LIBRARY; vacío = ninguno).
@export var shadow_sfx: StringName = &"phoenix_dive"

@export_group("Columnas de fuego")
## Escena de cada columna (no quema ni se mueve: es de utilería).
@export var column_scene: PackedScene = preload("res://scenes/fx/FireTornado.tscn")
## Segundos del acto en que estalla la primera columna.
@export var column_at: float = 2.7
## Segundos entre una columna y la del raider siguiente.
@export var column_stagger: float = 0.12
## Radio de cada columna, en metros.
@export var column_radius: float = 2.4
## Segundos que tarda en formarse.
@export var column_form_seconds: float = 0.25
## Sonido con que estalla cada columna (fila de Sfx.SOUND_LIBRARY).
@export var column_sfx: StringName = &"fireball_blast"

@export_group("Cámara")
## Altura del ojo en el plano de la sombra, en metros sobre el suelo (por encima de las matas).
@export var shadow_eye_height: float = 2.2
## Metros detrás del equipo desde los que mira en el plano de la sombra (más, si el equipo está desparramado).
@export var shadow_eye_back: float = 7.0
## Altura de la grúa al empezar y al terminar el plano de la columna, en metros.
@export var crane_from_height: float = 3.0
@export var crane_to_height: float = 13.0
## Metros detrás del equipo de la grúa al empezar y al terminar.
@export var crane_from_back: float = 10.0
@export var crane_to_back: float = 15.0
## Altura a la que mira el plano de abajo, en metros sobre el equipo (con el equipo abajo del cuadro).
@export var rise_look_height: float = 7.0
## Metros detrás del equipo del plano de abajo (más, si el equipo está desparramado).
@export var rise_eye_back: float = 9.0
## Campo de visión de cada plano, en grados: sombra, columna y abajo.
@export var shadow_fov: float = 70.0
@export var column_fov: float = 60.0
@export var rise_fov: float = 74.0

var _party: Array[Node3D] = []
var _centroid: Vector3 = Vector3.ZERO
## Hacia adelante (de la cámara al equipo) y hacia su derecha, a ras de suelo.
var _ahead: Vector3 = Vector3.FORWARD
var _right: Vector3 = Vector3.RIGHT
## Cuánto se desparrama el equipo, en metros: la cámara se aleja con eso.
var _spread: float = 0.0
## Por dónde viene la luz del sol (de él hacia el suelo).
var _light: Vector3 = Vector3.DOWN
var _caster: MeshInstance3D = null
var _columns_left: Array[Node3D] = []
var _shadow_sounded: bool = false


## Empieza el acto con `party` (los raiders, vivos o caídos) bajo el sol `sun`
## (null: luz cenital). Mide el mapa: tiene que pasar antes de congelarlo.
func begin(party: Array[Node3D], sun: DirectionalLight3D, facing: Vector3) -> void:
	stop()
	_party = party.duplicate()
	_centroid = Vector3.ZERO
	for raider: Node3D in _party:
		_centroid += raider.global_position
	_centroid /= float(maxi(_party.size(), 1))
	_spread = 0.0
	for raider: Node3D in _party:
		_spread = maxf(_spread, Vector2(raider.global_position.x - _centroid.x,
				raider.global_position.z - _centroid.z).length())
	_ahead = Vector3(facing.x, 0.0, facing.z).normalized() if facing.length_squared() > 0.01 \
			else Vector3.FORWARD
	_right = _ahead.cross(Vector3.UP).normalized()
	_light = -sun.global_basis.z.normalized() if sun != null else Vector3.DOWN
	if _light.y > -0.2:
		_light = Vector3(_light.x, -0.2, _light.z).normalized()
	_caster = _make_caster()
	add_child(_caster)
	_columns_left = _party.duplicate()
	_shadow_sounded = false
	_place_caster(0.0)


## Un frame del acto a los `seconds` segundos: mueve la sombra, levanta las
## columnas que tocan y pone la cámara. Devuelve el plano en curso.
func advance(seconds: float, camera: Camera3D) -> Shot:
	_place_caster(seconds)
	if not _shadow_sounded and seconds >= shadow_cross_at - 0.3:
		_shadow_sounded = true
		Sfx.play(shadow_sfx)
	while not _columns_left.is_empty() \
			and seconds >= column_at + column_stagger * float(_party.size() - _columns_left.size()):
		_raise_column(_columns_left.pop_front())
	var shot := shot_at(seconds)
	match shot:
		Shot.SHADOW:
			camera.fov = shadow_fov
			camera.look_at_from_position(_shadow_eye(), _centroid + _ahead * 12.0 + Vector3.UP * 3.0)
		Shot.COLUMN:
			var u := smoothstep(shadow_until, rise_from, seconds)
			var eye := _centroid - _ahead * (lerpf(crane_from_back, crane_to_back, u) + _spread) \
					+ Vector3.UP * lerpf(crane_from_height, crane_to_height, u)
			camera.fov = column_fov
			camera.look_at_from_position(eye, _centroid + Vector3.UP * 2.0)
		_:
			var eye := _centroid - _ahead * (rise_eye_back + _spread) + Vector3.UP * 1.2
			camera.fov = rise_fov
			camera.look_at_from_position(eye, _centroid + Vector3.UP * rise_look_height)
	return shot


## El plano que toca a los `seconds` segundos del acto.
func shot_at(seconds: float) -> Shot:
	if seconds < shadow_until:
		return Shot.SHADOW
	if seconds < rise_from:
		return Shot.COLUMN
	return Shot.RISE


## A quién filma cada plano: el pecho de cada raider (lo que la vista mide).
func subjects() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for raider: Node3D in _party:
		if is_instance_valid(raider):
			points.append(raider.global_position + Vector3.UP * 1.3)
	return points


## Saca la silueta y las columnas: el acto terminó o el viaje se fue. Se puede llamar siempre.
func stop() -> void:
	if _caster != null and is_instance_valid(_caster):
		_caster.queue_free()
	_caster = null
	for child: Node in get_children():
		if child.has_method(&"dissipate"):
			child.call(&"dissipate")
		else:
			child.queue_free()
	_columns_left.clear()


# --- privados ---------------------------------------------------------------------

## La silueta va donde su sombra cae sobre la línea que cruza al equipo.
func _place_caster(seconds: float) -> void:
	if _caster == null:
		return
	var ground := _centroid + _ahead * (shadow_speed * (shadow_cross_at - seconds))
	var height := shadow_altitude + (ground.y - _centroid.y)
	_caster.global_position = ground - _light * (height / -_light.y)
	_caster.global_basis = Basis.looking_at(-_ahead, Vector3.UP)


func _shadow_eye() -> Vector3:
	return _centroid - _ahead * (shadow_eye_back + _spread) + _right * 2.5 \
			+ Vector3.UP * shadow_eye_height


func _raise_column(raider: Node3D) -> void:
	if not is_instance_valid(raider):
		return
	var node := column_scene.instantiate() if column_scene != null else null
	var column := node as FireTornado
	if column == null:
		if node != null:
			node.queue_free()
		return
	add_child(column)
	column.start(raider.global_position, column_radius, column_form_seconds, 8.0, 0.0, 0.0, false)
	Sfx.play(column_sfx)


## La silueta de un fénix con las alas abiertas, plana, que solo echa sombra.
## Mira hacia -Z: el cuerpo, dos alas en flecha con plumas en la punta y la cola.
func _make_caster() -> MeshInstance3D:
	var half := shadow_wingspan * 0.5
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
	var view := MeshInstance3D.new()
	view.name = "ShadowCaster"
	view.mesh = tool.commit()
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return view
