extends Node
## PRIMERO SE HABLA, DESPUÉS SE PELEA. Lo crea level.gd en cada escena.
##
## Un enemigo que está cerca (HOLD_RANGE px) de personajes que no son del grupo (NPC) o de conversaciones de la
## historia queda ESCONDIDO e inactivo: no se ve, no ataca y nadie lo apunta. Aparece cuando terminó TODO lo que se
## habla en esa zona y no hay ningún diálogo abierto ni escena guionizada en curso:
##   - las conversaciones de la historia (StoryTrigger) que están entre el jugador y él,
##   - las escenas guionizadas (ScriptedSequence) pendientes,
##   - la conversación de cada personaje cercano (o el jugador ya lo pasó de largo).
## Una conversación que espera una bandera que todavía no existe no cuenta (no se puede ver ahora).
## Entonces el enemigo entra corriendo desde fuera de la pantalla y los personajes cercanos se ALEJAN CAMINANDO fuera
## de la pantalla, hacia el lado contrario. Cuando caen todos esos enemigos, vuelven caminando a su lugar.
##
## No se tocan: enemigos dormidos (encuentros con diálogo propio), jefes, emboscadas ni los que mueve una escena
## guionizada. Para que un NPC NO se aleje, ponlo en el grupo "sin_retirada".

const HOLD_RANGE := 1400.0
## Cuánto debe pasar el jugador a un personaje para dar por vista su zona.
const PASS_MARGIN := 220.0
const CHECK_EVERY := 0.2
const FADE := 0.5
const WALK_SPEED := 150.0
## Los personajes a menos de esta distancia de un enemigo que aparece se alejan caminando.
const RETIRE_RANGE := 650.0

var _level: Node2D
var _held: Array = []          # [{enemy, talkers, npcs, start_x}]
var _saved: Dictionary = {}    # nodo -> estado de colisión para restaurar
var _retired: Array = []       # {npc, foes, home_x, wander, side, hidden}
var _sequences: Array = []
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
	_sequences = []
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
			# Solo las conversaciones que quedan en el camino del jugador hacia el enemigo.
			if absf(tx - ex) <= HOLD_RANGE and _on_the_way(tx, ex, px):
				near_talkers.append(t)
		var entry := {"enemy": enemy, "talkers": near_talkers, "npcs": near_npcs, "start_x": px}
		if near_npcs.is_empty() and not _anything_pending(entry, px):
			continue
		_hide_enemy(enemy)
		_held.append(entry)


func _process(delta: float) -> void:
	if _held.is_empty() and _retired.is_empty():
		return
	_update_walkers()
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = CHECK_EVERY
	_check_releases()
	_check_returns()


# --- Cuándo aparecen -----------------------------------------------------------------------------------------------

func _check_releases() -> void:
	if _held.is_empty() or not DialogueManager.can_start_dialogue() or DialogueManager.visible:
		return
	for sequence in _sequences:
		if is_instance_valid(sequence) and sequence.call("is_running"):
			return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var px: float = _foot_x(player)
	var released: Array = []
	for entry in _held:
		if not is_instance_valid(entry.enemy) or not _anything_pending(entry, px):
			released.append(entry)
	if released.is_empty():
		return
	var foes: Array = []
	var npcs: Array = []
	for entry in released:
		_held.erase(entry)
		if not is_instance_valid(entry.enemy):
			continue
		_show_enemy(entry.enemy, player, foes.size())
		foes.append(entry.enemy)
		for npc in entry.npcs:
			if is_instance_valid(npc) and not npc in npcs:
				npcs.append(npc)
	for npc in npcs:
		# Solo se alejan los que quedan cerca de la pelea.
		for foe in foes:
			if absf(_foot_x(npc) - _foot_x(foe)) <= RETIRE_RANGE:
				_retire_npc(npc, foes)
				break


## ¿Queda algo por hablar antes de que este enemigo pueda aparecer?
func _anything_pending(entry: Dictionary, px: float) -> bool:
	var ex: float = _foot_x(entry.enemy) if is_instance_valid(entry.enemy) else px
	for t in entry.talkers:
		if is_instance_valid(t) and _applies(t) and not _talker_done(t):
			return true
	for sequence in _sequences:
		if is_instance_valid(sequence) and _sequence_pending(sequence, ex, float(entry.start_x)):
			return true
	for npc in entry.npcs:
		if is_instance_valid(npc) and _npc_pending(npc, ex, px, float(entry.start_x)):
			return true
	return false


func _applies(t: Node) -> bool:
	var needs := String(t.get("requires_flag"))
	return needs == "" or GameSession.has_flag(needs)


func _talker_done(t: Node) -> bool:
	return t.get("_triggered") == true


func _sequence_pending(sequence: Node, ex: float, start_x: float) -> bool:
	if sequence.get("enabled") == false or sequence.get("_done") == true:
		return false
	if sequence.call("is_running"):
		return true
	var needs := String(sequence.get("requires_flag"))
	if needs != "" and not GameSession.has_flag(needs):
		return false
	if sequence.get("start_on_ready") == true:
		return true
	# Empieza al llegar a una X: cuenta si esa X queda en el camino hacia el enemigo.
	var sx: float = float(sequence.get("start_at_x"))
	return absf(sx - ex) <= HOLD_RANGE and _on_the_way(sx, ex, start_x)


## Un personaje cercano frena al enemigo mientras su conversación no se haya visto y el jugador no lo haya pasado.
func _npc_pending(npc: Node, ex: float, px: float, start_x: float) -> bool:
	if not (npc as Node2D).is_visible_in_tree():
		return false
	var dir: float = signf(ex - start_x)
	if dir == 0.0:
		dir = 1.0
	var nx: float = _foot_x(npc)
	if (px - nx) * dir > PASS_MARGIN:
		return false  # ya lo pasó de largo
	var lines: Array = npc.get("dialogue_lines")
	var talks: bool = npc.get("auto_start") == true and not lines.is_empty() and npc.get("_auto_done") != true and npc.get("_completed") != true
	if talks and _on_the_way(nx, ex, start_x):
		return true
	# Sin conversación pendiente: basta con haberlo pasado (o que esté detrás del enemigo y el jugador se acerque).
	if _on_the_way(nx, ex, start_x):
		return (px - nx) * dir < PASS_MARGIN
	return absf(px - ex) > 900.0


func _check_returns() -> void:
	for item in _retired.duplicate():
		var alive := false
		for foe in item.foes:
			if is_instance_valid(foe) and foe.get("_dead") != true:
				alive = true
		if not alive and not item.get("returning", false):
			_return_npc(item)


# --- Quién cuenta ---------------------------------------------------------------------------------------------------

func _collect(node: Node, npcs: Array, talkers: Array) -> void:
	for child in node.get_children():
		if child.is_in_group("player") or child.is_in_group("companion") or child.is_in_group("party_actor") or child.has_method("engage"):
			continue
		if child.has_method("is_running") and "steps" in child:
			_sequences.append(child)
		elif child is Area2D and "dialogue_lines" in child and child.has_method("followup_pending"):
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


## ¿La X "a" queda en el camino del jugador (desde start_x) hacia el enemigo (ex)? No cuenta lo que está detrás.
func _on_the_way(a: float, ex: float, start_x: float) -> bool:
	var dir: float = signf(ex - start_x)
	if dir == 0.0:
		return false
	return (ex - a) * dir > 50.0 and (a - start_x) * dir > -150.0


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


# --- Enemigos: esconder y mostrar -----------------------------------------------------------------------------------

func _hide_enemy(enemy: Node2D) -> void:
	enemy.remove_from_group("enemy")
	enemy.visible = false
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	_save_and_disable(enemy)


func _view() -> Rect2:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return Rect2()
	var size := get_viewport().get_visible_rect().size / cam.zoom
	return Rect2(cam.get_screen_center_position() - size * 0.5, size)


func _show_enemy(enemy: Node2D, player: Node2D, order: int = 0) -> void:
	_restore(enemy)
	enemy.process_mode = Node.PROCESS_MODE_INHERIT
	enemy.add_to_group("enemy")
	# Entra desde fuera de la pantalla, por el lado donde estaba.
	var view := _view()
	if view.has_area():
		var ex: float = _foot_x(enemy)
		var side: float = signf(ex - _foot_x(player))
		if side == 0.0:
			side = 1.0
		var edge: float = view.get_center().x + side * (view.size.x * 0.5 + 90.0 + order * 80.0)
		var bounds = _level.get("camera_bounds")
		var lo: float = (bounds as Rect2).position.x + 60.0 if bounds is Rect2 else -INF
		var hi: float = (bounds as Rect2).end.x - 60.0 if bounds is Rect2 else INF
		if absf(ex - view.get_center().x) < view.size.x * 0.5 + 60.0:
			enemy.global_position.x += clampf(edge, lo, hi) - ex
		if absf(_foot_x(enemy) - view.get_center().x) < view.size.x * 1.6 and enemy.has_method("engage"):
			enemy.call("engage", player)
	enemy.modulate.a = 0.0
	enemy.visible = true
	create_tween().tween_property(enemy, "modulate:a", 1.0, FADE)


# --- Personajes: se alejan caminando y vuelven -----------------------------------------------------------------------

func _motion_of(npc: Node) -> Node:
	if npc.has_method("walk_to"):
		return npc
	var motion := npc.get_node_or_null("Motion")
	return motion if motion != null and motion.has_method("walk_to") else null


func _retire_npc(npc: Node2D, foes: Array) -> void:
	if not npc.visible or npc.get_meta("no_retirar", false):
		return
	var nx: float = _foot_x(npc)
	# Se va hacia el lado contrario a los enemigos.
	var foes_x := 0.0
	for foe in foes:
		foes_x += _foot_x(foe)
	foes_x /= maxf(1.0, foes.size())
	var side: float = -1.0 if foes_x >= nx else 1.0
	var item := {"npc": npc, "foes": foes, "home_x": npc.global_position.x, "side": side, "hidden": false}
	var motion := _motion_of(npc)
	if npc is Area2D:
		(npc as Area2D).set_deferred("monitoring", false)
	npc.set_meta("retirado_pelea", true)
	if motion != null:
		item["wander"] = motion.get("wander_range")
		motion.call("walk_to", npc.global_position.x + side * 2400.0, WALK_SPEED)
	else:
		var tween := create_tween()
		tween.tween_property(npc, "modulate:a", 0.0, FADE)
		tween.tween_callback(func() -> void:
			if is_instance_valid(npc) and npc.get_meta("retirado_pelea", false):
				npc.visible = false)
		item["hidden"] = true
	_retired.append(item)


# Los que se van caminando desaparecen recién cuando salen de la pantalla (y se quedan quietos ahí).
func _update_walkers() -> void:
	var view := _view().grow(80.0)
	for item in _retired:
		var npc = item.npc
		if not is_instance_valid(npc):
			continue
		if not item.hidden and not item.get("returning", false) and view.has_area() and not view.has_point(npc.global_position):
			item.hidden = true
			npc.visible = false
			var motion := _motion_of(npc)
			if motion != null:
				motion.call("walk_to", npc.global_position.x, WALK_SPEED)
		if item.get("returning", false):
			var motion := _motion_of(npc)
			if motion == null or not motion.call("is_walking"):
				_finish_return(item)


func _return_npc(item: Dictionary) -> void:
	var npc = item.npc
	if not is_instance_valid(npc) or not npc.get_meta("retirado_pelea", false):
		_retired.erase(item)
		return
	var motion := _motion_of(npc)
	npc.visible = true
	if motion == null:
		npc.modulate.a = 0.0
		create_tween().tween_property(npc, "modulate:a", 1.0, FADE)
		_finish_return(item)
		return
	# Entra caminando desde fuera de la pantalla, por donde se fue.
	var view := _view()
	if view.has_area() and not view.grow(80.0).has_point(npc.global_position):
		var home: float = float(item.home_x)
		if absf(home - view.get_center().x) < view.size.x * 0.5 + 60.0:
			npc.global_position.x = view.get_center().x + float(item.side) * (view.size.x * 0.5 + 60.0)
		else:
			npc.global_position.x = home + float(item.side) * 300.0
	motion.call("walk_to", float(item.home_x), WALK_SPEED * 0.85)
	item["returning"] = true


func _finish_return(item: Dictionary) -> void:
	var npc = item.npc
	_retired.erase(item)
	if not is_instance_valid(npc):
		return
	npc.remove_meta("retirado_pelea")
	npc.visible = true
	if npc is Area2D:
		(npc as Area2D).set_deferred("monitoring", true)
	var motion := _motion_of(npc)
	if motion != null and item.has("wander"):
		motion.set("wander_range", item.wander)
		if motion.has_method("face_towards"):
			motion.call("face_towards", 0.0)
		motion.set("_guided", false)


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
