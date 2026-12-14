class_name StoryTile
extends Control
## MAPA DE UN CUENTO (la tarjeta ilustrada de la plancha de mapas) con el TRAYECTO RECORRIDO encima.
## La usan la pantalla del mapa (grande) y el HUD mientras se juega (pequeña).
##   texture  -> la imagen del cuento (Caperucita = assets/ui/kit/mapa_cuento1.png)
##   progress -> 0..1: cuánto del camino lleva recorrido el jugador; se ilumina en dorado hasta ahí
##   marks    -> posiciones (0..1) de los puntos de escena sobre el camino
## El camino de cada cuento se define en PATHS (coordenadas dentro de la imagen de 251 x 275 px, siguiendo el camino
## punteado del dibujo, de abajo —donde empieza el cuento— hacia arriba). Si cambias la imagen, ajusta esos puntos.

const SOURCE_SIZE := Vector2(251, 275)
const PATHS := {
	# Cuento I · Caperucita (cabaña y puente): desde el puente sube hacia el bosque.
	1: [Vector2(125, 222), Vector2(108, 212), Vector2(106, 202), Vector2(115, 196), Vector2(132, 188),
		Vector2(150, 182), Vector2(167, 174), Vector2(173, 165), Vector2(165, 156), Vector2(152, 151),
		Vector2(137, 145), Vector2(122, 138), Vector2(110, 132), Vector2(107, 123), Vector2(110, 115), Vector2(100, 108)],
	# Cuento II · Hansel y Gretel (castillo en la colina): desde abajo hasta la puerta del castillo.
	2: [Vector2(127, 255), Vector2(120, 247), Vector2(100, 245), Vector2(93, 235), Vector2(100, 227),
		Vector2(117, 220), Vector2(137, 215), Vector2(157, 208), Vector2(165, 200), Vector2(158, 193),
		Vector2(143, 188), Vector2(127, 183), Vector2(110, 177), Vector2(107, 170), Vector2(120, 165),
		Vector2(140, 162), Vector2(157, 157), Vector2(162, 148)],
	# Cuento III · La Bella Durmiente (castillo entre rosales): el sendero de puntos hasta la entrada del castillo.
	3: [Vector2(122, 255), Vector2(110, 246), Vector2(112, 239), Vector2(143, 227), Vector2(173, 218), Vector2(184, 213), Vector2(180, 207),
		Vector2(147, 198), Vector2(128, 193), Vector2(122, 187), Vector2(130, 182), Vector2(153, 178), Vector2(167, 172), Vector2(160, 160)],
}
## Cuento de esta tarjeta (elige el camino de PATHS).
var story: int = 1:
	set(value):
		story = value
		queue_redraw()
const GOLD := Color(0.98, 0.82, 0.4)

var texture: Texture2D = null:
	set(value):
		texture = value
		queue_redraw()
var progress: float = 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		queue_redraw()
var marks: Array[float] = []:
	set(value):
		marks = value
		queue_redraw()
## Dónde está el jugador ahora (0..1 sobre el camino). Negativo = usar el avance (progress).
var here: float = -1.0:
	set(value):
		here = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if texture != null:
		draw_texture_rect(texture, Rect2(Vector2.ZERO, size), false)
	var points := _points()
	if points.size() < 2:
		return
	var unit := size.x / SOURCE_SIZE.x
	# Trayecto recorrido: brillo suave + línea dorada hasta el progreso actual.
	var walked := _walked_points(points, progress)
	if walked.size() >= 2:
		draw_polyline(walked, Color(1.0, 0.85, 0.4, 0.28), 9.0 * unit, true)
		draw_polyline(walked, Color(1.0, 0.88, 0.5, 0.95), 3.2 * unit, true)
	for mark in marks:
		var point := point_at(mark)
		var reached: bool = mark <= progress + 0.0001
		draw_circle(point, 6.5 * unit, Color(0.07, 0.05, 0.03, 0.9))
		draw_circle(point, 4.5 * unit, GOLD if reached else Color(0.45, 0.4, 0.33))
	# Cabeza del trayecto: donde está el jugador ahora (la escena actual), o el avance si no se está jugando.
	var head := point_at(here if here >= 0.0 else progress)
	draw_circle(head, 9.0 * unit, Color(1, 0.9, 0.55, 0.3))
	draw_circle(head, 5.5 * unit, Color(0.75, 0.1, 0.1))
	draw_arc(head, 5.5 * unit, 0.0, TAU, 20, Color(1, 0.95, 0.8), 1.6 * unit, true)


## Punto (en coordenadas de este control) que corresponde a una fracción 0..1 del camino.
func point_at(fraction: float) -> Vector2:
	var points := _points()
	if points.is_empty():
		return Vector2.ZERO
	return _along(points, clampf(fraction, 0.0, 1.0))


func _points() -> Array[Vector2]:
	var result: Array[Vector2] = []
	var scale_factor := size / SOURCE_SIZE
	for point in PATHS.get(story, PATHS[1]):
		result.append(point * scale_factor)
	return result


func _length(points: Array[Vector2]) -> float:
	var total := 0.0
	for index in range(1, points.size()):
		total += points[index - 1].distance_to(points[index])
	return total


func _along(points: Array[Vector2], fraction: float) -> Vector2:
	var target := _length(points) * fraction
	var walked := 0.0
	for index in range(1, points.size()):
		var segment := points[index - 1].distance_to(points[index])
		if walked + segment >= target:
			return points[index - 1].lerp(points[index], (target - walked) / maxf(segment, 0.001))
		walked += segment
	return points[points.size() - 1]


func _walked_points(points: Array[Vector2], fraction: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var target := _length(points) * fraction
	var walked := 0.0
	result.append(points[0])
	for index in range(1, points.size()):
		var segment := points[index - 1].distance_to(points[index])
		if walked + segment >= target:
			result.append(points[index - 1].lerp(points[index], (target - walked) / maxf(segment, 0.001)))
			return result
		result.append(points[index])
		walked += segment
	return result


# ---------------------------------------------------------------------------------------------
# AVANCE GUARDADO (lo escribe el HUD mientras se juega y lo lee el mapa)
# ---------------------------------------------------------------------------------------------
## Escenas que no son tramos del mapa: cuentan como el tramo indicado (cuartos de la casa de dulces, cocina de Talía...).
const LEVEL_ALIAS := {
	"res://scenes/levels/cuento2_pasillo.tscn": "res://scenes/levels/cuento2_escena3.tscn",
	"res://scenes/levels/cuento2_cuarto1.tscn": "res://scenes/levels/cuento2_escena3.tscn",
	"res://scenes/levels/cuento2_cuarto2.tscn": "res://scenes/levels/cuento2_escena3.tscn",
	"res://scenes/levels/cuento2_cuarto3.tscn": "res://scenes/levels/cuento2_escena3.tscn",
	"res://scenes/levels/cuento2_cuarto4.tscn": "res://scenes/levels/cuento2_escena3.tscn",
	"res://scenes/levels/cuento3_cocina_casa.tscn": "res://scenes/levels/cuento3_comedor.tscn",
	"res://scenes/levels/cuento3_despertar.tscn": "res://scenes/levels/cuento3_dormitorio.tscn",
}


## Posición (0..1) del punto de escena siguiente al tramo index dentro de su cuento (1.0 si es el último).
static func _next_mark(index: int) -> float:
	var story_number: int = GameSession.story_of_part(index)
	for other in range(index + 1, GameSession.PARTS.size()):
		if GameSession.story_of_part(other) == story_number:
			return float(GameSession.PARTS[other].mark)
	return 1.0


static func _route_of(index: int) -> float:
	var route: Array = GameSession.progress.get("route", [])
	return clampf(float(route[index]), 0.0, 1.0) if index < route.size() else 0.0


## Avance 0..1 del cuento sobre el camino del mapa: hasta el punto de la escena más lejana alcanzada (y lo recorrido de ella).
static func overall_progress(story: int = 1) -> float:
	var reached: int = GameSession.reached_index()
	var best := 0.0
	for index in GameSession.parts_of_story(story):
		var part := 1.0 if index < reached else _route_of(index)
		if index > reached and part <= 0.0:
			continue
		var mark := float(GameSession.PARTS[index].mark)
		best = maxf(best, lerpf(mark, _next_mark(index), part))
	return clampf(best, 0.0, 1.0)


## Tramo de PARTS en el que está el jugador ahora mismo (-1 si no está jugando una escena del cuento).
static func current_index() -> int:
	var tree := GameSession.get_tree()
	var scene: Node = tree.current_scene if tree != null else null
	if scene == null:
		return -1
	var path: String = scene.scene_file_path
	path = LEVEL_ALIAS.get(path, path)
	var index: int = GameSession.current_part
	if index >= 0 and index < GameSession.PARTS.size() and GameSession.PARTS[index].level == path:
		return index
	# Niveles con varios tramos: el tramo que contiene al jugador.
	var hero := tree.get_first_node_in_group("player") as Node2D
	var found := -1
	for candidate in GameSession.parts_of(path):
		if found < 0:
			found = candidate
		if hero != null and hero.global_position.x >= float(GameSession.PARTS[candidate].from):
			found = candidate
	return found


## Punto (0..1 del camino) donde está el jugador en el cuento story; -1 si está en otro cuento o fuera del juego.
static func here_mark(story: int) -> float:
	var index := current_index()
	if index < 0 or GameSession.story_of_part(index) != story:
		return -1.0
	var part: Dictionary = GameSession.PARTS[index]
	var mark := float(part.mark)
	# Dentro de la escena avanza un poco hacia el punto siguiente (sin llegar a él).
	var tree := GameSession.get_tree()
	var hero := tree.get_first_node_in_group("player") as Node2D
	var fraction := 0.0
	if hero != null and tree.current_scene != null and tree.current_scene.scene_file_path == part.level:
		fraction = clampf((hero.global_position.x - float(part.from)) / maxf(float(part.to) - float(part.from), 1.0), 0.0, 1.0)
	return lerpf(mark, _next_mark(index), fraction * 0.8)


## Anota cuánto de la escena lleva recorrido el jugador (solo sube, nunca baja).
static func record(scene_index: int, fraction: float) -> void:
	if scene_index < 0:
		return
	var route: Array = GameSession.progress.get("route", [])
	while route.size() <= scene_index:
		route.append(0.0)
	route[scene_index] = maxf(float(route[scene_index]), clampf(fraction, 0.0, 1.0))
	GameSession.progress["route"] = route
