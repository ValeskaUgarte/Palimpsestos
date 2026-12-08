extends Control
## JUGADAS GUARDADAS (botón Cargar del menú). Las escenas jugables van separadas POR CUENTO: a la izquierda la tarjeta del
## mapa de ese cuento (assets/ui/kit/mapa_cuentoN.png) y a la derecha sus escenas, numeradas desde 1 en cada cuento.
## Elegir una escena empieza en su inicio, igual que el mapa. Si hay partida guardada, arriba aparece "Continuar".
## Volver regresa al menú principal. Los títulos de cada cuento están en STORY_TITLES.

const STORY_TITLES := {1: "Cuento I · Caperucita Roja", 2: "Cuento II · Hansel y Gretel", 3: "Cuento III · La Bella Durmiente"}
const MAP_TILE := "res://assets/ui/kit/mapa_cuento%d.png"
const CARD_SIZE := Vector2(230, 150)


func _ready() -> void:
	ScenePages.reset()
	var parts: Dictionary = UIKit.parchment(Vector2(1000, 660))
	add_child(parts.root)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	(parts.content as MarginContainer).add_child(box)

	var title: Control = UIKit.banner("Jugadas guardadas", 80)
	if title == null:
		title = UIKit.ink_label("Jugadas guardadas", 30, UIKit.INK_RED)
		(title as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 14)
	scroll.add_child(list)

	var first: Button = null
	if FileAccess.file_exists(GameSession.save_path):
		var resume := _button("Continuar partida guardada", list)
		resume.pressed.connect(func(): GameSession.continue_game())
		first = resume
	var story := 1
	while not GameSession.parts_of_story(story).is_empty():
		var made := _story_section(story, list)
		if first == null:
			first = made
		story += 1

	var back := Button.new()
	back.text = "Volver"
	box.add_child(back)
	if not UIKit.skin_button(back, "btn_volver", 54):
		UIKit.style_plain_button(back)
	back.pressed.connect(func(): ScenePages.travel("res://scenes/main_menu.tscn"))
	if first != null:
		first.call_deferred("grab_focus")


# Un cuento: tarjeta de su mapa + título + sus escenas en dos columnas. Devuelve el primer botón.
func _story_section(story: int, parent: Control) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	var card := TextureRect.new()
	var tile_path: String = MAP_TILE % story
	if ResourceLoader.exists(tile_path):
		card.texture = load(tile_path) as Texture2D
	card.custom_minimum_size = CARD_SIZE
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(card)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	row.add_child(column)
	var heading := UIKit.ink_label(STORY_TITLES.get(story, "Cuento %d" % story), 24, UIKit.INK_RED)
	column.add_child(heading)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(grid)
	var first: Button = null
	var number := 1
	for index in GameSession.parts_of_story(story):
		var part: Dictionary = GameSession.PARTS[index]
		var button := _button("%d · %s" % [number, part.title], grid)
		button.tooltip_text = String(part.sub)
		button.pressed.connect(GameSession.enter_part.bind(index))
		if first == null:
			first = button
		number += 1
	parent.add_child(HSeparator.new())
	return first


func _button(text: String, parent: Control) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.style_plain_button(button, 42)
	parent.add_child(button)
	return button
