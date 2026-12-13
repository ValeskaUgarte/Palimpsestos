extends SceneTree
## Recorta assets/ui/kit/hoja_botones_menu.png (2 columnas x 4 filas) en los botones del kit.
## Cada botón se guarda a 150 px de alto (ui_kit.gd los dibuja más altos que los anchos antiguos).
## Uso: godot --headless --path . -s tools/recortar_botones_menu.gd
const SRC := "res://assets/ui/kit/hoja_botones_menu.png"
const NAMES := [
	["btn_demo", "btn_continuar_demo"],
	["btn_importar_checkpoint", "btn_continuar_partidas"],
	["btn_volver", "btn_comodidad"],
	["btn_volver_cuento", "btn_cerrar_b"],
]
const HEIGHT := 150

func _initialize() -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(SRC))
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	# Filas: franjas horizontales con píxeles visibles, separadas por huecos transparentes.
	var rows: Array = []
	var inside := false
	var start := 0
	for y in h:
		var any := false
		for x in range(0, w, 2):
			if img.get_pixel(x, y).a > 0.2:
				any = true
				break
		if any and not inside:
			inside = true
			start = y
		elif not any and inside:
			inside = false
			if y - start > 60:
				rows.append(Vector2i(start, y))
	if inside and h - start > 60:
		rows.append(Vector2i(start, h))
	print("filas: ", rows)
	for r in mini(rows.size(), NAMES.size()):
		# Corte entre los dos botones: la columna vacía más cercana al centro (los adornos casi se tocan).
		var split := w / 2
		var best := 99999
		for x in range(w / 2 - 120, w / 2 + 120):
			var empty := true
			for y in range(rows[r].x, rows[r].y):
				if img.get_pixel(x, y).a > 0.2:
					empty = false
					break
			if empty and absi(x - w / 2) < best:
				best = absi(x - w / 2)
				split = x
		for c in 2:
			var x0: int = 0 if c == 0 else split
			var cw: int = split if c == 0 else w - split
			var region := img.get_region(Rect2i(x0, rows[r].x, cw, rows[r].y - rows[r].x))
			var used := region.get_used_rect()
			var piece := region.get_region(used)
			var out_w := int(round(float(piece.get_width()) * HEIGHT / float(piece.get_height())))
			piece.resize(out_w, HEIGHT, Image.INTERPOLATE_LANCZOS)
			var path := "res://assets/ui/kit/%s.png" % NAMES[r][c]
			piece.save_png(ProjectSettings.globalize_path(path))
			print(NAMES[r][c], " ", piece.get_size())
	quit()
