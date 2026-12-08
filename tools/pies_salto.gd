extends SceneTree
## PIES DEL SALTO CUADRO A CUADRO (frame_feet["jump"]) de los personajes jugables.
## Uso: godot --headless --path . -s tools/pies_salto.gd
## Las hojas de salto dibujan al personaje subiendo dentro del cuadro. Con un solo punto de pies para toda la animación,
## esa subida del dibujo se sumaba a la del juego (el personaje se disparaba muy alto y parecía estirarse).
## Aquí se mide en cada cuadro dónde termina el dibujo (la suela) y se guarda como sus pies: así la altura del salto la
## decide SOLO el juego (más alto mientras se mantiene el botón). La X queda la de animation_feet["jump"].
## Se escribe directo en el texto del .tres (ResourceSaver quitaba los uid). Después se ajusta a mano en el Inspector.

const FILES := [
	"res://assets/characters/elliot/elliot-actions.tres",
	"res://assets/characters/John/jhon-actions.tres",
	"res://assets/characters/Thomas/thomas-actions.tres",
]


func _initialize() -> void:
	for path in FILES:
		_process_file(path)
	quit()


func _bottom(texture: Texture2D) -> int:
	var img: Image = texture.get_image()
	if img.is_compressed():
		img.decompress()
	for y in range(img.get_height() - 1, -1, -1):
		var count := 0
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				count += 1
				if count >= 3:
					return y
	return img.get_height() - 1


func _process_file(path: String) -> void:
	var frames := load(path) as CharacterFrames
	if frames == null or not frames.has_animation("jump"):
		return
	var base: Variant = frames.animation_feet.get("jump", null)
	var fx: float = (base as Vector2).x if base is Vector2 else frames.get_frame_texture("jump", 0).get_width() * 0.5
	var parts: PackedStringArray = []
	for i in frames.get_frame_count("jump"):
		parts.append("Vector2(%d, %d)" % [int(fx), _bottom(frames.get_frame_texture("jump", i))])
	var entry := "\"jump\": [%s]" % ", ".join(parts)
	var abs_path := ProjectSettings.globalize_path(path)
	var text := FileAccess.get_file_as_string(abs_path)
	var lines := text.split("\n")
	var out: PackedStringArray = []
	var i := 0
	var done := false
	while i < lines.size():
		var line: String = lines[i]
		if line.begins_with("frame_feet = {"):
			# Bloque existente: se reemplaza la entrada "jump" (si la hay) y se agrega la nueva.
			var body: PackedStringArray = []
			i += 1
			while i < lines.size() and lines[i] != "}":
				var item: String = lines[i].trim_suffix(",")
				if not item.begins_with("\"jump\""):
					body.append(item)
				i += 1
			body.append(entry)
			out.append("frame_feet = {")
			out.append(",\n".join(body))
			out.append("}")
			done = true
			i += 1
			continue
		if not done and line.begins_with("character_height = "):
			out.append("frame_feet = {")
			out.append(entry)
			out.append("}")
			done = true
		out.append(line)
		i += 1
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	print(path.get_file(), ": ", entry.left(160), "...")
