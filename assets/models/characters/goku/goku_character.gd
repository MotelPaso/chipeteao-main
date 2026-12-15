extends Node3D

@export_group("Derrape")
## Momento del clip slide en que se queda quieto mientras dura el derrape, como fracción del clip (0-1); 0.36 es su pose más baja.
@export_range(0.0, 1.0) var slide_hold_ratio: float = 0.36

var _ap: AnimationPlayer = null
var _player: CharacterBody3D = null
var _current_anim: String = ""
var _is_sliding: bool = false
var _slide_playing: bool = false


func _ready() -> void:
	_ap = find_child("AnimationPlayer", true, false)
	if _ap:
		for anim_name in ["idle", "run"]:
			if _ap.has_animation(anim_name):
				var anim := _ap.get_animation(anim_name)
				if anim:
					anim.loop_mode = Animation.LOOP_LINEAR
		if _ap.has_animation("slide"):
			var slide_anim := _ap.get_animation("slide")
			if slide_anim:
				slide_anim.loop_mode = Animation.LOOP_NONE
		if _ap.has_animation("idle"):
			_play_anim("idle", 1.0)

	# Buscar al CharacterBody3D (el Player) en los nodos padres
	var p: Node = get_parent()
	while p != null:
		if p is CharacterBody3D:
			_player = p as CharacterBody3D
			break
		p = p.get_parent()


## Llamado por SealRig.set_slide_ratio() al empezar o terminar el derrape. Al
## empezar baja con el clip slide (_hold_slide_pose lo deja en su pose más
## baja); al terminar, _process vuelve a correr/idle.
func set_sliding(sliding: bool) -> void:
	if _is_sliding == sliding:
		return
	_is_sliding = sliding
	if _ap == null or not _ap.has_animation("slide"):
		return
	if _is_sliding:
		_slide_playing = true
		_current_anim = "slide"
		_ap.stop()
		_ap.speed_scale = 1.45
		_ap.play("slide", 0.06)
		var slide_anim := _ap.get_animation("slide")
		if slide_anim != null:
			_ap.seek(slide_anim.length * 0.12, true)
	else:
		_slide_playing = false


func _process(delta: float) -> void:
	if _ap == null:
		return

	var is_moving := false
	var speed := 0.0

	if _player != null:
		var horizontal_velocity := Vector2(_player.velocity.x, _player.velocity.z)
		speed = horizontal_velocity.length()
		is_moving = speed > 0.2

		# Girar el cuerpo hacia la dirección del movimiento (igual que Tyrone)
		if is_moving:
			var local_vel := _player.global_transform.basis.inverse() * _player.velocity
			var target_rot := atan2(-local_vel.x, -local_vel.z)
			rotation.y = lerp_angle(rotation.y, target_rot, 14.0 * delta)

	if _slide_playing:
		# Mientras dure el derrape el clip slide manda y se queda en su pose más baja.
		if _ap.is_playing() and _ap.current_animation == "slide":
			_hold_slide_pose()
			return
		_slide_playing = false

	if is_moving:
		_play_anim("run", clampf(speed / 4.5, 0.7, 1.8))
	else:
		_play_anim("idle", 1.0)


func _play_anim(anim_name: String, speed_scale: float) -> void:
	if not _ap.has_animation(anim_name):
		return
	if _current_anim != anim_name:
		_current_anim = anim_name
		_ap.play(anim_name, 0.18)
	_ap.speed_scale = speed_scale


## Mientras dura el derrape la cápsula sigue agachada: el clip slide queda quieto
## (speed_scale 0) en slide_hold_ratio hasta que set_sliding(false) lo suelta.
func _hold_slide_pose() -> void:
	var hold_time := _ap.current_animation_length * slide_hold_ratio
	if _ap.speed_scale != 0.0 and _ap.current_animation_position >= hold_time:
		_ap.seek(hold_time, true)
		_ap.speed_scale = 0.0
