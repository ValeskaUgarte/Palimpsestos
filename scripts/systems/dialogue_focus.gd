extends Node
## ENFOQUE DE CÁMARA EN LAS CONVERSACIONES (como en los encuentros con el Lobo y el Ranger).
## Ponlo como nodo del nivel (ej. "EnfoqueConversacion") y elige en el Inspector a quién enfoca (focus_targets).
## Mientras hay un diálogo en pantalla:
##   - cuando habla uno de esos personajes (por su nombre de nodo, su speaker_label o los speaker_names de su Motion),
##     la cámara va hacia él y se acerca (speaker_zoom);
##   - cuando habla otro (el grupo, el narrador), la cámara se abre y encuadra a los dos (wide_zoom);
##   - al cerrarse el diálogo vuelve la cámara del juego.
## No actúa si otra cámara de escena ya manda (encuentros, secuencias guionizadas, despertar de Elliot).

@export var enabled: bool = true
## Personajes que la cámara enfoca cuando hablan (NPC, enemigos...).
@export var focus_targets: Array[NodePath] = []
## Acercamiento cuando habla el personaje enfocado (1 = encuadre normal del juego).
@export_range(1.0, 2.0, 0.05) var speaker_zoom: float = 1.2
## Encuadre cuando hablan los demás (1 = normal; menos de 1 no se usa para no salir del fondo).
@export_range(1.0, 2.0, 0.05) var wide_zoom: float = 1.0
## Solo enfoca personajes que estén a esta distancia (px) del jugador.
@export var max_distance: float = 1300.0
## Altura (px sobre los pies) a la que apunta la cámara.
@export var focus_height: float = 130.0
@export_range(0.1, 3.0, 0.05) var move_time: float = 0.55

const OTHER_CAMERAS := ["EncounterCamera", "SecuenciaCamera", "DespertarCamera"]

var _camera: Camera2D
var _last_target: Node2D
var _last_key: String = "-"
var _tween: Tween
var _base_zoom: Vector2 = Vector2.ONE


func _process(_delta: float) -> void:
	if not enabled:
		return
	if not DialogueManager.visible:
		if _camera != null:
			_release()
		return
	var current := get_viewport().get_camera_2d()
	if current != null and current != _camera and String(current.name) in OTHER_CAMERAS:
		return
	var key: String = DialogueManager.current_speaker_key
	if key == _last_key and _camera != null:
		return
	_last_key = key
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var speaker := _target_for(key, player)
	if speaker == null and _last_target == null:
		return
	if _camera == null:
		_make_camera(current)
	var aim: Vector2
	var zoom_factor: float
	if speaker != null:
		_last_target = speaker
		aim = _foot(speaker)
		zoom_factor = speaker_zoom
	else:
		aim = (_foot(player) + _foot(_last_target)) * 0.5
		zoom_factor = wide_zoom
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_camera, "global_position", aim - Vector2(0.0, focus_height), move_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_camera, "zoom", _base_zoom * zoom_factor, move_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _target_for(key: String, player: Node2D) -> Node2D:
	if key == "":
		return null
	for path in focus_targets:
		var node := get_node_or_null(path) as Node2D
		if node == null or not node.is_visible_in_tree():
			continue
		if absf(node.global_position.x - player.global_position.x) > max_distance:
			continue
		var keys: Array = [DialogueManager.speaker_key(String(node.name))]
		var label: Variant = node.get("speaker_label")
		if label is String and label != "":
			keys.append(DialogueManager.speaker_key(label))
		var motion := node.get_node_or_null("Motion")
		if motion != null and motion.get("speaker_names") is Array:
			for alias in motion.get("speaker_names"):
				keys.append(DialogueManager.speaker_key(String(alias)))
		if key in keys:
			return node
	return null


func _foot(node: Node2D) -> Vector2:
	return node.call("ground_position") if node.has_method("ground_position") else node.global_position


func _make_camera(current: Camera2D) -> void:
	_camera = Camera2D.new()
	_camera.name = "ConversacionCamera"
	if current != null:
		_base_zoom = current.zoom
		_camera.zoom = current.zoom
		_camera.limit_left = current.limit_left
		_camera.limit_right = current.limit_right
		_camera.limit_top = current.limit_top
		_camera.limit_bottom = current.limit_bottom
	get_parent().add_child(_camera)
	_camera.global_position = current.get_screen_center_position() if current != null else Vector2.ZERO
	_camera.make_current()
	_camera.reset_smoothing()


func _release() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var game_cam: Camera2D = null
	var party := get_tree().get_first_node_in_group("party")
	if party != null and party.get("_camera") is Camera2D:
		game_cam = party.get("_camera")
	if game_cam == null:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			game_cam = player.get_node_or_null("Camera2D") as Camera2D
	if game_cam != null:
		game_cam.make_current()
		game_cam.reset_smoothing()
	_camera.queue_free()
	_camera = null
	_last_target = null
	_last_key = "-"
