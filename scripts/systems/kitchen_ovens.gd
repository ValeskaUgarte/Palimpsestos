@tool
extends "res://scripts/systems/combination_lock.gd"
## LOS HORNOS DEL COCINERO (cuento 3, cocina del castillo). En la escena funciona igual que la cerradura (E para abrir,
## bandera al resolverlo, nodos que se esconden, líneas al acertar), pero el panel es una cocina:
##   - A la izquierda, la receta del cocinero escrita sobre la orden de la reina («los niños» raspado).
##   - Tres hornos (I, II, III). Toca un ingrediente de la repisa y después el horno donde va (tocar el horno sin nada en
##     la mano lo vacía). El termómetro de cada horno sube el fuego: apagado → lento → medio → vivo.
##   - «Hornear» prueba: lo que quedó bien sale cocinado en su bandeja; si todo está bien, se resuelve.
## Arte: assets/ui/acertijos/cocina/ (tools/recortar_cocina.gd). Todo se cambia en el Inspector.

const ART_KITCHEN := "res://assets/ui/acertijos/cocina/"
const ART_BUTTONS := "res://assets/ui/acertijos/cilindros/"
const FIRE_NAMES := ["apagado", "lento", "medio", "vivo"]
const ROMAN := ["I", "II", "III"]
## Tubo del termómetro dentro de termometro.png (px): se tapa según el fuego.
const TUBE := Rect2(50, 76, 34, 208)

@export_group("Hornos")
## Ingredientes de la repisa (id → crudo_<id>.png y plato_<id>.png) y su nombre.
@export var ingredients: Array[String] = ["res", "pollo", "pescado", "manzana", "zanahoria", "perejil", "queso", "cabrito"]
@export var ingredient_names: Array[String] = ["Carne de res", "Pollo", "Pescado", "Manzana", "Zanahorias", "Perejil", "Queso", "Cabrito"]
## Lo que va en cada horno (I, II, III) y con qué fuego (1 lento, 2 medio, 3 vivo).
@export var oven_items: Array[String] = ["cabrito", "zanahoria", "pollo"]
@export var oven_fire: PackedInt32Array = PackedInt32Array([1, 2, 3])
## Texto de la receta. La primera línea sale tachada (lo que el cocinero raspó).
@export var recipe_lines: Array[String] = [
	"los niños",
	"I. Lo que balaba, tierno.",
	"II. Lo que crece bajo tierra.",
	"III. Lo que tenía alas, bien dorado.",
	"«El cabrito pide paciencia; el ave, fuego que dore; las verduras, ni lo uno ni lo otro.»",
]
@export_group("")

var _held: String = ""
var _placed: Array = ["", "", ""]
var _fire: Array = [0, 0, 0]
var _shelf: Array = []          # TextureButton por ingrediente
var _oven_nodes: Array = []     # TextureButton de cada horno
var _oven_food: Array = []      # TextureRect con el ingrediente dentro del horno
var _covers: Array = []         # tapa del tubo de cada termómetro
var _fire_labels: Array = []
var _plates: Array = []         # plato cocinado en la bandeja de cada horno
var _held_label: Label = null
var _busy: bool = false


func _open_panel() -> void:
	get_tree().paused = true
	_prev_process_mode = process_mode
	process_mode = Node.PROCESS_MODE_ALWAYS
	_busy = false
	_layer = CanvasLayer.new()
	_layer.layer = 80
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.025, 0.015, 0.92)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	center.add_child(column)
	var heading := _label(title, 28, Color(0.96, 0.84, 0.55))
	heading.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	heading.add_theme_constant_override("outline_size", 6)
	column.add_child(heading)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	row.add_child(_build_recipe())
	_oven_nodes = []
	_oven_food = []
	_covers = []
	_fire_labels = []
	_plates = []
	for index in 3:
		row.add_child(_build_oven(index))

	# Repisa con los ingredientes crudos.
	var shelf := HBoxContainer.new()
	shelf.alignment = BoxContainer.ALIGNMENT_CENTER
	shelf.add_theme_constant_override("separation", 10)
	column.add_child(shelf)
	_shelf = []
	for index in ingredients.size():
		var id: String = ingredients[index]
		var button := _picture_button(load(ART_KITCHEN + "crudo_" + id + ".png") as Texture2D, null, Vector2(86, 66))
		button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		button.focus_mode = Control.FOCUS_ALL
		button.tooltip_text = _name_of(id)
		button.pressed.connect(_on_ingredient.bind(id))
		shelf.add_child(button)
		_shelf.append(button)
	_held_label = _label("Toca un ingrediente y después el horno donde va.", 17, Color(0.95, 0.88, 0.7))
	column.add_child(_held_label)
	_feedback = _label(instructions, 16, Color(0.86, 0.8, 0.68))
	column.add_child(_feedback)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 48)
	column.add_child(actions)
	var first: Control = null
	for spec in [["boton_probar", "Hornear", _test], ["boton_cerrar", "Cerrar", _close_panel]]:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		actions.add_child(box)
		var button := _picture_button(load(ART_BUTTONS + spec[0] + ".png") as Texture2D, null, Vector2(58, 58))
		button.focus_mode = Control.FOCUS_ALL
		button.pressed.connect(spec[2])
		box.add_child(button)
		var caption := _label(spec[1], 15, Color(0.95, 0.88, 0.7))
		caption.custom_minimum_size = Vector2.ZERO
		box.add_child(caption)
		if first == null:
			first = button
	_refresh_kitchen()
	(_shelf[0] as Control).call_deferred("grab_focus")


func _build_recipe() -> Control:
	var paper := TextureRect.new()
	paper.texture = load(ART_KITCHEN + "receta.png") as Texture2D
	paper.custom_minimum_size = Vector2(250, 420)
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_SCALE
	paper.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	margin.add_theme_constant_override("margin_top", 58)
	margin.add_theme_constant_override("margin_bottom", 66)
	paper.add_child(margin)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 6)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(text)
	var ink := Color(0.24, 0.14, 0.07)
	for i in recipe_lines.size():
		var line := _label(recipe_lines[i], 15, ink)
		line.custom_minimum_size = Vector2(186, 0)
		if i == 0:
			# Lo raspado: tachado y desvaído.
			line.add_theme_color_override("font_color", Color(0.45, 0.2, 0.12, 0.75))
			line.draw.connect(func() -> void:
				var y: float = line.size.y * 0.55
				line.draw_line(Vector2(line.size.x * 0.25, y), Vector2(line.size.x * 0.75, y), Color(0.45, 0.1, 0.06), 2.0))
		elif i == recipe_lines.size() - 1:
			line.add_theme_font_size_override("font_size", 13)
			line.add_theme_color_override("font_color", Color(0.38, 0.2, 0.1))
		text.add_child(line)
	return paper


func _build_oven(index: int) -> Control:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	cell.add_child(top)
	var tex := load(ART_KITCHEN + "horno_%d.png" % (index + 1)) as Texture2D
	var oven_size := Vector2(276.0 * tex.get_width() / tex.get_height(), 276)
	var oven := _picture_button(tex, null, oven_size)
	oven.focus_mode = Control.FOCUS_ALL
	oven.tooltip_text = "Horno " + ROMAN[index]
	oven.pressed.connect(_on_oven.bind(index))
	top.add_child(oven)
	_oven_nodes.append(oven)
	# Número en la placa ovalada de arriba.
	var number := _label(ROMAN[index], 26, Color(0.98, 0.86, 0.5))
	number.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	number.add_theme_constant_override("outline_size", 6)
	number.custom_minimum_size = Vector2.ZERO
	number.position = Vector2(0, oven_size.y * 0.15)
	number.size = Vector2(oven_size.x, oven_size.y * 0.14)
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oven.add_child(number)
	# El ingrediente, sobre la parrilla.
	var food := TextureRect.new()
	food.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	food.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	food.mouse_filter = Control.MOUSE_FILTER_IGNORE
	food.size = Vector2(oven_size.x * 0.42, oven_size.y * 0.16)
	food.position = Vector2(oven_size.x * 0.29, oven_size.y * 0.47)
	oven.add_child(food)
	_oven_food.append(food)
	# Termómetro: cada toque sube el fuego (y después de «vivo» se apaga).
	var thermo_tex := load(ART_KITCHEN + "termometro.png") as Texture2D
	var thermo_size := Vector2(46, 46.0 * thermo_tex.get_height() / thermo_tex.get_width())
	var thermo := _picture_button(thermo_tex, null, thermo_size)
	thermo.focus_mode = Control.FOCUS_ALL
	thermo.tooltip_text = "Fuego del horno " + ROMAN[index]
	thermo.size_flags_vertical = Control.SIZE_SHRINK_END
	thermo.pressed.connect(_on_thermometer.bind(index))
	top.add_child(thermo)
	var factor: float = thermo_size.x / float(thermo_tex.get_width())
	var cover := ColorRect.new()
	cover.color = Color(0.07, 0.035, 0.02)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.position = TUBE.position * factor
	cover.size = TUBE.size * factor
	thermo.add_child(cover)
	cover.set_meta("full", cover.size.y)
	_covers.append(cover)
	# Bandeja: aquí sale el plato cocinado.
	var tray := TextureRect.new()
	tray.texture = load(ART_KITCHEN + "bandeja.png") as Texture2D
	tray.custom_minimum_size = Vector2(190, 58)
	tray.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tray.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tray.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cell.add_child(tray)
	var plate := TextureRect.new()
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.position = Vector2(45, -12)
	plate.size = Vector2(100, 64)
	tray.add_child(plate)
	_plates.append(plate)
	var fire := _label("", 15, Color(0.95, 0.75, 0.45))
	fire.custom_minimum_size = Vector2(190, 0)
	fire.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cell.add_child(fire)
	_fire_labels.append(fire)
	return cell


func _name_of(id: String) -> String:
	var index := ingredients.find(id)
	return ingredient_names[index] if index >= 0 and index < ingredient_names.size() else id.capitalize()


func _on_ingredient(id: String) -> void:
	if _busy:
		return
	_held = "" if _held == id else id
	_refresh_kitchen()


func _on_oven(index: int) -> void:
	if _busy:
		return
	if _held != "":
		_placed[index] = _held
		_held = ""
	else:
		_placed[index] = ""
	(_plates[index] as TextureRect).texture = null
	_feedback.text = ""
	_refresh_kitchen()


func _on_thermometer(index: int) -> void:
	if _busy:
		return
	_fire[index] = posmod(int(_fire[index]) + 1, FIRE_NAMES.size())
	(_plates[index] as TextureRect).texture = null
	_feedback.text = ""
	_refresh_kitchen()


func _refresh_kitchen() -> void:
	for index in _shelf.size():
		var selected: bool = ingredients[index] == _held
		(_shelf[index] as CanvasItem).self_modulate = Color(1.45, 1.3, 0.95) if selected else Color.WHITE

	for index in _oven_nodes.size():
		var id: String = _placed[index]
		(_oven_food[index] as TextureRect).texture = load(ART_KITCHEN + "crudo_" + id + ".png") as Texture2D if id != "" else null
		var level: int = int(_fire[index])
		# El horno brilla más con más fuego.
		(_oven_nodes[index] as CanvasItem).self_modulate = Color(1, 1, 1).lerp(Color(1.35, 1.0, 0.75), level / 3.0)
		var cover := _covers[index] as ColorRect
		var full_h: float = float(cover.get_meta("full", cover.size.y))
		cover.size.y = full_h * (1.0 - level / 3.0)
		(_fire_labels[index] as Label).text = "Horno %s · fuego %s" % [ROMAN[index], FIRE_NAMES[level]]
	if _held_label != null:
		_held_label.text = ("En la mano: %s. Toca un horno." % _name_of(_held)) if _held != "" else "Toca un ingrediente y después el horno donde va."


## Prueba lo que hay en los hornos (lo usan el panel y las pruebas automáticas).
func try_kitchen(placed: Array, fire: Array) -> bool:
	for index in oven_items.size():
		if String(placed[index]) != oven_items[index] or int(fire[index]) != oven_fire[index]:
			return false
	return true


func _test() -> void:
	if _busy or _layer == null:
		return
	var message := ""
	for index in oven_items.size():
		var id: String = _placed[index]
		var level: int = int(_fire[index])
		var right: bool = id == oven_items[index] and level == oven_fire[index]
		var plate := _plates[index] as TextureRect
		plate.texture = load(ART_KITCHEN + "plato_" + id + ".png") as Texture2D if right and ResourceLoader.exists(ART_KITCHEN + "plato_" + id + ".png") else null
		if right or message != "":
			continue
		if id == "":
			message = "El horno %s está vacío." % ROMAN[index]
		elif id != oven_items[index]:
			message = "Cocinero-«¿%s en el horno %s? Eso no es lo que dice la receta.»" % [_name_of(id), ROMAN[index]]
		elif level == 0:
			message = "El horno %s está apagado." % ROMAN[index]
		elif level < oven_fire[index]:
			message = "Cocinero-«Así, lo del horno %s queda crudo.»" % ROMAN[index]
		else:
			message = "Cocinero-«Así, lo del horno %s se quema.»" % ROMAN[index]
	if message != "":
		_feedback.text = message.replace("Cocinero-", "El cocinero: ") if message.begins_with("Cocinero-") else message
		return
	# Todo bien: se ven los tres platos un momento y se resuelve.
	_busy = true
	_feedback.text = "Los tres hornos huelen a cena de rey."
	var wait := _layer.create_tween()
	wait.tween_interval(1.4)
	wait.tween_callback(func() -> void:
		_close_panel()
		_solve())


func _close_panel() -> void:
	_shelf = []
	_oven_nodes = []
	_oven_food = []
	_covers = []
	_fire_labels = []
	_plates = []
	_held_label = null
	_held = ""
	super._close_panel()
