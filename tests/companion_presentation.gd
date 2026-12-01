extends SceneTree
# Presentación de los jugables (Elliot, Jhon, Thomas). El tamaño y los pies vienen SOLO del Inspector de su SpriteFrames
# (CharacterFrames: sprite_scale, animation_scale, animation_feet). Invariantes:
#  - dentro de una misma animación, el sprite tiene la misma escala y la misma posición en todos los cuadros
#    (el código no mueve ni agranda nada cuadro a cuadro: el movimiento es el que está dibujado en la hoja);
#  - la escala de cada animación es exactamente sprite_scale × animation_scale;
#  - el punto de pies del Inspector (animation_feet) queda sobre la línea de suelo del actor.

const FOOT_TOLERANCE := 1.0

var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func _fail(message: String) -> void:
	failures += 1
	push_error(message)

func run() -> void:
	root.get_node("GameSession").enabled = false
	root.get_node("GamePreferences").config_path = OS.get_temp_dir().path_join("palim-preferences-tests.cfg")
	for character in ["Elliot", "Jhon", "Thomas"]:
		var actor = load("res://scenes/characters/player/" + character + ".tscn").instantiate()
		actor.is_companion = true
		root.add_child(actor)
		actor.set_physics_process(false)
		actor.set_process(false)
		var frames := actor.anim.sprite_frames as CharacterFrames
		if frames == null or not frames.uses_editor_pose():
			_fail(character + ": su SpriteFrames no tiene sprite_scale en el Inspector")
			actor.queue_free()
			await process_frame
			continue
		for animation in frames.get_animation_names():
			var count: int = frames.get_frame_count(animation)
			if count == 0:
				continue
			var first_scale := Vector2.ZERO
			var first_position := Vector2.ZERO
			for frame in count:
				actor.anim.animation = animation
				actor.anim.frame = frame
				actor._fit_pose()
				if frame == 0:
					first_scale = actor.anim.scale
					first_position = actor.anim.position
					var expected: float = frames.pose_scale(animation)
					if absf(actor.anim.scale.x - expected) > 0.0005:
						_fail("%s: escala de '%s' = %.4f, el Inspector dice %.4f" % [character, animation, actor.anim.scale.x, expected])
					var size: Vector2 = frames.get_frame_texture(animation, 0).get_size()
					var feet: Vector2 = frames.feet_of(animation, size, 0)
					var drawn_foot: float = actor.anim.global_position.y + (feet.y - size.y * 0.5) * actor.anim.scale.y - frames.offset_of(animation).y
					if absf(drawn_foot - actor.ground_position().y) > FOOT_TOLERANCE:
						_fail("%s: pies de '%s' fuera del suelo (%.1f px)" % [character, animation, drawn_foot - actor.ground_position().y])
				elif not actor.anim.scale.is_equal_approx(first_scale) or (not frames.frame_feet.has(String(animation)) and not actor.anim.position.is_equal_approx(first_position)):
					# Las animaciones con pies cuadro por cuadro (frame_feet, ej. despertar) sí cambian de posición: es el dato del Inspector.
					_fail("%s: '%s' cambia de tamaño o posición en el cuadro %d" % [character, animation, frame])
					break
		actor.queue_free()
		await process_frame
	print("COMPANION_PRESENTATION failures=", failures)
	quit(failures)
