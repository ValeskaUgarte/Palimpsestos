extends Area2D

## Área invisible que termina el capítulo (o pasa a la siguiente escena) cuando
## el jugador entra en ella. Solo hay que poner este nodo en cualquier nivel y
## asignarle "next_scene_path" en el Inspector -- no hace falta tocar código
## para agregar más escenas/capítulos más adelante.
@export var next_scene_path: String = "res://scenes/levels/chapter_end.tscn"
@export var one_shot: bool = true
@export var required_enemy: NodePath
## Conversación (nodo con story_trigger.gd) que tiene que haberse visto antes de cruzar. Vacío = sin requisito.
## Al entrar a la salida el jugador no cruza mientras haya un diálogo en pantalla ni antes de esa conversación.
@export var required_trigger: NodePath
## Punto de llegada en la escena de destino: nombre de un nodo (Marker2D) de esa escena. Elliot aparece en su X.
## Vacío = el inicio normal. Ej. al volver del pasillo a la sala, "DesdePasillo" (frente a la puerta del pasillo).
@export var arrive_at: String = ""
## Sentido en que mira / avanza el grupo al llegar: 1 = hacia la derecha, -1 = hacia la izquierda.
@export_range(-1.0, 1.0, 2.0) var arrive_facing: float = 1.0
## PUERTA: true = no se cruza caminando, sino con E (Interactuar) estando delante. Se muestra door_hint al acercarse.
@export var interact_to_enter: bool = false
@export var door_hint: String = "E · entrar"
## Escena jugable (índice en GameSession.PARTS) a la que lleva la salida. -1 = escena completa.
var next_part: int = -1
## Si no es INF, X donde aparece Elliot en el tramo de destino (volver atrás: junto a su salida derecha).
var arrive_x: float = INF
## Sentido de llegada: 1 = avanzando, -1 = volviendo atrás (los compañeros se colocan al otro lado).
var arrive_dir: float = 1.0
var _blocked_note: bool = false

var _triggered: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if not required_enemy.is_empty():
		var enemy=get_node_or_null(required_enemy)
		if enemy:enemy.health.died.connect(_on_guardian_defeated)

var _door_near: bool = false
var _quiet_until: int = 0

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		if interact_to_enter:
			_door_near = true
			var presentation := get_parent().get_node_or_null("ChapterPresentation")
			if presentation != null and presentation.has_method("rewrite") and door_hint != "":
				presentation.rewrite(door_hint)
			return
		if _ready_to_cross():
			travel()
		else:
			_waiting = true
			_waiting_body = body

var _waiting_body: Node2D = null

var _waiting: bool = false
var _boss_note: bool = false

# Cruzar caminando: nunca a mitad de un diálogo (la escena se cambiaba con el texto abierto y el grupo quedaba
# bloqueado) ni antes de la conversación requerida.
func _ready_to_cross() -> bool:
	if DialogueManager.visible:
		return false
	# En plena pelea con un jefe no se sale de la escena por los bordes (había que empezar la pelea de nuevo).
	if PlayerStatus.boss_fight_active():
		if not _boss_note:
			_boss_note = true
			var presentation := get_parent().get_node_or_null("ChapterPresentation")
			if presentation != null and presentation.has_method("rewrite"):
				presentation.rewrite("No hay salida mientras la pelea siga.")
		return false
	_boss_note = false
	if not required_trigger.is_empty():
		var trigger := get_node_or_null(required_trigger)
		if trigger != null and not bool(trigger.get("_triggered")):
			return false
	return true

func _unhandled_input(event: InputEvent) -> void:
	if not interact_to_enter or not _door_near or not monitoring:
		return
	if event.is_action_pressed("interact") and not event.is_echo() and _ready_to_cross() and not get_tree().paused:
		get_viewport().set_input_as_handled()
		travel()

func _physics_process(_delta: float) -> void:
	# Puerta: se revisa en cada cuadro si el jugador está delante (también si llegó ya parado encima o si cambió de
	# personaje frente a la puerta; antes solo contaba el instante de entrar y E no hacía nada).
	if interact_to_enter:
		var still := false
		if monitoring and visible:
			for body in get_overlapping_bodies():
				if body.is_in_group("player"):
					still = true
					break
		if still and not _door_near:
			var presentation := get_parent().get_node_or_null("ChapterPresentation")
			if presentation != null and presentation.has_method("rewrite") and door_hint != "":
				presentation.rewrite(door_hint)
		_door_near = still
		# Respaldo (celular): si otro nodo se quedó con la pulsación de Interactuar, la puerta igual la ve.
		if DialogueManager.visible or get_tree().paused:
			_quiet_until = Time.get_ticks_msec() + 400
		elif _door_near and not _triggered and Time.get_ticks_msec() >= _quiet_until and Input.is_action_just_pressed("interact") and _ready_to_cross():
			travel()
	if not _waiting:
		return
	var inside := false
	if monitoring:
		for body in get_overlapping_bodies():
			if body.is_in_group("player"):
				inside = true
				break
	# Sigue esperando mientras quien entró siga cerca de la salida (aunque la física no lo cuente dentro).
	if not inside and is_instance_valid(_waiting_body) and absf(_waiting_body.global_position.x - global_position.x) < 200.0:
		inside = true
	if not inside:
		_waiting = false
	elif _ready_to_cross():
		_waiting = false
		travel()

func travel() -> void:
	if not required_enemy.is_empty():
		var enemy := get_node_or_null(required_enemy)
		if enemy != null and enemy.health.current_health > 0:
			if not _blocked_note:
				_blocked_note=true
				var presentation := get_parent().get_node_or_null("ChapterPresentation")
				if presentation:presentation.rewrite("El guardián aún retiene esta página.")
			return
	if _triggered and one_shot:
		return
	_triggered = true
	# No retirar cuerpos/áreas mientras el motor está despachando contactos.
	_change_scene.call_deferred()

func _change_scene() -> void:
	if not ResourceLoader.exists(next_scene_path):
		_triggered = false
		push_error("No se pudo cruzar al escenario: "+next_scene_path)
		return
	# La energía del grupo pasa a la escena siguiente tal como está (no se restablece).
	GameSession.capture_party_health(get_tree().current_scene)
	# Sin tramo asignado (salidas de escenas sin tramo, como el pasillo o los cuartos): el primer tramo de la escena destino.
	GameSession.current_part = next_part if next_part >= 0 else GameSession.first_part_of(next_scene_path)
	GameSession.part_start_override = arrive_x
	GameSession.part_arrival_dir = arrive_dir
	GameSession.arrival_marker = arrive_at
	GameSession.arrival_facing = arrive_facing
	ScenePages.travel(next_scene_path)

func _on_guardian_defeated() -> void:
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			travel.call_deferred()
			break
