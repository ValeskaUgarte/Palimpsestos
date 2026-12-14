@tool
extends Area2D
## CERRADURA DE COMBINACIÓN (puzle). Sirve para cualquier puerta, cofre o candado del cuento: todo se edita en el Inspector.
## Ejemplos: la puerta de la casa de dulces (cuento2_escena2) y el candado de la jaula (cuento2_escena3).
##
## Cómo se juega: junto al objeto, E (o clic) abre el panel. Cada ruleta muestra una imagen (symbol_textures); se gira con
## < y > hasta formar la combinación (solution) y se pulsa "Probar". Las pistas están repartidas por la escena (carteles,
## diálogos, objetos). Al acertar: se marca solved_flag, se habilita la salida (exit_path), desaparece lo que bloquea
## (blocker_path), se muestran / ocultan nodos (reveal_nodes / hide_nodes) y se dicen success_lines.
##
## Para cambiar las imágenes del puzle: reemplaza los PNG de symbol_textures (cuadrados, fondo transparente) y el dibujo del
## objeto (prop_texture / prop_solved_texture).

signal solved

## Bandera que recuerda que ya se resolvió (cada cerradura necesita una distinta).
@export var solved_flag: String = "cerradura"
@export var title: String = "La cerradura"
@export_multiline var instructions: String = "Gira cada ruleta hasta formar la combinación."
## Imágenes posibles de cada ruleta (todas las ruletas usan las mismas) y su nombre, en el mismo orden.
@export var symbol_textures: Array[Texture2D] = []
@export var symbol_names: Array[String] = []
## Combinación correcta: índice (en symbol_textures) de cada ruleta, de izquierda a derecha. Su largo = número de ruletas.
@export var solution: PackedInt32Array = PackedInt32Array([0, 1, 2, 3])
## Texto cuando la combinación no es correcta.
@export var fail_text: String = "No cede. Algo no coincide con la pista."
## Lo que se dice al resolverla ("Personaje-texto"; sin guion = narrador).
@export var success_lines: Array[String] = []
## Texto de ayuda que aparece al acercarse.
@export var near_hint: String = "E · examinar"
## Salida (LevelExit) que se habilita al resolverla. Vacío = ninguna.
@export var exit_path: NodePath
## Cuerpo que bloquea el paso y desaparece al resolverla (StaticBody2D). Vacío = ninguno.
@export var blocker_path: NodePath
## Nodos que aparecen / desaparecen al resolverla (p. ej. la jaula abierta, Hansel libre).
@export var reveal_nodes: Array[NodePath] = []
@export var hide_nodes: Array[NodePath] = []
## Dibujo del objeto en el escenario (cerrado y abierto) y su ancho en px. Vacío = no se dibuja nada (el fondo ya lo tiene).
@export var prop_texture: Texture2D:
	set(value):
		prop_texture = value
		queue_redraw()
@export var prop_solved_texture: Texture2D
@export var prop_width: float = 300.0:
	set(value):
		prop_width = value
		queue_redraw()
## Imagen grande que se ve arriba del panel (vacío = el dibujo del objeto).
@export var panel_texture: Texture2D
@export var interaction_radius: float = 150.0

## --- TABLERO CON DISCOS (opcional) ---------------------------------------------------------------------------------
## Si board_texture y disc_texture tienen imagen, el panel es un tablero con una ventana por cada cerrojo (el largo de
## "solution"). Detrás de cada ventana hay un disco con cuatro dibujos y solo se ve uno a la vez. El botón del agujero chico
## de cada ventana gira ese disco un cuarto de vuelta (con el sol) y muestra el siguiente dibujo. La solución sigue siendo
## "solution" (índices de symbol_textures). Si board_texture está vacío se usa el panel de ruletas de siempre.
## Las posiciones están en píxeles de la imagen del tablero (board_texture).
@export_group("Tablero con discos")
@export var board_texture: Texture2D
@export var disc_texture: Texture2D
@export var rotate_texture: Texture2D
@export var rotate_pressed_texture: Texture2D
@export var confirm_texture: Texture2D
@export var confirm_pressed_texture: Texture2D
@export var cancel_texture: Texture2D
@export var cancel_pressed_texture: Texture2D
## Centro de cada ventana grande del tablero (en el mismo orden que "solution").
@export var board_windows: PackedVector2Array = PackedVector2Array([Vector2(164, 248), Vector2(510, 248), Vector2(164, 508), Vector2(510, 508)])
## Centro del agujero chico donde va el botón que gira cada disco (mismo orden).
@export var board_buttons: PackedVector2Array = PackedVector2Array([Vector2(306, 251), Vector2(652, 251), Vector2(306, 509), Vector2(652, 509)])
## Radio de las ventanas y tamaño del botón que gira (px de la imagen del tablero).
@export var window_radius: float = 88.0
@export var rotate_button_size: float = 86.0
## Distancia del centro del disco a sus dibujos (px de la imagen del disco): el dibujo de arriba queda en la ventana.
@export var disc_icon_radius: float = 128.0
## Dibujo (índice de symbol_textures) que se ve en la ventana tras 0, 1, 2 y 3 giros, en el orden en que va saliendo.
## Con el disco de la bruja: 0 = saco de harina, 1 = carne, 2 = tazón de cerezas, 3 = pastel.
@export var disc_symbols: PackedInt32Array = PackedInt32Array([0, 3, 2, 1])
## Giros con que empieza cada disco (ninguno debería empezar resuelto).
@export var disc_start_steps: PackedInt32Array = PackedInt32Array([2, 0, 1, 3])
## Tamaño del tablero en pantalla (1 = tamaño de la imagen) y duración del giro de un disco.
@export_range(0.3, 1.5, 0.01) var board_scale: float = 0.82
@export_range(0.05, 1.0, 0.01) var turn_seconds: float = 0.28
@export_group("")

var _prev_process_mode: Node.ProcessMode = Node.PROCESS_MODE_INHERIT
var _disc_steps: Array = []
var _disc_nodes: Array = []
var _disc_angle: Array = []
var _solved: bool = false
var _near: bool = false
var _layer: CanvasLayer = null
var _wheels: Array = []
var _icons: Array = []
var _names: Array = []
var _feedback: Label = null
var _last_hint: int = -100000


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if get_node_or_null("CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = interaction_radius
		shape.shape = circle
		shape.position = Vector2(0, -60)
		add_child(shape)
	collision_layer = 0
	collision_mask = 2
	_wheels = []
	for i in solution.size():
		_wheels.append(0)
	if solved_flag != "" and GameSession.has_flag(solved_flag):
		_apply_solved.call_deferred(false)
	else:
		var exit := get_node_or_null(exit_path)
		if exit != null:
			exit.set_deferred("monitoring", false)
		for path in reveal_nodes:
			var node := get_node_or_null(path) as CanvasItem
			if node != null:
				node.visible = false


func is_solved() -> bool:
	return _solved


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_near = true
	var now: int = Time.get_ticks_msec()
	if now - _last_hint > 4000 and near_hint != "":
		_last_hint = now
		var presentation := get_parent().get_node_or_null("ChapterPresentation")
		if presentation != null and presentation.has_method("rewrite"):
			presentation.rewrite(near_hint if not _solved else title + ": ya está abierta.")


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_near = false


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _solved or not _near or _layer != null:
		return
	if DialogueManager.visible or ScenePages.busy or get_tree().paused:
		_quiet_until = Time.get_ticks_msec() + QUIET_AFTER_DIALOGUE_MS
		return
	# Mientras una escena (ScriptedSequence) está en curso, o justo después de un diálogo, E/B solo sirve para
	# avanzar el texto: no abre el puzzle (antes se abría encima de la conversación de la vieja con los niños).
	if _story_running() or Time.get_ticks_msec() < _quiet_until:
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_open_panel()


const QUIET_AFTER_DIALOGUE_MS := 500
var _quiet_until: int = 0


func _process(_delta: float) -> void:
	# Cualquier diálogo o escena reinicia la espera: el botón que cerró el último texto no abre el puzzle.
	if Engine.is_editor_hint():
		return
	# Cerca o no se revisa en cada cuadro (si se cambió de personaje frente al puzzle, el nuevo también cuenta).
	if monitoring:
		var near_now := false
		for body in get_overlapping_bodies():
			if body.is_in_group("player"):
				near_now = true
				break
		_near = near_now
	# Mientras el jugador está frente al puzzle sin resolver, Interactuar es para el puzzle: los PNJ cercanos (la
	# hilandera junto a la rueca) no se quedan con la pulsación y repiten su frase en vez de abrirlo.
	var priority: bool = _near and not _solved
	if priority != is_in_group("interact_priority"):
		if priority:
			add_to_group("interact_priority")
		else:
			remove_from_group("interact_priority")
	if DialogueManager.visible or ScenePages.busy or _story_running():
		_quiet_until = Time.get_ticks_msec() + QUIET_AFTER_DIALOGUE_MS
	elif _near and not _solved and _layer == null and not get_tree().paused and Time.get_ticks_msec() >= _quiet_until and Input.is_action_just_pressed("interact"):
		# Respaldo (celular): si otro nodo se quedó con la pulsación de Interactuar, el puzzle igual se abre.
		_open_panel()


# true si alguna escena guionizada del nivel (Banquete, Pelea...) se está reproduciendo.
func _story_running() -> bool:
	var level := get_tree().current_scene
	if level == null:
		return false
	for node in level.get_children():
		if node.has_method("is_running") and bool(node.call("is_running")):
			return true
	return false


func _open_panel() -> void:
	if board_texture != null and disc_texture != null and board_windows.size() >= solution.size() and board_buttons.size() >= solution.size():
		_open_board_panel()
		return
	get_tree().paused = true
	_prev_process_mode = process_mode
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 80
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.12, 0.09, 0.08, 0.97), Color(0.58, 0.4, 0.3)))
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	column.add_child(_label(title, 28, Color(0.96, 0.86, 0.7)))
	var big: Texture2D = panel_texture if panel_texture != null else prop_texture
	if big != null:
		var picture := TextureRect.new()
		picture.texture = big
		picture.custom_minimum_size = Vector2(260, 150)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		column.add_child(picture)
	column.add_child(_label(instructions, 16, Color(0.86, 0.82, 0.74)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	column.add_child(row)
	_icons = []
	_names = []
	for index in solution.size():
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 6)
		row.add_child(cell)
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", _style(Color(0.2, 0.14, 0.11, 1.0), Color(0.45, 0.3, 0.22)))
		cell.add_child(frame)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(130, 130)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.add_child(icon)
		_icons.append(icon)
		var name_label := _label("", 14, Color(0.9, 0.85, 0.76))
		name_label.custom_minimum_size = Vector2(130, 0)
		cell.add_child(name_label)
		_names.append(name_label)
		var arrows := HBoxContainer.new()
		arrows.alignment = BoxContainer.ALIGNMENT_CENTER
		arrows.add_theme_constant_override("separation", 8)
		cell.add_child(arrows)
		for step in [-1, 1]:
			var button := Button.new()
			button.icon = load("res://assets/ui/kit/btn_flecha_izq.png" if step < 0 else "res://assets/ui/kit/btn_flecha_der.png") as Texture2D
			button.expand_icon = true
			button.custom_minimum_size = Vector2(60, 44)
			button.pressed.connect(_turn.bind(index, step))
			arrows.add_child(button)
			if index == 0 and step < 0:
				button.call_deferred("grab_focus")
	_refresh()
	_feedback = _label("", 15, Color(1.0, 0.62, 0.5))
	column.add_child(_feedback)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 14)
	column.add_child(actions)
	var test := Button.new()
	test.text = "Probar"
	UIKit.skin_by_text(test, 64.0)
	test.pressed.connect(_test)
	actions.add_child(test)
	var close := Button.new()
	close.text = "Cerrar"
	UIKit.skin_by_text(close, 64.0)
	close.pressed.connect(_close_panel)
	actions.add_child(close)


func _open_board_panel() -> void:
	get_tree().paused = true
	_prev_process_mode = process_mode
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 80
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	var view: Vector2 = get_viewport().get_visible_rect().size
	var board_px: Vector2 = board_texture.get_size()
	var s: float = minf(board_scale, (view.y - 30.0) / board_px.y)
	s = minf(s, (view.x * 0.62) / board_px.x)
	var board_size: Vector2 = board_px * s
	var text_width: float = clampf(view.x - board_size.x - 120.0, 260.0, 520.0)
	var total_width: float = board_size.x + 40.0 + text_width
	var origin := Vector2((view.x - total_width) * 0.5, (view.y - board_size.y) * 0.5)
	var holder := Control.new()
	holder.position = origin
	holder.size = board_size
	_layer.add_child(holder)
	if _wheels.size() != solution.size():
		_wheels = []
		for i in solution.size():
			_wheels.append(0)
	_disc_steps = []
	_disc_nodes = []
	_disc_angle = []
	var disc_px: Vector2 = disc_texture.get_size()
	var radius: float = window_radius * s
	# Los discos van DETRÁS del tablero; cada uno solo se ve por su propia ventana (el recuadro de la ventana recorta el resto).
	for i in solution.size():
		var steps: int = posmod(int(disc_start_steps[i]) if i < disc_start_steps.size() else 0, 4)
		_disc_steps.append(steps)
		_disc_angle.append(steps * 90.0)
		var clip := Control.new()
		clip.clip_contents = true
		clip.position = board_windows[i] * s - Vector2(radius, radius)
		clip.size = Vector2(radius, radius) * 2.0
		holder.add_child(clip)
		var disc := TextureRect.new()
		disc.texture = disc_texture
		disc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		disc.stretch_mode = TextureRect.STRETCH_SCALE
		disc.size = disc_px * s
		disc.pivot_offset = disc_px * s * 0.5
		# El centro del disco queda debajo de la ventana, a la distancia a la que están sus dibujos: el de arriba se ve en la ventana.
		disc.position = Vector2(radius, radius + disc_icon_radius * s) - disc_px * s * 0.5
		disc.rotation_degrees = float(_disc_angle[i])
		clip.add_child(disc)
		_disc_nodes.append(disc)
		_wheels[i] = int(disc_symbols[steps])
	var board := TextureRect.new()
	board.texture = board_texture
	board.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	board.stretch_mode = TextureRect.STRETCH_SCALE
	board.size = board_size
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(board)
	var button_px: float = rotate_button_size * s
	for i in solution.size():
		var turn_button := _picture_button(rotate_texture, rotate_pressed_texture, Vector2(button_px, button_px))
		turn_button.position = board_buttons[i] * s - Vector2(button_px, button_px) * 0.5
		turn_button.pressed.connect(_turn_disc.bind(i))
		holder.add_child(turn_button)
		if i == 0:
			turn_button.call_deferred("grab_focus")
	# Texto y botones a la derecha del tablero.
	var column := VBoxContainer.new()
	column.position = Vector2(origin.x + board_size.x + 40.0, origin.y + 24.0)
	column.custom_minimum_size = Vector2(text_width, 0)
	column.size = Vector2(text_width, board_size.y - 48.0)
	column.add_theme_constant_override("separation", 16)
	_layer.add_child(column)
	var heading := _label(title, 28, Color(0.96, 0.86, 0.7))
	heading.custom_minimum_size = Vector2(text_width, 0)
	column.add_child(heading)
	var riddle := _label(instructions, 18, Color(0.88, 0.84, 0.76))
	riddle.custom_minimum_size = Vector2(text_width, 0)
	column.add_child(riddle)
	_feedback = _label("", 17, Color(1.0, 0.62, 0.5))
	_feedback.custom_minimum_size = Vector2(text_width, 0)
	column.add_child(_feedback)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 28)
	column.add_child(actions)
	var ok_button := _picture_button(confirm_texture, confirm_pressed_texture, Vector2(96, 87))
	ok_button.pressed.connect(_test)
	actions.add_child(ok_button)
	var cancel_button := _picture_button(cancel_texture, cancel_pressed_texture, Vector2(96, 87))
	cancel_button.pressed.connect(_close_panel)
	actions.add_child(cancel_button)
	var hint := _label("Mando: A gira / acepta · Y prueba · B cierra", 14, Color(0.7, 0.66, 0.58))
	hint.custom_minimum_size = Vector2(text_width, 0)
	column.add_child(hint)
	# Foco con la cruceta o el stick: los cuatro botones de giro en cuadrícula, luego ✓ y ✕.
	var turners: Array = []
	for child in holder.get_children():
		if child is TextureButton:
			turners.append(child)
	if turners.size() >= 4:
		_link_focus(turners[0], turners[1], SIDE_RIGHT)
		_link_focus(turners[1], turners[0], SIDE_LEFT)
		_link_focus(turners[2], turners[3], SIDE_RIGHT)
		_link_focus(turners[3], turners[2], SIDE_LEFT)
		_link_focus(turners[0], turners[2], SIDE_BOTTOM)
		_link_focus(turners[2], turners[0], SIDE_TOP)
		_link_focus(turners[1], turners[3], SIDE_BOTTOM)
		_link_focus(turners[3], turners[1], SIDE_TOP)
		_link_focus(turners[1], ok_button, SIDE_RIGHT)
		_link_focus(turners[3], ok_button, SIDE_RIGHT)
	_link_focus(ok_button, cancel_button, SIDE_RIGHT)
	_link_focus(cancel_button, ok_button, SIDE_LEFT)
	_link_focus(ok_button, turners[1] if turners.size() > 1 else ok_button, SIDE_LEFT)


# Mando: B (ui_cancel) cierra el panel e Y prueba la combinación. A (ui_accept) pulsa el botón enfocado y la cruceta mueve el foco.
func _input(event: InputEvent) -> void:
	if _layer == null:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_panel()
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_Y:
		get_viewport().set_input_as_handled()
		_test()


# Une dos botones para que el foco (cruceta / flechas) pase de uno a otro.
func _link_focus(from: Control, to: Control, side: Side) -> void:
	var path: NodePath = from.get_path_to(to)
	match side:
		SIDE_LEFT: from.focus_neighbor_left = path
		SIDE_RIGHT: from.focus_neighbor_right = path
		SIDE_TOP: from.focus_neighbor_top = path
		SIDE_BOTTOM: from.focus_neighbor_bottom = path


# Botón con dibujo propio (tablero de discos): se oscurece al pulsarlo y se aclara al tener el foco.
func _picture_button(normal: Texture2D, pressed: Texture2D, size_px: Vector2) -> TextureButton:
	var button := TextureButton.new()
	button.texture_normal = normal
	button.texture_pressed = pressed if pressed != null else normal
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.custom_minimum_size = size_px
	button.size = size_px
	button.focus_entered.connect(func(): button.modulate = Color(1.3, 1.25, 1.1))
	button.focus_exited.connect(func(): button.modulate = Color.WHITE)
	return button


# Gira el disco un cuarto de vuelta con el sol y deja a la vista el dibujo siguiente.
func _turn_disc(index: int) -> void:
	if index < 0 or index >= _disc_nodes.size():
		return
	_disc_steps[index] = posmod(int(_disc_steps[index]) + 1, 4)
	_disc_angle[index] = float(_disc_angle[index]) + 90.0
	_wheels[index] = int(disc_symbols[int(_disc_steps[index])])
	if _feedback != null:
		_feedback.text = ""
	var disc := _disc_nodes[index] as Control
	var tween := _layer.create_tween()
	tween.tween_property(disc, "rotation_degrees", float(_disc_angle[index]), turn_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _turn(index: int, step: int) -> void:
	if symbol_textures.is_empty():
		return
	_wheels[index] = posmod(int(_wheels[index]) + step, symbol_textures.size())
	if _feedback != null:
		_feedback.text = ""
	_refresh()


func _refresh() -> void:
	for index in _icons.size():
		var symbol: int = int(_wheels[index])
		(_icons[index] as TextureRect).texture = symbol_textures[symbol] if symbol < symbol_textures.size() else null
		(_names[index] as Label).text = symbol_names[symbol] if symbol < symbol_names.size() else ""


## Prueba una combinación (la usan el panel y las pruebas automáticas).
func try_combination(wheels: Array) -> bool:
	if wheels.size() != solution.size():
		return false
	for index in solution.size():
		if int(wheels[index]) != solution[index]:
			return false
	return true


func _test() -> void:
	if not try_combination(_wheels):
		_feedback.text = fail_text
		return
	_close_panel()
	_solve()


func _solve() -> void:
	if _solved:
		return
	if solved_flag != "":
		GameSession.set_flag(solved_flag)
	AudioLandscape.cue(&"puzzle_complete", global_position)
	_apply_solved(true)
	GameSession.checkpoint(get_parent())
	if not success_lines.is_empty():
		var entries: Array = []
		for line in success_lines:
			entries.append({"text": line, "speaker": "", "portrait": null})
		DialogueManager.show_conversation(entries)
	solved.emit()


func _apply_solved(animated: bool) -> void:
	_solved = true
	var exit := get_node_or_null(exit_path)
	if exit != null:
		exit.set_deferred("monitoring", true)
	var blocker := get_node_or_null(blocker_path)
	if blocker != null:
		blocker.queue_free()
	for path in reveal_nodes:
		var node := get_node_or_null(path) as CanvasItem
		if node != null:
			node.visible = true
			if animated:
				node.modulate.a = 0.0
				create_tween().tween_property(node, "modulate:a", 1.0, 0.8)
	for path in hide_nodes:
		var node := get_node_or_null(path) as CanvasItem
		if node != null:
			if animated:
				var fade := create_tween()
				fade.tween_property(node, "modulate:a", 0.0, 0.8)
				fade.tween_callback(node.hide)
			else:
				node.visible = false
	queue_redraw()


func _close_panel() -> void:
	process_mode = _prev_process_mode
	_disc_nodes = []
	_disc_steps = []
	_disc_angle = []
	if _layer != null:
		_layer.queue_free()
		_layer = null
	_icons = []
	_names = []
	_feedback = null
	get_tree().paused = false


func _style(color: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	return style


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(560, 0) if size <= 16 else Vector2.ZERO
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _draw() -> void:
	var texture: Texture2D = prop_solved_texture if (_solved and prop_solved_texture != null) else prop_texture
	if texture == null:
		return
	var ratio := float(texture.get_height()) / float(texture.get_width())
	draw_texture_rect(texture, Rect2(-prop_width * 0.5, -prop_width * ratio, prop_width, prop_width * ratio), false)
