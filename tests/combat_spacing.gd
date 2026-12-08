extends SceneTree
## Combate sin taparse: (1) un enemigo que se acerca a Elliot se planta SIN solaparse con su dibujo y aun así lo golpea;
## (2) Elliot, parado en su puesto junto al enemigo, también lo alcanza; (3) Elliot no atraviesa al enemigo al caminar;
## (4) si el enemigo está a su espalda, el golpe sale hacia el enemigo; (5) un remate manda lejos al enemigo.
const SCENES := [
	"res://scenes/levels/cuento1_escena1.tscn",
	"res://scenes/levels/cuento1_escena3.tscn",
]
const MAX_STEADY_OVERLAP := 8.0   # px de solape visible tolerado con el enemigo plantado (brazos y hocico al golpear aparte)
var failures: int = 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func span(sprite: AnimatedSprite2D) -> Vector2:
	return SpriteFit.visible_span_x(sprite)

func _quiet(level: Node, keep: Array) -> void:
	for c in level.get_children():
		if c is CharacterBody2D and not keep.has(c):
			c.set_physics_process(false)

func _place(actor: Node2D, foot: Vector2) -> void:
	actor.global_position += foot - actor.ground_position()

func run() -> void:
	root.get_node("GameSession").enabled = false
	root.get_node("GamePreferences").config_path = OS.get_temp_dir().path_join("palim-spacing2-prefs.cfg")
	root.get_node("AudioLandscape").shutdown()
	var seen := {}
	for scene_path in SCENES:
		var level = load(scene_path).instantiate()
		root.add_child(level)
		current_scene = level
		for i in 4: await physics_frame
		var elliot = level.get_node("Elliot")
		var types := []
		for c in level.get_children():
			# El Ranger tiene guardia y caída propias (block_chance/knockdown_chance al azar) y su dibujo está corrido a mano:
			# su alcance ya lo cubre enemy_reach.gd, aquí se excluye para que la prueba no dependa del azar.
			if c.is_in_group("enemy") and not seen.has(c.scene_file_path) and not c.is_in_group("story_boss") and c.block_chance <= 0.0:
				seen[c.scene_file_path] = true
				types.append(c)
		for enemy in types:
			var label: String = "%s/%s" % [level.name, enemy.name]
			_quiet(level, [elliot, enemy])
			enemy.set_physics_process(true)
			elliot.set_physics_process(true)
			elliot._end_attack()
			enemy.dormant = false
			enemy.detection_radius = 5000.0
			enemy.health.current_health = enemy.health.max_health
			elliot.health.current_health = elliot.health.max_health
			enemy.player = elliot
			var y: float = elliot.ground_position().y
			_place(enemy, Vector2(elliot.ground_position().x + 450.0, y))
			# (1) el enemigo se acerca y se planta sin taparlo; debe lograr golpearlo.
			var hurt_before: int = elliot.health.current_health
			var worst_steady := -9999.0
			for i in 600:
				await physics_frame
				if i > 480 and not enemy.is_attacking:
					var a := span(elliot.anim); var b := span(enemy.visual)
					worst_steady = maxf(worst_steady, minf(a.y, b.y) - maxf(a.x, b.x))
			print("SPACING %s solape_en_reposo=%.0f daño_a_Elliot=%d distancia=%.0f min=%.0f front=%.0f back=%.0f" % [label, worst_steady, hurt_before - elliot.health.current_health, absf(elliot.ground_position().x - enemy.ground_position().x), CombatSpacing.min_distance(elliot, enemy), enemy._body_front, enemy._body_back])
			check(worst_steady <= MAX_STEADY_OVERLAP, "%s: el enemigo tapa a Elliot (%.0f px)" % [label, worst_steady])
			check(elliot.health.current_health < hurt_before, "%s: el enemigo plantado no alcanza a golpear a Elliot" % label)
			# (2) Elliot en su puesto junto al enemigo lo alcanza.
			enemy.set_physics_process(false)
			elliot.set_physics_process(false)
			enemy._stagger_left = 0.0
			_place(enemy, Vector2(enemy.ground_position().x, y))
			var side := 1.0
			var need: float = CombatSpacing.min_distance(elliot, enemy)
			for facing_side in [-1.0, 1.0]:
				_place(elliot, Vector2(enemy.ground_position().x - facing_side * need, y))
				elliot.facing = Vector2.RIGHT if facing_side > 0.0 else Vector2.LEFT
				enemy._face(-facing_side)
				elliot._end_attack()
				elliot.combo_step = 0
				enemy.health.current_health = enemy.health.max_health
				var before: int = enemy.health.current_health
				elliot._do_hit("attack")
				var waited := 0.0
				while waited < 1.6 and (enemy.health.current_health >= before or elliot.is_attacking):
					await physics_frame
					waited += 1.0 / 60.0
				check(enemy.health.current_health < before, "%s: Elliot, en su puesto junto al enemigo, no lo alcanza (lado %d)" % [label, int(facing_side)])
				elliot._end_attack()
				enemy.knockback = Vector2.ZERO
			# (3) Elliot puede pasar de largo (no se bloquea).
			elliot.set_physics_process(true)
			enemy.set_physics_process(false)
			_place(enemy, Vector2(elliot.ground_position().x + 500.0, y))
			Input.action_press("move_right")
			for i in 150: await physics_frame
			Input.action_release("move_right")
			# Elliot NO queda bloqueado: puede pasar de largo (no está obligado a pelear con todos).
			var boundary: float = enemy.ground_position().x - CombatSpacing.min_distance(elliot, enemy)
			check(elliot.ground_position().x > boundary + 10.0, "%s: Elliot quedó bloqueado por el enemigo" % label)
			for i in 30: await physics_frame
			# (4) enemigo a su espalda: el golpe sale hacia él.
			elliot.set_physics_process(false)
			elliot._end_attack()
			_place(elliot, Vector2(1000.0, y))
			_place(enemy, Vector2(700.0, y))
			elliot.facing = Vector2.RIGHT
			elliot._do_hit("attack")
			check(elliot.facing.x < 0.0, "%s: el golpe no se giró hacia el enemigo que quedó atrás" % label)
			elliot._end_attack()
			# (5) un remate lo manda lejos.
			enemy.health.current_health = enemy.health.max_health
			enemy.health.max_health = maxi(enemy.health.max_health, 400)
			enemy.health.current_health = enemy.health.max_health
			enemy.set_physics_process(true)
			enemy.player = null
			enemy.dormant = false
			enemy.patrol_range = 0.0
			enemy._stagger_left = 0.0
			_place(enemy, Vector2(1500.0, y))
			var start_x: float = enemy.ground_position().x
			enemy.receive_combat_hit(10, Vector2(start_x - 120.0, y), true, 2.0)
			for i in 90: await physics_frame
			var flown: float = absf(enemy.ground_position().x - start_x)
			print("SPACING %s remate_desplazó=%.0f px" % [label, flown])
			if enemy.impact_resistance < 0.5:
				check(flown >= 150.0, "%s: el remate no lo manda lejos (%.0f px)" % [label, flown])
			enemy.health.current_health = 0
		level.queue_free()
		await process_frame
	print("COMBAT_SPACING failures=", failures)
	quit(1 if failures else 0)
