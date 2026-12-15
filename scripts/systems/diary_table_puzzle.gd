@tool
extends "res://scripts/systems/combination_lock.gd"
## LA MESA DE LA SEÑORA (Cuento II, la cocina). La vieja sienta a sus "niños" (las muñecas) a la mesa, cada uno en su
## silla, en el orden en que llegaron a la casa. Ese orden está en las páginas de su diario que el grupo encontró en los
## cuartos del pasillo:
##   I · TRENZAS   II · GORRA   III · ENCAJE   IV · CASCABELES
## El panel muestra cuatro sillas. Sobre cada silla, la página del diario que le corresponde (si se leyó; si no, queda en
## blanco y hay que deducirla). Con las flechas se elige qué muñeca se sienta ahí. Al acertar, cada muñeca deja ver por un
## instante al niño que era (imagen de los niños vivos) y después siguen los success_lines.
## Todo se edita en el Inspector: muñecas (symbol_textures), niños (children_sheet + children_columns), páginas, palabras.

@export_group("Mesa del diario")
## Página del diario de cada silla (en orden I, II, III, IV).
@export var page_textures: Array[Texture2D] = []
## Bandera que indica que esa página ya se leyó ("visto:" + clave de la página). Vacío = siempre visible.
@export var page_flags: Array[String] = []
## Palabra destacada de cada página (se escribe bajo la página si se leyó).
@export var page_keywords: Array[String] = []
## Imagen con los niños vivos en columnas (ninos_munecas.png) y en qué columna está el niño de cada muñeca
## (mismo orden que symbol_textures).
@export var children_sheet: Texture2D
@export var children_sheet_columns: int = 4
@export var children_columns: PackedInt32Array = PackedInt32Array()
## Muñeca (índice de symbol_textures) con que empieza cada silla. Ninguna debería empezar en su lugar.
@export var start_wheels: PackedInt32Array = PackedInt32Array()
## Segundos entre que una muñeca y la siguiente se vuelven niño al acertar.
@export_range(0.1, 1.5, 0.05) var reveal_step: float = 0.45
## Muñecas dibujadas sobre la mesa del escenario (Sprite2D, una por silla): muestran la elección del panel y, al
## resolverlo, quedan en el orden correcto.
@export var table_sprites: Array[NodePath] = []
## Dibujo de cada muñeca sentada en la mesa del escenario (mismo orden que symbol_textures). Vacío = symbol_textures.
@export var table_textures: Array[Texture2D] = []
## Dibujos del panel (hoja de la mesa del diario). Sin marco se usa el panel dibujado por código.
@export var frame_texture: Texture2D
@export var arrow_up_texture: Texture2D
@export var arrow_down_texture: Texture2D
@export var check_texture: Texture2D
@export var rosette_texture: Texture2D
@export_group("")

const GOLD := Color(0.85, 0.7, 0.42)
const PARCH := Color(0.93, 0.86, 0.72)
const INK := Color(0.24, 0.15, 0.1)

var _children_rects: Array = []
var _zoom: Control = null
var _revealing: bool = false


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	_reset_wheels()
	_update_table()

func _reset_wheels() -> void:
	if start_wheels.size() == solution.size():
		_wheels = []
		for value in start_wheels:
			_wheels.append(int(value))


func _page_read(index: int) -> bool:
	if index >= page_flags.size() or page_flags[index] == "":
		return true
	var flag: String = page_flags[index]
	return GameSession.has_flag(flag) or GameSession.has_flag(flag.replace("visto:", "leido:"))


func _child_texture(symbol: int) -> Texture2D:
	if children_sheet == null or symbol >= children_columns.size():
		return null
	var columns: int = maxi(children_sheet_columns, 1)
	var width: float = float(children_sheet.get_width()) / float(columns)
	var atlas := AtlasTexture.new()
	atlas.atlas = children_sheet
	atlas.region = Rect2(width * children_columns[symbol], 0, width, children_sheet.get_height())
	return atlas


func _frame_style(bg: Color, border: Color, width: int = 3, radius: int = 10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 6
	style.set_content_margin_all(6)
	return style


func _open_panel() -> void:
	if frame_texture != null:
		_open_frame_panel()
	else:
		_open_plain_panel()


func _open_plain_panel() -> void:
	get_tree().paused = true
	_prev_process_mode = process_mode
	process_mode = Node.PROCESS_MODE_ALWAYS
	_revealing = false
	_layer = CanvasLayer.new()
	_layer.layer = 80
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.01, 0.01, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(center)
	var panel := PanelContainer.new()
	var wood := _frame_style(Color(0.2, 0.08, 0.07, 0.98), GOLD, 4, 18)
	wood.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", wood)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	column.add_child(_label(title, 28, Color(0.98, 0.86, 0.62)))
	var info := _label(instructions, 15, Color(0.92, 0.84, 0.72))
	info.custom_minimum_size = Vector2(820, 0)
	column.add_child(info)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	column.add_child(row)
	_icons = []
	_names = []
	_children_rects = []
	var first_button: Button = null
	var numerals := ["I", "II", "III", "IV", "V", "VI"]
	for index in solution.size():
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 5)
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(cell)
		# Número de la silla.
		var plate := PanelContainer.new()
		plate.add_theme_stylebox_override("panel", _frame_style(Color(0.45, 0.08, 0.08), GOLD, 2, 14))
		plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var numeral := _cell_label(numerals[index] if index < numerals.size() else str(index + 1), 18, Color(1.0, 0.88, 0.6))
		numeral.custom_minimum_size = Vector2(46, 0)
		plate.add_child(numeral)
		cell.add_child(plate)
		# Página del diario de esa silla.
		cell.add_child(_page_card(index))
		# Ventana con la muñeca (y, encima, el niño que aparece al acertar).
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", _frame_style(PARCH, GOLD, 4, 12))
		frame.custom_minimum_size = Vector2(150, 190)
		cell.add_child(frame)
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(138, 178)
		frame.add_child(holder)
		var doll := TextureRect.new()
		doll.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		doll.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		doll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		holder.add_child(doll)
		_icons.append(doll)
		var child := TextureRect.new()
		child.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		child.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		child.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		child.modulate.a = 0.0
		holder.add_child(child)
		_children_rects.append(child)
		var name_label := _cell_label("", 13, Color(0.92, 0.84, 0.72))
		name_label.custom_minimum_size = Vector2(150, 0)
		_names.append(name_label)
		var arrows := HBoxContainer.new()
		arrows.alignment = BoxContainer.ALIGNMENT_CENTER
		arrows.add_theme_constant_override("separation", 10)
		cell.add_child(arrows)
		for step in [-1, 1]:
			var button := _arrow_button(step)
			button.pressed.connect(_turn.bind(index, step))
			arrows.add_child(button)
			if first_button == null:
				first_button = button
	_refresh()
	_feedback = _label("", 15, Color(1.0, 0.66, 0.52))
	column.add_child(_feedback)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 14)
	column.add_child(actions)
	var test := Button.new()
	test.text = "Probar"
	UIKit.skin_by_text(test, 58.0)
	test.pressed.connect(_test)
	actions.add_child(test)
	var close := Button.new()
	close.text = "Cerrar"
	UIKit.skin_by_text(close, 58.0)
	close.pressed.connect(_close_panel)
	actions.add_child(close)
	if first_button != null:
		first_button.call_deferred("grab_focus")


# Tarjeta con la página del diario de una silla. Leída: la página (se toca para verla en grande) y su palabra.
# Sin leer: un papel en blanco con un signo de pregunta.
func _page_card(index: int) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var read: bool = _page_read(index)
	var texture: Texture2D = page_textures[index] if index < page_textures.size() else null
	if read and texture != null:
		var button := TextureButton.new()
		button.texture_normal = texture
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		button.custom_minimum_size = Vector2(150, 112)
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = "Ver la página"
		button.pressed.connect(_show_page.bind(texture))
		box.add_child(button)
		var word: String = page_keywords[index] if index < page_keywords.size() else ""
		box.add_child(_cell_label(word, 16, Color(1.0, 0.86, 0.55)))
	else:
		var blank := PanelContainer.new()
		blank.add_theme_stylebox_override("panel", _frame_style(Color(0.32, 0.26, 0.2, 0.8), Color(0.45, 0.34, 0.24), 2, 6))
		blank.custom_minimum_size = Vector2(84, 112)
		blank.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		blank.add_child(_cell_label("?", 40, Color(0.75, 0.66, 0.52)))
		box.add_child(blank)
		box.add_child(_cell_label("página perdida", 13, Color(0.7, 0.62, 0.52)))
	return box


# La página en grande sobre el panel (se cierra tocándola o con cualquier botón).
func _show_page(texture: Texture2D) -> void:
	if _layer == null or _zoom != null:
		return
	var cover := Button.new()
	cover.flat = true
	cover.focus_mode = Control.FOCUS_NONE
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.75)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(back)
	var page := TextureRect.new()
	page.texture = texture
	page.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	page.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_top = 30
	page.offset_bottom = -30
	cover.add_child(page)
	cover.pressed.connect(_hide_page)
	_layer.add_child(cover)
	_zoom = cover


func _hide_page() -> void:
	if _zoom != null:
		_zoom.queue_free()
		_zoom = null


func _input(event: InputEvent) -> void:
	if _layer != null and _zoom != null and event.is_pressed() and not event.is_echo():
		if not (event is InputEventMouseButton or event is InputEventScreenTouch):
			get_viewport().set_input_as_handled()
			_hide_page()
		return
	if _revealing:
		if _layer != null:
			get_viewport().set_input_as_handled()
		return
	super._input(event)


func _turn(index: int, step: int) -> void:
	if _revealing:
		return
	super._turn(index, step)


func _test() -> void:
	if _revealing or _layer == null:
		return
	if not try_combination(_wheels):
		_feedback.text = fail_text
		return
	# Acierto: una a una, las muñecas dejan ver al niño que eran.
	_revealing = true
	_feedback.add_theme_color_override("font_color", Color(0.3, 0.08, 0.05) if frame_texture != null else Color(1.0, 0.9, 0.7))
	_feedback.text = "Bajo los botones cosidos, algo parpadea..."
	var tween := _layer.create_tween()
	for index in _icons.size():
		var child := _children_rects[index] as TextureRect
		child.texture = _child_texture(int(_wheels[index]))
		if child.texture == null:
			continue
		tween.tween_property(_icons[index], "modulate", Color(2.0, 1.7, 1.4, 1.0), reveal_step * 0.4)
		tween.parallel().tween_property(child, "modulate:a", 1.0, reveal_step)
		tween.parallel().tween_property(_icons[index], "modulate:a", 0.0, reveal_step)
	tween.tween_interval(1.4)
	await tween.finished
	if _layer == null:
		return
	_revealing = false
	_close_panel()
	_solve()


func _close_panel() -> void:
	_hide_page()
	_children_rects = []
	_revealing = false
	super._close_panel()


# Etiqueta de una silla: sin el ancho mínimo de las instrucciones.
func _cell_label(text: String, size: int, color: Color) -> Label:
	var label := _label(text, size, color)
	label.custom_minimum_size = Vector2.ZERO
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label


# Las muñecas de la mesa del escenario siguen lo elegido en el panel (resuelto: el orden del diario).
func _update_table() -> void:
	for index in table_sprites.size():
		var sprite := get_node_or_null(table_sprites[index]) as Sprite2D
		if sprite == null or index >= _wheels.size():
			continue
		var symbol: int = solution[index] if _solved and index < solution.size() else int(_wheels[index])
		if symbol < table_textures.size():
			sprite.texture = table_textures[symbol]
		elif symbol < symbol_textures.size():
			sprite.texture = symbol_textures[symbol]


func _refresh() -> void:
	super._refresh()
	_update_table()


func _apply_solved(animated: bool) -> void:
	super._apply_solved(animated)
	_update_table()


# Flecha roja con borde dorado (grande, para tocarla bien en el celular).
func _arrow_button(step: int) -> Button:
	var button := Button.new()
	button.text = "◀" if step < 0 else "▶"
	button.custom_minimum_size = Vector2(64, 48)
	button.add_theme_font_size_override("font_size", 24)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, Color(1.0, 0.9, 0.66))
	button.add_theme_stylebox_override("normal", _frame_style(Color(0.55, 0.1, 0.1), GOLD, 2, 8))
	button.add_theme_stylebox_override("hover", _frame_style(Color(0.7, 0.16, 0.14), Color(1.0, 0.85, 0.55), 2, 8))
	button.add_theme_stylebox_override("pressed", _frame_style(Color(0.36, 0.06, 0.06), GOLD, 2, 8))
	button.add_theme_stylebox_override("focus", _frame_style(Color(0.7, 0.16, 0.14, 0.0), Color(1.0, 0.92, 0.6), 3, 8))
	return button


# ---- Panel con el marco de dos filas (dibujos de la hoja de la mesa) ----
# Medidas tomadas sobre el marco original de 1536x1024: ventanas de arriba (páginas), de abajo (muñecas) y la
# cartela de abajo (mensajes).
const FRAME_BASE := Vector2(1536, 1024)
const FRAME_COLUMNS_X := [[272, 492], [530, 748], [790, 1006], [1048, 1266]]
const FRAME_TOP_Y := Vector2(222, 464)
const FRAME_BOTTOM_Y := Vector2(540, 782)
const FRAME_PLAQUE := Rect2(360, 884, 820, 100)
const FRAME_SIZE := Vector2(840, 560)
const FRAME_POS := Vector2(220, 6)


func _frame_rect(x_range: Array, y_range: Vector2) -> Rect2:
	var k: Vector2 = FRAME_SIZE / FRAME_BASE
	var from := Vector2(float(x_range[0]), y_range.x) * k
	var to := Vector2(float(x_range[1]), y_range.y) * k
	return Rect2(FRAME_POS + from, to - from)


func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size
	control.custom_minimum_size = rect.size


func _open_frame_panel() -> void:
	get_tree().paused = true
	_prev_process_mode = process_mode
	process_mode = Node.PROCESS_MODE_ALWAYS
	_revealing = false
	_layer = CanvasLayer.new()
	_layer.layer = 80
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.01, 0.01, 0.9)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	var frame := TextureRect.new()
	frame.texture = frame_texture
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(frame, Rect2(FRAME_POS, FRAME_SIZE))
	root.add_child(frame)
	# Columna izquierda: título e instrucciones.
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 12)
	_place(side, Rect2(14, 120, 196, 420))
	root.add_child(side)
	if rosette_texture != null:
		var rose := TextureRect.new()
		rose.texture = rosette_texture
		rose.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rose.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rose.custom_minimum_size = Vector2(0, 56)
		side.add_child(rose)
	var head := _cell_label(title, 24, Color(0.98, 0.86, 0.62))
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size = Vector2(196, 0)
	side.add_child(head)
	var info := _cell_label(instructions, 15, Color(0.92, 0.84, 0.72))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(196, 0)
	side.add_child(info)
	_icons = []
	_names = []
	_children_rects = []
	var numerals := ["I", "II", "III", "IV", "V", "VI"]
	var ups: Array = []
	var downs: Array = []
	for index in mini(solution.size(), FRAME_COLUMNS_X.size()):
		var top := _frame_rect(FRAME_COLUMNS_X[index], FRAME_TOP_Y).grow(-6)
		var bottom := _frame_rect(FRAME_COLUMNS_X[index], FRAME_BOTTOM_Y).grow(-6)
		# Arriba: la página del diario de esa silla.
		var page := _page_slot(index)
		_place(page, top)
		root.add_child(page)
		var numeral := _cell_label(numerals[index], 18, Color(1.0, 0.88, 0.6))
		numeral.add_theme_color_override("font_outline_color", Color(0.25, 0.05, 0.04))
		numeral.add_theme_constant_override("outline_size", 6)
		numeral.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(numeral, Rect2(top.position + Vector2(2, 0), Vector2(36, 24)))
		root.add_child(numeral)
		# Abajo: la muñeca (y el niño que aparece al acertar).
		var doll := TextureRect.new()
		doll.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		doll.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		doll.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(doll, bottom)
		root.add_child(doll)
		_icons.append(doll)
		var child := TextureRect.new()
		child.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		child.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		child.modulate.a = 0.0
		_place(child, bottom)
		root.add_child(child)
		_children_rects.append(child)
		var hidden_name := Label.new()
		hidden_name.visible = false
		root.add_child(hidden_name)
		_names.append(hidden_name)
		# Flechas bajo cada columna: ▲ la muñeca anterior, ▼ la siguiente.
		var center_x: float = bottom.get_center().x
		var up := _picture_arrow(arrow_up_texture, -1)
		up.pressed.connect(_turn.bind(index, -1))
		_place(up, Rect2(center_x - 62, FRAME_POS.y + FRAME_SIZE.y + 4, 58, 42))
		root.add_child(up)
		var down := _picture_arrow(arrow_down_texture, 1)
		down.pressed.connect(_turn.bind(index, 1))
		_place(down, Rect2(center_x + 4, FRAME_POS.y + FRAME_SIZE.y + 4, 58, 42))
		root.add_child(down)
		ups.append(up)
		downs.append(down)
	_refresh()
	# Cartela: mensajes (al abrir, cómo leer las páginas).
	var k: Vector2 = FRAME_SIZE / FRAME_BASE
	_feedback = _cell_label("Toca una página para leerla.", 15, Color(0.42, 0.12, 0.08))
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_feedback, Rect2(FRAME_POS + FRAME_PLAQUE.position * k + Vector2(14, 0), FRAME_PLAQUE.size * k - Vector2(28, 0)))
	root.add_child(_feedback)
	# Columna derecha: Comprobar y Cerrar.
	var test := Button.new()
	if check_texture != null:
		test.icon = check_texture
		test.expand_icon = true
		test.flat = true
		test.tooltip_text = "Comprobar"
		_style_focus(test)
	else:
		test.text = "Comprobar"
		UIKit.skin_by_text(test, 58.0)
	test.pressed.connect(_test)
	_place(test, Rect2(1072, 250, 196, 90))
	root.add_child(test)
	var close := Button.new()
	close.text = "Cerrar"
	UIKit.skin_by_text(close, 58.0)
	close.pressed.connect(_close_panel)
	_place(close, Rect2(1100, 380, 140, 58))
	root.add_child(close)
	# Foco con cruceta: flechas en fila, y a la derecha Comprobar / Cerrar.
	var row: Array = []
	for i in ups.size():
		row.append(ups[i])
		row.append(downs[i])
	row.append(test)
	for i in row.size() - 1:
		_link_focus(row[i], row[i + 1], SIDE_RIGHT)
		_link_focus(row[i + 1], row[i], SIDE_LEFT)
	_link_focus(test, close, SIDE_BOTTOM)
	_link_focus(close, test, SIDE_TOP)
	if not row.is_empty():
		(row[0] as Control).call_deferred("grab_focus")


# Ventana de página: la página leída (se toca para verla en grande) o un papel con signo de pregunta.
func _page_slot(index: int) -> Control:
	var texture: Texture2D = page_textures[index] if index < page_textures.size() else null
	if _page_read(index) and texture != null:
		var button := TextureButton.new()
		button.texture_normal = texture
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = "Ver la página"
		button.pressed.connect(_show_page.bind(texture))
		return button
	var blank := PanelContainer.new()
	blank.add_theme_stylebox_override("panel", _frame_style(Color(0.3, 0.22, 0.16, 0.85), Color(0.5, 0.36, 0.22), 2, 6))
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	blank.add_child(box)
	box.add_child(_cell_label("?", 40, Color(0.8, 0.7, 0.55)))
	box.add_child(_cell_label("página perdida", 12, Color(0.75, 0.66, 0.54)))
	return blank


# Flecha con el dibujo de la hoja (si no hay dibujo, la flecha de texto).
func _picture_arrow(texture: Texture2D, step: int) -> Button:
	if texture == null:
		return _arrow_button(step)
	var button := Button.new()
	button.icon = texture
	button.expand_icon = true
	button.flat = true
	button.tooltip_text = "Anterior" if step < 0 else "Siguiente"
	_style_focus(button)
	return button


func _style_focus(button: Button) -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, empty)
	button.add_theme_stylebox_override("focus", _frame_style(Color(1, 1, 1, 0), Color(1.0, 0.9, 0.55), 3, 10))
	button.add_theme_color_override("icon_hover_color", Color(1.25, 1.2, 1.05))
	button.add_theme_color_override("icon_pressed_color", Color(0.75, 0.65, 0.6))
	button.add_theme_color_override("icon_focus_color", Color(1.2, 1.15, 1.0))
