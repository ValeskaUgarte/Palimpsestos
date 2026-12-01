@tool
extends Area2D
## COMIDA O POCIÓN DEL ESCENARIO QUE SE USA EN EL LUGAR (pasteles sobre la mesa, frascos en la repisa...).
## Junto a ella, E (Interactuar): Elliot se la come / bebe y recupera lo que diga su objeto (vida, cansancio, miedo:
## ver StoryItems, id item_id). Si en ese momento no le hace falta, se la guarda en la mochila para después.
## Se usa una sola vez (queda guardado). El nodo está parado en la base del dibujo: ponlo sobre la mesa o en el suelo.

@export var item_id: String = "pastel_cerezas"
## Dibujo (vacío = el ícono del objeto) y su ancho en px.
@export var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()
@export var draw_width: float = 80.0:
	set(value):
		draw_width = value
		queue_redraw()
## Texto de ayuda al acercarse (vacío = "E · comer <nombre>").
@export var hint: String = ""
@export var reach: float = 110.0
## true = está sobre un mueble del fondo (pintado en la imagen): se dibuja detrás de los personajes.
@export var on_background: bool = false

var _near: bool = false
var _used: bool = false
var _tex: Texture2D


func _ready() -> void:
	_tex = texture
	if _tex == null and item_id != "":
		var path: String = StoryItems.info(item_id).get("icon", "")
		if path != "" and ResourceLoader.exists(path):
			_tex = load(path) as Texture2D
	queue_redraw()
	if Engine.is_editor_hint():
		return
	# Sobre una mesa (hijo de otro objeto): se dibuja justo encima de ella. Suelto en la escena: con los personajes.
	z_index = 0 if (get_parent() is Area2D or on_background) else 1
	if GameSession.has_flag(_key()):
		queue_free()
		return
	collision_layer = 0
	collision_mask = 2
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = reach
	shape.shape = circle
	add_child(shape)
	body_entered.connect(_on_enter)
	body_exited.connect(func(body: Node2D): if body.is_in_group("player"): _near = false)


func _key() -> String:
	return "comido|%s|%s" % [GameSession.level_path_of(self), String(name)]


func _on_enter(body: Node2D) -> void:
	if not body.is_in_group("player") or _used:
		return
	_near = true
	var presentation := get_tree().current_scene.get_node_or_null("ChapterPresentation") if get_tree().current_scene else null
	if presentation != null and presentation.has_method("rewrite"):
		var label: String = hint if hint != "" else "E · comer: %s" % StoryItems.info(item_id).get("name", item_id)
		presentation.rewrite(label)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _used or not _near:
		return
	if DialogueManager.visible or get_tree().paused:
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_consume()


func _consume() -> void:
	var player := get_tree().get_first_node_in_group("player")
	var result: Dictionary = PlayerStatus.use_item(item_id, player)
	var message: String = String(result.get("msg", ""))
	if not bool(result.get("ok", false)):
		# No le hace falta ahora: se lo guarda.
		GameSession.add_item(item_id)
		message = "%s: a la mochila, para después." % StoryItems.info(item_id).get("name", item_id)
	_used = true
	if GameSession.enabled:
		GameSession.set_flag(_key())
	AudioLandscape.cue(&"clue", global_position)
	var presentation := get_tree().current_scene.get_node_or_null("ChapterPresentation") if get_tree().current_scene else null
	if presentation != null and presentation.has_method("rewrite"):
		presentation.rewrite(message)
	var fade := create_tween().set_parallel(true)
	fade.tween_property(self, "modulate:a", 0.0, 0.35)
	fade.tween_property(self, "position:y", position.y - 20.0, 0.35)
	fade.chain().tween_callback(queue_free)


func _draw() -> void:
	var tex: Texture2D = _tex if _tex != null else texture
	if tex == null:
		return
	var ratio := float(tex.get_height()) / float(tex.get_width())
	draw_texture_rect(tex, Rect2(-draw_width * 0.5, -draw_width * ratio, draw_width, draw_width * ratio), false)
	if not Engine.is_editor_hint() and _near and not _used:
		draw_arc(Vector2(0, -draw_width * ratio * 0.5), draw_width * 0.7, 0.0, TAU, 32, Color(1.0, 0.85, 0.5, 0.5), 2.0)


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		queue_redraw()
