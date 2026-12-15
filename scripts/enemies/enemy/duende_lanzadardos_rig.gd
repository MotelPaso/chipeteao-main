class_name DuendeLanzadardosRig
extends Node3D
## Cuerpo del Duende Lanzadardos (assets/models/enemies/duende_lanzadardos/duende_lanzadardos.tscn):
## reemplaza al Hostigador (Skirmisher) con animaciones de Mixamo (idle / run).
## El hijo AnimationEnabler (VisibleOnScreenEnabler3D) pausa la animación cuando
## el enemigo está fuera de cámara para mantener el rendimiento en hordas.

@export_group("Animación")
@export var idle_animation: StringName = &"idle"
@export var run_animation: StringName = &"run"
@export var run_speed_scale: float = 1.25
@export var desync_start: bool = true

var _ap: AnimationPlayer = null
var _body: CharacterBody3D = null
var _current_anim: StringName = &""


func _ready() -> void:
	var p: Node = get_parent()
	while p != null:
		if p is CharacterBody3D:
			_body = p as CharacterBody3D
			break
		p = p.get_parent()

	_ap = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _ap != null:
		for anim_name in [idle_animation, run_animation]:
			if _ap.has_animation(anim_name):
				var anim := _ap.get_animation(anim_name)
				if anim != null:
					anim.loop_mode = Animation.LOOP_LINEAR
		_ap.deterministic = false
		if _ap.has_animation(idle_animation):
			_play_anim(idle_animation, 1.0)
			if desync_start and _body != null:
				var anim := _ap.get_animation(idle_animation)
				if anim != null and anim.length > 0.0:
					var phase := float(get_instance_id() % 997) / 997.0
					_ap.seek(phase * anim.length, true)
			else:
				_ap.seek(0.0, true)


func _process(_delta: float) -> void:
	if _ap == null or _body == null:
		return
	var hspeed := Vector2(_body.velocity.x, _body.velocity.z).length()
	if hspeed > 0.25 and _ap.has_animation(run_animation):
		_play_anim(run_animation, clampf(hspeed / 3.2, 0.85, 1.65) * run_speed_scale)
	elif _ap.has_animation(idle_animation):
		_play_anim(idle_animation, 1.0)


func _play_anim(anim_name: StringName, speed_scale: float) -> void:
	if _current_anim != anim_name:
		_current_anim = anim_name
		_ap.play(anim_name, 0.18)
	_ap.speed_scale = speed_scale
