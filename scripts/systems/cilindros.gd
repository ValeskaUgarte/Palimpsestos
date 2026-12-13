extends Area2D
## BAÚL DE LOS CILINDROS (escena 1): PUZLE DE COMBINACIÓN.
##
## En el bosque, una nota (E para leerla) dice lo que hay que girar:
##   «Lo que la siguió. Lo que la distrajo. Lo que cantaba. Lo que llevaba.»
## Cada cilindro muestra un símbolo del camino. Con E (o clic) en el baúl se abre el panel.
## Cada cilindro de bronce gira (▲▼, clic arriba/abajo, rueda del ratón o ▲▼ del mando) y sus símbolos grabados ruedan
## por la cara curva (scripts/ui/cilindro_giratorio.gd). Sobre cada uno, su pregunta en un pergamino. ✓ (o E / A con un
## cilindro elegido) prueba la combinación. Arte en assets/ui/acertijos/cilindros/ (tools/recortar_cilindros.gd).
## Al acertar, el baúl del panel se abre: se habilita la salida hacia la escena 2 y se activa el portal.

const FLAG_SOLVED := "mesa_escena1"
## Fichas de cada cilindro. La combinación (lo que la siguió, lo que la distrajo, lo que cantaba, lo que llevaba):
## huella, flores, pájaro (lo que cantaba era el ave, no la pluma), pastel.
const ART := "res://assets/ui/acertijos/cilindros/"
const SYMBOLS_PER_CYLINDER := [
	["huella", "luna", "arbol", "garras"],
	["flores", "hoja", "hongo", "rama"],
	["pluma", "pajaro", "hojas", "ramita"],
	["pastel", "pocion", "tarta", "pan"],
]
const SYMBOL_NAMES := {"huella": "Huella", "luna": "Luna", "arbol": "Árbol", "garras": "Garras", "flores": "Flores",
	"hoja": "Hoja", "hongo": "Hongo", "rama": "Rama", "pluma": "Pluma", "pajaro": "Pájaro", "hojas": "Hojas", "ramita": "Ramita",
	"pastel": "Pastel", "pocion": "Poción", "tarta": "Tarta", "pan": "Pan"}
const QUESTIONS := ["pregunta_siguio", "pregunta_distrajo", "pregunta_cantaba", "pregunta_llevaba"]
const SOLUTION := ["huella", "flores", "pajaro", "pastel"]
## Con qué ficha empieza cada cilindro (ninguno en la respuesta).
const START := [2, 1, 3, 2]
## Cara de los 4 cilindros chicos en el dibujo del baúl (píxeles de baul_cerrado.png / baul_abierto.png). Encima se
## pintan los símbolos elegidos: el dibujo original trae grabada la respuesta.
const CHEST_DRUMS_CLOSED := [Rect2(202, 222, 48, 100), Rect2(278, 218, 46, 102), Rect2(353, 215, 47, 100), Rect2(425, 210, 44, 97)]
const CHEST_DRUMS_OPEN := [Rect2(113, 233, 47, 95), Rect2(186, 230, 48, 97), Rect2(258, 227, 49, 96), Rect2(335, 224, 44, 91)]

@export var exit_path: NodePath = ^"../ChapterExit"
@export var portal_path: NodePath = ^"../StoryPortal"
@export var chest_texture: Texture2D = preload("res://assets/ui/acertijos/cilindros/baul_cerrado.png")
## El baúl abierto (se ve en el bosque después de resolverlo).
@export var chest_open_texture: Texture2D = preload("res://assets/ui/acertijos/cilindros/baul_abierto.png")
@export var chest_width: float = 300.0

var _solved: bool = false
var _near: bool = false
var _layer: CanvasLayer = null
var _cylinders: Array = []   # índice de símbolo elegido en cada cilindro
var _reels: Array = []       # CilindroGiratorio de cada cilindro
var _names: Array = []       # Label con el nombre del símbolo
var _feedback: Label = null
var _panel_chest: TextureRect = null
var _chest_drums: Array = []   # cilindros chicos sobre el baúl del panel
var _engravings: Array = []    # grabados de cada cilindro (para el baúl del bosque)
var _brass: Texture2D = null
var _last_hint: int = -100000


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if get_node_or_null("CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 130.0
		shape.shape = circle
		add_child(shape)
	collision_layer = 0
	collision_mask = 2
	var exit := get_node_or_null(exit_path)
	if GameSession.has_flag(FLAG_SOLVED):
		_solved = true
		queue_redraw()
		if exit != null:
			exit.set_deferred("monitoring", true)
		_activate_portal.call_deferred()
	elif exit != null:
		exit.set_deferred("monitoring", false)
	_cylinders = START.duplicate()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_near = true
		var now: int = Time.get_ticks_msec()
		if now - _last_hint > 4000:
			_last_hint = now
			var presentation := get_parent().get_node_or_null("ChapterPresentation")
			if presentation != null and presentation.has_method("rewrite"):
				presentation.rewrite("E · abrir el baúl" if not _solved else "El baúl ya está abierto.")


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_near = false


func _unhandled_input(event: InputEvent) -> void:
	if _solved or not _near or _layer != null:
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
	dim.color = Color(0.04, 0.025, 0.015, 0.9)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	center.add_child(column)
	# Título sobre la placa de madera.
	var title := TextureRect.new()
	title.texture = load(ART + "placa_titulo.png") as Texture2D
	title.custom_minimum_size = Vector2(380, 82)
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var title_text := _label("El baúl de los cilindros", 22, Color(0.96, 0.88, 0.68))
	title_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title_text.add_theme_constant_override("outline_size", 6)
	title.add_child(title_text)
	column.add_child(title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	column.add_child(row)
	# El baúl (cerrado; se abre al acertar).
	_panel_chest = TextureRect.new()
	_panel_chest.texture = chest_texture
	_panel_chest.custom_minimum_size = Vector2(230, 170)
	_panel_chest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_panel_chest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_panel_chest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_panel_chest.pivot_offset = Vector2(115, 85)
	row.add_child(_panel_chest)
	# Flechas ▲▼: las del arte giradas.
	var up_tex := _rotated(ART + "flecha_izq.png", true)
	var down_tex := _rotated(ART + "flecha_izq.png", false)
	_reels = []
	_names = []
	var drum: Texture2D = load(ART + "cilindro_vacio.png") as Texture2D
	for index in 4:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		row.add_child(cell)
		# La pregunta de este cilindro, en su pergamino.
		var question := TextureRect.new()
		question.texture = load(ART + QUESTIONS[index] + ".png") as Texture2D
		question.custom_minimum_size = Vector2(205, 178)
		question.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		question.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.add_child(question)
		var up := _art_button(up_tex, Vector2(54, 36))
		cell.add_child(up)
		# El cilindro que gira.
		var reel := CilindroGiratorio.new()
		reel.drum_texture = drum
		var textures: Array[Texture2D] = []
		for id in SYMBOLS_PER_CYLINDER[index]:
			textures.append(load(ART + "grabado_" + String(id) + ".png") as Texture2D)
		reel.symbols = textures
		reel.custom_minimum_size = Vector2(150, 168)
		reel.set_selected(int(_cylinders[index]))
		reel.turned.connect(_on_reel_turned.bind(index))
		reel.gui_input.connect(_on_reel_input.bind(reel))
		cell.add_child(reel)
		_reels.append(reel)
		up.pressed.connect(reel.turn.bind(-1))
		var down := _art_button(down_tex, Vector2(54, 36))
		down.pressed.connect(reel.turn.bind(1))
		cell.add_child(down)
		var name_label := _label("", 19, Color(0.96, 0.9, 0.76))
		name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		name_label.add_theme_constant_override("outline_size", 4)
		cell.add_child(name_label)
		_names.append(name_label)
		# Su cilindro chico en el baúl gira con él.
		var small := CilindroGiratorio.new()
		small.follow = reel
		small.show_drum = false
		small.drum_texture = drum
		small.symbols = textures
		small.set_selected(int(_cylinders[index]))
		_panel_chest.add_child(small)
		_chest_drums.append(small)
	_panel_chest.resized.connect(_place_chest_drums)
	_place_chest_drums.call_deferred()
	_refresh()

	_feedback = _label("Gira los cilindros hasta formar lo que dice la nota.", 15, Color(0.86, 0.8, 0.68))
	column.add_child(_feedback)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 48)
	column.add_child(actions)
	for spec in [["boton_probar", "Probar", _test], ["boton_cerrar", "Cerrar", _close_panel]]:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		actions.add_child(box)
		var button := _art_button(load(ART + spec[0] + ".png") as Texture2D, Vector2(60, 60))
		button.focus_mode = Control.FOCUS_ALL
		button.tooltip_text = spec[1]
		button.pressed.connect(spec[2])
		box.add_child(button)
		box.add_child(_label(spec[1], 14, Color(0.9, 0.86, 0.78)))
	column.add_child(_label("▲▼ girar · ◀▶ cambiar de cilindro · E / A probar · Esc / B cerrar", 12, Color(0.7, 0.66, 0.58)))
	(_reels[0] as Control).call_deferred("grab_focus")


# Coloca los cilindros chicos sobre los del dibujo del baúl (cerrado o abierto) según cómo se ve la imagen.
func _place_chest_drums() -> void:
	if _panel_chest == null or _panel_chest.texture == null:
		return
	var tex_size := _panel_chest.texture.get_size()
	var k: float = minf(_panel_chest.size.x / tex_size.x, _panel_chest.size.y / tex_size.y)
	var offset := (_panel_chest.size - tex_size * k) * 0.5
	var rects: Array = CHEST_DRUMS_OPEN if _panel_chest.texture == chest_open_texture else CHEST_DRUMS_CLOSED
	for i in mini(_chest_drums.size(), rects.size()):
		var r: Rect2 = rects[i]
		var mini_reel := _chest_drums[i] as Control
		mini_reel.position = offset + r.position * k
		mini_reel.size = r.size * k


# Flecha del arte girada para que apunte arriba (o abajo).
func _rotated(path: String, up: bool) -> Texture2D:
	var img := (load(path) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.rotate_90(CLOCKWISE if up else COUNTERCLOCKWISE)
	return ImageTexture.create_from_image(img)


# Botón con una pieza del arte (flecha, ✓, ✗): se aclara al pasar el ratón o con el foco (mando, teclado).
# Las flechas no toman el foco: con el mando se gira el cilindro elegido con ▲▼.
func _art_button(texture: Texture2D, button_size: Vector2) -> TextureButton:
	var button := TextureButton.new()
	button.texture_normal = texture
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.custom_minimum_size = button_size
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.pivot_offset = button_size * 0.5
	var lit := func(on: bool) -> void:
		button.modulate = Color(1.35, 1.25, 1.05) if on else Color.WHITE
		button.scale = Vector2.ONE * (1.12 if on else 1.0)
	button.focus_entered.connect(lit.bind(true))
	button.focus_exited.connect(lit.bind(false))
	button.mouse_entered.connect(lit.bind(true))
	button.mouse_exited.connect(func() -> void: lit.call(button.has_focus()))
	return button


# Con un cilindro elegido: E / A prueba la combinación y Esc / B cierra.
func _on_reel_input(event: InputEvent, reel: Control) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		reel.accept_event()
		_test()
	elif event.is_action_pressed("ui_cancel"):
		reel.accept_event()
		_close_panel()


func _on_reel_turned(_step: int, index: int) -> void:
	_cylinders[index] = (_reels[index] as CilindroGiratorio).selected()
	if _feedback != null and not _solved:
		_feedback.text = ""
	AudioLandscape.cue(&"ui_accept")
	_refresh()


func _turn(index: int, step: int) -> void:
	if index < _reels.size():
		(_reels[index] as CilindroGiratorio).turn(step)
	else:
		_cylinders[index] = posmod(int(_cylinders[index]) + step, (SYMBOLS_PER_CYLINDER[index] as Array).size())


func _symbol(index: int) -> String:
	return SYMBOLS_PER_CYLINDER[index][_cylinders[index]]


func _refresh() -> void:
	for index in _names.size():
		var id: String = _symbol(index)
		(_names[index] as Label).text = SYMBOL_NAMES.get(id, id)


func _test() -> void:
	if _solved:
		return
	for index in 4:
		if _symbol(index) != SOLUTION[index]:
			if _feedback != null:
				_feedback.text = "El baúl no cede. Algo no coincide con la nota."
				_feedback.add_theme_color_override("font_color", Color(1.0, 0.62, 0.5))
			AudioLandscape.cue(&"rune_error")
			_shake_chest()
			return
	_solve()


# El baúl tiembla (combinación equivocada).
func _shake_chest() -> void:
	if _panel_chest == null:
		return
	var tween := _panel_chest.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for dx in [-8.0, 8.0, -5.0, 5.0, 0.0]:
		tween.tween_property(_panel_chest, "rotation", deg_to_rad(dx * 0.4), 0.05)


func _solve() -> void:
	_solved = true
	queue_redraw()
	GameSession.set_flag(FLAG_SOLVED)
	AudioLandscape.cue(&"puzzle_complete")
	var exit := get_node_or_null(exit_path)
	if exit != null:
		exit.set_deferred("monitoring", true)
	_activate_portal()
	GameSession.checkpoint(get_parent())
	if _layer == null:
		_after_solve()
		return
	# En el panel: los cilindros quedan fijos y el baúl se abre; después se cierra solo.
	for reel in _reels:
		(reel as CilindroGiratorio).locked = true
	if _feedback != null:
		_feedback.text = "¡Clic! El baúl se abre."
		_feedback.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	if _panel_chest != null and chest_open_texture != null:
		_panel_chest.texture = chest_open_texture
		_place_chest_drums()
		var tween := _panel_chest.create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(_panel_chest, "scale", Vector2.ONE * 1.12, 0.18)
		tween.parallel().tween_property(_panel_chest, "modulate", Color(1.4, 1.25, 0.95), 0.18)
		tween.tween_property(_panel_chest, "scale", Vector2.ONE, 0.3)
		tween.parallel().tween_property(_panel_chest, "modulate", Color.WHITE, 0.5)
	get_tree().create_timer(1.6, true).timeout.connect(_after_solve)


func _after_solve() -> void:
	_close_panel()
	DialogueManager.show_dialogue([
		"Elliot: Dentro, un papel con la letra de la abuela: el camino corto, marcado con una piedra.",
		"Elliot: La niña lo siguió desde el principio. Algo la desvió y algo la siguió.",
	], "Elliot")
	Autores.say(["Los autores: el papel estuvo siempre ahí. Nadie quiso abrir el baúl."])


func _activate_portal() -> void:
	var portal := get_node_or_null(portal_path)
	if portal != null and portal.has_method("activate"):
		portal.activate()


func _close_panel() -> void:
	if _layer != null:
		_layer.queue_free()
		_layer = null
	_reels = []
	_names = []
	_chest_drums = []
	_feedback = null
	_panel_chest = null
	get_tree().paused = false
	queue_redraw()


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
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _draw() -> void:
	# Cerrado hasta resolverlo; después, abierto.
	var texture: Texture2D = chest_open_texture if _solved and chest_open_texture != null else chest_texture
	if texture == null:
		return
	var ratio := float(texture.get_height()) / float(texture.get_width())
	var origin := Vector2(-chest_width * 0.5, -chest_width * ratio)
	draw_texture_rect(texture, Rect2(origin, Vector2(chest_width, chest_width * ratio)), false)
	# Los cilindros chicos muestran lo elegido (resuelto: la combinación); el dibujo trae grabada la respuesta.
	if _engravings.is_empty():
		_brass = load(ART + "cilindro_vacio.png") as Texture2D
		for list in SYMBOLS_PER_CYLINDER:
			var row: Array = []
			for id in list:
				row.append(load(ART + "grabado_" + String(id) + ".png") as Texture2D)
			_engravings.append(row)
	var k: float = chest_width / float(texture.get_width())
	var rects: Array = CHEST_DRUMS_OPEN if texture == chest_open_texture else CHEST_DRUMS_CLOSED
	for i in 4:
		var r: Rect2 = rects[i]
		var shown: int = 0 if _solved else int(_cylinders[i])
		CilindroGiratorio.draw_face(self, Rect2(origin + r.position * k, r.size * k), float(shown), _engravings[i], _brass,
			Rect2(66, 62, 90, 136))
