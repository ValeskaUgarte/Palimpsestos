class_name CilindroGiratorio
extends Control
## UN CILINDRO DEL BAÚL que gira de verdad: el tambor de bronce (cilindro_vacio.png) con los símbolos grabados en paneles
## alrededor. Al girar, los paneles ruedan por la cara curva: el de arriba se achata y oscurece, el siguiente sube desde
## abajo. Se ve el símbolo elegido al centro y asoman el anterior y el siguiente.
## Clic (o toque) en la mitad de arriba / abajo, la rueda del ratón o ▲▼ con el mando lo giran.
## Sin drum_texture (show_drum = false) dibuja solo la cara: así se pintan los cilindros chicos del dibujo del baúl.

signal turned(step: int)

## Tambor vacío y la parte de él que es la cara de bronce (en fracciones de la imagen) donde ruedan los paneles.
@export var drum_texture: Texture2D
@export var show_drum: bool = true
@export var face: Rect2 = Rect2(0.33, 0.1, 0.485, 0.85)
## Trozo de bronce liso del tambor (en píxeles de drum_texture) que se usa como panel.
@export var panel_source: Rect2 = Rect2(66, 62, 90, 136)
## Grabados (símbolos) del cilindro, en orden.
@export var symbols: Array[Texture2D] = []
## Ángulo entre panel y panel (grados): con 60 asoman el de arriba y el de abajo.
@export var panel_angle: float = 60.0
@export var turn_time: float = 0.32
@export var engrave_color: Color = Color(0.17, 0.1, 0.04)
## Los cilindros chicos (del dibujo del baúl) siguen a uno grande: copian su giro.
var follow: CilindroGiratorio = null

var value: float = 0.0:  # posición del giro (índice con decimales mientras rueda)
	set(v):
		value = v
		queue_redraw()
var target: int = 0
var locked: bool = false
var _tween: Tween = null


func _ready() -> void:
	if follow != null:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _process(_delta: float) -> void:
	if follow != null and not is_equal_approx(value, follow.value):
		value = follow.value


## Índice del símbolo que queda al frente.
func selected() -> int:
	return posmod(target, maxi(symbols.size(), 1))


func set_selected(index: int) -> void:
	target = index
	value = float(index)


func turn(step: int) -> void:
	if locked or symbols.is_empty():
		return
	target += step
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(self, "value", float(target), turn_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	turned.emit(step)


func _gui_input(event: InputEvent) -> void:
	if follow != null:
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			turn(-1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			turn(1)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			grab_focus()
			turn(-1 if mb.position.y < size.y * 0.5 else 1)
		accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		turn(-1 if (event as InputEventScreenTouch).position.y < size.y * 0.5 else 1)
		accept_event()
	elif event.is_action_pressed("ui_up"):
		turn(-1)
		accept_event()
	elif event.is_action_pressed("ui_down"):
		turn(1)
		accept_event()


## Rectángulo donde se dibuja el tambor (mantiene la proporción de la imagen, centrado).
func drum_rect() -> Rect2:
	if drum_texture == null or not show_drum:
		return Rect2(Vector2.ZERO, size)
	var tex_size := drum_texture.get_size()
	var k: float = minf(size.x / tex_size.x, size.y / tex_size.y)
	var s := tex_size * k
	return Rect2((size - s) * 0.5, s)


func _draw() -> void:
	var dr := drum_rect()
	if drum_texture != null and show_drum:
		draw_texture_rect(drum_texture, dr, false)
	var f := Rect2(dr.position + dr.size * face.position, dr.size * face.size) if show_drum else Rect2(Vector2.ZERO, size)
	draw_face(self, f, value, symbols, drum_texture, panel_source, panel_angle, engrave_color)
	# Marco del elegido (con el foco del mando o teclado).
	if has_focus():
		var step: float = deg_to_rad(panel_angle)
		var mid_h: float = f.size.y * sin(step * 0.5)
		var cy: float = f.position.y + f.size.y * 0.5
		draw_rect(Rect2(f.position.x - 4, cy - mid_h * 0.5 - 2, f.size.x + 8, mid_h + 4), Color(1.0, 0.84, 0.42, 0.95), false, 3.0)


## Dibuja la cara curva de un cilindro en el rectángulo f: paneles de bronce con sus juntas y los símbolos grabados,
## en la posición de giro value. La usan los cilindros del panel y el baúl del bosque.
static func draw_face(canvas: CanvasItem, f: Rect2, value: float, symbols: Array, brass: Texture2D, brass_source: Rect2,
		panel_angle: float = 60.0, engrave: Color = Color(0.17, 0.1, 0.04)) -> void:
	var radius: float = f.size.y * 0.5
	var cy: float = f.position.y + radius
	var step: float = deg_to_rad(panel_angle)
	var n: int = symbols.size()
	if n == 0:
		return
	var base: int = floori(value)
	var frac: float = value - float(base)
	var line_w: float = maxf(1.0, f.size.y / 110.0)
	for k in range(-3, 4):
		var theta: float = (float(k) - frac) * step
		var a0: float = clampf(theta - step * 0.5, -PI * 0.5, PI * 0.5)
		var a1: float = clampf(theta + step * 0.5, -PI * 0.5, PI * 0.5)
		if a1 - a0 <= 0.001:
			continue
		var y0: float = cy + radius * sin(a0)
		var y1: float = cy + radius * sin(a1)
		var light: float = clampf(0.25 + 0.75 * cos(theta), 0.0, 1.0)
		# Panel de bronce (oscurece hacia los bordes del cilindro).
		var panel := Rect2(f.position.x, y0, f.size.x, y1 - y0)
		if brass != null:
			canvas.draw_texture_rect_region(brass, panel, brass_source, Color(light, light * 0.97, light * 0.92))
		# Junta entre paneles.
		canvas.draw_line(Vector2(f.position.x, y0), Vector2(f.end.x, y0), Color(0.08, 0.05, 0.02, 0.9 * light + 0.1), line_w * 2.0)
		canvas.draw_line(Vector2(f.position.x, y0 + line_w * 2.0), Vector2(f.end.x, y0 + line_w * 2.0), Color(1.0, 0.85, 0.5, 0.35 * light), line_w)
		# Símbolo grabado, achatado según el ángulo (perspectiva del cilindro).
		if absf(theta) >= PI * 0.5:
			continue
		var tex: Texture2D = symbols[posmod(base + k, n)]
		if tex == null:
			continue
		var box: float = minf(f.size.x * 0.78, radius * 2.0 * sin(step * 0.5) * 0.86)
		var ts := tex.get_size()
		var ks: float = box / maxf(ts.x, ts.y)
		var sw: float = ts.x * ks
		var sh: float = ts.y * ks * cos(theta)
		var center := Vector2(f.position.x + f.size.x * 0.5, cy + radius * sin(theta))
		var rect := Rect2(center - Vector2(sw, sh) * 0.5, Vector2(sw, sh))
		var alpha: float = clampf(cos(theta) * 1.3, 0.0, 1.0)
		# Brillo abajo y luego el surco oscuro: se ve grabado en el metal.
		canvas.draw_texture_rect(tex, Rect2(rect.position + Vector2(0, line_w * 1.5), rect.size), false, Color(1.0, 0.86, 0.55, 0.35 * alpha))
		canvas.draw_texture_rect(tex, rect, false, Color(engrave.r, engrave.g, engrave.b, 0.92 * alpha))
	# Sombra de curvatura arriba y abajo de la cara.
	var shade_h: float = f.size.y * 0.18
	for i in 6:
		var t: float = float(i) / 6.0
		var c := Color(0.04, 0.02, 0.0, 0.32 * (1.0 - t))
		canvas.draw_rect(Rect2(f.position.x, f.position.y + shade_h * t, f.size.x, shade_h / 6.0 + 0.5), c)
		canvas.draw_rect(Rect2(f.position.x, f.end.y - shade_h * (t + 1.0 / 6.0), f.size.x, shade_h / 6.0 + 0.5), c)
