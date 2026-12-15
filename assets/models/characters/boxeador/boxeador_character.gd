extends Node3D

const JAB_SPEED_SCALE: float = 1.45
const HOOK_SPEED_SCALE: float = 1.35
const SLIDE_SPEED_SCALE: float = 1.55

const LOWER_BODY_KEYS: Array[String] = [
	"Hips", "UpLeg", "Leg", "Foot", "Toe"
]

@export_group("Derrape")
## Momento del clip slide en que se queda quieto mientras dura el derrape, como fracción del clip (0-1); 0.65 es sentado tras la voltereta, su pose más baja.
@export_range(0.0, 1.0) var slide_hold_ratio: float = 0.65

var _ap: AnimationPlayer = null
var _tree: AnimationTree = null
var _player: CharacterBody3D = null
var _attack_timer: float = 0.0
var _attack_dir: Vector3 = Vector3.ZERO
var _move_blend: float = 0.0
var _next_left: bool = true
var _jab_duration: float = 1.1
var _hook_duration: float = 0.85
var _is_sliding: bool = false
## Duración del clip slide en segundos; 0 si el modelo no lo trae.
var _slide_length: float = 0.0


func _ready() -> void:
	_ap = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _ap != null:
		for anim_name in ["idle", "run"]:
			if _ap.has_animation(anim_name):
				var anim := _ap.get_animation(anim_name)
				if anim != null:
					anim.loop_mode = Animation.LOOP_LINEAR
		for punch_name in ["punch_left", "punch_right", "slide"]:
			if _ap.has_animation(punch_name):
				var p_anim := _ap.get_animation(punch_name)
				if p_anim != null:
					p_anim.loop_mode = Animation.LOOP_NONE
		_setup_animation_tree()

	# Buscar al CharacterBody3D (el Player) en los nodos padres
	var p: Node = get_parent()
	while p != null:
		if p is CharacterBody3D:
			_player = p as CharacterBody3D
			break
		p = p.get_parent()


func _setup_animation_tree() -> void:
	if not (_ap.has_animation("idle") and _ap.has_animation("run")
			and _ap.has_animation("punch_left") and _ap.has_animation("punch_right")):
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

	var node_pl := AnimationNodeAnimation.new()
	node_pl.animation = &"punch_left"
	var node_pl_scale := AnimationNodeTimeScale.new()

	var node_pr := AnimationNodeAnimation.new()
	node_pr.animation = &"punch_right"
	var node_pr_scale := AnimationNodeTimeScale.new()

	var oneshot_l := _make_upper_body_oneshot(_ap.get_animation("punch_left"))
	var oneshot_r := _make_upper_body_oneshot(_ap.get_animation("punch_right"))

	blend_tree.add_node(&"idle", node_idle)
	blend_tree.add_node(&"run", node_run)
	blend_tree.add_node(&"run_scale", node_run_scale)
	blend_tree.add_node(&"loco", node_loco)
	blend_tree.add_node(&"punch_left", node_pl)
	blend_tree.add_node(&"pl_scale", node_pl_scale)
	blend_tree.add_node(&"oneshot_l", oneshot_l)
	blend_tree.add_node(&"punch_right", node_pr)
	blend_tree.add_node(&"pr_scale", node_pr_scale)
	blend_tree.add_node(&"oneshot_r", oneshot_r)

	blend_tree.connect_node(&"run_scale", 0, &"run")
	blend_tree.connect_node(&"loco", 0, &"idle")
	blend_tree.connect_node(&"loco", 1, &"run_scale")
	blend_tree.connect_node(&"pl_scale", 0, &"punch_left")
	blend_tree.connect_node(&"oneshot_l", 0, &"loco")
	blend_tree.connect_node(&"oneshot_l", 1, &"pl_scale")
	blend_tree.connect_node(&"pr_scale", 0, &"punch_right")
	blend_tree.connect_node(&"oneshot_r", 0, &"oneshot_l")
	blend_tree.connect_node(&"oneshot_r", 1, &"pr_scale")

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
		blend_tree.connect_node(&"oneshot_slide", 0, &"oneshot_r")
		blend_tree.connect_node(&"oneshot_slide", 1, &"slide_scale")
		blend_tree.connect_node(&"output", 0, &"oneshot_slide")
	else:
		blend_tree.connect_node(&"output", 0, &"oneshot_r")

	_tree = AnimationTree.new()
	_tree.name = "BoxeadorAnimTree"
	_tree.tree_root = blend_tree
	var model_root := _ap.get_parent()
	model_root.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(_ap)
	_tree.root_node = _ap.root_node
	_tree.active = true
	_tree.set("parameters/loco/blend_amount", 0.0)
	_tree.set("parameters/run_scale/scale", 0.75)

	var pl_len := _ap.get_animation("punch_left").length
	var pr_len := _ap.get_animation("punch_right").length
	_tree.set("parameters/pl_scale/scale", JAB_SPEED_SCALE)
	_tree.set("parameters/pr_scale/scale", HOOK_SPEED_SCALE)
	if _ap.has_animation("slide"):
		_tree.set("parameters/slide_scale/scale", SLIDE_SPEED_SCALE)
		_slide_length = _ap.get_animation("slide").length
	_jab_duration = (pl_len if pl_len > 0.01 else 1.6) / JAB_SPEED_SCALE
	_hook_duration = (pr_len if pr_len > 0.01 else 1.2) / HOOK_SPEED_SCALE


func _make_upper_body_oneshot(anim: Animation) -> AnimationNodeOneShot:
	var os := AnimationNodeOneShot.new()
	os.fadein_time = 0.04
	os.fadeout_time = 0.12
	os.filter_enabled = true
	if anim != null:
		for i in anim.get_track_count():
			var path := anim.track_get_path(i)
			var path_str := String(path)
			var is_lower := false
			for key in LOWER_BODY_KEYS:
				if path_str.contains(key):
					is_lower = true
					break
			if not is_lower:
				os.set_filter_path(path, true)
	return os


## Llamado por SealRig.set_slide_ratio() al empezar o terminar el dash/slide.
## Al empezar dispara el clip slide (_hold_slide_pose lo deja quieto en su pose
## más baja); al terminar le devuelve su velocidad: se levanta y vuelve a correr/idle.
func set_sliding(sliding: bool) -> void:
	if _is_sliding == sliding:
		return
	_is_sliding = sliding
	if _tree == null or not _ap.has_animation("slide"):
		return
	_tree.set("parameters/slide_scale/scale", SLIDE_SPEED_SCALE)
	if _is_sliding:
		_tree.set("parameters/oneshot_slide/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Llamado por TwinDaggers._stab() alternando Jab Cross y Hook.
## No interrumpe un golpe a mitad de ejecución para que cada animación se distinga completa.
## La mano la elige _next_left, que cambia solo cuando el golpe sale (no _is_left):
## así los golpes que se ven siempre alternan aunque se salten algunos.
func trigger_punch(world_dir: Vector3 = Vector3.ZERO, _is_left: bool = true) -> void:
	if _tree == null or _attack_timer > 0.08:
		return
	_attack_dir = Vector3(world_dir.x, 0.0, world_dir.z)
	if _next_left:
		_attack_timer = _jab_duration
		_tree.set("parameters/oneshot_l/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	else:
		_attack_timer = _hook_duration
		_tree.set("parameters/oneshot_r/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_next_left = not _next_left


## Respaldo si equipa Shortsword u otra arma que llame trigger_attack(): el mismo
## golpe alternado de trigger_punch, que ya cambia de mano cuando el golpe sale.
func trigger_attack(world_dir: Vector3 = Vector3.ZERO) -> void:
	trigger_punch(world_dir, _next_left)


func _process(delta: float) -> void:
	var is_moving := false
	var speed := 0.0

	if _attack_timer > 0.0:
		_attack_timer = maxf(_attack_timer - delta, 0.0)

	if _player != null:
		var horizontal_velocity := Vector2(_player.velocity.x, _player.velocity.z)
		speed = horizontal_velocity.length()
		is_moving = speed > 0.2

		# Respetar la dirección de movimiento al correr; girar suave al objetivo si está quieto.
		if is_moving:
			var local_vel := _player.global_transform.basis.inverse() * _player.velocity
			var target_rot := atan2(-local_vel.x, -local_vel.z)
			rotation.y = lerp_angle(rotation.y, target_rot, 11.0 * delta)
		elif _attack_timer > 0.0 and _attack_dir.length_squared() > 0.0001:
			var local_dir := _player.global_transform.basis.inverse() * _attack_dir
			var target_rot := atan2(-local_dir.x, -local_dir.z)
			rotation.y = lerp_angle(rotation.y, target_rot, 10.0 * delta)

	if _tree != null:
		var target_blend := 1.0 if is_moving else 0.0
		_move_blend = move_toward(_move_blend, target_blend, 9.0 * delta)
		_tree.set("parameters/loco/blend_amount", _move_blend)
		if is_moving:
			# Trote pesado y robusto de boxeador peso pesado
			_tree.set("parameters/run_scale/scale", clampf(speed / 12.0, 0.45, 0.72))
	if _is_sliding and _slide_length > 0.0:
		_hold_slide_pose(delta)


## Mientras dura el derrape la cápsula sigue agachada: el clip slide avanza hasta
## slide_hold_ratio y queda quieto ahí (escala de tiempo 0). El último paso usa
## la escala justa para caer en ese cuadro con cualquier framerate.
func _hold_slide_pose(delta: float) -> void:
	if delta <= 0.0:
		return
	# Sin ese parámetro (un AnimationTree sin el nodo slide) no hay nada que sostener.
	var clip_at: Variant = _tree.get("parameters/slide/current_position")
	if typeof(clip_at) != TYPE_FLOAT:
		return
	var played := float(clip_at)
	var left := _slide_length * slide_hold_ratio - played
	_tree.set("parameters/slide_scale/scale", clampf(left / delta, 0.0, SLIDE_SPEED_SCALE))
