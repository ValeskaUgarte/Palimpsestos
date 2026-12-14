extends Node
## DIÁLOGO AL DERROTAR A UN ENEMIGO (para las últimas palabras de un guardabosque, el aviso de un jefe, etc.).
## Ponlo como nodo en el nivel y rellena en el Inspector:
##  - enemy_path: el enemigo (ej. ../RangerWood).
##  - lines: una entrada por pantalla de texto. Si empieza con "Nombre-" (ej. "Ranger-No continúen..."), habla ese personaje y sale
##    su retrato; si no lleva nombre, es texto de narrador (acotación del guion).
##  - delay: segundos que se espera tras la derrota antes de mostrar el texto.
## Solo se muestra una vez, y solo si el enemigo cae durante la partida (si ya estaba derrotado al cargar, no vuelve a salir).
##
## POCIÓN DESPUÉS DE LA PELEA (opcional): si potion_texture tiene imagen, al terminar el diálogo aparece una poción en el
## suelo, se dicen potion_lines (ej. Elliot la comenta) y Elliot se detiene a beberla: se ve el gesto y no avanza hasta que
## termina. Recupera heal_amount de vida (0 = toda).

@export var enemy_path: NodePath
@export var lines: Array[String] = []
@export var delay: float = 1.0
@export var potion_texture: Texture2D
@export var potion_lines: Array[String] = []
@export var heal_amount: int = 0
## Tamaño en pantalla (px) de la poción en el suelo y en la mano al beberla. La primera poción del juego va grande para que
## se note qué se está bebiendo (también en el celular).
@export var potion_size: float = 120.0
## Quién bebe la poción (por defecto Elliot).
@export var drinker_path: NodePath = ^"../Elliot"

var _shown: bool = false


func _ready() -> void:
	var enemy := get_node_or_null(enemy_path)
	if enemy != null and enemy.get("health") != null:
		enemy.health.died.connect(_on_enemy_died)


func _entries(texts: Array[String]) -> Array:
	var entries: Array = []
	for line in texts:
		entries.append({"text": line, "speaker": "", "portrait": null})
	return entries


func _on_enemy_died() -> void:
	if _shown or (lines.is_empty() and potion_texture == null):
		return
	_shown = true
	var enemy := get_node_or_null(enemy_path) as Node2D
	var drop: Vector2 = enemy.ground_position() if enemy != null and enemy.has_method("ground_position") else Vector2.INF
	await get_tree().create_timer(delay).timeout
	if not is_inside_tree():
		return
	if not lines.is_empty():
		await _say(lines)
	# Epílogo según lo que se descubrió (p. ej. las hojas del diario del cuento II).
	if not memory_flags.is_empty() and is_inside_tree():
		var found := 0
		for flag in memory_flags:
			# "visto:" (leído alguna vez); las partidas antiguas solo tienen "leido:" (cartel cerrado).
			if GameSession.has_flag(flag) or GameSession.has_flag(flag.replace("visto:", "leido:")):
				found += 1
		var epilogue: Array[String] = memory_lines_none
		var picture_line: int = -1
		if found >= memory_flags.size():
			epilogue = memory_lines_all
			picture_line = memory_picture_line_all
		elif found > 0:
			epilogue = memory_lines_some
			picture_line = memory_picture_line_some
		if memory_picture != null and picture_line >= 0 and not epilogue.is_empty():
			# La ilustración aparece en la línea indicada y queda a la vista hasta el final del epílogo.
			picture_line = clampi(picture_line, 0, epilogue.size())
			if picture_line > 0:
				await _say(epilogue.slice(0, picture_line))
			if is_inside_tree():
				Mochila.show_poster_texture(_memory_picture_texture(), memory_picture_height)
				if picture_line < epilogue.size():
					await _say(epilogue.slice(picture_line))
				Mochila.hide_poster()
		elif not epilogue.is_empty():
			await _say(epilogue)
	if potion_texture != null and is_inside_tree():
		await _potion(drop)
	if finish_flag != "" and GameSession.enabled:
		GameSession.set_flag(finish_flag)
	# Fin del cuento: tras el diálogo se pasa a la escena indicada (p. ej. el fin de capítulo).
	if next_scene_path != "" and is_inside_tree():
		await get_tree().create_timer(0.6).timeout
		if is_inside_tree():
			GameSession.capture_party_health(get_tree().current_scene)
			GameSession.current_part = -1
			ScenePages.travel(next_scene_path)


## EPÍLOGO SEGÚN LO DESCUBIERTO (opcional): banderas a revisar (ej. leido:hyg_pagina1...) y lo que se dice si se
## encontraron todas, solo algunas o ninguna. Va después de lines.
@export var memory_flags: Array[String] = []
@export var memory_lines_all: Array[String] = []
@export var memory_lines_some: Array[String] = []
@export var memory_lines_none: Array[String] = []
## Ilustración que acompaña el epílogo (ej. las muñecas vueltas niños). Se divide en columnas iguales, una por
## personaje; memory_picture_slots dice qué columna corresponde a cada bandera de memory_flags (mismo orden).
## Con algunas banderas, las columnas no descubiertas quedan en sombra.
@export var memory_picture: Texture2D
@export var memory_picture_columns: int = 4
@export var memory_picture_slots: PackedInt32Array = PackedInt32Array()
## Línea del epílogo en que aparece la ilustración (0 = desde el principio).
@export var memory_picture_line_all: int = 3
@export var memory_picture_line_some: int = 2
@export var memory_picture_height: float = 380.0


func _memory_picture_texture() -> Texture2D:
	var columns: int = maxi(memory_picture_columns, 1)
	var shown: Array[bool] = []
	shown.resize(columns)
	shown.fill(false)
	var everything := true
	for i in memory_flags.size():
		var flag: String = memory_flags[i]
		var has_it: bool = GameSession.has_flag(flag) or GameSession.has_flag(flag.replace("visto:", "leido:"))
		if not has_it:
			everything = false
		if has_it and i < memory_picture_slots.size():
			var slot: int = memory_picture_slots[i]
			if slot >= 0 and slot < columns:
				shown[slot] = true
	if everything:
		return memory_picture
	var image: Image = memory_picture.get_image()
	if image == null:
		return memory_picture
	image = image.duplicate()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var width: int = image.get_width()
	var height: int = image.get_height()
	for column in columns:
		if shown[column]:
			continue
		# Columna no descubierta: casi negra (se adivina una silueta, nada más).
		var x0: int = column * width / columns
		var x1: int = (column + 1) * width / columns
		var shade := Image.create(x1 - x0, height, false, Image.FORMAT_RGBA8)
		shade.fill(Color(0.02, 0.01, 0.01, 0.88))
		# La propia figura hace de máscara: lo transparente sigue transparente (sin un rectángulo oscuro alrededor).
		var mask: Image = image.get_region(Rect2i(x0, 0, x1 - x0, height))
		image.blend_rect_mask(shade, mask, Rect2i(0, 0, x1 - x0, height), Vector2i(x0, 0))
	return ImageTexture.create_from_image(image)
## Bandera que se marca al terminar el diálogo (vacío = ninguna).
@export var finish_flag: String = ""
## Escena a la que se pasa al terminar el diálogo (vacío = ninguna). Ej. res://scenes/levels/chapter_end.tscn.
@export_file("*.tscn") var next_scene_path: String = ""


# Muestra una conversación y espera a que termine (si hay otra abierta, espera su turno).
func _say(texts: Array[String]) -> void:
	while not DialogueManager.can_start_dialogue():
		if not is_inside_tree():
			return
		await get_tree().process_frame
	if not is_inside_tree():
		return
	DialogueManager.show_conversation(_entries(texts))
	await DialogueManager.dialogue_finished


func _potion(drop: Vector2) -> void:
	var drinker := get_node_or_null(drinker_path) as Node2D
	if drinker == null or not drinker.has_method("drink_potion"):
		return
	# La poción aparece en el suelo, junto a donde cayó el enemigo (o junto a Elliot), con un brillo suave.
	var spot: Vector2 = drop if drop != Vector2.INF else drinker.ground_position() + Vector2(90, 0)
	spot.x = clampf(spot.x, drinker.ground_position().x - 220.0, drinker.ground_position().x + 220.0)
	spot.y = drinker.ground_position().y
	var bottle := Sprite2D.new()
	bottle.texture = potion_texture
	bottle.scale = Vector2.ONE * (potion_size / maxf(maxf(potion_texture.get_width(), potion_texture.get_height()), 1.0))
	bottle.z_index = 1
	bottle.global_position = spot + Vector2(0, -potion_size * 0.7)
	bottle.modulate.a = 0.0
	get_parent().add_child(bottle)
	var appear := bottle.create_tween()
	appear.tween_property(bottle, "modulate:a", 1.0, 0.3)
	var bob := bottle.create_tween().set_loops()
	bob.tween_property(bottle, "position:y", bottle.position.y - 10.0, 0.5).set_trans(Tween.TRANS_SINE)
	bob.tween_property(bottle, "position:y", bottle.position.y, 0.5).set_trans(Tween.TRANS_SINE)
	AudioLandscape.cue(&"clue", spot)
	# Mientras la comentan y la bebe, nadie se mueve.
	var locked: Array = []
	for actor in get_tree().get_nodes_in_group("player"):
		if "input_locked" in actor:
			actor.input_locked = true
			locked.append(actor)
	if not potion_lines.is_empty():
		await _say(potion_lines)
	if not is_inside_tree() or not is_instance_valid(drinker) or not drinker.is_inside_tree():
		_unlock(locked)
		return
	# Elliot mira hacia la poción y la bebe.
	if "facing" in drinker:
		drinker.facing = Vector2.LEFT if spot.x < drinker.ground_position().x else Vector2.RIGHT
	bob.kill()
	bottle.queue_free()
	drinker.drink_potion(potion_texture, 1.8, potion_size * 0.8)
	await drinker.drink_finished
	if not is_inside_tree() or not is_instance_valid(drinker):
		_unlock(locked)
		return
	var health: Node = drinker.get("health")
	if health != null and health.has_method("heal"):
		health.heal(heal_amount)
		var fx: Node = get_node_or_null("/root/CombatFX")
		if fx != null and fx.has_method("hit_impact"):
			fx.hit_impact(drinker.ground_position() + Vector2(0, -160), 0.4)
	_unlock(locked)


func _unlock(locked: Array) -> void:
	for actor in locked:
		if is_instance_valid(actor):
			actor.input_locked = false
