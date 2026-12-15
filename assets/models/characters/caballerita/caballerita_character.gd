extends Node3D

const ATTACK_DURATION: float = 0.34
const SLIDE_SPEED_SCALE: float = 1.55

const LOWER_BODY_KEYS: Array[String] = [
	"Hips", "UpLeg", "Leg", "Foot", "Toe"
]

var _ap: AnimationPlayer = null
var _tree: AnimationTree = null
var _player: CharacterBody3D = null
var _attack_timer: float = 0.0
var _attack_dir: Vector3 = Vector3.ZERO
var _move_blend: float = 0.0
var _is_sliding: bool = false


func _ready() -> void:
	_ap = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _ap != null:
		for anim_name in ["idle", "run", "walk"]:
			if _ap.has_animation(anim_name):
				var anim := _ap.get_animation(anim_name)
				if anim != null:
					anim.loop_mode = Animation.LOOP_LINEAR
		for one_shot_name in ["attack", "slide"]:
			if _ap.has_animation(one_shot_name):
				var atk := _ap.get_animation(one_shot_name)
				if atk != null:
					atk.loop_mode = Animation.LOOP_NONE
		_setup_animation_tree()

	# Buscar al CharacterBody3D (el Player) en los nodos padres
	var p: Node = get_parent()
	while p != null:
		if p is CharacterBody3D:
			_player = p as CharacterBody3D
			break
		p = p.get_parent()


func _setup_animation_tree() -> void:
	if not (_ap.has_animation("idle") and _ap.has_animation("run") and _ap.has_animation("attack")):
		if _ap.has_animation("idle"):
			_ap.play("idle")
		return

	var blend_tree := AnimationNodeBlendTree.new()

	var node_idle := AnimationNodeAnimation.new()
	node_idle.animation = &"idle"

	var node_run := AnimationNodeAnimation.new()
	node_run.animation = &"run"

	var node_run_scale := AnimationNodeTimeScale.new()
	var node_loco := AnimationNodeBlend2.new()

	var node_attack := AnimationNodeAnimation.new()
	node_attack.animation = &"attack"

	var node_attack_scale := AnimationNodeTimeScale.new()

	var node_oneshot := AnimationNodeOneShot.new()
	node_oneshot.fadein_time = 0.05
	node_oneshot.fadeout_time = 0.14
	node_oneshot.filter_enabled = true

	# Filtrar SOLO el tren superior (torso, brazos, cabeza, espada) en el OneShot
	# para que las piernas sigan corriendo o en idle sin congelarse nunca.
	var atk_anim := _ap.get_animation("attack")
	for i in atk_anim.get_track_count():
		var path := atk_anim.track_get_path(i)
		var path_str := String(path)
		var is_lower := false
		for key in LOWER_BODY_KEYS:
			if path_str.contains(key):
				is_lower = true
				break
		if not is_lower:
			node_oneshot.set_filter_path(path, true)

	blend_tree.add_node(&"idle", node_idle)
	blend_tree.add_node(&"run", node_run)
	blend_tree.add_node(&"run_scale", node_run_scale)
	blend_tree.add_node(&"loco", node_loco)
	blend_tree.add_node(&"attack", node_attack)
	blend_tree.add_node(&"attack_scale", node_attack_scale)
	blend_tree.add_node(&"attack_oneshot", node_oneshot)

	blend_tree.connect_node(&"run_scale", 0, &"run")
	blend_tree.connect_node(&"loco", 0, &"idle")
	blend_tree.connect_node(&"loco", 1, &"run_scale")
	blend_tree.connect_node(&"attack_scale", 0, &"attack")
	blend_tree.connect_node(&"attack_oneshot", 0, &"loco")
	blend_tree.connect_node(&"attack_oneshot", 1, &"attack_scale")

	if _ap.has_animation("slide"):
		var node_slide := AnimationNodeAnimation.new()
		node_slide.animation = &"slide"
		var node_slide_scale := AnimationNodeTimeScale.new()
		var oneshot_slide := AnimationNodeOneShot.new()
		oneshot_slide.fadein_time = 0.05
		oneshot_slide.fadeout_time = 0.14
		blend_tree.add_node(&"slide", node_slide)
		blend_tree.add_node(&"slide_scale", node_slide_scale)
		blend_tree.add_node(&"oneshot_slide", oneshot_slide)
		blend_tree.connect_node(&"slide_scale", 0, &"slide")
		blend_tree.connect_node(&"oneshot_slide", 0, &"attack_oneshot")
		blend_tree.connect_node(&"oneshot_slide", 1, &"slide_scale")
		blend_tree.connect_node(&"output", 0, &"oneshot_slide")
	else:
		blend_tree.connect_node(&"output", 0, &"attack_oneshot")

	_tree = AnimationTree.new()
	_tree.name = "CaballeritaAnimTree"
	_tree.tree_root = blend_tree
	var model_root := _ap.get_parent()
	model_root.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(_ap)
	_tree.root_node = _ap.root_node
	_tree.active = true
	_tree.set("parameters/loco/blend_amount", 0.0)
	_tree.set("parameters/run_scale/scale", 1.0)

	var atk_len := atk_anim.length if atk_anim.length > 0.01 else 0.65
	_tree.set("parameters/attack_scale/scale", clampf(atk_len / ATTACK_DURATION, 1.2, 3.5))
	if _ap.has_animation("slide"):
		_tree.set("parameters/slide_scale/scale", SLIDE_SPEED_SCALE)


## Llamado por SealRig.set_slide_ratio() al empezar o terminar el dash/roll.
func set_sliding(sliding: bool) -> void:
	if _is_sliding == sliding:
		return
	_is_sliding = sliding
	if _tree == null or not _ap.has_animation("slide"):
		return
	if _is_sliding:
		_tree.set("parameters/oneshot_slide/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Llamado por Shortsword._swing() cada vez que la espada corta realiza un tajo.
func trigger_attack(world_dir: Vector3 = Vector3.ZERO) -> void:
	if _tree == null:
		return
	_attack_timer = ATTACK_DURATION
	_attack_dir = Vector3(world_dir.x, 0.0, world_dir.z)
	_tree.set("parameters/attack_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _process(delta: float) -> void:
	var is_moving := false
	var speed := 0.0

	if _attack_timer > 0.0:
		_attack_timer = maxf(_attack_timer - delta, 0.0)

	if _player != null:
		var horizontal_velocity := Vector2(_player.velocity.x, _player.velocity.z)
		speed = horizontal_velocity.length()
		is_moving = speed > 0.2

		# Si el jugador está corriendo, siempre respeta la dirección de movimiento
		# para evitar giros bruscos de 180° al golpear enemigos detrás/al costado.
		# Si está quieta atacando, gira suavemente hacia el objetivo del tajo.
		if is_moving:
			var local_vel := _player.global_transform.basis.inverse() * _player.velocity
			var target_rot := atan2(-local_vel.x, -local_vel.z)
			rotation.y = lerp_angle(rotation.y, target_rot, 12.0 * delta)
		elif _attack_timer > 0.0 and _attack_dir.length_squared() > 0.0001:
			var local_dir := _player.global_transform.basis.inverse() * _attack_dir
			var target_rot := atan2(-local_dir.x, -local_dir.z)
			rotation.y = lerp_angle(rotation.y, target_rot, 10.0 * delta)

	if _tree != null:
		var target_blend := 1.0 if is_moving else 0.0
		_move_blend = move_toward(_move_blend, target_blend, 10.0 * delta)
		_tree.set("parameters/loco/blend_amount", _move_blend)
		if is_moving:
			_tree.set("parameters/run_scale/scale", clampf(speed / 4.5, 0.7, 1.8))
