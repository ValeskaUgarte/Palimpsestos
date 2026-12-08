extends Node
## DESPERTAR DEL GRUPO (inicio de un cuento que sigue a otro, p. ej. el Cuento III después del terremoto del II).
## Al entrar por primera vez: la pantalla se aclara desde negro y el grupo está tendido en el suelo, como quedó al caer
## → la introducción del cuento (intro_lines) → cada uno se levanta → diálogo corto (closing_lines) → se juega.
## Cada uno se levanta con su animación wake_animation ("despertar", hecha con los GIF); si no la tiene, con "wake_up" o
## con "death" al revés; los que no tienen ninguna se enderezan. Se ve una sola vez por partida. Se puede saltar con Interactuar o Pausa. Todo se edita en el Inspector.

@export var enabled: bool = true
## Introducción del cuento, sobre la pantalla negra (formato "Personaje-texto"; sin guion = narrador).
@export var intro_lines: Array[String] = []
## Quienes están tendidos al empezar, en el orden en que se levantan.
@export var sleepers: Array[NodePath] = []
## Segundos entre que se levanta uno y el siguiente.
@export_range(0.0, 3.0, 0.1) var wake_gap: float = 0.5
## Animación con que se levantan (tendido → de pie). Su primer cuadro es como están tendidos al empezar.
@export var wake_animation: StringName = &"despertar"
## Segundos que tarda la pantalla en aclararse.
@export_range(0.1, 5.0, 0.1) var fade_time: float = 1.6
## Lo que dicen al levantarse.
@export var closing_lines: Array[String] = []
@export var player_path: NodePath = ^"../Elliot"

var _player: Node2D
var _black: ColorRect
var _layer: CanvasLayer
var _skipped: bool = false
var _running: bool = false
var _lying: Dictionary = {}


func _ready() -> void:
	# GameSession.enabled = false solo en las pruebas automáticas: ahí no se reproduce.
	if not enabled or not GameSession.enabled:
		return
	_player = get_node_or_null(player_path) as Node2D
	var key := "despertar|" + GameSession.dialogue_key(GameSession.level_path_of(self), String(name), str(intro_lines.size()))
	if GameSession.dialogue_seen(key):
		return
	var part: int = GameSession.part_for_scene(get_parent())
	if part > 0 and String(GameSession.PARTS[part - 1].level) == String(GameSession.PARTS[part].level):
		return
	GameSession.mark_dialogue_seen(key)
	if _player != null:
		_player.set("input_locked", true)
	_layer = CanvasLayer.new()
	_layer.layer = 9
	add_child(_layer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_black)
	_run.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if not _running or event.is_echo():
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_skipped = true
		if DialogueManager.visible:
			DialogueManager.queue.clear()
			DialogueManager._next_line()


func _run() -> void:
	_running = true
	# El nivel termina de prepararse después de este nodo: recién ahora se tienden.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	for path in sleepers:
		_lie_down(get_node_or_null(path) as Node2D)
	# Se aclara la pantalla: el grupo se ve tendido mientras se lee la introducción.
	if not _skipped:
		var fade := create_tween()
		fade.tween_property(_black, "color:a", 0.0, fade_time)
		await _wait(fade_time + 0.4)
		# Después de cada espera: si se salió de la escena a mitad del despertar (mapa, menú...), no queda nada que hacer.
		if not is_inside_tree():
			return
	_black.color.a = 0.0
	await _say(intro_lines)
	if not is_inside_tree():
		return
	for path in sleepers:
		var actor := get_node_or_null(path) as Node2D
		if actor == null:
			continue
		var length := _get_up(actor)
		if not _skipped:
			await _wait(maxf(wake_gap, length * 0.6))
			if not is_inside_tree():
				return
	await _wait(0.4)
	if not is_inside_tree():
		return
	for path in sleepers:
		_finish_up(get_node_or_null(path) as Node2D)
	_running = false
	_skipped = false
	await _say(closing_lines)
	if is_instance_valid(_player):
		_player.set("input_locked", false)
	if is_instance_valid(_layer):
		_layer.queue_free()


func _say(lines: Array[String]) -> void:
	var entries: Array = []
	for line in lines:
		if line.strip_edges() != "":
			entries.append({"text": line, "speaker": "", "portrait": null})
	if entries.is_empty() or _skipped:
		return
	while not DialogueManager.can_start_dialogue():
		if not is_inside_tree():
			return
		await get_tree().process_frame
	DialogueManager.show_conversation(entries)
	await DialogueManager.dialogue_finished


func _wait(seconds: float) -> void:
	var left := seconds
	# is_inside_tree: al cambiar de escena a mitad de la espera, el nodo ya no tiene árbol (get_tree() sería null).
	while left > 0.0 and not _skipped and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()


# Tendido: en el primer cuadro de wake_animation ("despertar"); si no la tienen, los jugadores en el último cuadro de
# "death" y los demás girados sobre la espalda.
func _lie_down(actor: Node2D) -> void:
	if actor == null:
		return
	if actor.has_method("play_cutscene_animation") and bool(actor.call("play_cutscene_animation", wake_animation)):
		var body := actor.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		if body != null:
			body.pause()
		_lying[actor.get_instance_id()] = "wake"
		return
	var motion := actor.get_node_or_null("Motion")
	if motion != null and motion.has_method("play_scene_clip") and bool(motion.call("play_scene_clip", wake_animation)):
		(motion as AnimatedSprite2D).pause()
		_lying[actor.get_instance_id()] = "npc_wake"
		return
	if actor.has_method("play_cutscene_animation") and bool(actor.call("play_cutscene_animation", &"death")):
		var anim := actor.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		if anim != null:
			anim.set_frame_and_progress(anim.sprite_frames.get_frame_count(&"death") - 1, 1.0)
			anim.pause()
		_lying[actor.get_instance_id()] = "player"
		return
	var sprite := actor.get_node_or_null("Motion") as Node2D
	if sprite == null:
		sprite = actor
	sprite.set_process(false)
	if sprite is AnimatedSprite2D:
		(sprite as AnimatedSprite2D).pause()
	_lying[actor.get_instance_id()] = {"sprite": sprite, "rotation": sprite.rotation, "y": sprite.position.y}
	sprite.rotation = -1.45
	sprite.position.y += 60.0


# Se levanta. Devuelve cuánto dura.
func _get_up(actor: Node2D) -> float:
	var how = _lying.get(actor.get_instance_id(), null)
	if how == null:
		return 0.0
	if how is String and how == "wake":
		var body := actor.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		body.play(wake_animation)
		return _clip_length(body, wake_animation)
	if how is String and how == "npc_wake":
		var motion := actor.get_node_or_null("Motion") as AnimatedSprite2D
		motion.play(wake_animation)
		return _clip_length(motion, wake_animation)
	if how is String:
		var anim := actor.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		if bool(actor.call("play_cutscene_animation", &"wake_up")):
			return _clip_length(anim, &"wake_up")
		if anim != null and anim.sprite_frames.has_animation(&"death"):
			anim.play_backwards(&"death")
			return _clip_length(anim, &"death")
		return 0.0
	var sprite: Node2D = how["sprite"]
	var up := create_tween().set_parallel(true)
	up.tween_property(sprite, "rotation", float(how["rotation"]), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	up.tween_property(sprite, "position:y", float(how["y"]), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return 0.6


func _finish_up(actor: Node2D) -> void:
	if actor == null:
		return
	var how = _lying.get(actor.get_instance_id(), null)
	if how is String and how == "npc_wake":
		actor.get_node("Motion").call("end_scene_clip")
		_lying.erase(actor.get_instance_id())
		return
	if how is String:
		actor.call("end_cutscene_animation")
	elif how is Dictionary:
		var sprite: Node2D = how["sprite"]
		sprite.rotation = float(how["rotation"])
		sprite.position.y = float(how["y"])
		sprite.set_process(true)
		if sprite is AnimatedSprite2D:
			(sprite as AnimatedSprite2D).play()
	_lying.erase(actor.get_instance_id())


func _clip_length(anim: AnimatedSprite2D, clip: StringName) -> float:
	if anim == null or not anim.sprite_frames.has_animation(clip):
		return 0.0
	var total := 0.0
	for i in anim.sprite_frames.get_frame_count(clip):
		total += anim.sprite_frames.get_frame_duration(clip, i)
	return total / maxf(anim.sprite_frames.get_animation_speed(clip), 0.01)
