extends CanvasLayer

func _ready() -> void:
	layer = 30
	visible = false
	var settings := Button.new()
	settings.text="Comodidad y controles"
	$VBoxContainer.add_child(settings)
	$VBoxContainer.move_child(settings,2)
	settings.pressed.connect(func():add_child(preload("res://scripts/ui/preferences_panel.gd").new()))
	var menu: VBoxContainer = $VBoxContainer
	menu.offset_left = -190; menu.offset_right = 190
	menu.offset_top = -170; menu.offset_bottom = 170
	menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	menu.add_theme_constant_override("separation", 10)
	# Mismo diseño que el menú inicial: el título en letras doradas y los botones con sus placas (ícono + texto).
	var title_label: Label = $VBoxContainer/Title
	title_label.add_theme_color_override("font_color", UIKit.MENU_TEXT)
	title_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	title_label.add_theme_constant_override("outline_size", 8)
	title_label.add_theme_font_size_override("font_size", 34)
	for button in [$VBoxContainer/ResumeButton, settings, $VBoxContainer/QuitButton]:
		if not UIKit.skin_menu_button(button, "", 70.0):
			UIKit.skin_by_text(button, 56)
	process_mode = Node.PROCESS_MODE_ALWAYS
	$Dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _input(event: InputEvent) -> void:
	var player=get_tree().current_scene.get_node_or_null("Elliot") if get_tree().current_scene else null
	if (player and player.get("_dead") == true) or not get_tree().get_nodes_in_group("preferences_panel").is_empty():return
	if event.is_action_pressed("pause"):
		if visible:
			_on_resume_pressed()
		else:
			visible=true
			get_tree().paused=true
			$VBoxContainer/ResumeButton.grab_focus()

func _on_resume_pressed() -> void:
	var player=get_tree().current_scene.get_node_or_null("Elliot")
	if player:player._await_action_release=true
	visible = false
	get_tree().paused = false

func _on_quit_pressed() -> void:
	GameSession.checkpoint(get_tree().current_scene)
	ScenePages.travel("res://scenes/main_menu.tscn")
