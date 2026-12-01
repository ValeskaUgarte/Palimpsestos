extends SceneTree
# Verifica que cada animación use exactamente la escala del Inspector de su SpriteFrames
# (sprite_scale × animation_scale), igual en todos sus cuadros.
# Así el personaje no cambia de tamaño al golpear, patear, correr o saltar, y se ve como en el panel SpriteFrames.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var failures := 0
	for path in ["res://scenes/characters/player/Elliot.tscn", "res://scenes/characters/player/Jhon.tscn", "res://scenes/characters/player/Thomas.tscn"]:
		var hero = load(path).instantiate()
		root.add_child(hero)
		await process_frame
		hero.set_physics_process(false)   # que el controlador no cambie la animación durante la prueba
		hero.set_process(false)
		var anim: AnimatedSprite2D = hero.get_node("AnimatedSprite2D")
		var frames := anim.sprite_frames as CharacterFrames
		if frames == null or not frames.uses_editor_pose():
			print("%s sin sprite_scale en el Inspector de su recurso de animaciones FALLA" % hero.name)
			failures += 1
			hero.queue_free()
			await process_frame
			continue
		var base := -1.0
		for clip in ["idle", "walk", "run", "attack", "attack_1", "attack_2", "finisher", "kick", "jump", "hurt", "block", "death"]:
			if not SpriteFit.has_clip(frames, clip):
				continue
			for index in frames.get_frame_count(clip):
				anim.play(clip)
				anim.frame = index
				hero._fit_pose()
				var unit: float = anim.scale.x / frames.scale_of(clip)
				if base < 0.0:
					base = unit
				var ok := absf(unit - base) < 0.001
				if not ok:
					failures += 1
				if index == 0 or not ok:
					print("%-7s %-9s cuadro %2d scale=%.4f base=%.4f %s" % [hero.name, clip, index, anim.scale.x, base, "OK" if ok else "FALLA"])
		hero.queue_free()
		await process_frame
	print("CLIP_SCALE failures=", failures)
	quit(failures)
