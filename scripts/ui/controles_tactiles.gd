extends CanvasLayer
## CONTROLES TÁCTILES (celular / tablet). Escena: scenes/ui/controles_tactiles.tscn (se carga sola, es un autoload).
## Cada botón es un TouchScreenButton con su acción del juego (move_left, attack, interact...): se pueden pulsar varios a
## la vez (caminar y golpear). Muévelos, agrándalos (Scale) o cámbiales la imagen en el editor, abriendo la escena.
##   Izquierda → cruceta (se pega a la esquina inferior izquierda de la pantalla).
##   Derecha   → acciones (se pega a la esquina inferior derecha).
##   Superior  → Pausa (arriba al centro; arriba a la derecha están el mapa y la mochila del HUD, que se tocan directo).
## Solo se ven en pantallas táctiles, mientras se juega y sin la mochila, la pausa ni un panel de puzzle abiertos.
## Para probarlos en la PC: show_on_desktop.

@export var show_on_desktop: bool = false
## Transparencia de los botones (1 = opacos).
@export_range(0.2, 1.0, 0.05) var opacity: float = 0.75


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().size_changed.connect(_layout)
	_layout()
	for group in [$Izquierda, $Derecha, $Superior]:
		(group as CanvasItem).modulate.a = opacity
	if DisplayServer.is_touchscreen_available():
		_remove_mouse_bindings()


# En el celular cada toque llega también como clic del ratón: si "Golpe" e "Interactuar" siguen asignados a los botones
# del ratón, tocar un menú, la mochila o un objeto hacía golpear. Con pantalla táctil se usan solo estos botones.
func _remove_mouse_bindings() -> void:
	for action in ["attack", "interact", "kick", "jump", "block", "run"]:
		if not InputMap.has_action(action):
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventMouseButton:
				InputMap.action_erase_event(action, event)


func _layout() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	$Izquierda.position = Vector2(0, size.y)
	$Derecha.position = Vector2(size.x, size.y)
	$Superior.position = Vector2(size.x * 0.5, 0)


func _process(_delta: float) -> void:
	var touch: bool = show_on_desktop or DisplayServer.is_touchscreen_available()
	var scene := get_tree().current_scene
	var playing: bool = scene != null and scene.get_node_or_null("Elliot") != null
	var backpack_open: bool = Mochila.has_method("is_open") and bool(Mochila.call("is_open"))
	visible = touch and playing and not backpack_open
	# En pausa (menú de pausa o un panel de puzzle abierto) solo queda el botón de pausa.
	$Izquierda.visible = not get_tree().paused
	$Derecha.visible = not get_tree().paused
