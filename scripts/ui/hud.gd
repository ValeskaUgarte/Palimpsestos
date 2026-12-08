extends CanvasLayer

@onready var bar: TextureProgressBar = $HealthBar
@onready var label: Label = $HealthBar/HealthLabel

# Bajo la barra de vida: cansancio, miedo y poder. El mapa pequeño va arriba a la derecha, junto a la mochila;
# los objetos recogidos se anuncian debajo de la mochila (scripts/ui/backpack.gd).
const MINIMAP_SIZE := Vector2(96, 64)
const BACKPACK_ICON_REGION := Rect2(0, 0, 190, 195)
var _fatigue_bar: ProgressBar = null
var _fear_bar: ProgressBar = null
var _minimap: StoryTile = null
var _minimap_story: int = 1
var _route_clock: float = 0.0


func _ready() -> void:
	_build_shortcuts()
	_build_status_widgets()


func _process(delta: float) -> void:
	if _fatigue_bar != null:
		_fatigue_bar.value = PlayerStatus.energy()  # la barra muestra la ENERGÍA que queda (llena = descansado)
		_fear_bar.value = PlayerStatus.fear()
	_update_power_bar()
	# Cada medio segundo se anota hasta dónde ha llegado Elliot y se actualiza el mapa pequeño.
	_route_clock += delta
	if _route_clock >= 0.5:
		_route_clock = 0.0
		_update_route()


## En celular (pantalla táctil) el mapa y la mochila de arriba se agrandan esto, para tocarlos con el dedo.
const TOUCH_ICON_SCALE := 1.35

func _touch_scale() -> float:
	return TOUCH_ICON_SCALE if DisplayServer.is_touchscreen_available() else 1.0


# Barra superior derecha: mapa pequeño y mochila, uno al lado del otro.
func _build_shortcuts() -> void:
	var row := HBoxContainer.new()
	row.name = "AtajosSuperiores"
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	row.offset_left = -360.0
	row.offset_right = -24.0
	row.offset_top = 24.0
	row.offset_bottom = 24.0 + 64.0 * _touch_scale()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	_build_minimap(row)
	var backpack := TextureButton.new()
	# El PNG trae la palabra «Mochila» dibujada: se recorta solo el medallón con la mochila (sin texto).
	var atlas := AtlasTexture.new()
	atlas.atlas = load("res://assets/ui/nuevos/botones_texto/mochila.png") as Texture2D
	atlas.region = BACKPACK_ICON_REGION
	backpack.texture_normal = atlas
	backpack.ignore_texture_size = true
	backpack.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	backpack.custom_minimum_size = Vector2(64, 64) * _touch_scale()
	backpack.focus_mode = Control.FOCUS_NONE
	backpack.tooltip_text = "Mochila [I]"
	backpack.pressed.connect(_on_backpack_pressed)
	row.add_child(backpack)


# Mapa pequeño de Caperucita (clic = abrir el mapa grande).
func _build_minimap(row: Control) -> void:
	_minimap = StoryTile.new()
	# Tarjeta y escenas del cuento que se está jugando (cuento I, cuento II...).
	var level_path: String = get_parent().scene_file_path if get_parent() != null else ""
	_minimap_story = GameSession.story_of_level(level_path)
	var tile_path: String = "res://assets/ui/kit/mapa_cuento%d.png" % _minimap_story
	_minimap.texture = load(tile_path if ResourceLoader.exists(tile_path) else "res://assets/ui/kit/mapa_cuento1.png") as Texture2D
	_minimap.story = _minimap_story
	var minimap_marks: Array[float] = []  # un punto por escena jugable del cuento
	for index in GameSession.parts_of_story(_minimap_story):
		minimap_marks.append(float(GameSession.PARTS[index].mark))
	_minimap.marks = minimap_marks
	_minimap.custom_minimum_size = MINIMAP_SIZE * _touch_scale()
	_minimap.size = MINIMAP_SIZE * _touch_scale()
	_minimap.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_minimap)
	# Botón invisible encima del mapa pequeño: al pulsarlo se abre el mapa grande.
	var click := Button.new()
	click.flat = true
	click.focus_mode = Control.FOCUS_NONE
	click.tooltip_text = "Mapa"
	click.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	click.pressed.connect(_on_map_pressed)
	_minimap.add_child(click)
	_update_route()


# Barras finas de cansancio y miedo.
func _build_status_widgets() -> void:
	var column := VBoxContainer.new()
	column.name = "EstadoPersonaje"
	column.position = Vector2(30, 86)
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_fatigue_bar = _thin_bar(column, "Energía", Color(0.85, 0.62, 0.25), FRAME_FATIGUE, HOLE_FATIGUE)
	_fear_bar = _thin_bar(column, "Miedo", Color(0.55, 0.4, 0.8), FRAME_FEAR, HOLE_FEAR)
	_build_power_bar(column)


# BARRA DE PODER: bajo energía y miedo. Se llena al pegar; llena, el golpe poderoso NO sale solo:
# se activa con U, R1 o R3 del mando, Golpe + Patada a la vez, o tocando esta barra (celular).
# Imágenes: barra_poder.png (marco) y barra_poder_relleno.png. POWER_HOLE = hueco negro del marco, en px de la imagen.
const FRAME_POWER := "res://assets/ui/nuevos/barras/barra_poder.png"
const FILL_POWER := "res://assets/ui/nuevos/barras/barra_poder_relleno.png"
const POWER_FRAME_SIZE := Vector2(743, 157)
const POWER_HOLE := Rect2(172, 54, 464, 46)
const POWER_WIDTH := 150.0  # mismo ancho que las barras de energía y miedo
var _power_gauge: Control = null
var _power_clip: Control = null
var _power_fill: TextureRect = null
var _power_hint: Label = null

func _build_power_bar(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.name = "Poder"
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	# Su nombre a la izquierda, igual que "Energía" y "Miedo" (mismo ancho, así las tres barras quedan alineadas).
	var name_label := Label.new()
	name_label.text = "Poder"
	name_label.custom_minimum_size = Vector2(72, 0)
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", Color(0.93, 0.88, 0.74))
	name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	name_label.add_theme_constant_override("outline_size", 4)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_label)
	var factor: float = POWER_WIDTH / POWER_FRAME_SIZE.x
	_power_gauge = Control.new()
	_power_gauge.custom_minimum_size = POWER_FRAME_SIZE * factor
	_power_gauge.mouse_filter = Control.MOUSE_FILTER_STOP
	_power_gauge.tooltip_text = "Poder: U · R1 · Golpe + Patada"
	_power_gauge.gui_input.connect(_on_power_gauge_input)
	row.add_child(_power_gauge)
	var frame := TextureRect.new()
	frame.texture = load(FRAME_POWER) as Texture2D
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_power_gauge.add_child(frame)
	# El relleno va encima del hueco negro del marco; un recorte (clip) muestra solo la parte cargada.
	_power_clip = Control.new()
	_power_clip.clip_contents = true
	_power_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_power_clip.position = POWER_HOLE.position * factor
	_power_clip.size = Vector2(0.0, POWER_HOLE.size.y * factor)
	_power_gauge.add_child(_power_clip)
	_power_fill = TextureRect.new()
	_power_fill.texture = load(FILL_POWER) as Texture2D
	_power_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_power_fill.stretch_mode = TextureRect.STRETCH_SCALE
	_power_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_power_fill.size = POWER_HOLE.size * factor
	_power_clip.add_child(_power_fill)
	_power_hint = Label.new()
	_power_hint.add_theme_font_size_override("font_size", 12)
	_power_hint.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	_power_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_power_hint.add_theme_constant_override("outline_size", 5)
	_power_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_power_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_power_hint.hide()
	row.add_child(_power_hint)


func _update_power_bar() -> void:
	if _power_gauge == null:
		return
	var hero := get_tree().get_first_node_in_group("player")
	var has_power: bool = hero != null and hero.has_method("power_ready")
	_power_gauge.visible = has_power
	if not has_power:
		_power_hint.hide()
		return
	var ratio: float = clampf(float(hero.power_charge) / maxf(float(hero.power_charge_max), 1.0), 0.0, 1.0)
	var factor: float = POWER_WIDTH / POWER_FRAME_SIZE.x
	_power_clip.size.x = POWER_HOLE.size.x * factor * ratio
	var full: bool = hero.power_ready()
	# Llena: el relleno late y aparece el aviso con cómo activarla.
	_power_fill.modulate = Color(1, 1, 1).lerp(Color(1.6, 1.4, 1.0), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.01)) if full else Color(1, 1, 1)
	_power_hint.visible = full
	if full:
		_power_hint.text = "¡Toca la barra!" if DisplayServer.is_touchscreen_available() else "¡Poder! U · R1"


# Tocar o hacer clic en la barra llena lanza el golpe poderoso (pensado para el celular).
func _on_power_gauge_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if not pressed:
		return
	var hero := get_tree().get_first_node_in_group("player")
	if hero != null and hero.has_method("activate_power") and hero.activate_power():
		_power_gauge.accept_event()


# Barra de estado con el marco nuevo: la barra de progreso va detrás y el marco encima, por el hueco transparente.
# hole = (x, y, ancho, alto) del hueco dentro de la imagen del marco, medido en píxeles.
const GAUGE_WIDTH := 150.0
const FRAME_FATIGUE := "res://assets/ui/nuevos/barras/barra_cansancio.png"
const FRAME_FEAR := "res://assets/ui/nuevos/barras/barra_miedo.png"
const HOLE_FATIGUE := Rect2(59, 18, 165, 17)
const HOLE_FEAR := Rect2(60, 18, 162, 17)
const FRAME_SIZE := Vector2(258, 55)

func _thin_bar(parent: Control, title: String, color: Color, frame_path: String, hole: Rect2) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var name_label := Label.new()
	name_label.text = title
	name_label.custom_minimum_size = Vector2(72, 0)
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", Color(0.93, 0.88, 0.74))
	name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	name_label.add_theme_constant_override("outline_size", 4)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_label)
	var scale_factor := GAUGE_WIDTH / FRAME_SIZE.x
	var gauge := Control.new()
	gauge.custom_minimum_size = FRAME_SIZE * scale_factor
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gauge)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_left = hole.position.x / FRAME_SIZE.x
	bar.anchor_top = hole.position.y / FRAME_SIZE.y
	bar.anchor_right = (hole.position.x + hole.size.x) / FRAME_SIZE.x
	bar.anchor_bottom = (hole.position.y + hole.size.y) / FRAME_SIZE.y
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.04, 0.03, 0.6)
	bar.add_theme_stylebox_override("background", back)
	gauge.add_child(bar)
	var frame := TextureRect.new()
	frame.texture = load(frame_path) as Texture2D
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gauge.add_child(frame)
	return bar


# Anota el avance de Elliot en la escena actual (x dentro de los límites de la cámara) y lo dibuja en el mapa pequeño.
func _update_route() -> void:
	var scene := get_parent()
	if scene == null:
		return
	var index: int = GameSession.part_for_scene(scene)
	var hero := get_tree().get_first_node_in_group("player")
	var bounds = scene.get("camera_bounds")
	if index >= 0 and hero != null and bounds is Rect2:
		StoryTile.record(index, (hero.global_position.x - bounds.position.x) / maxf(bounds.size.x, 1.0))
	if _minimap != null:
		_minimap.progress = StoryTile.overall_progress(_minimap_story)


func _shortcut(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 40)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.03, 0.72)
	style.border_color = Color(0.85, 0.7, 0.4, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 14
	style.content_margin_right = 14
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color(0.96, 0.88, 0.68))
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(action)
	return button


func _on_backpack_pressed() -> void:
	Mochila.open_diary()


var _l2_down: bool = false


func _unhandled_input(event: InputEvent) -> void:
	var joy := event as InputEventJoypadButton
	# El mapa: botón Select / Back (o Share) del mando, o L2. R1 quedó para el PODER (más cómodo que R3).
	if joy != null and joy.pressed and joy.button_index == JOY_BUTTON_BACK:
		get_viewport().set_input_as_handled()
		_on_map_pressed()
		return
	# L2 (gatillo izquierdo) también abre el mapa.
	var trigger := event as InputEventJoypadMotion
	if trigger != null and trigger.axis == JOY_AXIS_TRIGGER_LEFT:
		var down: bool = trigger.axis_value > 0.6
		if down and not _l2_down:
			_l2_down = true
			get_viewport().set_input_as_handled()
			_on_map_pressed()
		elif not down:
			_l2_down = false
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_M:
		get_viewport().set_input_as_handled()
		_on_map_pressed()

func _on_map_pressed() -> void:
	# Un diálogo en pantalla ya no impide abrir el mapa.
	if ScenePages.busy or get_tree().paused:
		return
	# El mapa se abre ENCIMA del juego y la partida queda en pausa; al cerrarlo se sigue jugando.
	var layer := CanvasLayer.new()
	layer.layer = 90
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(layer)
	var map_script := load("res://scripts/ui/map_screen.gd") as GDScript
	map_script.set("overlay", true)
	var map := (load("res://scenes/ui/map_screen.tscn") as PackedScene).instantiate()
	layer.add_child(map)
	get_tree().paused = true


func update_health(current: int, max_health: int) -> void:
	bar.max_value = max_health
	bar.value = current
	label.text = "%d / %d" % [current, max_health]

# Conecta esta función a la señal health_changed del HealthComponent del jugador.
# Se llama desde el script del nivel (level.gd) al iniciar la escena.
func bind_to_health_component(health_component: Node) -> void:
	if not health_component.health_changed.is_connected(update_health):
		health_component.health_changed.connect(update_health)
	update_health(health_component.current_health, health_component.max_health)
