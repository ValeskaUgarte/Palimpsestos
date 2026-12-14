extends Control

## Cinemática de intro antes de la primera escena al pulsar "Iniciar partida". Desactívala para entrar directo al juego.
@export var play_intro: bool = true
## Escena de la intro (al terminar abre cuento1_escena1).
@export_file("*.tscn") var intro_scene: String = "res://scenes/cinematics/intro.tscn"

@onready var load_toast: Label = $LoadToast

## Al abrir el juego: el logo de Valkyra Studio es la pantalla de carga (project.godot) y después se muestra el cartel
## del juego a pantalla completa, solo la primera vez que se abre el menú en cada sesión.
@export var show_studio_intro: bool = true
const STUDIO_IMAGE := "res://assets/ui/inicio_collage.png"
static var _studio_shown: bool = false
var _studio: Control

func _ready() -> void:
	ScenePages.reset()
	AudioLandscape.set_music(null)
	# Primera impresión sin retrasar ni bloquear los botones.
	var first := find_child("PlayButton",true,false) as Control
	if first:first.grab_focus()
	$Logo.modulate.a = 0.0
	$Tagline.modulate.a = 0.0
	var reveal := create_tween().set_parallel(true)
	reveal.tween_property($Logo, "modulate:a", 1.0, 0.75)
	reveal.tween_property($Tagline, "modulate:a", 1.0, 0.8).set_delay(0.2)
	if show_studio_intro and not _studio_shown:
		_studio_shown = true
		_show_studio()


## Cartel del juego ocupando toda la pantalla (sin recortarlo), sobre fondo negro. Tocar o una tecla lo salta.
func _show_studio() -> void:
	var tex := load(STUDIO_IMAGE) as Texture2D
	if tex == null:
		return
	_studio = ColorRect.new()
	(_studio as ColorRect).color = Color.BLACK
	_studio.set_anchors_preset(Control.PRESET_FULL_RECT)
	_studio.mouse_filter = Control.MOUSE_FILTER_STOP
	_studio.z_index = 100
	add_child(_studio)
	var image := TextureRect.new()
	image.texture = tex
	image.set_anchors_preset(Control.PRESET_FULL_RECT)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.modulate.a = 0.0
	_studio.add_child(image)
	_studio.gui_input.connect(func(event: InputEvent) -> void:
		if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
			_hide_studio())
	var tween := _studio.create_tween()
	tween.tween_property(image, "modulate:a", 1.0, 0.6)
	tween.tween_interval(2.4)
	tween.tween_callback(_hide_studio)


func _unhandled_input(event: InputEvent) -> void:
	if _studio != null and (event is InputEventKey or event is InputEventJoypadButton) and event.pressed:
		get_viewport().set_input_as_handled()
		_hide_studio()


func _hide_studio() -> void:
	if _studio == null:
		return
	var veil := _studio
	_studio = null
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := veil.create_tween()
	tween.tween_property(veil, "modulate:a", 0.0, 0.5)
	tween.tween_callback(veil.queue_free)

# Demo de combate (opcional): los tres botones son nodos de main_menu.tscn > DemoCombate.
# Se pueden mover o editar en el editor. Las escenas de la demo están en scenes/demo/.
func _on_demo_new_pressed() -> void:
	LateralStory.new_game()

func _on_demo_continue_pressed() -> void:
	if not LateralStory.continue_game(): _toast("No hay una demo de combate guardada.")

func _on_demo_import_pressed() -> void:
	if not LateralStory.import_legacy_checkpoint(): _toast("No se pudo importar el checkpoint anterior.")

func _toast(message: String) -> void:
	load_toast.text = message
	load_toast.show()
	await get_tree().create_timer(2).timeout
	if is_instance_valid(load_toast): load_toast.hide()

func _on_play_pressed() -> void:
	# "Iniciar partida" siempre abre la historia: Cuento I y sus escenas.
	GameSession.new_game(intro_scene if play_intro else "")

func _on_load_pressed() -> void:
	ScenePages.travel("res://scenes/ui/saved_plays_menu.tscn")

func _on_config_pressed() -> void:
	ScenePages.travel("res://scenes/ui/settings_menu.tscn")

func _on_map_pressed() -> void:
	ScenePages.travel("res://scenes/ui/map_screen.tscn")

func _on_credits_pressed() -> void:
	ScenePages.travel("res://scenes/ui/credits_menu.tscn")

func _on_quit_pressed() -> void:
	GameSession.quit_game()
