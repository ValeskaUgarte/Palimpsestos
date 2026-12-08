extends "res://scripts/systems/combination_lock.gd"

# Cerradura del pasador (jaula de Hansel). Hereda TODO de CombinationLock (bandera de resuelto, diálogos de éxito,
# nodos que se muestran/ocultan, salida, texto de ayuda) y solo cambia el panel y la mecánica.
#
# EL PUZZLE
#   - Pasador: la barra de metal que sale hacia la derecha. Está sujeta a la puerta de la jaula por la argolla (pieza fija).
#   - Placa roja: lleva el pasador pegado. Solo se mueve a izquierda y derecha, por la fila central del tablero.
#   - Placas oscuras: las horizontales solo se deslizan a izquierda y derecha; las verticales, arriba y abajo. Ninguna se
#     atraviesa con otra. Estorban el camino de la placa roja.
#   - Hueso: es el asa con que se acciona la placa roja.
#   OBJETIVO: despejar el camino hacia la izquierda y llevar la placa roja hasta el borde izquierdo. Así el pasador sale
#   de la argolla y la jaula se abre. (El pasador también ocupa la fila central a la derecha de la placa roja.)
#
# CONTROLES
#   Ratón o dedo: arrastra una placa en su sentido.
#   Teclado o mando: hay siempre una placa marcada (borde dorado). La cruceta/flechas/stick SOLO cambian la marca a la placa
#   más cercana en esa dirección (nunca mueven nada). A (o Enter/Espacio) AGARRA la placa marcada (borde verde): ahora la
#   cruceta la desliza una casilla en su sentido (las horizontales a izquierda y derecha, las verticales arriba y abajo).
#   A otra vez la suelta. Los gatillos L1/R1 (o Tab) pasan a la placa anterior/siguiente. B/Esc cierra el panel y X reinicia.
#
# Todo lo que depende del dibujo (posiciones, tamaños, disposición de las placas) es editable en el Inspector, en el grupo
# "Cerradura del pasador". Las posiciones están en píxeles de la imagen del marco (frame_texture).

@export_group("Cerradura del pasador")
@export var frame_texture: Texture2D
@export var pin_texture: Texture2D
@export var ring_texture: Texture2D
@export var bone_texture: Texture2D
@export var red_plate_texture: Texture2D
## Imágenes de las placas horizontales y de las verticales de 2 casillas (se reparten en el orden en que aparecen en plate_layout).
@export var plates_h: Array[Texture2D] = []
@export var plates_v: Array[Texture2D] = []
## Imagen de la placa vertical larga (la de 3 o más casillas).
@export var plate_v_long: Texture2D
@export var restart_texture: Texture2D
@export var restart_pressed_texture: Texture2D
@export var close_texture: Texture2D
@export var close_pressed_texture: Texture2D
## Tamaño de la imagen del marco y zona del tablero dentro de él (px de la imagen del marco).
@export var frame_size: Vector2 = Vector2(1254, 1254)
@export var grid_rect: Rect2 = Rect2(190, 192, 875, 875)
## Casillas por lado, fila de la placa roja (la ranura del marco queda en esa fila), su largo y su columna de salida.
@export var grid_cells: int = 7
@export var red_row: int = 3
@export var red_length: int = 3
@export var red_start_col: int = 4
## Disposición inicial de las placas oscuras: de a cuatro números por placa = columna, fila, largo, vertical (0 = horizontal, 1 = vertical).
## Con las placas del tablero 7×7 esta disposición se resuelve en 14 movimientos como mínimo.
@export var plate_layout: PackedInt32Array = PackedInt32Array([
	0, 5, 2, 0,
	2, 2, 2, 1,
	3, 4, 2, 1,
	1, 0, 2, 0,
	4, 5, 2, 1,
	3, 0, 2, 1,
	1, 1, 3, 1,
	5, 2, 2, 0,
	3, 2, 2, 0])
## Altura de la ranura del marco (píxeles del marco) y grosor del pasador.
@export var slot_y: float = 629.5
@export var pin_thickness: float = 13.0
## Esquina superior izquierda de la argolla fuera del marco, su escala y dónde empieza su agujero (px de la imagen de la argolla).
@export var ring_position: Vector2 = Vector2(1250, 556)
@export var ring_scale: float = 0.444
@export var ring_hole_left: float = 76.0
## Tamaño del tablero en pantalla (se reduce solo si no cabe) y velocidad con que se desliza una placa.
@export_range(0.25, 0.9, 0.01) var panel_scale: float = 0.5
@export_range(0.03, 0.5, 0.01) var slide_seconds: float = 0.12
@export_group("")

var _pnodes: Array = []        # TextureRect de cada placa oscura
var _ppos: Array = []          # posición de cada placa a lo largo de su eje (casillas)
var _pfix: Array = []          # fila (horizontales) o columna (verticales) fija
var _plen: Array = []
var _pvert: Array = []
var _red_node: TextureRect = null
var _bone_node: TextureRect = null
var _pin_nodes: Array = []     # dos copias del pasador: una detrás del marco y otra dentro del tablero
var _red_c: int = 0
var _sel: int = -1             # placa elegida; la roja es el índice _pnodes.size()
var _grabbed: bool = false
var _drag_index: int = -1
var _drag_start_mouse: float = 0.0
var _drag_start_pos: float = 0.0
var _drag_range: Vector2 = Vector2.ZERO
var _drag_float: float = 0.0
var _holder: Control = null
var _cursor: Panel = null
var _won: bool = false
var _cell_size: Vector2 = Vector2(125, 125)
var _pin_tip_start: float = 0.0
const PAD: float = 5.0


func _open_panel() -> void:
	if frame_texture == null or red_plate_texture == null or plate_layout.size() < 4:
		super._open_panel()
		return
	get_tree().paused = true
	_prev_process_mode = process_mode
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 80
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	_cell_size = grid_rect.size / float(grid_cells)
	var hole_x: float = ring_position.x + ring_hole_left * ring_scale
	# La punta del pasador sale de la argolla justo cuando la placa roja llega al borde izquierdo.
	_pin_tip_start = hole_x + float(red_start_col) * _cell_size.x - 4.0
	var total_width: float = _pin_tip_start + 30.0
	var view: Vector2 = get_viewport().get_visible_rect().size
	var s: float = minf(panel_scale, (view.y - 30.0) / frame_size.y)
	s = minf(s, (view.x * 0.74) / total_width)
	var origin := Vector2(maxf(16.0, (view.x - (total_width * s + 24.0 + 260.0)) * 0.5), (view.y - frame_size.y * s) * 0.5)
	_holder = Control.new()
	_holder.position = origin
	_holder.scale = Vector2(s, s)
	_holder.size = Vector2(total_width, frame_size.y)
	_layer.add_child(_holder)
	# 1) Pasador detrás del marco: se ve por la ranura y fuera del marco.
	_pin_nodes = []
	var pin_back := _pin_rect()
	_holder.add_child(pin_back)
	_pin_nodes.append(pin_back)
	# 2) Marco.
	var frame := TextureRect.new()
	frame.texture = frame_texture
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.size = frame_size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.add_child(frame)
	# 3) Tablero: placas, placa roja, hueso y el pasador de dentro; todo recortado a la zona del tablero.
	var board := Control.new()
	board.position = grid_rect.position
	board.size = grid_rect.size
	board.clip_contents = true
	_holder.add_child(board)
	var pin_front := _pin_rect()
	board.add_child(pin_front)
	_pin_nodes.append(pin_front)
	_pnodes = []
	_ppos = []
	_pfix = []
	_plen = []
	_pvert = []
	var h_count: int = 0
	var v_count: int = 0
	for i in range(plate_layout.size() / 4):
		var col: int = plate_layout[i * 4]
		var row: int = plate_layout[i * 4 + 1]
		var length: int = plate_layout[i * 4 + 2]
		var vertical: bool = plate_layout[i * 4 + 3] == 1
		var texture: Texture2D = null
		if vertical and length >= 3:
			texture = plate_v_long if plate_v_long != null else (plates_v[0] if not plates_v.is_empty() else null)
		elif vertical:
			texture = plates_v[v_count % plates_v.size()] if not plates_v.is_empty() else null
			v_count += 1
		else:
			texture = plates_h[h_count % plates_h.size()] if not plates_h.is_empty() else null
			h_count += 1
		var plate := TextureRect.new()
		plate.texture = texture
		plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		plate.stretch_mode = TextureRect.STRETCH_SCALE
		plate.mouse_filter = Control.MOUSE_FILTER_STOP
		plate.gui_input.connect(_on_piece_gui_input.bind(_pnodes.size()))
		board.add_child(plate)
		_pnodes.append(plate)
		_ppos.append(row if vertical else col)
		_pfix.append(col if vertical else row)
		_plen.append(length)
		_pvert.append(vertical)
	_red_c = red_start_col
	_red_node = TextureRect.new()
	_red_node.texture = red_plate_texture
	_red_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_red_node.stretch_mode = TextureRect.STRETCH_SCALE
	_red_node.mouse_filter = Control.MOUSE_FILTER_STOP
	_red_node.gui_input.connect(_on_piece_gui_input.bind(_pnodes.size()))
	board.add_child(_red_node)
	if bone_texture != null:
		_bone_node = TextureRect.new()
		_bone_node.texture = bone_texture
		_bone_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bone_node.stretch_mode = TextureRect.STRETCH_SCALE
		_bone_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		board.add_child(_bone_node)
	_cursor = Panel.new()
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.z_index = 5
	board.add_child(_cursor)
	# 4) Argolla: fija, por encima del pasador (el pasador la atraviesa por su agujero).
	if ring_texture != null:
		var ring := TextureRect.new()
		ring.texture = ring_texture
		ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ring.stretch_mode = TextureRect.STRETCH_SCALE
		ring.position = ring_position
		ring.size = ring_texture.get_size() * ring_scale
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_holder.add_child(ring)
	_won = false
	_grabbed = false
	_drag_index = -1
	_sel = _pnodes.size()   # empieza con la placa roja elegida
	_refresh_all(false)
	# Texto y botones a la derecha.
	var col_x: float = origin.x + total_width * s + 24.0
	var text_width: float = clampf(view.x - col_x - 24.0, 200.0, 380.0)
	var column := VBoxContainer.new()
	column.position = Vector2(col_x, origin.y + 12.0)
	column.size = Vector2(text_width, frame_size.y * s - 24.0)
	column.add_theme_constant_override("separation", 14)
	_layer.add_child(column)
	var heading := _label(title, 24, Color(0.96, 0.86, 0.7))
	heading.custom_minimum_size = Vector2(text_width, 0)
	column.add_child(heading)
	var riddle := _label(instructions, 16, Color(0.88, 0.84, 0.76))
	riddle.custom_minimum_size = Vector2(text_width, 0)
	column.add_child(riddle)
	var hint := _label("Arrastra las placas. Mando: la cruceta elige la placa · A la agarra (borde verde) y la cruceta la desliza · A otra vez la suelta · L1/R1 cambian de placa · B cierra · X reinicia", 13, Color(0.7, 0.66, 0.58))
	hint.custom_minimum_size = Vector2(text_width, 0)
	column.add_child(hint)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 20)
	column.add_child(actions)
	var restart_button := _picture_button(restart_texture, restart_pressed_texture, Vector2(58, 58))
	restart_button.focus_mode = Control.FOCUS_NONE
	restart_button.pressed.connect(_restart)
	actions.add_child(restart_button)
	var close_button := _picture_button(close_texture, close_pressed_texture, Vector2(58, 58))
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(_close_panel)
	actions.add_child(close_button)


func _pin_rect() -> TextureRect:
	var pin := TextureRect.new()
	pin.texture = pin_texture
	pin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pin.stretch_mode = TextureRect.STRETCH_SCALE
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pin


# ---------------------------------------------------------------------------------------------------------------------
# Estado del tablero
# ---------------------------------------------------------------------------------------------------------------------

# Casillas (columna, fila) que ocupa la placa i en la posición pos. i == cantidad de placas = la placa roja con su pasador.
func _cells_of(index: int, pos: int) -> Array:
	var found: Array = []
	if index >= _pnodes.size():
		for x in range(pos, grid_cells):
			found.append(Vector2i(x, red_row))
		return found
	for k in int(_plen[index]):
		found.append(Vector2i(int(_pfix[index]), pos + k) if _pvert[index] else Vector2i(pos + k, int(_pfix[index])))
	return found


func _pos_of(index: int) -> int:
	return _red_c if index >= _pnodes.size() else int(_ppos[index])


func _occupied_except(index: int) -> Dictionary:
	var occupied: Dictionary = {}
	for i in range(_pnodes.size() + 1):
		if i == index:
			continue
		for cell in _cells_of(i, _pos_of(i)):
			occupied[cell] = i
	return occupied


func _extent_of(index: int) -> int:
	return int(_plen[index]) if index < _pnodes.size() else red_length


# Rango [mínimo, máximo] de posiciones a las que puede llegar la placa desde donde está (sin atravesar otras).
func _range_of(index: int) -> Vector2i:
	var occupied: Dictionary = _occupied_except(index)
	var pos: int = _pos_of(index)
	var low: int = pos
	var high: int = pos
	var is_red: bool = index >= _pnodes.size()
	var max_pos: int = red_start_col if is_red else grid_cells - int(_plen[index])
	while low - 1 >= 0 and _fits(index, low - 1, occupied):
		low -= 1
	while high + 1 <= max_pos and _fits(index, high + 1, occupied):
		high += 1
	return Vector2i(low, high)


func _fits(index: int, pos: int, occupied: Dictionary) -> bool:
	for cell in _cells_of(index, pos):
		if cell.x < 0 or cell.y < 0 or cell.x >= grid_cells or cell.y >= grid_cells or occupied.has(cell):
			return false
	return true


func _is_vertical(index: int) -> bool:
	return index < _pnodes.size() and bool(_pvert[index])


func _set_pos(index: int, pos: int) -> void:
	if index >= _pnodes.size():
		_red_c = pos
	else:
		_ppos[index] = pos


# ---------------------------------------------------------------------------------------------------------------------
# Dibujo
# ---------------------------------------------------------------------------------------------------------------------

func _rect_of(index: int, pos_f: float) -> Rect2:
	var cw: float = _cell_size.x
	var ch: float = _cell_size.y
	if index >= _pnodes.size():
		var width: float = red_length * cw - PAD * 2.0
		var aspect: float = float(red_plate_texture.get_height()) / float(red_plate_texture.get_width())
		var height: float = minf(width * aspect, ch - PAD * 2.0)
		return Rect2(pos_f * cw + PAD, red_row * ch + (ch - height) * 0.5, width, height)
	var length: float = float(_plen[index])
	if _pvert[index]:
		return Rect2(float(_pfix[index]) * cw + PAD, pos_f * ch + PAD, cw - PAD * 2.0, length * ch - PAD * 2.0)
	return Rect2(pos_f * cw + PAD, float(_pfix[index]) * ch + PAD, length * cw - PAD * 2.0, ch - PAD * 2.0)


func _place_node(index: int, pos_f: float, animate: bool) -> void:
	var node: Control = _red_node if index >= _pnodes.size() else _pnodes[index]
	var rect: Rect2 = _rect_of(index, pos_f)
	node.size = rect.size
	if animate:
		var tween := _layer.create_tween()
		tween.tween_property(node, "position", rect.position, slide_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		node.position = rect.position
	if index >= _pnodes.size():
		_update_red_parts(pos_f, animate)


# Hueso sobre el aro de la placa roja y pasador pegado a su borde derecho.
func _update_red_parts(pos_f: float, animate: bool) -> void:
	var rect: Rect2 = _rect_of(_pnodes.size(), pos_f)
	if _bone_node != null:
		var bone_width: float = _cell_size.x * 1.15
		var bone_height: float = bone_width * float(bone_texture.get_height()) / float(bone_texture.get_width())
		_bone_node.size = Vector2(bone_width, bone_height)
		var bone_position := rect.get_center() - _bone_node.size * 0.5
		if animate:
			_layer.create_tween().tween_property(_bone_node, "position", bone_position, slide_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			_bone_node.position = bone_position
	# Pasador: de la placa roja hacia la derecha; su punta se mueve con ella (la longitud total se mantiene).
	var shift: float = (float(red_start_col) - pos_f) * _cell_size.x
	var tip_x: float = _pin_tip_start - shift
	var left_x: float = grid_rect.position.x + rect.end.x - PAD
	for i in _pin_nodes.size():
		var pin: TextureRect = _pin_nodes[i]
		var pin_x: float = left_x if i == 0 else left_x - grid_rect.position.x
		var pin_y: float = slot_y - pin_thickness * 0.5 if i == 0 else slot_y - pin_thickness * 0.5 - grid_rect.position.y
		pin.size = Vector2(maxf(tip_x - left_x, 4.0), pin_thickness)
		pin.position = Vector2(pin_x, pin_y)


func _refresh_all(animate: bool) -> void:
	for i in range(_pnodes.size() + 1):
		_place_node(i, float(_pos_of(i)), animate)
	_refresh_cursor()


func _refresh_cursor() -> void:
	if _cursor == null:
		return
	if _sel < 0:
		_cursor.visible = false
		return
	_cursor.visible = true
	var rect: Rect2 = _rect_of(_sel, float(_pos_of(_sel)))
	_cursor.position = rect.position - Vector2(3, 3)
	_cursor.size = rect.size + Vector2(6, 6)
	var style := StyleBoxFlat.new()
	# Agarrada: borde verde y más grueso (la cruceta la desliza). Solo marcada: borde dorado (la cruceta elige otra).
	style.bg_color = Color(0.5, 1.0, 0.55, 0.2) if _grabbed else Color(1, 0.9, 0.5, 0.14)
	style.border_color = Color(0.45, 1.0, 0.5) if _grabbed else Color(1.0, 0.85, 0.35)
	style.set_border_width_all(6 if _grabbed else 4)
	style.set_corner_radius_all(10)
	_cursor.add_theme_stylebox_override("panel", style)


# ---------------------------------------------------------------------------------------------------------------------
# Entradas: ratón / dedo
# ---------------------------------------------------------------------------------------------------------------------

func _on_piece_gui_input(event: InputEvent, index: int) -> void:
	if _won:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_sel = index
		_grabbed = false
		_drag_index = index
		_drag_range = Vector2(_range_of(index))
		_drag_start_pos = float(_pos_of(index))
		_drag_float = _drag_start_pos
		_drag_start_mouse = _mouse_axis(index)
		_refresh_cursor()
		accept_event_safe()


func accept_event_safe() -> void:
	if _holder != null and _holder.get_viewport() != null:
		_holder.get_viewport().set_input_as_handled()


# Posición del puntero a lo largo del eje de la placa, en casillas.
func _mouse_axis(index: int) -> float:
	var local: Vector2 = (_holder.get_local_mouse_position() - grid_rect.position)
	return local.y / _cell_size.y if _is_vertical(index) else local.x / _cell_size.x


func _input(event: InputEvent) -> void:
	if _layer == null:
		return
	if _pnodes.is_empty():
		super._input(event)
		return
	if _won:
		return
	# Arrastre con el ratón o el dedo.
	if _drag_index >= 0:
		if event is InputEventMouseMotion:
			var moved: float = _mouse_axis(_drag_index) - _drag_start_mouse
			_drag_float = clampf(_drag_start_pos + moved, _drag_range.x, _drag_range.y)
			var node: Control = _red_node if _drag_index >= _pnodes.size() else _pnodes[_drag_index]
			node.position = _rect_of(_drag_index, _drag_float).position
			if _drag_index >= _pnodes.size():
				_update_red_parts(_drag_float, false)
			_refresh_cursor_follow(_drag_index, _drag_float)
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			var index: int = _drag_index
			_drag_index = -1
			_set_pos(index, int(round(_drag_float)))
			_place_node(index, float(_pos_of(index)), true)
			_refresh_cursor()
			_after_move()
			return
	# Teclado y mando.
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_panel()
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_X:
		get_viewport().set_input_as_handled()
		_restart()
	# A (mando) o Enter/Espacio (teclado): agarra / suelta la placa marcada.
	elif (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A) \
			or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE)):
		get_viewport().set_input_as_handled()
		if _sel < 0:
			_sel = _pnodes.size()
		_grabbed = not _grabbed
		_refresh_cursor()
	elif event.is_action_pressed("ui_focus_next") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_RIGHT_SHOULDER):
		get_viewport().set_input_as_handled()
		_select_cycle(1)
	elif event.is_action_pressed("ui_focus_prev") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_LEFT_SHOULDER):
		get_viewport().set_input_as_handled()
		_select_cycle(-1)
	else:
		var direction := Vector2i.ZERO
		if event.is_action_pressed("ui_left"):
			direction = Vector2i(-1, 0)
		elif event.is_action_pressed("ui_right"):
			direction = Vector2i(1, 0)
		elif event.is_action_pressed("ui_up"):
			direction = Vector2i(0, -1)
		elif event.is_action_pressed("ui_down"):
			direction = Vector2i(0, 1)
		if direction != Vector2i.ZERO:
			get_viewport().set_input_as_handled()
			if _sel < 0:
				_sel = _pnodes.size()
				_refresh_cursor()
			# Sin agarrar: la cruceta/stick solo MARCA otra placa (en cualquier dirección, nunca mueve nada).
			# Agarrada (A): la cruceta la desliza en su sentido; hacia el otro lado no pasa nada. A otra vez la suelta.
			if not _grabbed:
				_select_toward(direction)
			else:
				var slides_vertically: bool = _is_vertical(_sel)
				if (slides_vertically and direction.y != 0) or (not slides_vertically and direction.x != 0):
					_step_selected(direction)


# Pasa a la placa anterior (-1) o siguiente (1) de la lista; la roja es la última.
func _select_cycle(step: int) -> void:
	var count: int = _pnodes.size() + 1
	_sel = posmod((_sel if _sel >= 0 else count - 1) + step, count)
	_grabbed = false
	_refresh_cursor()


func _refresh_cursor_follow(index: int, pos_f: float) -> void:
	if _cursor == null:
		return
	var rect: Rect2 = _rect_of(index, pos_f)
	_cursor.position = rect.position - Vector2(3, 3)


# La placa marcada se mueve UNA casilla si el sentido es el suyo y el camino está libre.
func _step_selected(direction: Vector2i) -> void:
	if _sel < 0:
		return
	var vertical: bool = _is_vertical(_sel)
	var step: int = direction.y if vertical else direction.x
	if step == 0:
		return
	var target: int = _pos_of(_sel) + step
	var limits: Vector2i = _range_of(_sel)
	if target < limits.x or target > limits.y:
		return
	_set_pos(_sel, target)
	_place_node(_sel, float(target), true)
	_refresh_cursor()
	_after_move()


# Marca la placa más cercana en esa dirección.
func _select_toward(direction: Vector2i) -> void:
	if _sel < 0:
		_sel = _pnodes.size()
		_refresh_cursor()
		return
	var origin: Vector2 = _rect_of(_sel, float(_pos_of(_sel))).get_center()
	var best: int = -1
	var best_score: float = INF
	for i in range(_pnodes.size() + 1):
		if i == _sel:
			continue
		var offset: Vector2 = _rect_of(i, float(_pos_of(i))).get_center() - origin
		var along: float = offset.dot(Vector2(direction))
		if along <= 4.0:
			continue
		var across: float = absf(offset.dot(Vector2(-direction.y, direction.x)))
		var score: float = along + across * 1.4
		if score < best_score:
			best_score = score
			best = i
	if best >= 0:
		_sel = best
		_refresh_cursor()


func _after_move() -> void:
	AudioLandscape.cue(&"impact", global_position)
	if _red_c <= 0 and not _won:
		_win()


func _win() -> void:
	_won = true
	_grabbed = false
	_refresh_cursor()
	if _cursor != null:
		_cursor.visible = false
	# La placa roja llegó al borde izquierdo: el pasador salió de la argolla. Pausa breve para verlo y se abre la jaula.
	var done := _layer.create_tween()
	done.tween_interval(0.8)
	done.tween_callback(_finish_win)


func _finish_win() -> void:
	_close_panel()
	_solve()


func _restart() -> void:
	if _won or _pnodes.is_empty():
		return
	for i in range(plate_layout.size() / 4):
		var vertical: bool = plate_layout[i * 4 + 3] == 1
		_ppos[i] = plate_layout[i * 4 + 1] if vertical else plate_layout[i * 4]
	_red_c = red_start_col
	_grabbed = false
	_drag_index = -1
	_refresh_all(true)


func _close_panel() -> void:
	_pnodes = []
	_ppos = []
	_pfix = []
	_plen = []
	_pvert = []
	_pin_nodes = []
	_red_node = null
	_bone_node = null
	_cursor = null
	_holder = null
	_sel = -1
	_grabbed = false
	_drag_index = -1
	super._close_panel()
