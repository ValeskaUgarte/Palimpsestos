@tool
extends Area2D
## OBJETO GOLPEABLE DEL ESCENARIO (pasteles, frascos, sacos, la mesa de la cocina...). Todo en el Inspector:
##   texture / draw_width → el dibujo (PNG sin fondo) y su ancho en px. El nodo está parado en la base del objeto.
##   hits_to_break        → golpes que aguanta. Cada golpe lo sacude y lo empuja un poco (push_distance).
##   drop_item / amount   → lo que suelta al romperse (id de la mochila: pan, empanada, sopa, leche, pastel_frutas,
##                          pocion, pocion_verde...). Vacío = no suelta nada.
##   break_lines          → frase al romperse (vacío = ninguna). "Personaje-texto" o narrador.
##   breakable = false    → no se rompe: solo se mueve al golpearlo (muebles pesados).
##   spill_on_hit         → lo que tiene encima (platos, copas, comida...) se cae al suelo con el primer golpe. La comida
##                          queda en el piso y se puede recoger igual.
## Una vez roto queda roto (se guarda con el progreso).

@export var texture: Texture2D:
	set(value):
		texture = value
		_refresh_sprite()
@export var draw_width: float = 120.0:
	set(value):
		draw_width = value
		_refresh_sprite()
@export var breakable: bool = true
@export var hits_to_break: int = 2
@export var push_distance: float = 18.0
@export var drop_item: String = ""
@export var amount: int = 1
@export var break_lines: Array[String] = []
## Alto de la zona que se puede golpear (px).
@export var hit_height: float = 120.0
## Al golpearlo, lo que tiene encima se cae al suelo (platos, copas, comida).
@export var spill_on_hit: bool = true

var _hits: int = 0
var _broken: bool = false
var _sprite: Sprite2D
var _hurtbox: Area2D
var _spilled: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false
	_refresh_sprite()
	if Engine.is_editor_hint():
		return
	z_index = 1
	if GameSession.has_flag(_save_key()):
		queue_free()
		return
	_hurtbox = Area2D.new()
	_hurtbox.name = "Hurtbox"
	_hurtbox.collision_layer = 16
	_hurtbox.collision_mask = 0
	_hurtbox.monitoring = false
	_hurtbox.set_script(preload("res://scenes/characters/player/hurtbox.gd"))
	_hurtbox.add_to_group("enemy_hurtbox")
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var box := RectangleShape2D.new()
	box.size = Vector2(maxf(draw_width * 0.8, 60.0), hit_height)
	shape.shape = box
	shape.position = Vector2(0, -hit_height * 0.5)
	_hurtbox.add_child(shape)
	add_child(_hurtbox)


# El dibujo es un hijo "Motion" (así el nivel lo ordena por profundidad como a los personajes).
func _refresh_sprite() -> void:
	if not is_inside_tree():
		return
	_sprite = get_node_or_null("Motion") as Sprite2D
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "Motion"
		add_child(_sprite)
		if Engine.is_editor_hint() and get_tree().edited_scene_root != null:
			_sprite.owner = null
	# El dibujo va primero: lo que cuelga de este nodo (p. ej. los platos sobre la mesa) se dibuja encima.
	move_child(_sprite, 0)
	_sprite.texture = texture
	if texture == null:
		return
	var s: float = draw_width / float(texture.get_width())
	_sprite.scale = Vector2.ONE * s
	_sprite.position = Vector2(0, -texture.get_height() * s * 0.5)


func _save_key() -> String:
	return "roto|%s|%s" % [GameSession.level_path_of(self), String(name)]


# Lo llama el golpe del jugador o de un compañero (hurtbox.gd).
func receive_combat_hit(amount_hit: int, from_position: Vector2, finisher: bool = false, _power: float = 1.0) -> void:
	take_damage(amount_hit, from_position)


func take_damage(_amount: int, from_position: Vector2 = Vector2.INF) -> void:
	if _broken:
		return
	_hits += 1
	var away: float = 1.0 if from_position == Vector2.INF or from_position.x < global_position.x else -1.0
	var tween := create_tween()
	tween.tween_property(self, "position:x", position.x + away * push_distance, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _sprite != null:
		var wobble := create_tween()
		wobble.tween_property(_sprite, "rotation", 0.12 * away, 0.06)
		wobble.tween_property(_sprite, "rotation", -0.08 * away, 0.08)
		wobble.tween_property(_sprite, "rotation", 0.0, 0.08)
		_sprite.modulate = Color(1.6, 1.4, 1.2)
		create_tween().tween_property(_sprite, "modulate", Color.WHITE, 0.2)
	if spill_on_hit and not _spilled:
		# Diferido: el golpe llega durante la física y ahí no se pueden mover zonas (la comida) de un nodo a otro.
		_spilled = true
		_spill.call_deferred(away)
	AudioLandscape.cue(&"impact", global_position)
	if breakable and _hits >= hits_to_break:
		_break(away)


# Lo que está encima de la mueble (hijos que no son su dibujo ni su zona de golpe) cae al suelo delante de ella.
# Pasa a ser hijo del nivel: si después la mueble se rompe, lo caído sigue ahí.
func _spill(away: float) -> void:
	var level := get_parent()
	var index := 0
	for child in get_children():
		if child == _sprite or child == _hurtbox or not (child is Node2D):
			continue
		var thing := child as Node2D
		var start: Vector2 = thing.global_position
		remove_child(thing)
		level.add_child(thing)
		thing.global_position = start
		thing.z_index = 1
		index += 1
		# Cae hasta el piso, delante de la mesa, un poco hacia el lado del golpe y girando.
		var spread: float = away * randf_range(30.0, 110.0)
		var floor_y: float = global_position.y + randf_range(18.0, 46.0)
		var drop: float = floor_y - start.y
		if thing is Sprite2D and not (thing as Sprite2D).centered:
			# Los adornos se dibujan desde su esquina: se apoya su base en el piso.
			drop -= (thing as Sprite2D).texture.get_height() * thing.scale.y
		var fall := create_tween().set_parallel(true)
		fall.tween_property(thing, "global_position:x", start.x + spread, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fall.tween_property(thing, "global_position:y", start.y + drop, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		if thing is Sprite2D:
			fall.tween_property(thing, "rotation", away * randf_range(0.6, 1.6), 0.45)
	if index > 0:
		AudioLandscape.cue(&"impact", global_position)


func _break(away: float) -> void:
	_broken = true
	if _hurtbox != null:
		_hurtbox.queue_free()
	if GameSession.enabled:
		GameSession.set_flag(_save_key())
	if drop_item != "":
		var pickup := StoryPickup.new()
		pickup.item_id = drop_item
		pickup.amount = amount
		pickup.key = _save_key() + "|botin"
		pickup.position = position + Vector2(away * 50.0, 6.0)
		# Diferido: el golpe llega durante la física y ahí no se pueden crear zonas nuevas.
		get_parent().add_child.call_deferred(pickup)
	if not break_lines.is_empty() and DialogueManager.can_start_dialogue():
		var entries: Array = []
		for line in break_lines:
			entries.append({"text": line, "speaker": "", "portrait": null})
		DialogueManager.show_conversation(entries)
	if _sprite != null:
		var fall := create_tween().set_parallel(true)
		fall.tween_property(_sprite, "rotation", 1.2 * away, 0.35)
		fall.tween_property(_sprite, "position:y", _sprite.position.y + 30.0, 0.35)
		fall.tween_property(_sprite, "modulate:a", 0.0, 0.45)
		fall.chain().tween_callback(queue_free)
	else:
		queue_free()
