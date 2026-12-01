extends "res://scripts/characters/story_boss.gd"
## LA VIEJA DE LA CASA DE DULCES (jefa final del Cuento II). Pelea primero como vieja; al bajar su vida a
## transform_at (fracción) se detiene, reproduce la animación "transform" (el GIF de su transformación) y sigue la pelea
## como monstruo, con las animaciones de monster_frames. Todo se ajusta en el Inspector.

## Nombre que se ve sobre la barra de vida grande.
@export var boss_title: String = "LA VIEJA · Dueña de la casa de dulces"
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

var _transforming: bool = false
var _transformed: bool = false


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


func receive_combat_hit(amount: int, from_position: Vector2, finisher: bool = false) -> void:
	if _transforming:
		return
	super.receive_combat_hit(amount, from_position, finisher)


func is_transformed() -> bool:
	return _transformed


func _start_transform() -> void:
	_transforming = true
	_transformed = true
	_attack_generation += 1
	is_attacking = false
	hitbox_shape.set_deferred("disabled", true)
	knockback = Vector2.ZERO
	if _warn:
		_warn.hide()
	AudioLandscape.hush(.35, .8)
	AudioLandscape.cue(&"corruption", ground_position())
	var presentation = get_parent().get_node_or_null("ChapterPresentation")
	if presentation:
		presentation.rewrite("La vieja se quita la piel del cuento.")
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
	await get_tree().create_timer(length + 0.3, false).timeout
	if _dead or not is_inside_tree():
		return
	if not transform_lines.is_empty() and DialogueManager.can_start_dialogue():
		var entries: Array = []
		for line in transform_lines:
			entries.append({"text": line, "speaker": "", "portrait": null})
		DialogueManager.show_conversation(entries)
		await DialogueManager.dialogue_finished
	if _dead or not is_inside_tree():
		return
	speed *= monster_speed_multiplier
	attack_damage = int(round(attack_damage * monster_damage_multiplier))
	_transforming = false
	_play_animation(&"idle")
