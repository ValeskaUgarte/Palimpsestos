extends SceneTree
## AGREGA "despertar" (tendido → de pie) Y "desmayo" (lo mismo al revés: de pie → tendido) A CADA PERSONAJE,
## DESDE LOS CUADROS DE SUS GIF (assets/cinematicas/despertar_<nombre>/frame_*.png).
## Uso: godot --headless --path . -s tools/armar_despertar.gd
##
## - El tamaño queda igual al del personaje de pie en el juego (se mide su animación "idle"): el último cuadro del GIF
##   (ya de pie) mide en pantalla lo mismo que el idle.
## - Los pies: abajo al centro de la figura de pie del último cuadro (todos los cuadros del GIF comparten el suelo).
## - La velocidad y la duración de cada cuadro vienen del GIF (despertar_<nombre>.tres).
## No toca nada más del recurso. Después todo se sigue ajustando en el Inspector (animation_scale / animation_feet).

const PEDIDOS := {
	"res://assets/characters/elliot/elliot-actions.tres": "res://assets/cinematicas/despertar_elliot",
	"res://assets/characters/ethan/ethan-actions.tres": "res://assets/cinematicas/despertar_ethan",
	"res://assets/characters/John/jhon-actions.tres": "res://assets/cinematicas/despertar_jhon",
	"res://assets/characters/Mara/mara-actions.tres": "res://assets/cinematicas/despertar_mara",
	"res://assets/characters/Stephy/stephy-actions.tres": "res://assets/cinematicas/despertar_stephy",
	"res://assets/characters/Thomas/thomas-actions.tres": "res://assets/cinematicas/despertar_thomas",
}


func _initialize() -> void:
	for path in PEDIDOS:
		_build(path, PEDIDOS[path])
	print("DESPERTAR LISTO")
	quit()


func _image_of(texture: Texture2D) -> Image:
	var img: Image
	if texture is AtlasTexture:
		var at := texture as AtlasTexture
		img = at.atlas.get_image()
		if img.is_compressed():
			img.decompress()
		img = img.get_region(Rect2i(at.region))
	else:
		img = texture.get_image()
		if img.is_compressed():
			img.decompress()
	return img


func _median(values: Array) -> float:
	values.sort()
	return float(values[values.size() / 2])


# Alto en pantalla del personaje de pie (mediana del alto dibujado de su idle × escalas).
func _standing_height(frames: CharacterFrames) -> float:
	var clip: StringName = &"idle" if frames.has_animation(&"idle") else &"walk"
	var heights: Array = []
	for i in frames.get_frame_count(clip):
		var used := _image_of(frames.get_frame_texture(clip, i)).get_used_rect()
		if used.size.y > 0:
			heights.append(used.size.y)
	return _median(heights) * frames.sprite_scale * frames.scale_of(clip)


func _build(path: String, folder: String) -> void:
	var frames := load(path) as CharacterFrames
	var gif := load(folder + "/" + folder.get_file() + ".tres") as SpriteFrames
	if frames == null or gif == null:
		push_error("Falta " + path + " o " + folder)
		return
	var target: float = _standing_height(frames)
	var count: int = gif.get_frame_count(&"default")
	var textures: Array = []
	var durations: Array = []
	for i in count:
		textures.append(gif.get_frame_texture(&"default", i))
		durations.append(gif.get_frame_duration(&"default", i))
	# El último cuadro: de pie. De ahí salen el alto y los pies.
	var last := _image_of(textures[count - 1])
	var used := last.get_used_rect()
	var total := 0.0
	var n := 0
	for y in range(maxi(used.end.y - 12, used.position.y), used.end.y):
		for x in range(used.position.x, used.end.x):
			if last.get_pixel(x, y).a > 0.4:
				total += x
				n += 1
	var feet := Vector2(roundf(total / n if n > 0 else used.get_center().x), used.end.y)
	var anim_scale: float = snappedf(target / (used.size.y * frames.sprite_scale), 0.001)
	var feet_dict: Dictionary = frames.animation_feet.duplicate()
	var scale_dict: Dictionary = frames.animation_scale.duplicate()
	for clip in [&"despertar", &"desmayo"]:
		if frames.has_animation(clip):
			frames.remove_animation(clip)
		frames.add_animation(clip)
		frames.set_animation_speed(clip, gif.get_animation_speed(&"default"))
		frames.set_animation_loop(clip, false)
		for k in count:
			var i: int = k if clip == &"despertar" else count - 1 - k
			frames.add_frame(clip, textures[i], durations[i])
		feet_dict[String(clip)] = feet
		scale_dict[String(clip)] = anim_scale
	frames.animation_feet = feet_dict
	frames.animation_scale = scale_dict
	var err := ResourceSaver.save(frames, path)
	print(path.get_file(), ": de pie mide ", target, " px · pies ", feet, " · escala ", anim_scale, " · guardado (", err, ")")
