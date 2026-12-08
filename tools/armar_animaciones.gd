extends SceneTree
## ARMA ANIMACIONES (CharacterFrames) DESDE HOJAS DE 5 × 5 CUADROS CON FONDO TRANSPARENTE.
## Uso: godot --headless --path . -s tools/armar_animaciones.gd
##
## Para cada animación de la lista PEDIDOS:
##   - corta la hoja en cuadros (se saltan los vacíos) y la agrega al recurso (si ya existía, la reemplaza);
##   - anota en animation_feet dónde están los pies (abajo al centro de lo dibujado, mediana de los cuadros);
##   - anota en animation_scale el tamaño que deja al personaje con el ALTO pedido en pantalla, igual en todas sus
##     acciones (así no se ve más grande al caminar y más chico al hablar).
## No toca las demás animaciones ni otros datos del recurso. Después todo se sigue ajustando en el Inspector.

const COLS := 5
const ROWS := 5

## recurso → {"alto": alto en pantalla (px), "escala": sprite_scale (0 = no cambiar), "nuevo": true = recurso nuevo,
##            "anims": [[nombre, hoja, fps, bucle, cuadros (vacío = todos)], ...], "golpe": cuadro de contacto del ataque}
const PEDIDOS := {
	"res://assets/characters/Talia/talia-actions.tres": {
		"alto": 299.0, "escala": 1.4, "nuevo": true,
		"anims": [["idle", "res://assets/characters/Talia/talia-talk.png", 1.0, false, [0]],
			["talk", "res://assets/characters/Talia/talia-talk.png", 12.0, true, []],
			["walk", "res://assets/characters/Talia/talia-walk.png", 16.0, true, []]]},
	"res://assets/npc/bella/Secretario/secretario-actions.tres": {
		"alto": 291.0, "escala": 1.4, "nuevo": true,
		"anims": [["idle", "res://assets/npc/bella/Secretario/secretario-talk.png", 1.0, false, [0]],
			["talk", "res://assets/npc/bella/Secretario/secretario-talk.png", 12.0, true, []],
			["walk", "res://assets/npc/bella/Secretario/secretario-talk.png", 1.0, false, [0]]]},
	"res://assets/npc/bella/Gemelos/sol-actions.tres": {
		"alto": 120.0, "escala": 0.6, "nuevo": true,
		"anims": [["idle", "res://assets/npc/bella/Gemelos/sol-walk.png", 1.0, false, [2]],
			["walk", "res://assets/npc/bella/Gemelos/sol-walk.png", 16.0, true, []]]},
	"res://assets/npc/bella/Gemelos/luna-actions.tres": {
		"alto": 112.0, "escala": 0.6, "nuevo": true,
		"anims": [["idle", "res://assets/npc/bella/Gemelos/luna-walk.png", 1.0, false, [2]],
			["walk", "res://assets/npc/bella/Gemelos/luna-walk.png", 16.0, true, []]]},
	"res://assets/enemies/Reina/reina-transformada-actions.tres": {
		"alto": 329.0, "escala": 1.5, "nuevo": true, "golpe": 7,
		"anims": [["idle", "res://assets/enemies/Reina/reina-transformada-talk.png", 1.0, false, [0]],
			["talk", "res://assets/enemies/Reina/reina-transformada-talk.png", 12.0, true, []],
			["walk", "res://assets/enemies/Reina/reina-transformada-walk.png", 16.0, true, []],
			["attack", "res://assets/enemies/Reina/reina-transformada-punch.png", 18.0, false, []],
			["kick", "res://assets/enemies/Reina/reina-transformada-kick.png", 18.0, false, []],
			["death", "res://assets/enemies/Reina/reina-transformada-death.png", 14.0, false, []]]},
	# El Rey: quieto y hablando con la hoja "talk" (antes el quieto era un cuadro de caminar).
	"res://assets/enemies/Rey/rey-actions.tres": {
		"alto": 0.0, "escala": 0.0, "nuevo": false, "medir_con": "walk",
		"anims": [["idle", "res://assets/enemies/Rey/rey-talk.png", 1.0, false, [0]],
			["talk", "res://assets/enemies/Rey/rey-talk.png", 12.0, true, []]]},
}

var _images: Dictionary = {}


func _initialize() -> void:
	for path in PEDIDOS:
		_build(path, PEDIDOS[path])
	print("ANIMACIONES LISTAS")
	quit()


func _sheet(path: String) -> Image:
	if not _images.has(path):
		var img: Image = (load(path) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		_images[path] = img
	return _images[path]


func _cell(sheet: Image, index: int) -> Rect2i:
	var w: int = sheet.get_width() / COLS
	var h: int = sheet.get_height() / ROWS
	return Rect2i((index % COLS) * w, (index / COLS) * h, w, h)


# Mediana de alto dibujado y de pies (x al centro de lo que toca el suelo, y = borde de abajo) en los cuadros dados.
func _measure(sheet: Image, cells: Array) -> Dictionary:
	var heights: Array = []
	var feet_x: Array = []
	var feet_y: Array = []
	for index in cells:
		var region: Image = sheet.get_region(_cell(sheet, index))
		var used: Rect2i = region.get_used_rect()
		if used.size.y <= 0:
			continue
		heights.append(used.size.y)
		feet_y.append(used.end.y)
		# Centro de los píxeles visibles en la franja de los pies (las 14 filas de abajo).
		var total := 0.0
		var count := 0
		for y in range(maxi(used.end.y - 14, used.position.y), used.end.y):
			for x in range(used.position.x, used.end.x):
				if region.get_pixel(x, y).a > 0.4:
					total += x
					count += 1
		feet_x.append(total / count if count > 0 else used.get_center().x)
	heights.sort(); feet_x.sort(); feet_y.sort()
	if heights.is_empty():
		return {}
	return {"h": float(heights[heights.size() / 2]), "feet": Vector2(roundf(feet_x[feet_x.size() / 2]), feet_y[feet_y.size() / 2])}


func _cells_with_art(sheet: Image) -> Array:
	var out: Array = []
	for i in COLS * ROWS:
		if sheet.get_region(_cell(sheet, i)).get_used_rect().size.y > 0:
			out.append(i)
	return out


func _build(path: String, spec: Dictionary) -> void:
	var frames: CharacterFrames
	if bool(spec.get("nuevo", false)) or not ResourceLoader.exists(path):
		frames = CharacterFrames.new()
		if frames.has_animation(&"default"):
			frames.remove_animation(&"default")
	else:
		frames = load(path) as CharacterFrames
	if float(spec.get("escala", 0.0)) > 0.0:
		frames.sprite_scale = float(spec["escala"])
	var target: float = float(spec.get("alto", 0.0))
	# Sin alto pedido: el de una animación que ya está (ej. el Rey: el alto con que camina).
	if target <= 0.0 and spec.has("medir_con"):
		var ref: StringName = StringName(spec["medir_con"])
		var tex := frames.get_frame_texture(ref, 0) as AtlasTexture
		var cells_ref: Array = []
		for i in frames.get_frame_count(ref):
			var t := frames.get_frame_texture(ref, i) as AtlasTexture
			var cw: int = t.atlas.get_width() / COLS
			var ch: int = t.atlas.get_height() / ROWS
			cells_ref.append(int(t.region.position.y) / ch * COLS + int(t.region.position.x) / cw)
		var m: Dictionary = _measure(_sheet(tex.atlas.resource_path), cells_ref)
		target = m["h"] * frames.sprite_scale * frames.scale_of(ref)
	var feet: Dictionary = frames.animation_feet.duplicate()
	var scales: Dictionary = frames.animation_scale.duplicate()
	for a in spec["anims"]:
		var anim: StringName = StringName(a[0])
		var sheet_path: String = a[1]
		var sheet: Image = _sheet(sheet_path)
		var cells: Array = a[4] if not (a[4] as Array).is_empty() else _cells_with_art(sheet)
		if frames.has_animation(anim):
			frames.remove_animation(anim)
		frames.add_animation(anim)
		frames.set_animation_speed(anim, float(a[2]))
		frames.set_animation_loop(anim, bool(a[3]))
		var texture: Texture2D = load(sheet_path)
		for index in cells:
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(_cell(sheet, index))
			atlas.filter_clip = true
			frames.add_frame(anim, atlas)
		# La muerte termina en el suelo: el alto se mide en sus primeros cuadros, todavía de pie.
		var m: Dictionary = _measure(sheet, cells.slice(0, 3) if anim == &"death" else cells)
		if m.is_empty():
			continue
		feet[String(anim)] = m["feet"]
		scales[String(anim)] = snappedf(target / (m["h"] * frames.sprite_scale), 0.001)
		print("  ", path.get_file(), " · ", anim, ": cuadros=", cells.size(), " alto dibujo=", m["h"], " pies=", m["feet"], " escala=", scales[String(anim)])
	frames.animation_feet = feet
	frames.animation_scale = scales
	if spec.has("golpe"):
		frames.attack_contact_frame = int(spec["golpe"])
	var err := ResourceSaver.save(frames, path)
	print(path.get_file(), " guardado (", err, ") alto=", target)
