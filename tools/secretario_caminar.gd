extends SceneTree
## SECRETARIO (cuento 3): pone su caminata nueva en secretario-actions.tres.
## Hoja: assets/npc/bella/Secretario/secretario_walk.png (grilla 5x5 de 256 px, 25 cuadros, mira a la derecha).
## Mantiene "idle" y "talk"; la caminata se ajusta al mismo alto que "talk".
## Uso: godot --headless --path . -s tools/secretario_caminar.gd
const D := "res://assets/npc/bella/Secretario/"
const CELL := 256
const PER_ROW := 5
const COUNT := 25

func _used(tex: Texture2D) -> Rect2i:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	return img.get_used_rect()

func _initialize() -> void:
	var frames := load(D + "secretario-actions.tres") as SpriteFrames
	var sheet := load(D + "secretario_walk.png") as Texture2D
	var img := sheet.get_image()
	if img.is_compressed():
		img.decompress()
	var talk_rect := _used(frames.get_frame_texture(&"talk", 0))
	var top := 99999
	var bottom := 0
	var cx := 0.0
	frames.clear(&"walk")
	for i in COUNT:
		var cell := Rect2i((i % PER_ROW) * CELL, (i / PER_ROW) * CELL, CELL, CELL)
		var used := img.get_region(cell).get_used_rect()
		top = mini(top, used.position.y)
		bottom = maxi(bottom, used.end.y)
		cx += used.get_center().x
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(cell)
		frames.add_frame(&"walk", atlas)
	cx /= COUNT
	frames.set_animation_speed(&"walk", 16.0)
	frames.set_animation_loop(&"walk", true)
	var scales: Dictionary = frames.get("animation_scale")
	var talk_scale: float = float(scales.get("talk", 1.0))
	scales["walk"] = snappedf(talk_scale * float(talk_rect.size.y) / float(bottom - top), 0.001)
	frames.set("animation_scale", scales)
	var feet: Dictionary = frames.get("animation_feet")
	feet["walk"] = Vector2(roundf(cx), bottom)
	frames.set("animation_feet", feet)
	ResourceSaver.save(frames, D + "secretario-actions.tres")
	print("SECRETARIO LISTO alto_caminata=", bottom - top, " alto_talk=", talk_rect.size.y, " escala_walk=", scales["walk"], " pies=", feet["walk"])
	quit()
