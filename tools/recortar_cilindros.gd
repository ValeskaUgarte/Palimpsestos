extends SceneTree
## RECORTA LAS PIEZAS DEL BAÚL DE LOS CILINDROS (Cuento I, escena 1) desde las hojas del autor y les quita el fondo.
## Uso: godot --headless --path . -s tools/recortar_cilindros.gd
## Hojas en assets/ui/acertijos/cilindros/hojas/; las piezas salen en assets/ui/acertijos/cilindros/.
## Cada pieza: [hoja, nombre, Rect2i aproximado, tolerancia (opcional; más baja para dibujos oscuros como el baúl)]. El fondo café de la hoja se borra desde los bordes del recorte
## (relleno por color parecido al del borde) y la imagen se ajusta a lo dibujado.

const D := "res://assets/ui/acertijos/cilindros/"
const P := "hojas/hoja_preguntas.png"
const B := "hojas/hoja_baul.png"
const C := "hojas/hoja_cilindros.png"

const PIEZAS := [
	[P, "pregunta_siguio", Rect2i(18, 250, 375, 505)],
	[P, "pregunta_distrajo", Rect2i(398, 250, 358, 505)],
	[P, "pregunta_cantaba", Rect2i(772, 250, 372, 505)],
	[P, "pregunta_llevaba", Rect2i(1148, 250, 375, 505)],
	[B, "baul_cerrado", Rect2i(0, 0, 530, 380), 0.03],
	[B, "baul_abierto", Rect2i(535, 0, 425, 380), 0.03],
	[B, "cilindro_vacio", Rect2i(30, 425, 195, 275), 0.03],
	[C, "placa_titulo", Rect2i(575, 790, 435, 205), 0.03],
	[C, "flecha_izq", Rect2i(125, 795, 165, 200)],
	[C, "flecha_der", Rect2i(305, 795, 150, 200)],
	[C, "boton_probar", Rect2i(1025, 800, 180, 190)],
	[C, "boton_cerrar", Rect2i(1210, 800, 185, 190)],
	# Fichas de cada cilindro (la primera de cada uno es la respuesta).
	[C, "ficha_huella", Rect2i(8, 512, 118, 130)],
	[C, "ficha_luna", Rect2i(128, 512, 117, 130)],
	[C, "ficha_arbol", Rect2i(243, 512, 120, 130)],
	[C, "ficha_garras", Rect2i(360, 512, 118, 130)],
	[C, "ficha_flores", Rect2i(525, 515, 115, 120)],
	[C, "ficha_hoja", Rect2i(637, 515, 113, 120)],
	[C, "ficha_hongo", Rect2i(747, 515, 113, 120)],
	[C, "ficha_rama", Rect2i(637, 640, 113, 120)],
	[C, "ficha_pluma", Rect2i(900, 515, 107, 120)],
	[C, "ficha_pajaro", Rect2i(1008, 515, 106, 120)],
	[C, "ficha_hojas", Rect2i(1008, 640, 106, 120)],
	[C, "ficha_ramita", Rect2i(1115, 640, 113, 120)],
	[C, "ficha_pastel", Rect2i(1250, 515, 110, 120)],
	[C, "ficha_pocion", Rect2i(1355, 515, 110, 120)],
	[C, "ficha_tarta", Rect2i(1250, 640, 110, 120)],
	[C, "ficha_pan", Rect2i(1355, 640, 110, 120)],
]

var _sheets: Dictionary = {}


func _initialize() -> void:
	for p in PIEZAS:
		_cut(p[0], p[1], p[2], p[3] if p.size() > 3 else 0.075)
	# Grabados: el símbolo de cada ficha sin el pergamino ni el marco, para grabarlo en el bronce del cilindro.
	for p in PIEZAS:
		if String(p[1]).begins_with("ficha_"):
			_engrave(String(p[1]))
	print("PIEZAS LISTAS")
	quit()


func _engrave(piece: String) -> void:
	var tile := Image.load_from_file(ProjectSettings.globalize_path(D + piece + ".png"))
	tile.convert(Image.FORMAT_RGBA8)
	var w := tile.get_width()
	var h := tile.get_height()
	# Solo el interior (sin el marco ni los remaches de las esquinas).
	var inner := Rect2i(int(w * 0.17), int(h * 0.15), int(w * 0.66), int(h * 0.64))
	var out := Image.create(inner.size.x, inner.size.y, false, Image.FORMAT_RGBA8)
	for y in inner.size.y:
		for x in inner.size.x:
			var c := tile.get_pixel(inner.position.x + x, inner.position.y + y)
			var lum := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
			var a := clampf((0.42 - lum) / 0.2, 0.0, 1.0) * c.a
			out.set_pixel(x, y, Color(1, 1, 1, a))
	var used := out.get_used_rect()
	if used.size.x > 0:
		out = out.get_region(used)
	out.save_png(ProjectSettings.globalize_path(D + piece.replace("ficha_", "grabado_") + ".png"))


func _sheet(path: String) -> Image:
	if not _sheets.has(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(D + path))
		img.convert(Image.FORMAT_RGBA8)
		_sheets[path] = img
	return _sheets[path]


func _close(a: Color, b: Color, tol: float) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < tol


func _cut(sheet_path: String, piece: String, rect: Rect2i, tol: float) -> void:
	var img: Image = _sheet(sheet_path).get_region(rect)
	var w := img.get_width()
	var h := img.get_height()
	# Si la hoja ya trae el fondo transparente (los bordes del recorte sin dibujo), solo se recorta: la varita se comía
	# partes oscuras del dibujo (la rueda del cilindro).
	var clear := 0
	for x in w:
		clear += int(img.get_pixel(x, 0).a < 0.1) + int(img.get_pixel(x, h - 1).a < 0.1)
	if clear > w:
		var trimmed := img.get_region(img.get_used_rect())
		trimmed.save_png(ProjectSettings.globalize_path(D + piece + ".png"))
		print(piece, " ", trimmed.get_size(), " (fondo transparente)")
		return
	# Color de fondo: el de los bordes del recorte. Se borra todo lo parecido que esté conectado al borde.
	var seen := PackedByteArray()
	seen.resize(w * h)
	# Varita mágica: se avanza desde los bordes por píxeles que cambian poco respecto al vecino (el degradado suave
	# del fondo). En el contorno del dibujo hay un salto de color y ahí se detiene (aunque el dibujo sea oscuro).
	var src := img.duplicate() as Image
	var stack: Array = []
	for x in w:
		stack.append([Vector2i(x, 0), src.get_pixel(x, 0)]); stack.append([Vector2i(x, h - 1), src.get_pixel(x, h - 1)])
	for y in h:
		stack.append([Vector2i(0, y), src.get_pixel(0, y)]); stack.append([Vector2i(w - 1, y), src.get_pixel(w - 1, y)])
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var p: Vector2i = item[0]
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var i := p.y * w + p.x
		if seen[i] == 1:
			continue
		var c := src.get_pixelv(p)
		if not _close(c, item[1], tol):
			continue
		var lum := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
		if lum > 0.42:
			continue
		seen[i] = 1
		img.set_pixelv(p, Color(0, 0, 0, 0))
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			stack.append([p + d, c])
	# Borde suave: lo que toca el fondo borrado queda semitransparente (sin aserrado).
	var soft := img.duplicate() as Image
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if seen[y * w + x] == 1:
				continue
			var holes := 0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if seen[(y + d.y) * w + x + d.x] == 1:
					holes += 1
			if holes > 0:
				var c2 := soft.get_pixel(x, y)
				c2.a *= 1.0 - 0.2 * holes
				soft.set_pixel(x, y, c2)
	img = soft
	var used := img.get_used_rect()
	var out := img.get_region(used)
	out.save_png(ProjectSettings.globalize_path(D + piece + ".png"))
	print(piece, " ", out.get_size())
