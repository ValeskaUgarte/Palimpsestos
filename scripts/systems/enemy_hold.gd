extends Node
## PRIMERO SE HABLA, DESPUÉS SE PELEA. Lo crea level.gd en cada escena.
##
## Un enemigo que está cerca (HOLD_RANGE px) de personajes que no son del grupo (NPC) o de una conversación de la
## historia que todavía no se ha visto, queda ESCONDIDO e inactivo: no se ve, no ataca y nadie lo apunta.
## Aparece cuando:
##   - terminaron todas las conversaciones de la historia que hay entre el jugador y él (y ningún diálogo está abierto), o
##   - el jugador pasó de largo a los personajes de esa zona.
## Entonces entra corriendo desde fuera de la pantalla, y los NPC cercanos se retiran (se desvanecen) mientras dura
## la pelea; vuelven cuando caen todos los enemigos que aparecieron.
##
## No se tocan: enemigos dormidos (encuentros con diálogo propio), jefes, emboscadas ni los que mueve una escena
## guionizada. Para que un NPC NO se retire (ej. Talía, atada a la hoguera), ponlo en el grupo "sin_retirada".

const HOLD_RANGE := 1400.0
## Cuánto debe pasar el jugador al último personaje de la zona para que los enemigos aparezcan igual.
const PASS_MARGIN := 220.0
const CHECK_EVERY := 0.2
const FADE := 0.5

var _level: Node2D
var _held: Array = []          # [{enemy, talkers:[...], npcs:[...]}]
var _saved: Dictionary = {}    # nodo -> estado de colisión para restaurar
var _retired: Array = []       # NPC retirados: {npc, foes:[...]}
var _timer: float = 0.0


func setup(level: Node2D) -> void:
	_level = level
	call_deferred("_scan")


func _scan() -> void:
	var player := _level.get_node_or_null("Elliot") as Node2D
	if player == null:
		return
	var excluded := _excluded_enemies()
	var npcs: Array = []
	var talkers: Array = []
	_collect(_level, npcs, talkers)
	var px: float = _foot_x(player)
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not (enemy is Node2D) or not _level.is_ancestor_of(enemy) or enemy.is_queued_for_deletion():
			continue
		if enemy in excluded or enemy.get("dormant") == true or enemy.is_in_group("story_boss") or enemy.is_in_group("emboscada"):
			continue
		if not (enemy as Node2D).is_visible_in_tree():
			continue
		var ex: float = _foot_x(enemy)
		var near_npcs: Array = []
		for npc in npcs:
			if absf(_foot_x(npc) - ex) <= HOLD_RANGE:
				near_npcs.append(npc)
		var near_talkers: Array = []
		for t in talkers:
			var tx: float = (t as Node2D).global_position.x
			# Solo las conversaciones que quedan del lado del jugador (antes de llegar al enemigo).
			if absf(tx - ex) <= HOLD_RANGE and _before(tx, ex, px):
				near_talkers.append(t)
		var pending := false
		for t in near_talkers:
			if not _talker_done(t):
				pending = true
		if near_npcs.is_empty() and not pending:
			continue
		_hide_enemy(enemy)
		_held.append({"enemy": enemy, "talkers": near_talkers, "npcs": near_npcs, "start_x": px})


func _process(delta: float) -> void:
	if _held.is_empty() and _retired.is_empty():
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = CHECK_EVERY
	_check_releases()
	_check_returns()


func _check_releases() -> void:
	if _held.is_empty() or not DialogueManager.can_start_dialogue() or DialogueManager.visible:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var px: float = _foot_x(player)
	var released: Array = []
	for entry in _held:
		var enemy = entry.enemy
		if not is_instance_valid(enemy):
			released.append(entry)
			continue
		if _ready_to_release(entry, px):
			released.append(entry)
	if released.is_empty():
		return
	var foes: Array = []
	var npcs: Array = []
	for entry in released:
		_held.erase(entry)
		if not is_instance_valid(entry.enemy):
			continue
		_show_enemy(entry.enemy, player)
		foes.append(entry.enemy)
		for npc in entry.npcs:
			if is_instance_valid(npc) and not npc in npcs:
				npcs.append(npc)
	for npc in npcs:
		_retire_npc(npc, foes)


func _ready_to_release(entry: Dictionary, px: float) -> bool:
	var all_done := true
	for t in entry.talkers:
		if is_instance_valid(t) and not _talker_done(t):
			all_done = false
	var ex: float = _foot_x(entry.enemy)
	if entry.talkers.size() > 0 and all_done:
		return true
	# Pasó de largo a los personajes y conversaciones de la zona, en dirección al enemigo.
	var dir: float = signf(ex - float(entry.start_x))
	if dir == 0.0:
		dir = 1.0
	var farthest: float = -INF
	for node in entry.npcs + entry.talkers:
		if is_instance_valid(node) and _before((node as Node2D).global_position.x, ex, float(entry.start_x)):
			farthest = maxf(farthest, (node as Node2D).global_position.x * dir)
	if farthest == -INF:
		# Ningún personaje en el camino (están detrás del enemigo): aparece cuando el jugador se le acerca.
		return absf(px - ex) < 900.0 and (entry.talkers.is_empty() or all_done)
	return px * dir > farthest + PASS_MARGIN


func _check_returns() -> void:
	for item in _retired.duplicate():
		var alive := false
		for foe in item.foes:
			if is_instance_valid(foe) and foe.get("_dead") != true:
				alive = true
		if not alive:
			_retired.erase(item)
			_return_npc(item.npc)


# --- Quién cuenta ---------------------------------------------------------------------------------------------------

func _collect(node: Node, npcs: Array, talkers: Array) -> void:
	for child in node.get_children():
		if child.is_in_group("player") or child.is_in_group("companion") or child.is_in_group("party_actor") or child.has_method("engage"):
			continue
		if child is Area2D and "dialogue_lines" in child and child.has_method("followup_pending"):
			if (child as Node2D).is_visible_in_tree() and child.process_mode != Node.PROCESS_MODE_DISABLED and not child.is_in_group("sin_retirada"):
				npcs.append(child)
		elif child is Area2D and "conversation_lines" in child:
			if child.process_mode != Node.PROCESS_MODE_DISABLED and _is_conversation(child):
				talkers.append(child)
		_collect(child, npcs, talkers)


## Conversación de la historia: se ve una sola vez y la dice al menos un personaje ("Nombre-texto").
func _is_conversation(t: Node) -> bool:
	if t.get("one_shot") == false or String(t.get("encounter_enemy")) != "":
		return false
	var lines: Array = t.get("conversation_lines")
	if lines.is_empty():
		lines = t.get("lines")
		if String(t.get("speaker")) != "":
			return true
	for line in lines:
		var s := String(line)
		var dash := s.find("-")
		if dash > 0 and dash < 22 and not s.substr(0, dash).contains(" "):
			return true
	return false


func _talker_done(t: Node) -> bool:
	if t.get("_triggered") == true:
		return true
	var needs := String(t.get("requires_flag"))
	# Si espera una bandera que todavía no existe, no se puede ver ahora: no frena a nadie.
	return needs != "" and not GameSession.has_flag(needs)


## ¿La X "a" queda antes que el enemigo (ex), mirando desde el jugador (px)?
func _before(a: float, ex: float, px: float) -> bool:
	var dir: float = signf(ex - px)
	if dir == 0.0:
		return false
	return (ex - a) * dir > 50.0


func _excluded_enemies() -> Array:
	var out: Array = []
	_collect_sequence_actors(_level, out)
	return out


func _collect_sequence_actors(node: Node, out: Array) -> void:
	for child in node.get_children():
		var steps = child.get("steps")
		if steps is Array:
			for step in steps:
				if step == null:
					continue
				var path = step.get("actor")
				if path is NodePath and String(path) != "":
					var actor := child.get_node_or_null(path)
					if actor != null:
						out.append(actor)
		var enemy_path = child.get("enemy_path")
		if enemy_path is NodePath and String(enemy_path) != "":
			var foe := child.get_node_or_null(enemy_path)
			if foe != null:
				out.append(foe)
		_collect_sequence_actors(child, out)


func _foot_x(node: Node) -> float:
	if node.has_method("ground_position"):
		return (node.call("ground_position") as Vector2).x
	return (node as Node2D).global_position.x


# --- Esconder y mostrar ---------------------------------------------------------------------------------------------

func _hide_enemy(enemy: Node2D) -> void:
	enemy.remove_from_group("enemy")
	enemy.visible = false
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	_save_and_disable(enemy)


func _show_enemy(enemy: Node2D, player: Node2D) -> void:
	_restore(enemy)
	enemy.process_mode = Node.PROCESS_MODE_INHERIT
	enemy.add_to_group("enemy")
	# Entra desde fuera de la pantalla, por el lado donde estaba.
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		var view := get_viewport().get_visible_rect().size / cam.zoom
		var center := cam.get_screen_center_position()
		var ex: float = _foot_x(enemy)
		var side: float = signf(ex - _foot_x(player))
		if side == 0.0:
			side = 1.0
		var edge: float = center.x + side * (view.x * 0.5 + 90.0)
		var lo: float = -INF
		var hi: float = INF
		var bounds = _level.get("camera_bounds")
		if bounds is Rect2:
			lo = (bounds as Rect2).position.x + 60.0
			hi = (bounds as Rect2).end.x - 60.0
		if absf(ex - center.x) < view.x * 0.5 + 60.0:
			var wanted: float = clampf(edge, lo, hi)
			enemy.global_position.x += wanted - ex
		if absf(_foot_x(enemy) - center.x) < view.x * 1.6 and enemy.has_method("engage"):
			enemy.call("engage", player)
	enemy.modulate.a = 0.0
	enemy.visible = true
	create_tween().tween_property(enemy, "modulate:a", 1.0, FADE)


func _retire_npc(npc: Node2D, foes: Array) -> void:
	if not npc.visible:
		return
	_retired.append({"npc": npc, "foes": foes})
	npc.set_meta("retirado_pelea", true)
	if npc is Area2D:
		(npc as Area2D).set_deferred("monitoring", false)
	var tween := create_tween()
	tween.tween_property(npc, "modulate:a", 0.0, FADE)
	tween.tween_callback(func() -> void:
		if is_instance_valid(npc) and npc.get_meta("retirado_pelea", false):
			npc.visible = false)


func _return_npc(npc: Node2D) -> void:
	if not is_instance_valid(npc) or not npc.get_meta("retirado_pelea", false):
		return
	npc.remove_meta("retirado_pelea")
	npc.visible = true
	if npc is Area2D:
		(npc as Area2D).set_deferred("monitoring", true)
	create_tween().tween_property(npc, "modulate:a", 1.0, FADE)


func _save_and_disable(node: Node) -> void:
	var state := {}
	if node is CollisionObject2D:
		state["layer"] = node.collision_layer
		state["mask"] = node.collision_mask
		node.collision_layer = 0
		node.collision_mask = 0
	if node is Area2D:
		state["monitoring"] = node.monitoring
		state["monitorable"] = node.monitorable
		node.set_deferred("monitoring", false)
		node.set_deferred("monitorable", false)
	if not state.is_empty():
		_saved[node] = state
	for child in node.get_children():
		_save_and_disable(child)


func _restore(node: Node) -> void:
	if _saved.has(node):
		var state: Dictionary = _saved[node]
		if state.has("layer"):
			node.collision_layer = state.layer
			node.collision_mask = state.mask
		if state.has("monitoring"):
			node.set_deferred("monitoring", state.monitoring)
			node.set_deferred("monitorable", state.monitorable)
		_saved.erase(node)
	for child in node.get_children():
		_restore(child)
