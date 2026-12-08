extends Node
## DESPERTAR DE ELLIOT (inicio del juego). Se coloca como hijo del nivel (cuento1_escena1, nodo "DespertarElliot").
## Al entrar por primera vez: Elliot está tendido en el suelo del pueblo, despierta y se levanta ("wake_up"), mira a su
## alrededor ("look_around") mientras la cámara recorre a los aldeanos y el lugar, y recién entonces empieza el juego.
## Todo se edita en el Inspector; las animaciones están en el SpriteFrames de Elliot (panel SpriteFrames, FPS y bucle ahí).
## Se puede saltar con Interactuar o Pausa. Se ve una sola vez por partida.

@export var enabled: bool = true
## Personaje que despierta.
@export var player_path: NodePath = NodePath("../Elliot")
## Animación de despertar (tendido → de pie). Vacía o sin cuadros = se salta este paso.
@export var wake_animation: StringName = &"wake_up"
## Animación de mirar alrededor (se reproduce mientras la cámara recorre el lugar).
@export var look_animation: StringName = &"look_around"
## Segundos tendido en el suelo antes de empezar a despertar (con el primer cuadro quieto).
@export_range(0.0, 10.0, 0.1) var lie_still_time: float = 1.2
## Lo que la cámara muestra al mirar alrededor, en orden (aldeanos, casas...). Vacío = la cámara no se mueve.
@export var look_targets: Array[NodePath] = []
## Segundos que tarda la cámara en ir de un punto al siguiente, y segundos que se queda mirando cada uno.
@export_range(0.2, 6.0, 0.1) var pan_time: float = 1.4
@export_range(0.0, 6.0, 0.1) var hold_time: float = 1.1
## Acercamiento de la cámara (1 = el encuadre normal del juego): al despertar se ve de cerca a Elliot en el suelo;
## al mirar alrededor, un poco más abierto; al final la cámara se abre al encuadre normal y empieza el juego.
@export_range(1.0, 3.0, 0.05) var wake_zoom: float = 1.7
@export_range(1.0, 3.0, 0.05) var look_zoom: float = 1.35
## Altura (px sobre los pies) a la que apunta la cámara de cerca.
@export var focus_height: float = 110.0
## Elliot se gira hacia cada cosa que mira.
@export var face_targets: bool = true
## Lo que dice al terminar (formato "Personaje-texto"; sin guion = narrador). Vacío = no dice nada.
@export var closing_lines: Array[String] = ["Elliot-¿Dónde... estoy?"]

var _player: Node2D
var _anim: AnimatedSprite2D
var _camera: Camera2D
var _skipped: bool = false
var _running: bool = false
var _paused_triggers: Array = []
var _session_key: String = ""


func _ready() -> void:
	# GameSession.enabled = false solo en las pruebas automáticas: ahí no se reproduce la escena.
	if not enabled or not GameSession.enabled:
		return
	_player = get_node_or_null(player_path) as Node2D
	if _player == null or not _player.has_method("play_cutscene_animation"):
		return
	var level_path := GameSession.level_path_of(self)
	_session_key = "wake|" + GameSession.dialogue_key(level_path, String(name), String(wake_animation) + String(look_animation))
	if _session_key != "" and GameSession.dialogue_seen(_session_key):
		return
	# Solo al empezar la escena desde su inicio (no al volver desde el tramo siguiente ni en otros tramos).
	var part: int = GameSession.part_for_scene(get_parent())
	if part > 0 and String(GameSession.PARTS[part - 1].level) == String(GameSession.PARTS[part].level):
		return
	_anim = _player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if _anim == null:
		return
	_player.set("input_locked", true)
	# Arranca ya tendido (antes del primer cuadro visible), así no se ve un instante de pie.
	if not _player.call("play_cutscene_animation", wake_animation):
		_player.call("play_cutscene_animation", look_animation)
	_anim.pause()
	_run.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if not _running or event.is_echo():
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_skipped = true


func _run() -> void:
	_running = true
	_pause_story_triggers(true)
	# El nivel termina de prepararse después de este nodo: se vuelve a dejar a Elliot tendido.
	if not _player.call("play_cutscene_animation", wake_animation):
		_player.call("play_cutscene_animation", look_animation)
	_anim.pause()
	if _session_key != "":
		GameSession.mark_dialogue_seen(_session_key)
	_make_camera()
	await _wait(lie_still_time)
	if not is_inside_tree():
		return
	# 1) Despertar y levantarse.
	if not _skipped and _player.call("play_cutscene_animation", wake_animation):
		await _wait_animation()
	# 2) Mirar alrededor mientras la cámara recorre el pueblo.
	if not _skipped:
		_player.call("play_cutscene_animation", look_animation)
		await _look_around()
	# Si se salió de la escena a mitad del despertar (mapa, menú...), no queda nada que terminar.
	if not is_inside_tree():
		return
	_release_camera()
	_player.call("end_cutscene_animation")
	_pause_story_triggers(false)
	_running = false
	# 3) Primera línea; el control vuelve al terminar.
	var entries: Array = []
	for line in closing_lines:
		if line.strip_edges() != "":
			entries.append({"text": line, "speaker": "", "portrait": null})
	if not entries.is_empty() and DialogueManager.can_start_dialogue():
		DialogueManager.show_conversation(entries)
		await DialogueManager.dialogue_finished
	if is_instance_valid(_player):
		_player.set("input_locked", false)


func _wait(seconds: float) -> void:
	var left := seconds
	# is_inside_tree: al cambiar de escena a mitad de la espera, el nodo ya no tiene árbol (get_tree() sería null).
	while left > 0.0 and not _skipped and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()


func _wait_animation() -> void:
	var clip: StringName = _anim.animation
	var frames := _anim.sprite_frames
	var length: float = 0.0
	for i in frames.get_frame_count(clip):
		length += frames.get_frame_duration(clip, i)
	length /= maxf(frames.get_animation_speed(clip), 0.01)
	await _wait(length + 0.1)


func _look_around() -> void:
	var targets: Array[Node2D] = []
	for path in look_targets:
		var node := get_node_or_null(path) as Node2D
		if node != null and node.is_visible_in_tree():
			targets.append(node)
	if targets.is_empty() or _camera == null:
		await _wait_animation()
	else:
		for target in targets:
			if _skipped or not is_inside_tree():
				break
			if face_targets:
				var to_target: float = target.global_position.x - _player.global_position.x
				if absf(to_target) > 4.0:
					_player.set("facing", Vector2.LEFT if to_target < 0.0 else Vector2.RIGHT)
					_anim.flip_h = to_target < 0.0
			var aim := _focus_point(target)
			var tween := create_tween().set_parallel(true)
			tween.tween_property(_camera, "global_position", aim, pan_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tween.tween_property(_camera, "zoom", _base_zoom * look_zoom, pan_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			await _wait(pan_time + hold_time)
			if tween.is_valid():
				tween.kill()
	# La cámara se abre al encuadre del juego.
	if not _skipped and _camera != null and is_inside_tree():
		var back := create_tween().set_parallel(true)
		back.tween_property(_camera, "global_position", _game_center, pan_time * 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		back.tween_property(_camera, "zoom", _base_zoom, pan_time * 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await _wait(pan_time * 1.3)
		if back.is_valid():
			back.kill()
	if face_targets:
		_player.set("facing", Vector2.RIGHT)
		_anim.flip_h = false


var _base_zoom: Vector2 = Vector2.ONE
var _game_center: Vector2 = Vector2.ZERO


# Cámara propia de la escena: copia zoom y límites de la del juego y arranca de cerca sobre Elliot tendido.
func _make_camera() -> void:
	var game_cam := get_viewport().get_camera_2d()
	_camera = Camera2D.new()
	_camera.name = "DespertarCamera"
	_base_zoom = game_cam.zoom if game_cam != null else Vector2.ONE
	_game_center = game_cam.get_screen_center_position() if game_cam != null else _player.global_position
	if game_cam != null:
		_camera.limit_left = game_cam.limit_left
		_camera.limit_right = game_cam.limit_right
		_camera.limit_top = game_cam.limit_top
		_camera.limit_bottom = game_cam.limit_bottom
	_camera.zoom = _base_zoom * wake_zoom
	get_parent().add_child(_camera)
	_camera.global_position = _focus_point(_player)
	_camera.make_current()
	_camera.reset_smoothing()


func _focus_point(node: Node2D) -> Vector2:
	var ground: Vector2 = node.call("ground_position") if node.has_method("ground_position") else node.global_position
	return ground - Vector2(0.0, focus_height)


func _release_camera() -> void:
	if _camera == null:
		return
	var own := _player.get_node_or_null("Camera2D") as Camera2D
	var party := get_tree().get_first_node_in_group("party")
	if party != null and party.get("_camera") is Camera2D:
		own = party.get("_camera")
	if own != null:
		own.make_current()
		own.reset_smoothing()
	_camera.queue_free()
	_camera = null


# Las conversaciones de la zona esperan a que Elliot termine de despertar (si no, salían encima de la escena).
func _pause_story_triggers(paused: bool) -> void:
	if paused:
		for trigger in get_tree().get_nodes_in_group("narrative_trigger"):
			if trigger.is_physics_processing():
				trigger.set_physics_process(false)
				_paused_triggers.append(trigger)
	else:
		for trigger in _paused_triggers:
			if is_instance_valid(trigger):
				trigger.set_physics_process(true)
		_paused_triggers.clear()
