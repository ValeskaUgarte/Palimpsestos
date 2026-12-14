extends Node
## APARECE / DESAPARECE SEGÚN LA HISTORIA. Ponlo como nodo del nivel y elige en el Inspector:
##   flag        → bandera del progreso (GameSession) que lo decide (ej. "hyg_jaula" = Hansel ya salió de la jaula).
##   show_nodes  → solo existen cuando la bandera YA está (antes: invisibles, sin colisión, sin moverse, no cuentan como
##                 enemigos). Ej. la vieja y los niños en la cocina, que aparecen al volver de la mazmorra.
##   hide_nodes  → existen solo MIENTRAS la bandera no está. Ej. Gretel en la sala (después se va a la cocina).
## Se revisa al entrar a la escena y cada medio segundo (si la bandera se marca aquí mismo, el cambio es inmediato).

@export var flag: String = ""
@export var show_nodes: Array[NodePath] = []
@export var hide_nodes: Array[NodePath] = []
## Opcional: si esta otra bandera ya está, cuenta como si "flag" no estuviera (ej. la puerta del dormitorio existe
## desde la rueca HASTA los nueve meses). Así una misma puerta la decide un solo nodo.
@export var unless_flag: String = ""

var _state: int = -1
var _saved: Dictionary = {}
var _timer: float = 0.0


func _ready() -> void:
	# Al cargar, antes de que corra la física (cambiarlo durante un paso de física da avisos del motor).
	_apply()


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.5
	_apply()


func _apply() -> void:
	var on: bool = flag != "" and GameSession.has_flag(flag) and (unless_flag == "" or not GameSession.has_flag(unless_flag))
	var state: int = 1 if on else 0
	if state == _state:
		return
	_state = state
	for path in show_nodes:
		_set_active(get_node_or_null(path), on)
	for path in hide_nodes:
		_set_active(get_node_or_null(path), not on)


func _set_active(node: Node, active: bool) -> void:
	if node == null:
		return
	var id := node.get_instance_id()
	if not active:
		if not _saved.has(id):
			_saved[id] = {"enemy": node.is_in_group("enemy"), "mode": node.process_mode}
		if node.is_in_group("enemy"):
			node.remove_from_group("enemy")
		node.process_mode = Node.PROCESS_MODE_DISABLED
		if node is CanvasItem:
			(node as CanvasItem).visible = false
		_set_collisions(node, false)
	else:
		var saved: Dictionary = _saved.get(id, {})
		if bool(saved.get("enemy", false)):
			node.add_to_group("enemy")
		node.process_mode = int(saved.get("mode", Node.PROCESS_MODE_INHERIT))
		if node is CanvasItem:
			(node as CanvasItem).visible = true
		_set_collisions(node, true)


# Al ocultar se recuerda cómo estaba cada forma (la zona de golpe de un enemigo está apagada hasta que ataca) y al
# mostrar se deja exactamente igual.
var _shapes: Dictionary = {}

func _set_collisions(node: Node, enabled: bool) -> void:
	if node is CollisionShape2D:
		var shape := node as CollisionShape2D
		if not enabled:
			if not _shapes.has(shape.get_instance_id()):
				_shapes[shape.get_instance_id()] = shape.disabled
			shape.set_deferred("disabled", true)
		else:
			shape.set_deferred("disabled", bool(_shapes.get(shape.get_instance_id(), false)))
	for child in node.get_children():
		_set_collisions(child, enabled)
