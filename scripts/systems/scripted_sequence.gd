extends Node
## ESCENA GUIONIZADA DENTRO DEL NIVEL (prólogos, encuentros, finales): los personajes caminan, hablan y la cámara se mueve
## según una lista de pasos que se arma en el Inspector (propiedad "steps", cada paso es un SequenceStep: ver su ayuda).
## Ejemplo: cuento2_escena1, nodo "Prologo": la madre convence al padre y él se lleva a los niños al bosque.
##
## Cuándo empieza: al entrar a la escena (start_on_ready) o cuando Elliot pasa la X "start_at_x".
## Se ve una sola vez por partida; se puede saltar con Pausa o Esc (los pasos restantes se aplican al
## instante: quien tenía que irse se va, las banderas se marcan, etc.). En las pruebas automáticas se aplica al instante.

signal finished

@export var enabled: bool = true
@export var steps: Array[SequenceStep] = []
## true = empieza al cargar la escena. false = empieza cuando Elliot pasa start_at_x.
@export var start_on_ready: bool = true
@export var start_at_x: float = 0.0
## Bandera necesaria para empezar (vacío = ninguna).
@export var requires_flag: String = ""
## Bandera que se marca al terminar (vacío = ninguna).
@export var done_flag: String = ""
## Elliot no se mueve mientras dura.
@export var lock_player: bool = true
## Elliot y sus compañeros no se ven hasta el paso APARECER_GRUPO (o hasta el final). Para prólogos sin el grupo.
@export var hide_party: bool = false
## Al aparecer el grupo, Elliot se coloca en esta X (NAN = donde está en el editor).
@export var party_appear_x: float = NAN
@export var skippable: bool = true
@export var player_path: NodePath = ^"../Elliot"
## Altura (px sobre los pies) a la que apunta la cámara al enfocar a alguien.
@export var focus_height: float = 120.0

var _player: Node2D
var _camera: Camera2D
var _base_zoom: Vector2 = Vector2.ONE
var _running: bool = false
var _done: bool = false
var _skipping: bool = false
var _party_hidden: bool = false
var _paused_triggers: Array = []
var _key: String = ""


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node2D
	if not enabled:
		return
	_key = "seq|" + GameSession.dialogue_key(GameSession.level_path_of(self), String(name), str(steps.size()))
	var instant: bool = not GameSession.enabled or (GameSession.dialogue_seen(_key))
	if instant:
		_done = true
		_apply_all_instantly.call_deferred()
		return
	if hide_party and start_on_ready:
		_set_party_visible(false)
	if start_on_ready:
		_begin.call_deferred()


func _physics_process(_delta: float) -> void:
	if _done or _running or start_on_ready or not enabled or _player == null:
		return
	if requires_flag != "" and not GameSession.has_flag(requires_flag):
		return
	if _player.global_position.x >= start_at_x and DialogueManager.can_start_dialogue() and not _enemies_near():
		_begin()


## Distancia (px) a la que un enemigo vivo impide empezar (si no, golpearía a Elliot mientras está quieto).
@export var clear_radius: float = 800.0

func _enemies_near() -> bool:
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy is Node2D and get_parent().is_ancestor_of(enemy) and absf((enemy as Node2D).global_position.x - _player.global_position.x) < clear_radius:
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not _running or not skippable or event.is_echo():
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_skipping = true
		if DialogueManager.visible:
			# Cierra el texto abierto (vacía la cola y termina la conversación).
			DialogueManager.queue.clear()
			DialogueManager._next_line()


func is_running() -> bool:
	return _running


func _begin() -> void:
	if _running or _done:
		return
	if requires_flag != "" and not GameSession.has_flag(requires_flag):
		return
	_running = true
	GameSession.mark_dialogue_seen(_key)
	if lock_player and _player != null:
		_player.set("input_locked", true)
	_pause_story_triggers(true)
	for step in steps:
		if step == null:
			continue
		await _run_step(step)
		if not is_inside_tree():
			return
	_finish()


func _finish() -> void:
	if _camera != null:
		_release_camera()
	if _party_hidden:
		_show_party(0.6)
	_pause_story_triggers(false)
	if done_flag != "":
		GameSession.set_flag(done_flag)
	if lock_player and is_instance_valid(_player):
		_player.set("input_locked", false)
	_running = false
	_done = true
	finished.emit()


# Sin animación (pruebas, ya vista, o saltada): deja la escena como queda al final.
func _apply_all_instantly() -> void:
	_skipping = true
	for step in steps:
		if step != null:
			await _run_step(step)
			if not is_inside_tree():
				return
	if _party_hidden:
		_set_party_visible(true)
	if done_flag != "" and GameSession.enabled:
		GameSession.set_flag(done_flag)


func _run_step(step: SequenceStep) -> void:
	var actor := get_node_or_null(step.actor) as Node2D if not step.actor.is_empty() else null
	match step.action:
		SequenceStep.Action.DECIR:
			if _skipping or step.lines.is_empty():
				return
			var entries: Array = []
			for line in step.lines:
				if line.strip_edges() != "":
					entries.append({"text": line, "speaker": "", "portrait": null})
			while not DialogueManager.can_start_dialogue():
				if not await _next_frame():
					return
			DialogueManager.show_conversation(entries)
			await DialogueManager.dialogue_finished
		SequenceStep.Action.CAMINAR, SequenceStep.Action.CORRER:
			if actor == null:
				return
			var motion := _motion_of(actor)
			if _skipping or motion == null:
				actor.global_position.x = step.x
				return
			motion.call("walk_to", step.x, step.speed, step.action == SequenceStep.Action.CORRER)
			if step.wait_until_done:
				await _wait_arrival(motion)
		SequenceStep.Action.ESPERAR_LLEGADA:
			var walker := _motion_of(actor) if actor != null else null
			if walker != null and not _skipping:
				await _wait_arrival(walker)
		SequenceStep.Action.MIRAR:
			if actor == null:
				return
			var direction: float = step.x
			var look := get_node_or_null(step.target) as Node2D if not step.target.is_empty() else null
			if look != null:
				direction = signf(look.global_position.x - actor.global_position.x)
			var face_motion := _motion_of(actor)
			if face_motion != null:
				face_motion.call("face_towards", direction)
			elif actor.get("facing") != null:
				actor.set("facing", Vector2.LEFT if direction < 0.0 else Vector2.RIGHT)
				var sprite := actor.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
				if sprite != null:
					sprite.flip_h = direction < 0.0
		SequenceStep.Action.ESPERAR:
			await _wait(step.seconds)
		SequenceStep.Action.OCULTAR, SequenceStep.Action.MOSTRAR:
			if actor == null:
				return
			var show_it: bool = step.action == SequenceStep.Action.MOSTRAR
			if show_it:
				_bring_to_stage_edge(actor)
			if _skipping or step.seconds <= 0.0:
				actor.visible = show_it
				actor.modulate.a = 1.0
				return
			if show_it:
				actor.modulate.a = 0.0
				actor.visible = true
			var fade := create_tween()
			fade.tween_property(actor, "modulate:a", 1.0 if show_it else 0.0, step.seconds)
			await _wait(step.seconds)
			if fade.is_valid():
				fade.kill()
			actor.modulate.a = 1.0
			actor.visible = show_it
		SequenceStep.Action.CAMARA:
			if _skipping:
				return
			if _camera == null:
				_make_camera()
			var aim := Vector2(step.x, _focus_point(_player).y if _player != null else 0.0)
			var point := get_node_or_null(step.target) as Node2D if not step.target.is_empty() else null
			if point != null:
				aim = _focus_point(point)
			var pan := create_tween().set_parallel(true)
			pan.tween_property(_camera, "global_position", aim, maxf(step.seconds, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			pan.tween_property(_camera, "zoom", _base_zoom * maxf(step.zoom, 0.1), maxf(step.seconds, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			await _wait(step.seconds)
		SequenceStep.Action.CAMARA_JUEGO:
			if _camera == null:
				return
			if not _skipping and _player != null:
				var game_cam := _player.get_node_or_null("Camera2D") as Camera2D
				var back_to: Vector2 = game_cam.get_screen_center_position() if game_cam != null else _focus_point(_player)
				var back := create_tween().set_parallel(true)
				back.tween_property(_camera, "global_position", back_to, maxf(step.seconds, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				back.tween_property(_camera, "zoom", _base_zoom, maxf(step.seconds, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				await _wait(step.seconds)
			_release_camera()
		SequenceStep.Action.ANIMACION:
			if actor == null or step.clip == &"":
				return
			var sprite_node := _motion_of(actor)
			if sprite_node == null:
				sprite_node = actor.get_node_or_null("AnimatedSprite2D")
			if sprite_node is AnimatedSprite2D and (sprite_node as AnimatedSprite2D).sprite_frames.has_animation(step.clip):
				(sprite_node as AnimatedSprite2D).play(step.clip)
		SequenceStep.Action.BANDERA:
			if step.flag != "" and GameSession.enabled:
				GameSession.set_flag(step.flag)
		SequenceStep.Action.APARECER_GRUPO:
			if _party_hidden:
				if not is_nan(party_appear_x) and _player != null:
					_player.global_position.x = party_appear_x
				_show_party(0.0 if _skipping else maxf(step.seconds, 0.0))
				if not _skipping:
					await _wait(step.seconds)
		SequenceStep.Action.TITULO:
			if _skipping or step.lines.is_empty():
				return
			var presentation := get_parent().get_node_or_null("ChapterPresentation")
			if presentation != null and presentation.has_method("rewrite"):
				presentation.rewrite(step.lines[0])
		SequenceStep.Action.PELEA:
			if actor != null and actor.has_method("engage"):
				actor.call("engage", _player)
		SequenceStep.Action.TEMBLOR:
			if _skipping:
				return
			await _shake(step.seconds, step.zoom if step.zoom > 1.0 else 14.0)
		SequenceStep.Action.CAER:
			if actor == null:
				return
			_fall(actor)
		SequenceStep.Action.FUNDIDO_NEGRO:
			var veil := CanvasLayer.new()
			veil.layer = 90
			var black := ColorRect.new()
			black.color = Color(0, 0, 0, 0)
			black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			black.mouse_filter = Control.MOUSE_FILTER_IGNORE
			veil.add_child(black)
			add_child(veil)
			if _skipping or step.seconds <= 0.0:
				black.color.a = 1.0
				return
			create_tween().tween_property(black, "color:a", 1.0, step.seconds)
			await _wait(step.seconds)
			black.color.a = 1.0
		SequenceStep.Action.VIAJAR:
			if step.scene_path == "" or not GameSession.enabled:
				return
			if lock_player and is_instance_valid(_player):
				_player.set("input_locked", false)
			GameSession.current_part = GameSession.first_part_of(step.scene_path)
			ScenePages.travel(step.scene_path)


# Terremoto: sacude la cámara activa (offset al azar que se apaga al final).
func _shake(seconds: float, strength: float) -> void:
	var left := seconds
	while left > 0.0 and not _skipping:
		var cam := get_viewport().get_camera_2d()
		if cam != null:
			var power: float = strength * clampf(left / maxf(seconds, 0.01) * 1.5, 0.25, 1.0) * GamePreferences.shake
			cam.offset = Vector2(randf_range(-power, power), randf_range(-power, power))
		if not await _next_frame():
			return
		left -= get_process_delta_time()
	var cam_end := get_viewport().get_camera_2d()
	if cam_end != null:
		cam_end.offset = Vector2.ZERO


# Caída al suelo: los personajes jugables usan su animación "death" (sin morir); los demás se tumban hacia atrás.
func _fall(actor: Node2D) -> void:
	# Primero "desmayo" (el despertar al revés: se desploma), si el personaje lo tiene; si no, "death".
	for clip in [&"desmayo", &"death"]:
		if actor.has_method("play_cutscene_animation") and bool(actor.call("play_cutscene_animation", clip)):
			return
	var motion := actor.get_node_or_null("Motion")
	if motion != null and motion.has_method("play_scene_clip") and bool(motion.call("play_scene_clip", &"desmayo")):
		return
	var sprite := actor.get_node_or_null("Motion") as Node2D
	if sprite == null:
		sprite = actor
	if sprite is AnimatedSprite2D:
		(sprite as AnimatedSprite2D).set_process(false)
		(sprite as AnimatedSprite2D).pause()
	var side: float = -1.0 if (sprite is AnimatedSprite2D and (sprite as AnimatedSprite2D).flip_h) else 1.0
	var fall := create_tween().set_parallel(true)
	fall.tween_property(sprite, "rotation", -1.45 * side, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(sprite, "position:y", sprite.position.y + 60.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _motion_of(actor: Node) -> Node:
	if actor == null:
		return null
	if actor.has_method("walk_to"):
		return actor
	var motion := actor.get_node_or_null("Motion")
	return motion if motion != null and motion.has_method("walk_to") else null


func _wait_arrival(motion: Node) -> void:
	while is_instance_valid(motion) and bool(motion.call("is_walking")):
		if _skipping:
			motion.set("_guided", false)
			var npc := motion.get_parent() as Node2D
			if npc != null:
				npc.global_position.x = float(motion.get("_guided_x"))
			return
		if not await _next_frame():
			return


func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not _skipping:
		if not await _next_frame():
			return
		left -= get_process_delta_time()


# --- Grupo oculto (prólogo sin protagonistas) ---------------------------------------------------------------------
func _party_nodes() -> Array:
	var nodes: Array = []
	if _player != null:
		nodes.append(_player)
	for member in get_tree().get_nodes_in_group("companion"):
		if get_parent().is_ancestor_of(member) and not member in nodes:
			nodes.append(member)
	return nodes


func _set_party_visible(value: bool) -> void:
	_party_hidden = not value
	for member in _party_nodes():
		(member as CanvasItem).visible = value
		(member as CanvasItem).modulate.a = 1.0
		if not value:
			member.set_physics_process(false)
		else:
			member.set_physics_process(true)


func _show_party(seconds: float) -> void:
	_party_hidden = false
	for member in _party_nodes():
		var item := member as CanvasItem
		member.set_physics_process(true)
		item.visible = true
		if seconds <= 0.0:
			item.modulate.a = 1.0
			continue
		item.modulate.a = 0.0
		create_tween().tween_property(item, "modulate:a", 1.0, seconds)


# --- Cámara propia (mismo método que el despertar de Elliot) -------------------------------------------------------
func _make_camera() -> void:
	var game_cam := get_viewport().get_camera_2d()
	_camera = Camera2D.new()
	_camera.name = "SecuenciaCamera"
	_base_zoom = game_cam.zoom if game_cam != null else Vector2.ONE
	if game_cam != null:
		_camera.limit_left = game_cam.limit_left
		_camera.limit_right = game_cam.limit_right
		_camera.limit_top = game_cam.limit_top
		_camera.limit_bottom = game_cam.limit_bottom
	_camera.zoom = _base_zoom
	get_parent().add_child(_camera)
	_camera.global_position = game_cam.get_screen_center_position() if game_cam != null else Vector2.ZERO
	_camera.make_current()
	_camera.reset_smoothing()


func _focus_point(node: Node2D) -> Vector2:
	var ground: Vector2 = node.call("ground_position") if node.has_method("ground_position") else node.global_position
	return ground - Vector2(0.0, focus_height)


func _release_camera() -> void:
	if _camera == null:
		return
	var own := _player.get_node_or_null("Camera2D") as Camera2D if _player != null else null
	var party := get_tree().get_first_node_in_group("party")
	if party != null and party.get("_camera") is Camera2D:
		own = party.get("_camera")
	if own != null:
		own.make_current()
		own.reset_smoothing()
	_camera.queue_free()
	_camera = null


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


## Espera un cuadro. false si la escena se cerró (cambio de escena a mitad de la secuencia): get_tree() ya no existe.
func _next_frame() -> bool:
	if not is_inside_tree():
		return false
	await get_tree().process_frame
	return is_inside_tree()


## Un actor que espera FUERA del escenario (más allá de los límites de cámara del nivel, p. ej. x negativa) se acerca
## justo al borde de la vista antes de MOSTRAR: así el CAMINAR siguiente lo hace entrar caminando enseguida, en vez
## de aparecer de la nada en pantalla o tardar en llegar desde muy lejos.
func _bring_to_stage_edge(actor: Node) -> void:
	if not (actor is Node2D):
		return
	var level := get_parent()
	var bounds = level.get("camera_bounds") if level != null else null
	var cam := get_viewport().get_camera_2d()
	if not (bounds is Rect2) or cam == null:
		return
	var node := actor as Node2D
	var x: float = node.global_position.x
	var rect: Rect2 = bounds
	if x >= rect.position.x and x <= rect.end.x:
		return
	var half: float = get_viewport().get_visible_rect().size.x / cam.zoom.x * 0.5
	var center: float = cam.get_screen_center_position().x
	var side: float = -1.0 if x < rect.position.x else 1.0
	var edge: float = center + side * (half + 120.0)
	if side < 0.0:
		node.global_position.x = maxf(x, edge)
	else:
		node.global_position.x = minf(x, edge)
