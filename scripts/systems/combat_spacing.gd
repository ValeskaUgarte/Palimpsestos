class_name CombatSpacing
extends RefCounted

# CombatSpacing — evita que los personajes jugables y los enemigos se monten unos sobre otros.
#
# PROBLEMA QUE RESUELVE
#   Antes el enemigo se detenía a una distancia fija (attack_range) medida entre PIES, sin mirar cuánto mide de ancho
#   su dibujo. El lobo mide ~380 px de ancho: se paraba a 125 px de Elliot y su cuerpo quedaba ENCIMA de él (hasta
#   100 px de solape visible). Además nada impedía que Elliot caminara a través del enemigo.
#
# CÓMO LO RESUELVE
#   1) Cada combatiente mide UNA vez el ancho de su dibujo visible en reposo (idle): cuánto sobresale hacia delante
#      ("front") y hacia atrás ("back") desde sus pies. Ver measure_body().
#   2) La distancia mínima entre dos rivales es: lo que sobresale uno hacia el otro + lo que sobresale el otro hacia el
#      uno + un pequeño espacio (gap). A esa distancia quedan "juntos pero sin taparse".
#   3) Antes de moverse, cada combatiente pasa su velocidad por adjust_velocity_x(): no puede acercarse más que esa
#      distancia mínima (si ya estaban solapados, se separan suavemente).
#
# QUÉ NO BLOQUEA (para no atascar la historia)
#   Enemigos dormidos (esperando su diálogo), derribados en el suelo, muertos, ocultos; ni a nadie derribado.
#   Tampoco actúa fuera de la misma franja de profundidad (LANE_DEPTH).

## Espacio (px) que queda entre los dibujos visibles en reposo. Los brazos y hocicos al golpear lo cruzan, es normal.
const GAP: float = 14.0
## Diferencia máxima de profundidad (Y de los pies) para que dos combatientes se estorben.
const LANE_DEPTH: float = 90.0
## Velocidad (px/s) con que se separan dos combatientes que ya estaban solapados.
const SEPARATE_SPEED: float = 170.0
const MAX_EXTENT: float = 700.0
const DEFAULT_EXTENT: float = 55.0


## Mide cuánto sobresale el dibujo visible (en reposo) por delante y por detrás de los pies del actor.
## Devuelve Vector2(front, back) en px de pantalla. Vector2.ZERO si no se pudo medir.
## `align` es la función del propio actor que coloca el sprite (_fit_pose o _apply_frame_alignment).
## El sprite queda exactamente como estaba: se guarda y se restaura su animación, cuadro, escala y posición.
static func measure_body(actor: Node2D, sprite: AnimatedSprite2D, align: Callable, facing_sign: float) -> Vector2:
	if sprite == null or sprite.sprite_frames == null:
		return Vector2.ZERO
	var clip: StringName = SpriteFit.resolve_clip(sprite.sprite_frames, &"idle")
	if clip == &"" or sprite.sprite_frames.get_frame_count(clip) == 0:
		return Vector2.ZERO
	var previous_clip: StringName = sprite.animation
	var previous_frame: int = sprite.frame
	var previous_progress: float = sprite.frame_progress
	var previous_scale: Vector2 = sprite.scale
	var previous_position: Vector2 = sprite.position
	var previous_flip: bool = sprite.flip_h
	sprite.animation = clip
	sprite.frame = 0
	if align.is_valid():
		align.call()
	var span: Vector2 = SpriteFit.visible_span_x(sprite)
	var origin_x: float = actor.call("ground_position").x
	var result := Vector2.ZERO
	if span != Vector2.ZERO:
		var left: float = span.x - origin_x
		var right: float = span.y - origin_x
		if facing_sign >= 0.0:
			result = Vector2(maxf(right, 0.0), maxf(-left, 0.0))
		else:
			result = Vector2(maxf(-left, 0.0), maxf(right, 0.0))
		result = Vector2(minf(result.x, MAX_EXTENT), minf(result.y, MAX_EXTENT))
	# Restaura el sprite tal cual estaba.
	sprite.animation = previous_clip
	sprite.set_frame_and_progress(previous_frame, previous_progress)
	sprite.scale = previous_scale
	sprite.position = previous_position
	sprite.flip_h = previous_flip
	return result


## Cuánto sobresale el cuerpo de `actor` hacia el lado donde está `world_x` (delante o detrás, según hacia dónde mira).
static func extent_toward(actor: Node, world_x: float) -> float:
	if actor != null and actor.has_method("combat_extent_toward"):
		return float(actor.call("combat_extent_toward", world_x))
	return DEFAULT_EXTENT


## Distancia mínima (en X, entre pies) para que los dibujos de a y b no se tapen.
static func min_distance(a: Node2D, b: Node2D) -> float:
	var ax: float = _foot(a).x
	var bx: float = _foot(b).x
	return extent_toward(a, bx) + extent_toward(b, ax) + maxf(_gap_of(a), _gap_of(b))


static func _gap_of(actor: Node) -> float:
	var own = actor.get("combat_spacing_gap")
	return float(own) if own != null else GAP


static func _foot(actor: Node) -> Vector2:
	return actor.call("ground_position") if actor.has_method("ground_position") else (actor as Node2D).global_position


static func is_enemy(actor: Node) -> bool:
	return actor.is_in_group("enemy")


## true si `other` estorba físicamente a `actor` ahora mismo (rival vivo, despierto, de pie y visible).
static func is_solid(other: Node) -> bool:
	if not is_instance_valid(other) or not other.is_inside_tree():
		return false
	var dead = other.get("_dead")
	if dead is bool and dead:
		return false
	if other is CanvasItem and not (other as CanvasItem).is_visible_in_tree():
		return false
	if other.has_method("can_process") and not other.can_process():
		return false
	if other.is_in_group("enemy"):
		var dormant = other.get("dormant")
		if dormant is bool and dormant:
			return false
		var down_phase = other.get("_down_phase")
		if down_phase is int and down_phase > 0:
			return false
	else:
		if other.has_method("is_knocked_down") and bool(other.call("is_knocked_down")):
			return false
		if other.has_method("is_in_cutscene_animation") and bool(other.call("is_in_cutscene_animation")):
			return false
	return true


## Rivales que pueden estorbar a `actor`: los jugables para un enemigo, los enemigos para un jugable.
static func opponents_of(actor: Node) -> Array[Node2D]:
	var found: Array[Node2D] = []
	var groups: Array[String] = []
	if is_enemy(actor):
		groups.append("player")
		groups.append("companion")
	else:
		groups.append("enemy")
	var tree: SceneTree = actor.get_tree()
	if tree == null:
		return found
	for group_name in groups:
		for member in tree.get_nodes_in_group(group_name):
			if member == actor or not (member is Node2D) or not member.has_method("ground_position"):
				continue
			if not found.has(member):
				found.append(member)
	return found


## Ajusta la velocidad horizontal de `actor` para que no se meta en el cuerpo de ningún rival.
## No puede acercarse más que la distancia mínima; si ya estaba más cerca, se aleja despacio (SEPARATE_SPEED).
static func adjust_velocity_x(actor: Node2D, vx: float, delta: float) -> float:
	if delta <= 0.0 or not actor.is_inside_tree():
		return vx
	# Solo el enemigo respeta el espacio (se planta junto a quien ataca, sin taparlo). Los personajes jugables NO se
	# bloquean: se puede pasar de largo de cualquier enemigo sin estar obligado a pelear.
	if not is_enemy(actor):
		return vx
	if actor.has_method("is_in_cutscene_animation") and bool(actor.call("is_in_cutscene_animation")):
		return vx
	var dead = actor.get("_dead")
	if dead is bool and dead:
		return vx
	if is_enemy(actor):
		var asleep = actor.get("dormant")
		if asleep is bool and asleep:
			return vx
	var foot: Vector2 = _foot(actor)
	for other in opponents_of(actor):
		if not is_solid(other):
			continue
		var other_foot: Vector2 = _foot(other)
		if absf(other_foot.y - foot.y) > LANE_DEPTH:
			continue
		var dx: float = other_foot.x - foot.x
		var need: float = min_distance(actor, other)
		var distance: float = absf(dx)
		var toward: float = signf(dx)
		if toward == 0.0:
			# Justo uno sobre otro: el de menor id se va a la izquierda, el otro a la derecha (siempre se separan).
			toward = 1.0 if actor.get_instance_id() > other.get_instance_id() else -1.0
		if distance >= need:
			# Fuera del solape: solo se limita cuánto puede avanzar en este cuadro.
			if vx * toward > 0.0:
				var room: float = (distance - need) / delta
				vx = toward * minf(vx * toward, room)
		else:
			# Ya está encima (p. ej. Elliot pasó a través de él): solo se le prohíbe acercarse más. No se le empuja:
			# así el enemigo no "salta" al otro lado ni se da vuelta sin motivo.
			if vx * toward > 0.0:
				vx = 0.0
	return vx


## Primer rival sólido en la franja que estorba a `actor` si avanza hacia `direction_x`. null = camino libre.
## Sirve para que un enemigo que quería cruzar a Elliot ataque a quien le cierra el paso en vez de quedarse parado.
static func blocker_toward(actor: Node2D, direction_x: float) -> Node2D:
	if direction_x == 0.0:
		return null
	var foot: Vector2 = _foot(actor)
	var best: Node2D = null
	var best_distance: float = INF
	for other in opponents_of(actor):
		if not is_solid(other):
			continue
		var other_foot: Vector2 = _foot(other)
		if absf(other_foot.y - foot.y) > LANE_DEPTH:
			continue
		var dx: float = other_foot.x - foot.x
		if signf(dx) != signf(direction_x):
			continue
		if absf(dx) < best_distance:
			best_distance = absf(dx)
			best = other
	return best
