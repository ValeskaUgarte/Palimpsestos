@tool
extends "res://scripts/systems/combination_lock.gd"
## ACERTIJOS DE LA HILANDERA (Cuento III). Junto a la rueca, E abre el panel:
##  - La hilandera dice uno de los acertijos (marco de la izquierda).
##  - La rueca (centro) tiene cuatro casillas con las cuatro respuestas posibles. Se gira con las flechas
##    (teclado, cruceta o palanca del mando, o tocando los botones) hasta dejar arriba, bajo el puntero, la respuesta
##    elegida, y se acciona el hilado ("Hilar": E, Enter, A del mando o el botón).
##  - Correcto: un hilo sale de la rueca y se suma al tejido del telar (derecha); se ve la lámina del acertijo.
##  - Incorrecto: el hilo se rompe, aparece la astilla ensangrentada, baja la vida, sube el miedo y se empieza de nuevo.
##  - riddles_to_ask aciertos seguidos: el tejido se completa, se marca solved_flag y sigue la historia.
##
## En el Inspector (grupo "Acertijos"): riddle_texts (el acertijo), riddle_options (4 opciones separadas por "|")
## y riddle_answers (número de la opción correcta, 0 a 3). Las tres listas van en el mismo orden. riddle_cards: la
## lámina de cada acertijo, en el mismo orden. El dibujo de cada respuesta se busca en icons_folder con el nombre de
## la opción en minúsculas, sin tildes y con "_" (ej. "Una astilla de lino" → una_astilla_de_lino.png).

@export_group("Acertijos")
@export var riddle_texts: Array[String] = []
@export var riddle_options: Array[String] = []
@export var riddle_answers: PackedInt32Array = PackedInt32Array()
## Cuántos acertijos seguidos hay que acertar.
@export_range(1, 7) var riddles_to_ask: int = 3
## Quien los dice (nombre sobre el acertijo).
@export var riddle_speaker: String = "Hilandera"
## Vida que quita cada error (la astilla) y miedo que suma.
@export var wrong_damage: int = 60
@export var wrong_fear: float = 8.0
## Lámina de cada acertijo (mismo orden que riddle_texts). Se muestra al acertarlo.
@export var riddle_cards: Array[Texture2D] = []
@export_group("Dibujos de la rueca")
## Carpeta con un dibujo por respuesta (ver arriba).
@export_dir var icons_folder: String = "res://assets/props/bella/acertijo/iconos"
@export var wheel_texture: Texture2D = preload("res://assets/props/bella/acertijo/disco.png")
@export var pointer_texture: Texture2D = preload("res://assets/props/bella/acertijo/puntero.png")
@export var turn_left_texture: Texture2D = preload("res://assets/props/bella/acertijo/girar_izq.png")
@export var turn_right_texture: Texture2D = preload("res://assets/props/bella/acertijo/girar_der.png")
@export var plaque_texture: Texture2D = preload("res://assets/props/bella/acertijo/placa_grande.png")
@export var button_texture: Texture2D = preload("res://assets/props/bella/acertijo/placa.png")
@export var frame_texture: Texture2D = preload("res://assets/props/bella/acertijo/marco_texto.png")
@export var loom_texture: Texture2D = preload("res://assets/props/bella/acertijo/telar.png")
## Tejido del telar: 0, 1, 2 y 3 hilos tejidos.
@export var weave_textures: Array[Texture2D] = [
	preload("res://assets/props/bella/acertijo/tejido_0.png"), preload("res://assets/props/bella/acertijo/tejido_1.png"),
	preload("res://assets/props/bella/acertijo/tejido_2.png"), preload("res://assets/props/bella/acertijo/tejido_3.png")]
@export var broken_thread_texture: Texture2D = preload("res://assets/props/bella/acertijo/hilo_roto_sangre.png")
@export var splinter_texture: Texture2D = preload("res://assets/props/bella/acertijo/astilla_sangre.png")
@export_group("")

const PANEL_SIZE := Vector2(1240, 660)
const WHEEL_CENTER := Vector2(620, 300)
const WHEEL_SIZE := 330.0
const ICON_RADIUS := 92.0
const ICON_SIZE := 86.0
const LOOM_RECT := Rect2(850, 40, 390, 340)

var _round: Array = []
var _asked: int = 0
var _selected: int = 0
var _busy: bool = false
var _table: Control = null
var _wheel: Control = null
var _wheel_icons: Array = []
var _question_label: Label = null
var _count_label: Label = null
var _option_label: Label = null
var _weave: TextureRect = null
var _overlay: TextureRect = null
var _splinter: TextureRect = null
var _flash: ColorRect = null


func _open_panel() -> void:
	if riddle_texts.is_empty():
		return
	_round = _pick_round()
	_asked = 0
	_selected = 0
	_busy = false
	get_tree().paused = true
	_prev_process_mode = process_mode
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 80
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.01, 0.92)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	# Mesa de tamaño fijo, centrada y escalada para caber en cualquier pantalla.
	_table = Control.new()
	_table.size = PANEL_SIZE
	_layer.add_child(_table)
	_fit_table()
	get_viewport().size_changed.connect(_fit_table)

	var title_label := _label(title, 30, Color(0.96, 0.86, 0.66))
	title_label.position = Vector2(0, 0)
	title_label.size = Vector2(PANEL_SIZE.x, 40)
	_table.add_child(title_label)

	# Izquierda: el acertijo, dentro del marco gótico.
	var frame := _picture(frame_texture, Rect2(0, 40, 430, 376))
	_table.add_child(frame)
	_count_label = _label("", 16, Color(0.85, 0.72, 0.52))
	_count_label.custom_minimum_size = Vector2.ZERO
	_count_label.position = Vector2(60, 158)
	_count_label.size = Vector2(310, 24)
	_table.add_child(_count_label)
	_question_label = _label("", 18, Color(0.97, 0.92, 0.82))
	_question_label.custom_minimum_size = Vector2.ZERO
	_question_label.position = Vector2(62, 184)
	_question_label.size = Vector2(306, 150)
	_question_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_table.add_child(_question_label)

	# Centro: la rueca con las cuatro respuestas.
	_wheel = Control.new()
	_wheel.size = Vector2(WHEEL_SIZE, WHEEL_SIZE)
	_wheel.position = WHEEL_CENTER - _wheel.size * 0.5
	_wheel.pivot_offset = _wheel.size * 0.5
	_table.add_child(_wheel)
	var disc := _picture(wheel_texture, Rect2(Vector2.ZERO, _wheel.size))
	# El disco tiene una cruz "+": girado 45°, cada casilla queda arriba, a la derecha, abajo y a la izquierda.
	disc.pivot_offset = _wheel.size * 0.5
	disc.rotation = PI * 0.25
	_wheel.add_child(disc)
	_wheel_icons = []
	for i in 4:
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = Vector2(ICON_SIZE, ICON_SIZE)
		icon.pivot_offset = icon.size * 0.5
		var angle := -PI * 0.5 + i * PI * 0.5
		icon.position = _wheel.size * 0.5 + Vector2(cos(angle), sin(angle)) * ICON_RADIUS - icon.size * 0.5
		_wheel.add_child(icon)
		_wheel_icons.append(icon)
	var pointer := _picture(pointer_texture, Rect2(WHEEL_CENTER.x - 26, WHEEL_CENTER.y - WHEEL_SIZE * 0.5 - 52, 52, 64))
	_table.add_child(pointer)
	var left := _texture_button(turn_left_texture, Rect2(WHEEL_CENTER.x - 300, 486, 88, 88))
	left.pressed.connect(_rotate_wheel.bind(-1))
	_table.add_child(left)
	var right := _texture_button(turn_right_texture, Rect2(WHEEL_CENTER.x + 212, 486, 88, 88))
	right.pressed.connect(_rotate_wheel.bind(1))
	_table.add_child(right)
	var plaque := _picture(plaque_texture, Rect2(WHEEL_CENTER.x - 200, 478, 400, 104))
	_table.add_child(plaque)
	_option_label = _label("", 24, Color(0.96, 0.88, 0.7))
	_option_label.custom_minimum_size = Vector2.ZERO
	_option_label.position = Vector2(WHEEL_CENTER.x - 170, 506)
	_option_label.size = Vector2(340, 48)
	_option_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_table.add_child(_option_label)
	var spin := _texture_button(button_texture, Rect2(WHEEL_CENTER.x - 130, 590, 260, 66))
	spin.pressed.connect(_spin)
	_table.add_child(spin)
	var spin_label := _label("Hilar  [%s]" % GamePreferences.hint_label("interact"), 22, Color(0.98, 0.9, 0.7))
	spin_label.custom_minimum_size = Vector2.ZERO
	spin_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spin_label.position = Vector2(WHEEL_CENTER.x - 130, 590)
	spin_label.size = Vector2(260, 66)
	spin_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_table.add_child(spin_label)

	# Derecha: el telar con el tejido que se va formando.
	_table.add_child(_picture(loom_texture, LOOM_RECT))
	_weave = _picture(weave_textures[0] if not weave_textures.is_empty() else null, Rect2(LOOM_RECT.get_center() + Vector2(-55, -105), Vector2(110, 230)))
	_table.add_child(_weave)
	_overlay = _picture(null, Rect2(LOOM_RECT.position + Vector2(20, 0), LOOM_RECT.size - Vector2(40, 0)))
	_overlay.modulate.a = 0.0
	_table.add_child(_overlay)
	_feedback = _label("Gira la rueca y elige la respuesta.", 16, Color(1.0, 0.82, 0.62))
	_feedback.custom_minimum_size = Vector2.ZERO
	_feedback.position = Vector2(LOOM_RECT.position.x - 10, LOOM_RECT.end.y + 10)
	_feedback.size = Vector2(LOOM_RECT.size.x + 20, 90)
	_table.add_child(_feedback)
	var close := Button.new()
	close.text = "Cerrar"
	UIKit.skin_by_text(close, 56.0)
	close.focus_mode = Control.FOCUS_NONE
	close.position = Vector2(PANEL_SIZE.x - 180, PANEL_SIZE.y - 60)
	close.pressed.connect(_close_panel)
	_table.add_child(close)

	_splinter = _picture(splinter_texture, Rect2(WHEEL_CENTER - Vector2(95, 125), Vector2(190, 250)))
	_splinter.modulate.a = 0.0
	_table.add_child(_splinter)
	_flash = ColorRect.new()
	_flash.color = Color(0.6, 0.0, 0.0, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_flash)
	_show_question()


func _fit_table() -> void:
	if _table == null or not is_instance_valid(_table):
		return
	var view: Vector2 = get_viewport().get_visible_rect().size
	var s: float = minf(1.0, minf((view.x - 20.0) / PANEL_SIZE.x, (view.y - 20.0) / PANEL_SIZE.y))
	_table.scale = Vector2(s, s)
	_table.position = (view - PANEL_SIZE * s) * 0.5


func _picture(texture: Texture2D, rect: Rect2) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.position = rect.position
	picture.size = rect.size
	return picture


func _texture_button(texture: Texture2D, rect: Rect2) -> TextureButton:
	var button := TextureButton.new()
	button.texture_normal = texture
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.focus_mode = Control.FOCUS_NONE
	button.position = rect.position
	button.size = rect.size
	button.pivot_offset = rect.size * 0.5
	button.mouse_entered.connect(func(): button.modulate = Color(1.25, 1.15, 0.95))
	button.mouse_exited.connect(func(): button.modulate = Color.WHITE)
	return button


# Ronda: riddles_to_ask acertijos distintos al azar.
func _pick_round() -> Array:
	var all: Array = []
	for i in riddle_texts.size():
		if i < riddle_options.size() and i < riddle_answers.size():
			all.append(i)
	all.shuffle()
	return all.slice(0, mini(riddles_to_ask, all.size()))


func _options() -> PackedStringArray:
	return riddle_options[_round[_asked]].split("|")


func _show_question() -> void:
	var index: int = _round[_asked]
	_count_label.text = "Acertijo %d de %d" % [_asked + 1, _round.size()]
	_question_label.text = "%s:\n«%s»" % [riddle_speaker, riddle_texts[index]]
	var options := _options()
	for i in _wheel_icons.size():
		var icon: TextureRect = _wheel_icons[i]
		icon.texture = _icon_for(options[i].strip_edges()) if i < options.size() else null
	_selected = 0
	_wheel.rotation = 0.0
	for icon in _wheel_icons:
		(icon as Control).rotation = 0.0
	_update_option_label()
	_set_weave(_asked)


func _update_option_label() -> void:
	var options := _options()
	_option_label.text = options[_selected].strip_edges() if _selected < options.size() else ""


static func icon_name(option: String) -> String:
	var s := option.strip_edges().to_lower()
	for pair in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"], ["ñ", "n"]]:
		s = s.replace(pair[0], pair[1])
	return s.replace(" ", "_")


func _icon_for(option: String) -> Texture2D:
	var path := icons_folder.path_join(icon_name(option) + ".png")
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _set_weave(count: int) -> void:
	if _weave != null and not weave_textures.is_empty():
		_weave.texture = weave_textures[clampi(count, 0, weave_textures.size() - 1)]


# Girar la rueca una casilla: la respuesta siguiente queda arriba, bajo el puntero.
func _rotate_wheel(direction: int) -> void:
	if _busy or _wheel == null:
		return
	_selected = posmod(_selected + direction, 4)
	var target: float = -_selected * PI * 0.5
	# Por el camino corto (sin dar la vuelta completa al pasar de la casilla 3 a la 0).
	var current: float = _wheel.rotation
	target = current + wrapf(target - current, -PI, PI)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_wheel, "rotation", target, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Los dibujos giran al revés: siempre quedan derechos.
	for icon in _wheel_icons:
		tween.tween_property(icon, "rotation", -target, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	AudioLandscape.cue(&"ui_accept")
	_update_option_label()


# Accionar el hilado con la respuesta que está arriba.
func _spin() -> void:
	if _busy:
		return
	_answer(_selected)


func _answer(option: int) -> void:
	if _busy or _layer == null:
		return
	var index: int = _round[_asked]
	if option == riddle_answers[index]:
		_asked += 1
		AudioLandscape.cue(&"clue", global_position)
		_busy = true
		_feedback.text = "La vieja asiente. Un hilo sale de la rueca y se suma al tejido."
		await _thread_to_loom(index)
		if _layer == null:
			return
		_set_weave(_asked)
		if _asked >= _round.size():
			_feedback.text = "El tejido está completo."
			await _pause(0.9)
			_busy = false
			if _layer != null:
				_close_panel()
				_solve()
			return
		await _pause(0.3)
		_busy = false
		if _layer != null:
			_show_question()
		return
	# Error: el hilo se rompe y la astilla se clava. Se empieza otra ronda.
	_busy = true
	_feedback.text = "El hilo se rompe. Una astilla de lino se clava bajo la uña. La vieja empieza de nuevo."
	var hero := get_tree().get_first_node_in_group("player")
	if hero != null and hero.get("health") != null and wrong_damage > 0:
		hero.health.take_damage(mini(wrong_damage, maxi(hero.health.current_health - 1, 0)))
	var status: Dictionary = GameSession.progress.get("status", {})
	if status.has("miedo"):
		status["miedo"] = clampf(float(status["miedo"]) + wrong_fear, 0.0, 100.0)
	AudioLandscape.cue(&"rune_error")
	AudioLandscape.cue(&"damage", global_position)
	await _broken_thread()
	_busy = false
	if _layer == null:
		return
	_round = _pick_round()
	_asked = 0
	_show_question()


# Acierto: el hilo va de la rueca al telar y se muestra la lámina del acertijo.
func _thread_to_loom(index: int) -> void:
	var line := Line2D.new()
	line.width = 4.0
	line.default_color = Color(0.93, 0.86, 0.68)
	line.antialiased = true
	var start := WHEEL_CENTER + Vector2(0, -WHEEL_SIZE * 0.5 + 6)
	var finish := LOOM_RECT.get_center() + Vector2(0, -60)
	line.points = PackedVector2Array([start, start])
	_table.add_child(line)
	var grow := create_tween()
	grow.tween_method(func(t: float): line.points = PackedVector2Array([start, start.lerp(finish, t)]), 0.0, 1.0, 0.45)
	await grow.finished
	if index < riddle_cards.size() and riddle_cards[index] != null and _overlay != null:
		_overlay.texture = riddle_cards[index]
		var show := create_tween()
		show.tween_property(_overlay, "modulate:a", 1.0, 0.2)
		show.tween_interval(0.8)
		show.tween_property(_overlay, "modulate:a", 0.0, 0.25)
		await show.finished
	if is_instance_valid(line):
		line.queue_free()


# Error: hilo roto, astilla ensangrentada, destello rojo y temblor.
func _broken_thread() -> void:
	if _overlay == null:
		return
	_overlay.texture = broken_thread_texture
	var shake_origin := _table.position
	var fx := create_tween().set_parallel(true)
	fx.tween_property(_overlay, "modulate:a", 1.0, 0.12)
	fx.tween_property(_splinter, "modulate:a", 1.0, 0.12)
	fx.tween_property(_flash, "color:a", 0.35, 0.1)
	await fx.finished
	for i in 6:
		if _table == null or not is_instance_valid(_table):
			return
		_table.position = shake_origin + Vector2(randf_range(-10, 10), randf_range(-6, 6))
		await _pause(0.04)
	if _table == null or not is_instance_valid(_table):
		return
	_table.position = shake_origin
	_set_weave(0)
	await _pause(0.7)
	if _overlay == null:
		return
	var out := create_tween().set_parallel(true)
	out.tween_property(_overlay, "modulate:a", 0.0, 0.3)
	out.tween_property(_splinter, "modulate:a", 0.0, 0.3)
	out.tween_property(_flash, "color:a", 0.0, 0.3)
	await out.finished


func _pause(seconds: float) -> void:
	if not is_inside_tree():
		return
	await get_tree().create_timer(seconds, true).timeout


# Teclado y mando: izquierda/derecha giran la rueca; Interactuar / A / Enter hila; B / Esc cierra.
func _input(event: InputEvent) -> void:
	if _layer == null or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_panel()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		get_viewport().set_input_as_handled()
		_rotate_wheel(-1)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		get_viewport().set_input_as_handled()
		_rotate_wheel(1)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		if event is InputEventMouseButton:
			return
		get_viewport().set_input_as_handled()
		_spin()


func _close_panel() -> void:
	if get_viewport() != null and get_viewport().size_changed.is_connected(_fit_table):
		get_viewport().size_changed.disconnect(_fit_table)
	_wheel_icons = []
	_wheel = null
	_table = null
	_question_label = null
	_count_label = null
	_option_label = null
	_weave = null
	_overlay = null
	_splinter = null
	_flash = null
	_busy = false
	super._close_panel()
