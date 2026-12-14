extends Control
## FIN DE CAPÍTULO. Se ve igual que los créditos del menú (pergamino con texto que avanza despacio),
## pero cuenta cómo termina la historia del Capítulo 1. Abajo hay tres botones:
## volver al menú, empezar de nuevo o ir al mapa.
## El texto se cambia en LINES. Tipos: h = encabezado, t = texto, q = frase destacada, s = espacio, v = sello de Valkyra.

const SPEED: float = 26.0
const IDLE_BEFORE_RESUME: float = 3.0

const LINES := [
	["q", "Fin del Capítulo 1"],
	["s", ""],
	["t", "El lobo cayó y el cuento de Caperucita llegó a su final.\nEse capítulo ya no se está escribiendo: está terminado."],
	["s", ""],
	["t", "Pero los autores no se marcharon.\nSiguen detrás de cada página, y seguirán intentando\nque sus obras no vuelvan a ser ensuciadas."],
	["s", ""],
	["q", "No soltarán a los personajes."],
	["t", "Los mantendrán a su lado, entre líneas, porque serán\nlos primeros en abrir los ojos."],
	["s", ""],
	["t", "Elliot, Jhon y Thomas comprendieron que el lobo era más que una bestia:\nel guardián de lo que el relato decidió olvidar."],
	["s", ""],
	["h", "La historia terminó. La lucha por cuidarla, no."],
	["t", "Una página se cierra. Otra espera."],
	["s", ""],
	["t", "Un juego de"],
	["v", ""],
	["s", ""],
	["s", ""],
]

## Texto del final del Cuento II (Hansel y Gretel). Mismo formato que LINES.
const LINES_2 := [
	["q", "Fin del Capítulo 2"],
	["s", ""],
	["t", "El horno se apagó con la vieja adentro.\nLa casa de dulces se derrumbó como se derrumba el azúcar: sin hacer ruido."],
	["s", ""],
	["t", "Hansel y Gretel volvieron a casa con los bolsillos llenos.\nEl padre los esperaba en la puerta. La madre, no."],
	["s", ""],
	["q", "Nadie preguntó adónde se había ido."],
	["t", "Nadie preguntó por qué la vieja tenía su misma voz."],
	["s", ""],
	["t", "Mara guardó una página más: la primera versión, la que dice «madre»\ny no «madrastra». La que alguien raspó para que el cuento doliera menos."],
	["s", ""],
	["h", "Lo borrado no desaparece. Solo espera."],
	["t", "Una página se cierra. Otra espera."],
	["s", ""],
	["t", "Un juego de"],
	["v", ""],
	["s", ""],
	["s", ""],
]

## Texto del final del Cuento III (La Bella Durmiente, versión de Basile). Mismo formato que LINES.
const LINES_3 := [
	["q", "Fin del Capítulo 3"],
	["s", ""],
	["t", "La hoguera del patio ardió sin la mujer que iba a quemar.\nLa reina que la encendió no volvió a pedir ningún plato."],
	["s", ""],
	["t", "Sol y Luna crecieron en el palacio. El cocinero, también:\nfue el único que se atrevió a raspar una palabra para salvar dos vidas."],
	["s", ""],
	["q", "«A quien tiene suerte, el bien le llega aunque duerma.»"],
	["t", "Eso escribió Basile. Talía no lo llamó suerte."],
	["s", ""],
	["t", "Stephy guardó la página más vieja: la de la astilla, la del rey que no pidió permiso.\nLa que otros cambiaron por un beso y cien años de sueño. Ella sabe por qué."],
	["s", ""],
	["h", "Lo que se cuenta bonito también se cuenta para que no se vea."],
	["t", "Una página se cierra. Otra espera."],
	["s", ""],
	["t", "Un juego de"],
	["v", ""],
	["s", ""],
	["s", ""],
]

## Cuento que acaba de terminar (lo dice GameSession.last_story) y si hay uno siguiente con escenas.
var _story: int = 1

var _scroll: ScrollContainer
var _position: float = 0.0
var _idle: float = 0.0


func _ready() -> void:
	_story = GameSession.last_story
	GameSession.complete_chapter()
	AudioLandscape.hush(.1, 2)
	# El pergamino de los créditos (mismo módulo de interfaz), con fondo y velo del menú (nodos de la escena).
	var parts: Dictionary = UIKit.parchment(Vector2(1000, 660))
	add_child(parts.root)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	(parts.content as MarginContainer).add_child(box)

	var title: Control = UIKit.banner("Fin del capítulo · no todo lo escrito permanece", 78)
	if title == null:
		title = UIKit.ink_label("Fin del capítulo", 30, UIKit.INK_RED)
		(title as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	# El texto no toma el foco: el mando queda siempre sobre los botones.
	_scroll.focus_mode = Control.FOCUS_NONE
	box.add_child(_scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	_scroll.add_child(column)
	for line in (LINES_3 if _story == 3 else (LINES_2 if _story == 2 else LINES)):
		column.add_child(_make_line(line[0], line[1]))

	# Botones: menú, empezar de nuevo, mapa.
	# Mismo diseño que el menú inicial; en dos columnas para que quepan en el pergamino y se vea cuál está elegido.
	var buttons := GridContainer.new()
	buttons.columns = 2
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	buttons.add_theme_constant_override("h_separation", 22)
	buttons.add_theme_constant_override("v_separation", 10)
	box.add_child(buttons)
	# Si hay un cuento siguiente con escenas, el primer botón lo empieza (Cuento I → Cuento II).
	var next_button: Button = null
	if not GameSession.parts_of_story(_story + 1).is_empty():
		next_button = _make_button("Ir al Cuento %d" % (_story + 1), "", _on_next_story_pressed)
		buttons.add_child(next_button)
	var to_menu := _make_button("Volver al menú", "btn_salir_menu", _on_menu_pressed)
	buttons.add_child(to_menu)
	buttons.add_child(_make_button("Nueva partida", "btn_nueva_partida", _on_restart_pressed))
	buttons.add_child(_make_button("Ir al mapa", "", _on_map_pressed))
	_buttons = buttons
	_link_buttons()
	if next_button != null:
		next_button.call_deferred("grab_focus")
	else:
		to_menu.call_deferred("grab_focus")


var _buttons: GridContainer


# Vecinos de foco explícitos (con vuelta al otro extremo): arriba/abajo cambian de fila y
# izquierda/derecha de columna, así todos los botones se alcanzan en ambos sentidos.
func _link_buttons() -> void:
	var list: Array = _buttons.get_children()
	var n: int = list.size()
	var cols: int = _buttons.columns
	for i in n:
		var b := list[i] as Button
		b.focus_mode = Control.FOCUS_ALL
		var down: int = i + cols
		if down >= n:
			down = i % cols
		var up: int = i - cols
		if up < 0:
			up = i + cols * int((n - 1 - i) / cols)
		b.focus_neighbor_bottom = b.get_path_to(list[down])
		b.focus_neighbor_top = b.get_path_to(list[up])
		b.focus_neighbor_right = b.get_path_to(list[(i + 1) % n])
		b.focus_neighbor_left = b.get_path_to(list[(i - 1 + n) % n])
		b.focus_next = b.focus_neighbor_right
		b.focus_previous = b.focus_neighbor_left


# Botón con la imagen del juego si existe; si no (p. ej. "Ir al mapa"), un botón de pergamino liso.
func _make_button(text: String, skin_key: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	if not UIKit.skin_menu_button(button, "", 58.0) and (skin_key == "" or not UIKit.skin_button(button, skin_key, 54)):
		# Sin recuadro: solo el texto en dorado, con el mismo tono que el resto del juego.
		button.flat = true
		button.custom_minimum_size = Vector2(190, 54)
		button.add_theme_color_override("font_color", Color("e6d6ae"))
		button.add_theme_color_override("font_hover_color", Color("fff1c9"))
		button.add_theme_color_override("font_pressed_color", Color("c9b27a"))
		button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(action)
	return button


func _make_line(kind: String, text: String) -> Control:
	if kind == "v":
		# Sello de Valkyra Studio (tools/logo_valkyra.gd).
		var seal := TextureRect.new()
		seal.texture = load("res://assets/ui/valkyra/valkyra_sello.png") as Texture2D
		seal.custom_minimum_size = Vector2(460, 206)
		seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		return seal
	if kind == "s":
		var gap := Control.new()
		gap.custom_minimum_size.y = 26
		return gap
	var font_size: int = 20
	var color: Color = UIKit.INK
	match kind:
		"h":
			font_size = 24
			color = UIKit.INK_RED
		"q":
			font_size = 30
			color = UIKit.INK_RED
	var label := UIKit.ink_label(text, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _process(delta: float) -> void:
	if _idle > 0.0:
		_idle -= delta
		_position = float(_scroll.scroll_vertical)
		return
	_position += SPEED * delta
	_scroll.scroll_vertical = int(_position)


# La rueda del ratón o las flechas toman el control del texto unos segundos.
func _input(event: InputEvent) -> void:
	var touched: bool = event is InputEventMouseButton and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN)
	if event is InputEventKey and event.pressed and event.keycode in [KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN]:
		touched = true
	if touched:
		_idle = IDLE_BEFORE_RESUME
		if event is InputEventKey:
			var step: float = 60.0 if event.keycode in [KEY_UP, KEY_DOWN] else 240.0
			var direction: float = -1.0 if event.keycode in [KEY_UP, KEY_PAGEUP] else 1.0
			_scroll.scroll_vertical = maxi(0, _scroll.scroll_vertical + int(step * direction))
	# Mando: arriba/abajo eligen entre los botones (el texto sigue subiendo solo); A / Interactuar pulsa el elegido.
	if not event is InputEventKey and (event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down")):
		var owner_now := get_viewport().gui_get_focus_owner()
		if owner_now == null or not is_ancestor_of(owner_now):
			var first := find_children("*", "Button", true, false)
			if not first.is_empty():
				(first[0] as Control).grab_focus()
				get_viewport().set_input_as_handled()
		return
	if (event.is_action_pressed("ui_accept") or event.is_action_pressed("interact")) and not event is InputEventMouseButton and _buttons != null:
		var focused := get_viewport().gui_get_focus_owner() as Button
		if focused == null or not _buttons.is_ancestor_of(focused):
			focused = _buttons.get_child(0) as Button
		get_viewport().set_input_as_handled()
		focused.pressed.emit()


func _on_menu_pressed() -> void:
	ScenePages.travel("res://scenes/main_menu.tscn")


# "Nueva partida" empieza el Cuento I otra vez desde la primera escena.
func _on_restart_pressed() -> void:
	GameSession.new_game()


func _on_next_story_pressed() -> void:
	GameSession.start_story(_story + 1)


func _on_map_pressed() -> void:
	ScenePages.travel("res://scenes/ui/map_screen.tscn")
