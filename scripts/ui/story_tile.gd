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
	3: [Vector2(118, 252), Vector2(112, 241), Vector2(124, 233), Vector2(144, 227), Vector2(150, 218),
		Vector2(136, 210), Vector2(122, 203), Vector2(128, 195), Vector2(145, 188), Vector2(155, 179),
		Vector2(151, 169), Vector2(150, 158)],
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
	# Cabeza del trayecto: donde va Elliot ahora.
	var head := point_at(progress)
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
## Fracción total 0..1 del Cuento I: las escenas ya superadas cuentan enteras, la actual según hasta dónde llegó.
static func overall_progress(story: int = 1) -> float:
	var route: Array = GameSession.progress.get("route", [])
	var reached: int = GameSession.reached_index()
	var total := 0.0
	var indexes: Array = GameSession.parts_of_story(story)
	var count: int = maxi(indexes.size(), 1)
	for index in indexes:
		var part := 1.0 if index < reached else 0.0
		if index < route.size():
			part = maxf(part, float(route[index]))
		total += clampf(part, 0.0, 1.0)
	return total / float(count)


## Anota cuánto de la escena lleva recorrido el jugador (solo sube, nunca baja).
static func record(scene_index: int, fraction: float) -> void:
	if scene_index < 0:
		return
	var route: Array = GameSession.progress.get("route", [])
	while route.size() <= scene_index:
		route.append(0.0)
	route[scene_index] = maxf(float(route[scene_index]), clampf(fraction, 0.0, 1.0))
	GameSession.progress["route"] = route
