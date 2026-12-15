extends "res://scripts/characters/story_boss.gd"
## LA VIEJA DE LA CASA DE DULCES (jefa final del Cuento II). Pelea en DOS FASES:
##   Fase 1: la vieja (bruja-actions). Al bajar su vida a transform_at (fracción) se detiene y SE TRANSFORMA:
##           empuja al grupo hacia atrás, tiembla, se tiñe de rojo, suelta humo oscuro y la animación "transform"
##           la hace crecer cuadro a cuadro (frame_scale en bruja-monstruo-actions) hasta el tamaño del monstruo.
##   Fase 2: el monstruo (monster_frames): más grande, más rápido, pega más fuerte, embiste más seguido y su golpe
##           llega más lejos (el cuerpo y las cajas de golpe se vuelven a medir con el dibujo nuevo).
## Todo se ajusta en el Inspector.

## Nombre que se ve sobre la barra de vida grande (fase 1).
@export var boss_title: String = "LA VIEJA · Dueña de la casa de dulces"
## Nombre de la barra en la fase 2 (después de transformarse).
@export var monster_title: String = "LA BRUJA · Lo que había bajo la piel"
## Vida (fracción de la máxima) en que se transforma.
@export_range(0.05, 0.95, 0.05) var transform_at: float = 0.5
## Animaciones del monstruo (incluye "transform", que empieza con la vieja y termina con el monstruo).
@export var monster_frames: SpriteFrames = preload("res://assets/enemies/BrujaMonstruo/bruja-monstruo-actions.tres")
@export var transform_animation: StringName = &"transform"
## Lo que se dice mientras se transforma ("Personaje-texto"; sin guion = narrador). Vacío = nada.
@export var transform_lines: Array[String] = []
## Como monstruo: velocidad y daño se multiplican por esto.
@export var monster_speed_multiplier: float = 1.25
@export var monster_damage_multiplier: float = 1.3
## Como monstruo: su golpe y su embestida llegan más lejos (es más grande).
@export var monster_reach_multiplier: float = 1.4
## Como monstruo: embiste 1 de cada tantos ataques (en la fase 1 es charge_every).
@export_range(2, 8) var monster_charge_every: int = 2

@export_group("Efecto de transformación")
## Segundos que tiembla y se tiñe ANTES de que empiece la animación de transformación.
@export var tremble_time: float = 0.35
## Fuerza con que el grupo sale despedido hacia atrás al empezar (px/s). 0 = no los empuja.
@export var transform_push: float = 650.0
## Distancia (px) hasta la que empuja al grupo.
@export var transform_push_radius: float = 480.0
## Color con que late mientras se transforma.
@export var transform_tint: Color = Color(1.6, 0.45, 0.35)
## Humo oscuro que suelta mientras se transforma.
@export var transform_smoke_color: Color = Color(0.22, 0.03, 0.04, 0.85)
## Destello de pantalla al terminar (0 = sin destello).
@export_range(0.0, 1.0, 0.05) var transform_flash: float = 0.75

var _transforming: bool = false
var _transformed: bool = false
var _smoke: CPUParticles2D = null
var _tint_tween: Tween = null


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if _transforming:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	if not _transformed and health.current_health <= int(health.max_health * transform_at):
		_start_transform()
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


# Fase 1: su embestida usa la animación "dash" de la vieja (si la tiene); los golpes normales, "attack".
func _attack() -> void:
	attack_clip = &"dash" if (not _transformed and _charge_pattern) else &"attack"
	await super._attack()


func is_transformed() -> bool:
	return _transformed


func is_transforming() -> bool:
	return _transforming


func _start_transform() -> void:
	_transforming = true
	_transformed = true
	_attack_generation += 1
	is_attacking = false
	_charging = false
	knockback = Vector2.ZERO
	hitbox_shape.set_deferred("disabled", true)
	if _warn:
		_warn.hide()
	AudioLandscape.hush(.35, .8)
	AudioLandscape.cue(&"corruption", ground_position())
	var presentation = get_parent().get_node_or_null("ChapterPresentation")
	if presentation:
		presentation.rewrite("La vieja se quita la piel del cuento.")
	# 1) Onda que aparta al grupo: la transformación se ve completa, sin nadie tapándola.
	_push_party_away()
	CombatFX.death_burst(ground_position() + Vector2(0, -60), 1.6)
	_shake(10.0, 0.5)
	_start_smoke()
	# 2) La vieja tiembla y late en rojo antes de romperse.
	_start_tint_pulse(0.22)
	var tremble_end: int = Time.get_ticks_msec() + int(tremble_time * 1000.0)
	var base_x: float = visual.position.x
	while Time.get_ticks_msec() < tremble_end and is_inside_tree() and not _dead:
		visual.position.x = base_x + randf_range(-4.0, 4.0)
		_shake(2.5, 0.12)
		await get_tree().physics_frame
	if _dead or not is_inside_tree():
		return
	visual.position.x = base_x
	# 3) La animación de transformación: crece cuadro a cuadro hasta el tamaño del monstruo.
	if monster_frames != null:
		visual.sprite_frames = monster_frames
	var length: float = 1.5
	if visual.sprite_frames.has_animation(transform_animation) and visual.sprite_frames.get_frame_count(transform_animation) > 0:
		_play_animation(transform_animation)
		var frames := visual.sprite_frames
		length = 0.0
		for i in frames.get_frame_count(transform_animation):
			length += frames.get_frame_duration(transform_animation, i)
		length /= maxf(frames.get_animation_speed(transform_animation), 0.01)
	_start_tint_pulse(0.14)
	# Lo que dice se lee MIENTRAS crece (antes se esperaba al final y quedaba quieta todo el diálogo).
	if not transform_lines.is_empty() and DialogueManager.can_start_dialogue():
		var entries: Array = []
		for line in transform_lines:
			entries.append({"text": line, "speaker": "", "portrait": null})
		DialogueManager.show_conversation(entries)
	var grow_end: int = Time.get_ticks_msec() + int(length * 1000.0)
	while Time.get_ticks_msec() < grow_end and is_inside_tree() and not _dead:
		# Temblor que crece con la transformación.
		var progress: float = 1.0 - float(grow_end - Time.get_ticks_msec()) / maxf(length * 1000.0, 1.0)
		_shake(3.0 + 7.0 * progress, 0.15)
		await get_tree().create_timer(0.12, false).timeout
	if _dead or not is_inside_tree():
		return
	# 4) Rugido: destello, gran sacudida y onda.
	_stop_tint_pulse()
	_flash_screen()
	_shake(16.0, 0.7)
	CombatFX.death_burst(ground_position() + Vector2(0, -120), 2.0)
	AudioLandscape.cue(&"corruption", ground_position())
	_push_party_away()
	await get_tree().create_timer(0.25, false).timeout
	if _dead or not is_inside_tree():
		return
	_stop_smoke()
	# 5) Fase 2: el monstruo pelea con su propio tamaño.
	boss_title = monster_title
	speed *= monster_speed_multiplier
	attack_damage = int(round(attack_damage * monster_damage_multiplier))
	melee_range *= monster_reach_multiplier
	charge_range *= monster_reach_multiplier
	attack_range = melee_range
	charge_every = monster_charge_every
	_phase_two = true
	_play_animation(&"idle")
	# El cuerpo cambió de tamaño: se vuelven a medir el espacio que ocupa y sus cajas de golpe.
	_setup_combat_body()
	_transforming = false


# Aparta a Elliot y a los compañeros que estén cerca (salen despedidos hacia afuera).
func _push_party_away() -> void:
	if transform_push <= 0.0:
		return
	var center: Vector2 = ground_position()
	for group_name in ["player", "companion"]:
		for member in get_tree().get_nodes_in_group(group_name):
			if not (member is Node2D) or not ("knockback" in member):
				continue
			var feet: Vector2 = member.ground_position() if member.has_method("ground_position") else (member as Node2D).global_position
			var dx: float = feet.x - center.x
			if absf(dx) > transform_push_radius:
				continue
			var side: float = signf(dx) if dx != 0.0 else -_facing_sign
			member.set("knockback", Vector2(side * transform_push, 0.0))


func _shake(strength: float, duration: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam != null and cam.has_method("add_impact"):
		cam.call("add_impact", strength, duration)


func _start_tint_pulse(period: float) -> void:
	_stop_tint_pulse()
	_tint_tween = create_tween().set_loops()
	_tint_tween.tween_property(visual, "modulate", transform_tint, period)
	_tint_tween.tween_property(visual, "modulate", Color.WHITE, period)


func _stop_tint_pulse() -> void:
	if _tint_tween != null and _tint_tween.is_valid():
		_tint_tween.kill()
	_tint_tween = null
	visual.modulate = Color.WHITE


# Humo oscuro que sube del cuerpo mientras se transforma.
func _start_smoke() -> void:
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
		var ramp := Gradient.new()
		ramp.set_color(0, transform_smoke_color)
		ramp.set_color(1, Color(transform_smoke_color.r, transform_smoke_color.g, transform_smoke_color.b, 0.0))
		_smoke.color_ramp = ramp
		_smoke.z_index = 1
		add_child(_smoke)
	_smoke.position = Vector2(0, $CollisionShape2D.position.y - 120.0)
	_smoke.emitting = true


func _stop_smoke() -> void:
	if _smoke != null:
		_smoke.emitting = false


# Destello blanco de toda la pantalla que se apaga solo.
func _flash_screen() -> void:
	if transform_flash <= 0.0:
		return
	var layer := CanvasLayer.new()
	layer.layer = 20
	var rect := ColorRect.new()
	rect.color = Color(1.0, 0.92, 0.85, transform_flash)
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
