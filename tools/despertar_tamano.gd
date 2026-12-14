extends SceneTree
## Tamaño parejo en "despertar" (tendido → de pie): tendidos medían distinto que de pie (Elliot y Jhon ~25% más
## largos, Thomas casi la mitad). Escribe frame_scale["despertar"] en cada CharacterFrames: el cuadro tendido queda
## con el largo del alto de pie (x0.95) y los siguientes van hacia 1 según cuánto se levantó (alto del cuadro).
## Uso: godot --headless --path . -s tools/despertar_tamano.gd
const FILES := {
	"Elliot": "res://assets/characters/elliot/elliot-actions.tres",
	"Jhon": "res://assets/characters/John/jhon-actions.tres",
	"Thomas": "res://assets/characters/Thomas/thomas-actions.tres",
}
const CLIP := &"despertar"

func _size(frames: SpriteFrames, i: int) -> Vector2:
	var img := frames.get_frame_texture(CLIP, i).get_image()
	if img.is_compressed():
		img.decompress()
	return Vector2(img.get_used_rect().size)

func _initialize() -> void:
	for who in FILES:
		var frames := load(FILES[who]) as SpriteFrames
		if not frames.has_animation(CLIP):
			continue
		var fs: Dictionary = frames.get("frame_scale")
		fs.erase(String(CLIP))
		fs.erase(CLIP)
		var n := frames.get_frame_count(CLIP)
		var first := _size(frames, 0)
		var last := _size(frames, n - 1)
		var s0: float = 0.95 * last.y / first.x
		var list: Array = []
		for i in n:
			var h: float = _size(frames, i).y
			var t: float = clampf((h - first.y) / maxf(1.0, last.y - first.y), 0.0, 1.0)
			list.append(snappedf(lerpf(s0, 1.0, t), 0.001))
		fs[String(CLIP)] = list
		frames.set("frame_scale", fs)
		ResourceSaver.save(frames, FILES[who])
		print(who, " despertar frame_scale=", list)
	quit()
