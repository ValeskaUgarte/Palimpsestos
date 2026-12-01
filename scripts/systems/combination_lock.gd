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
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_open_panel()


func _open_panel() -> void:
	get_tree().paused = true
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
