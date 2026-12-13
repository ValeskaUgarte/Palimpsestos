extends SceneTree
## ESPOSA DEL COCINERO (cuento 3, patio): arma su SpriteFrames desde la hoja de caminata.
## Hoja: assets/npc/bella/MujerCocinero/mujer_cocinero_walk.png (cuadros de 256x256, 5 por fila, 13 cuadros, mira a la derecha).
## Uso: godot --headless --path . -s tools/mujer_cocinero.gd  → mujer_cocinero-actions.tres
const D := "res://assets/npc/bella/MujerCocinero/"
const CELL := 256
const PER_ROW := 5
const COUNT := 13
## Alto en pantalla de la figura (px), antes de la escala del nodo en la escena.
const ALTO := 330.0

func _initialize() -> void:
	var sheet := load(D + "mujer_cocinero_walk.png") as Texture2D
	var img := sheet.get_image()
	if img.is_compressed():
		img.decompress()
	var frames := CharacterFrames.new()
	frames.remove_animation(&"default")
	var top := 99999
	var bottom := 0
	var cx := 0.0
	var walk: Array[AtlasTexture] = []
	for i in COUNT:
		var cell := Rect2i((i % PER_ROW) * CELL, (i / PER_ROW) * CELL, CELL, CELL)
		var used := img.get_region(cell).get_used_rect()
		top = mini(top, used.position.y)
		bottom = maxi(bottom, used.end.y)
		cx += used.get_center().x
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(cell)
		walk.append(atlas)
	cx /= COUNT
	frames.add_animation(&"walk")
	frames.set_animation_speed(&"walk", 10.0)
	for t in walk:
		frames.add_frame(&"walk", t)
	for anim in [&"idle", &"talk"]:
		frames.add_animation(anim)
		frames.set_animation_speed(anim, 5.0)
		frames.add_frame(anim, walk[0])
	frames.sprite_scale = ALTO / float(bottom - top)
	var feet := Vector2(roundf(cx), bottom)
	frames.animation_feet = {"idle": feet, "talk": feet, "walk": feet}
	ResourceSaver.save(frames, D + "mujer_cocinero-actions.tres")
	print("MUJER LISTA alto=", bottom - top, " escala=", frames.sprite_scale, " pies=", feet)
	quit()
