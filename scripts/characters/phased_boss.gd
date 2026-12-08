extends "res://scripts/characters/story_boss.gd"
## JEFE CON VARIAS FASES Y TRANSFORMACIONES VISIBLES (Cuento III: el Rey y la Reina; sirve para cualquier jefe).
## En el Inspector, "phases" es una lista de BossPhase: la 1.ª es como empieza; cada una de las siguientes empieza
## cuando la vida baja a su health_at, con una transformación que se nota:
##   1) onda que aparta al grupo (la transformación se ve entera, sin nadie tapándola),
##   2) temblor y latido de color + humo,
##   3) cambio de animaciones (y su animación "transform", si la tiene) mientras el cuerpo crece hasta size_scale,
##   4) destello, sacudida fuerte y rugido; luego su diálogo, su nuevo nombre en la barra y su forma de pelear.

@export var phases: Array[BossPhase] = []

var boss_title: String = ""
var _phase_index: int = 0
var _transforming: bool = false
var _smoke: CPUParticles2D = null
var _tint_tween: Tween = null
var _base_self_modulate: Color = Color.WHITE


func _ready() -> void:
	super._ready()
	_base_self_modulate = visual.self_modulate
	if not phases.is_empty():
		_apply_look(phases[0])
		if phases[0].title != "":
			boss_title = phases[0].title


func current_phase() -> int:
	return _phase_index


func is_transforming() -> bool:
	return _transforming


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if _transforming:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var next: int = _phase_index + 1
	if next < phases.size() and phases[next] != null and health.current_health <= int(health.max_health * phases[next].health_at):
		_transform_to(next)
		return
	super._physics_process(delta)


func take_damage(amount: int, from_position: Vector2 = Vector2.INF) -> void:
	if _transforming:
		return
	super.take_damage(amount, from_position)


func receive_combat_hit(amount: int, from_position: Vector2, finisher: bool = false, power: float = 1.0) -> void:
	if _transforming:
		return
	super.receive_combat_hit(amount, from_position, finisher, power)


func _apply_look(phase: BossPhase) -> void:
	if phase.frames != null:
		visual.sprite_frames = phase.frames
	size_multiplier = phase.size_scale
	visual.self_modulate = _base_self_modulate * phase.tint


func _transform_to(index: int) -> void:
	var phase: BossPhase = phases[index]
	_phase_index = index
	_transforming = true
	_phase_two = true
	_attack_generation += 1
	is_attacking = false
	_charging = false
	knockback = Vector2.ZERO
	hitbox_shape.set_deferred("disabled", true)
	visual.modulate = Color.WHITE
	if _warn:
		_warn.hide()
	AudioLandscape.hush(.35, .8)
	AudioLandscape.cue(&"corruption", ground_position())
	var presentation = get_parent().get_node_or_null("ChapterPresentation")
	if presentation and phase.presentation_text != "":
		presentation.rewrite(phase.presentation_text)
	_push_party_away()
	CombatFX.death_burst(ground_position() + Vector2(0, -60), 1.6)
	_shake(10.0, 0.5)
	_start_smoke(phase.smoke_color)
	# Temblor y latido antes de romperse.
	_start_tint_pulse(phase.transform_tint, 0.22)
	_play_animation(&"idle")
	var tremble_end: int = Time.get_ticks_msec() + int(phase.tremble_time * 1000.0)
	while Time.get_ticks_msec() < tremble_end and is_inside_tree() and not _dead:
		visual.position.x += randf_range(-4.0, 4.0)
		_shake(2.5, 0.12)
		await get_tree().physics_frame
		_apply_frame_alignment()
	if _dead or not is_inside_tree():
		return
	# Cambio de forma: animaciones nuevas y crecimiento de a poco hasta el tamaño de la fase.
	var from_size: float = size_multiplier
	if phase.frames != null:
		visual.sprite_frames = phase.frames
	var length: float = phase.grow_time
	if phase.transform_animation != &"" and visual.sprite_frames.has_animation(phase.transform_animation) \
			and visual.sprite_frames.get_frame_count(phase.transform_animation) > 0:
		_play_animation(phase.transform_animation)
		var frames := visual.sprite_frames
		length = 0.0
		for i in frames.get_frame_count(phase.transform_animation):
			length += frames.get_frame_duration(phase.transform_animation, i)
		length /= maxf(frames.get_animation_speed(phase.transform_animation), 0.01)
	else:
		_play_animation(&"idle")
	_start_tint_pulse(phase.transform_tint, 0.14)
	var start: int = Time.get_ticks_msec()
	var total_ms: float = maxf(length * 1000.0, 1.0)
	while float(Time.get_ticks_msec() - start) < total_ms and is_inside_tree() and not _dead:
		var progress: float = clampf(float(Time.get_ticks_msec() - start) / total_ms, 0.0, 1.0)
		size_multiplier = lerpf(from_size, phase.size_scale, ease(progress, -2.0))
		visual.self_modulate = _base_self_modulate * Color.WHITE.lerp(phase.tint, progress)
		_apply_frame_alignment()
		_shake(3.0 + 7.0 * progress, 0.15)
		await get_tree().create_timer(0.05, false).timeout
	if _dead or not is_inside_tree():
		return
	_apply_look(phase)
	# Rugido: destello, sacudida y onda.
	_stop_tint_pulse()
	_flash_screen()
	_shake(16.0, 0.7)
	CombatFX.death_burst(ground_position() + Vector2(0, -120), 2.0)
	AudioLandscape.cue(&"corruption", ground_position())
	_push_party_away()
	_play_animation(&"idle")
	await get_tree().create_timer(0.6, false).timeout
	if _dead or not is_inside_tree():
		return
	if not phase.lines.is_empty() and DialogueManager.can_start_dialogue():
		DialogueManager.show_conversation(_entries(phase.lines))
		await DialogueManager.dialogue_finished
	if _dead or not is_inside_tree():
		return
	_stop_smoke()
	# La forma nueva pelea distinto.
	if phase.title != "":
		boss_title = phase.title
	speed *= phase.speed_multiplier
	attack_damage = int(round(attack_damage * phase.damage_multiplier))
	melee_range *= phase.reach_multiplier
	charge_range *= phase.reach_multiplier
	attack_range = melee_range
	if phase.charge_every > 0:
		charge_every = phase.charge_every
	_summon(phase)
	_play_animation(&"idle")
	_setup_combat_body()
	# El golpe que la transformación interrumpió ya no devuelve el permiso de atacar (su generación quedó vieja):
	# sin esto, la forma nueva solo caminaba y nunca volvía a golpear.
	can_attack = true
	_transforming = false


# Entradas para el diálogo ("Nombre-texto" → el retrato sale del nombre).
func _entries(lines: Array[String]) -> Array:
	var entries: Array = []
	for line in lines:
		entries.append({"text": line, "speaker": "", "portrait": null})
	return entries


func _summon(phase: BossPhase) -> void:
	if phase.summon_scenes.is_empty() or phase.summon_count <= 0:
		return
	var target: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	for i in phase.summon_count:
		var scene: PackedScene = phase.summon_scenes[i % phase.summon_scenes.size()]
		if scene == null:
			continue
		var guard := scene.instantiate() as Node2D
		var side: float = -1.0 if i % 2 == 0 else 1.0
		get_parent().add_child(guard)
		guard.global_position = global_position + Vector2(side * (320.0 + 60.0 * float(i / 2)), 0.0)
		if arena_max_x > arena_min_x:
			guard.global_position.x = clampf(guard.global_position.x, arena_min_x, arena_max_x)
		CombatFX.death_burst(guard.global_position + Vector2(0, -60), 0.9)
		if target != null and guard.has_method("engage"):
			guard.call("engage", target)


func _push_party_away() -> void:
	var center: Vector2 = ground_position()
	for group_name in ["player", "companion"]:
		for member in get_tree().get_nodes_in_group(group_name):
			if not (member is Node2D) or not ("knockback" in member):
				continue
			var feet: Vector2 = member.ground_position() if member.has_method("ground_position") else (member as Node2D).global_position
			var dx: float = feet.x - center.x
			if absf(dx) > 480.0:
				continue
			var side: float = signf(dx) if dx != 0.0 else -_facing_sign
			member.set("knockback", Vector2(side * 650.0, 0.0))


func _shake(strength: float, duration: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam != null and cam.has_method("add_impact"):
		cam.call("add_impact", strength, duration)


func _start_tint_pulse(color: Color, period: float) -> void:
	_stop_tint_pulse()
	_tint_tween = create_tween().set_loops()
	_tint_tween.tween_property(visual, "modulate", color, period)
	_tint_tween.tween_property(visual, "modulate", Color.WHITE, period)


func _stop_tint_pulse() -> void:
	if _tint_tween != null and _tint_tween.is_valid():
		_tint_tween.kill()
	_tint_tween = null
	visual.modulate = Color.WHITE


func _start_smoke(color: Color) -> void:
	if _smoke == null:
		_smoke = CPUParticles2D.new()
		_smoke.amount = 70
		_smoke.lifetime = 1.4
		_smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_smoke.emission_rect_extents = Vector2(70, 110)
		_smoke.direction = Vector2(0, -1)
		_smoke.spread = 35.0
		_smoke.gravity = Vector2(0, -60)
		_smoke.initial_velocity_min = 30.0
		_smoke.initial_velocity_max = 90.0
		_smoke.scale_amount_min = 6.0
		_smoke.scale_amount_max = 16.0
		_smoke.z_index = 1
		add_child(_smoke)
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color.r, color.g, color.b, 0.0))
	_smoke.color_ramp = ramp
	_smoke.position = Vector2(0, $CollisionShape2D.position.y - 120.0)
	_smoke.emitting = true


func _stop_smoke() -> void:
	if _smoke != null:
		_smoke.emitting = false


func _flash_screen() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	var rect := ColorRect.new()
	rect.color = Color(1.0, 0.92, 0.85, 0.75)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	get_tree().current_scene.add_child(layer)
	var tween := layer.create_tween()
	tween.tween_property(rect, "color:a", 0.0, 0.55)
	tween.tween_callback(layer.queue_free)


func _on_died() -> void:
	_stop_tint_pulse()
	_stop_smoke()
	super._on_died()
