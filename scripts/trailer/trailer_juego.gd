extends Node
## TRÁILER CON EL JUEGO REAL (modo historia). Escena: scenes/trailer/trailer_juego.tscn
## Cada ejecución graba UNA toma del juego, cargando el nivel real del modo historia (nada de la demo). Elliot lo maneja
## un "jugador automático" que pulsa los mismos botones que tú (caminar, correr, golpe, patada, bloquear, interactuar);
## Jhon, Thomas y los enemigos usan su IA normal, así que las peleas son peleas de verdad.
##   Godot --path <proyecto> --write-movie build/trailer/<toma>.avi --fixed-fps 25 --resolution 1920x1080
##         res://scenes/trailer/trailer_juego.tscn -- toma=<toma>
## Tomas: caminata, ranger, lobo. tools/armar_trailer.ps1 las graba todas y las une con las secuencias
## (assets/secuencia01..04.mp4) y el audio "El lado oscuro del relato".
## Nunca toca tu partida: el guardado y el progreso van a archivos temporales mientras graba.

const PRESENTACION := "res://assets/trailer/presentacion/%s/"
const JHON := preload("res://scenes/characters/player/Jhon.tscn")
const THOMAS := preload("res://scenes/characters/player/Thomas.tscn")
## Scripts de la historia que se quitan del nivel al grabar (diálogos y narraciones que detendrían la toma).
const QUITAR_SCRIPTS := ["story_trigger.gd", "defeat_dialogue.gd", "wake_up_intro.gd"]
## Cosas del juego que no van en el tráiler (en cualquier parte del nivel): carteles e inscripciones con texto,
## objetos del suelo, obstáculos de salto (rocas, troncos, pilas), puzzles y comida para recoger.
const QUITAR_COSAS := ["clue_sign.gd", "story_pickup.gd", "story_trail.gd", "jump_obstacle.gd", "cilindros.gd",
	"monolith_puzzle.gd", "story_portal.gd", "breakable_prop.gd", "food_item.gd", "combination_lock.gd",
	"writing_pairs.gd", "testimonios.gd", "level_exit.gd"]
const QUITAR_NODOS := ["ChapterPresentation", "NarracionHistoria", "DespertarElliot"]

var lvl: Node
var elliot: CharacterBody2D
var _held: Dictionary = {}
var _capa: CanvasLayer
var _fuente: SystemFont


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000  # corre al final de cada cuadro: lo que oculta ya no se vuelve a mostrar
	var toma := "caminata"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("toma="):
			toma = arg.substr(5)
	# La partida real no se toca: guardado y progreso a temporales, progreso limpio.
	GameSession.enabled = false
	GameSession.save_path = OS.get_temp_dir().path_join("palimpsestos-trailer-save.json")
	GameSession.progress_path = OS.get_temp_dir().path_join("palimpsestos-trailer-progress.json")
	GameSession.progress = {"reached": 0, "flags": {}, "items": {}, "seen": {}}
	_fuente = SystemFont.new()
	_fuente.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Times New Roman"])
	_capa = CanvasLayer.new()
	_capa.layer = 20
	add_child(_capa)
	# Seguro: ninguna toma dura más de 70 s (si algo falla, la grabación se cierra sola en vez de quedar pegada).
	get_tree().create_timer(70.0, true, true).timeout.connect(get_tree().quit)
	_run.call_deferred(toma)


func _run(toma: String) -> void:
	match toma:
		"caminata":
			await toma_caminata()
		"ranger":
			await toma_ranger()
		"lobo":
			await toma_lobo()
		"lobos":
			await toma_lobos()
		"hyg":
			await toma_hyg()
		"mecanicas":
			await toma_mecanicas()
		"stephy":
			await toma_stephy()
		"abuela":
			await toma_abuela()
		_:
			push_error("Toma desconocida: " + toma)
	get_tree().quit()


# --- Utilidades ----------------------------------------------------------------------------------------------------
## La interfaz del juego se vuelve a ocultar en cada cuadro (por si algo la muestra a mitad de la toma).
func _process(_delta: float) -> void:
	if lvl != null and is_instance_valid(lvl):
		ocultar_interfaz()


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func wait(seconds: float) -> void:
	await frames(maxi(1, int(round(seconds * Engine.physics_ticks_per_second))))


## Carga el tramo `part` de GameSession.PARTS con Elliot en `start_x`. `prep` recibe el nivel antes de entrar al árbol
## (para quitar o mover nodos). Se quitan los diálogos de la historia y el título del tramo.
func load_level(part: int, start_x: float, prep: Callable, mantener: Array = []) -> void:
	GameSession.current_part = part
	GameSession.part_start_override = start_x
	GameSession.part_arrival_dir = 1.0
	lvl = (load(GameSession.PARTS[part].level) as PackedScene).instantiate()
	for node_name in QUITAR_NODOS:
		var n := lvl.get_node_or_null(node_name)
		if n != null:
			lvl.remove_child(n)
			n.free()
	for child in lvl.get_children():
		var s := child.get_script() as Script
		if s == null:
			continue
		var file := s.resource_path.get_file()
		# Solo los personajes jugables (Elliot, Jhon, Thomas): fuera diálogos y todos los PNJ (Caperucita, Stephy,
		# Ethan, aldeanos, animales del pueblo).
		if String(child.name) in mantener:
			continue
		if file in QUITAR_SCRIPTS or file in ["npc.gd", "ambient_walker.gd"]:
			lvl.remove_child(child)
			child.free()
	for node in lvl.find_children("*", "", true, false):
		if not is_instance_valid(node) or String(node.name) in mantener:
			continue
		var sc := node.get_script() as Script
		if sc != null and sc.resource_path.get_file() in QUITAR_COSAS:
			node.get_parent().remove_child(node)
			node.free()
	prep.call(lvl)
	get_tree().root.add_child(lvl)
	get_tree().current_scene = lvl
	elliot = lvl.get_node("Elliot") as CharacterBody2D
	await frames(2)
	ocultar_interfaz()
	# El grupo no muere en la toma (los golpes se reciben igual: retroceso, caídas y números de daño).
	for actor in get_tree().get_nodes_in_group("party_actor") + [elliot]:
		var hc: Node = actor.get("health")
		if hc != null:
			hc.max_health = 99999
			hc.current_health = 99999


## Nada de la interfaz del juego en el tráiler: sin HUD, barras de vida (grupo y jefe), números de daño, diálogos,
## mochila, pausa ni botones táctiles. Solo queda el escenario (con su follaje delantero) y los personajes.
func ocultar_interfaz() -> void:
	for layer in lvl.find_children("*", "CanvasLayer", true, false):
		var sc := layer.get_script() as Script
		if sc != null and sc.resource_path.get_file() == "boss_health.gd":
			layer.queue_free()  # la barra del jefe se vuelve a mostrar sola: se quita
		elif String(layer.name) != "ForestFrame":
			(layer as CanvasLayer).visible = false
	for autoload in ["DialogueManager", "Mochila", "Autores", "ControlesTactiles", "ScenePages"]:
		var n := get_tree().root.get_node_or_null(autoload)
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false
			n.set_process(false)
	for actor in get_tree().get_nodes_in_group("enemy") + get_tree().get_nodes_in_group("party_actor") + [elliot]:
		var bar: Node = actor.get_node_or_null("HealthBar")
		if bar != null:
			bar.queue_free()
		var hc: Node = actor.get_node_or_null("HealthComponent")
		if hc != null and "show_damage_numbers" in hc:
			hc.show_damage_numbers = false


func quitar(level: Node, names: Array) -> void:
	for node_name in names:
		var n := level.get_node_or_null(String(node_name))
		if n != null:
			level.remove_child(n)
			n.free()


## Compañero (Jhon o Thomas) agregado al nivel antes de que entre al árbol.
func sumar_companero(level: Node, scene: PackedScene, node_name: String) -> void:
	if level.get_node_or_null(node_name) != null:
		return
	var c := scene.instantiate()
	c.name = node_name
	c.set("is_companion", true)
	c.set("follow_target_path", NodePath("../Elliot"))
	level.add_child(c)


# --- El "jugador automático": pulsa las acciones del juego como un mando -----------------------------------------------
func boton(action: String, pressed: bool) -> void:
	if bool(_held.get(action, false)) == pressed:
		return
	_held[action] = pressed
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)


func pulsar(action: String) -> void:
	boton(action, true)
	await frames(2)
	boton(action, false)


func direccion(dir: float, correr := false) -> void:
	boton("move_right", dir > 0.0)
	boton("move_left", dir < 0.0)
	boton("run", correr and dir != 0.0)


func soltar_todo() -> void:
	for action in _held.keys():
		boton(String(action), false)


## Pelea real de Elliot contra `enemies` (uno o varios) durante `duration` s: va por el más cercano que siga en pie, se
## acerca (corriendo si está lejos), encadena combos y patadas, se cubre de los golpes fuertes y retrocede a veces.
## Si `final_en` > 0, a ese segundo los enemigos quedan con 1 de vida (el siguiente golpe los derriba).
func pelear(enemies: Array, duration: float, final_en := -1.0) -> void:
	var patron := ["attack", "attack", "attack", "kick", "retro", "attack", "attack", "kick", "attack", "attack", "attack", "retro", "kick", "kick"]
	var paso := 0
	var espera := 0.0
	var retro := 0.0
	var t := 0.0
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	while t < duration:
		await get_tree().physics_frame
		t += dt
		espera = maxf(0.0, espera - dt)
		if final_en > 0.0 and t >= final_en:
			final_en = -1.0
			for e in enemies:
				if is_instance_valid(e) and not e.get("_dead"):
					(e.get("health") as Node).current_health = 1
		var enemy: Node2D = null
		var best := INF
		for e in enemies:
			if is_instance_valid(e) and not e.get("_dead"):
				var d: float = absf(e.call("ground_position").x - elliot.call("ground_position").x)
				if d < best:
					best = d
					enemy = e
		if enemy == null:
			direccion(0.0)
			continue
		var ex: float = enemy.call("ground_position").x
		var px: float = elliot.call("ground_position").x
		var dx := ex - px
		var reach: float = float(elliot.call("_companion_reach_to", enemy)) - 8.0
		# Golpe fuerte anunciado: se cubre.
		if enemy.get("is_attacking") and enemy.get("_attack_is_heavy") and absf(dx) < reach + 90.0:
			direccion(0.0)
			boton("block", true)
			continue
		boton("block", false)
		if retro > 0.0:
			retro -= dt
			direccion(-signf(dx))
			continue
		if absf(dx) > reach:
			direccion(signf(dx), absf(dx) > 320.0)
			continue
		direccion(0.0)
		if espera > 0.0 or elliot.get("is_attacking"):
			continue
		# Mirar al enemigo antes de golpear.
		var facing: Vector2 = elliot.get("facing")
		if signf(facing.x) != signf(dx) and absf(dx) > 6.0:
			direccion(signf(dx))
			await frames(2)
			direccion(0.0)
			continue
		var accion: String = patron[paso % patron.size()]
		paso += 1
		if accion == "retro":
			retro = 0.35
			espera = 0.2
		else:
			pulsar(accion)
			espera = 0.16 if accion == "attack" else 0.42
	soltar_todo()
	var caidos := 0
	for e in enemies:
		if not is_instance_valid(e) or e.get("_dead"):
			caidos += 1
	var grupo: Array = []
	for a in get_tree().get_nodes_in_group("party_actor"):
		grupo.append("%s(-%d)" % [a.name, 99999 - int(a.get("health").current_health)])
	print("[trailer] pelea: %d/%d enemigos caídos · grupo: %s · Elliot x=%d" % [caidos, enemies.size(), ", ".join(grupo), int(elliot.global_position.x)])


# --- Presentación de personajes: el GIF (sin fondo) sobre el escenario, con su nombre -------------------------------
func _cargar_gif(id: String, fps: float) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.set_animation_speed(&"default", fps)
	sf.set_animation_loop(&"default", true)
	# Imagen fija (p. ej. la abuelita, que no tiene GIF): una ruta res://...png.
	if id.ends_with(".png"):
		sf.add_frame(&"default", ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(id))))
		return sf
	var dir := PRESENTACION % id
	var i := 0
	while true:
		var path := dir + "frame_%03d.png" % (i + 1)
		if not FileAccess.file_exists(path):
			break
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		sf.add_frame(&"default", ImageTexture.create_from_image(img))
		i += 1
	return sf


## Muestra el GIF `id` de pie sobre el suelo, a la izquierda o derecha de la pantalla, con su nombre al lado.
## Entra deslizándose y con fundido; dura `hold` segundos. No espera.
func presentar(id: String, fps: float, nombre: String, frase: String, derecha: bool, hold: float, alto := 500.0) -> void:
	var vp := get_viewport().get_visible_rect().size
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.modulate.a = 0.0
	_capa.add_child(holder)
	var cx: float = vp.x * (0.8 if derecha else 0.2)
	# Penumbra suave detrás del personaje (sin marco): solo para que el nombre se lea sobre el bosque.
	var sombra := TextureRect.new()
	var grad := GradientTexture2D.new()
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(1.0, 0.5)
	grad.gradient = Gradient.new()
	grad.gradient.set_color(0, Color(0, 0, 0, 0.55))
	grad.gradient.set_color(1, Color(0, 0, 0, 0.0))
	grad.width = 256
	grad.height = 256
	sombra.texture = grad
	sombra.size = Vector2(vp.x * 0.62, vp.y * 1.1)
	sombra.position = Vector2(cx - sombra.size.x * 0.5, vp.y - sombra.size.y * 0.82)
	holder.add_child(sombra)
	var anim := AnimatedSprite2D.new()
	anim.sprite_frames = _cargar_gif(id, fps)
	var tex := anim.sprite_frames.get_frame_texture(&"default", 0)
	var sc: float = alto / float(tex.get_height())
	anim.scale = Vector2.ONE * sc
	anim.centered = true
	anim.position = Vector2(cx, vp.y - alto * 0.5 - 6.0)
	if not derecha:
		anim.flip_h = false
	holder.add_child(anim)
	anim.play(&"default")
	var texto := VBoxContainer.new()
	texto.add_theme_constant_override("separation", 0)
	var titulo := Label.new()
	titulo.text = nombre
	titulo.add_theme_font_override("font", _fuente)
	titulo.add_theme_font_size_override("font_size", 64)
	titulo.add_theme_color_override("font_color", Color(0.95, 0.88, 0.7))
	titulo.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
	titulo.add_theme_constant_override("outline_size", 10)
	texto.add_child(titulo)
	var sub := Label.new()
	sub.text = frase
	sub.add_theme_font_override("font", _fuente)
	sub.add_theme_font_size_override("font_size", 24)
	sub.add_theme_color_override("font_color", Color(0.9, 0.84, 0.72))
	sub.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
	sub.add_theme_constant_override("outline_size", 8)
	texto.add_child(sub)
	holder.add_child(texto)
	var ancho_fig: float = tex.get_width() * sc
	texto.position = Vector2(cx - ancho_fig * 0.5 - 420.0 if derecha else cx + ancho_fig * 0.42, vp.y * 0.66)
	texto.size = Vector2(420, 120)
	if derecha:
		titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var desde: float = 70.0 if derecha else -70.0
	holder.position.x = desde
	var tw := create_tween().set_parallel(true)
	tw.tween_property(holder, "modulate:a", 1.0, 0.45)
	tw.tween_property(holder, "position:x", 0.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(maxf(0.2, hold - 0.85))
	tw.chain().tween_property(holder, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(holder.queue_free)


# --- Tomas -------------------------------------------------------------------------------------------------------
## 1. CAMINATA (Cuento I, la aldea): Elliot camina solo; Jhon llega corriendo y se une; luego llega Thomas corriendo y
## se les une; al final Ethan viene caminando y se juntan los cuatro a la salida del pueblo. Un GIF presenta a cada uno.
func toma_caminata() -> void:
	await load_level(0, -150.0, func(level: Node) -> void:
		quitar(level, ["WolfSolo1", "RangerWood", "NPC_Padre_HyG", "NPC_Madre_HyG", "NPC_Hansel", "NPC_Gretel", "NPC_Vieja"])
		for pair in [[JHON, "Jhon"], [THOMAS, "Thomas"]]:
			sumar_companero(level, pair[0], pair[1])
			var c := level.get_node(String(pair[1])) as CanvasItem
			c.set("companion_wait_for_flag", "trailer_" + String(pair[1]))
			c.visible = false
		var ethan := level.get_node_or_null("Ethan") as Node2D
		if ethan != null:
			ethan.set("dialogue_lines", [] as Array[String])
			ethan.position.x = 5800.0
	, ["Ethan"])
	await wait(0.6)
	direccion(1.0)
	await wait(0.6)
	presentar("elliot", 5.0, "ELLIOT", "Llegó a la página equivocada", true, 4.3)
	await wait(3.8)
	await llega_corriendo("Jhon")
	await wait(1.4)
	presentar("jhon", 4.5, "JHON", "Un hombre de números, perdido entre cuentos", true, 4.3)
	await wait(4.6)
	await llega_corriendo("Thomas")
	await wait(1.4)
	presentar("thomas", 4.2, "THOMAS", "Busca a la familia de una vieja foto", true, 4.3)
	await wait(3.0)
	# Ethan viene caminando hacia ellos y se encuentran a la salida del pueblo.
	var parada: float = elliot.global_position.x + 160.0 * 4.5
	var ethan := lvl.get_node_or_null("Ethan") as Node2D
	if ethan != null:
		var desde: float = elliot.global_position.x + 1250.0
		ethan.position.x = desde
		var motion := ethan.get_node_or_null("Motion")
		var meta: float = parada + 240.0
		if motion != null and motion.has_method("walk_to"):
			motion.call("walk_to", meta + (motion as Node2D).position.x, (desde - meta) / 5.0)
	await wait(4.5)
	direccion(0.0)
	await wait(0.8)
	presentar("ethan", 2.5, "ETHAN", "Conoce los cuentos viejos, pero no quiere meterse en ellos.", true, 4.3)
	await wait(4.6)
	soltar_todo()


## Jhon o Thomas aparece detrás de Elliot, fuera de cuadro, y llega corriendo a unirse (su IA de compañero corre
## cuando queda lejos y camina al alcanzarlo).
func llega_corriendo(node_name: String) -> void:
	var c := lvl.get_node(node_name) as CharacterBody2D
	var g: Vector2 = c.call("ground_position")
	c.global_position.x += (elliot.global_position.x - 820.0) - g.x
	c.visible = true
	GameSession.set_flag("trailer_" + node_name)
	_caminar_al_llegar(c)
	await frames(1)


## Al alcanzar al grupo deja de correr y camina junto a los demás (el compañero que va más atrás, como Thomas, quedaba
## "lejos" según su IA y seguía corriendo).
func _caminar_al_llegar(c: CharacterBody2D) -> void:
	while is_instance_valid(c):
		await get_tree().physics_frame
		var gap: float = absf(c.global_position.x - elliot.global_position.x)
		if gap < 380.0:
			c.set("companion_max_distance", 900.0)
			c.set("_companion_catching_up", false)
			return

## 2. PELEA CON LOS LOBOS (Cuento I, el claro): Elliot, Jhon y Thomas contra los lobos del camino.
func toma_lobos() -> void:
	await load_level(7, 8880.0, func(level: Node) -> void:
		quitar(level, ["Lobo", "RangerWood", "RangerWood2"])
		GameSession.set_flag("thomas_se_une")
	)
	var lobos: Array = []
	for n in ["Oleada19_Wolf2", "Oleada5_WolfWhite", "Oleada8_WolfWhite"]:
		var w := lvl.get_node_or_null(n)
		if w != null:
			lobos.append(w)
			w.call("engage", elliot)
	await pelear(lobos, 12.5, 9.5)
	await wait(1.0)


## 3. PELEA CON EL RANGER (Cuento I, el bosque antiguo): Elliot solo contra él.
func toma_ranger() -> void:
	await load_level(0, 5130.0, func(level: Node) -> void:
		quitar(level, ["WolfSolo1", "Obstaculo2_tronco1"])
	)
	var ranger := lvl.get_node("RangerWood") as Node2D
	var hc: Node = ranger.get("health")
	hc.max_health = 320
	hc.current_health = 320
	await wait(0.3)
	ranger.call("taunt")
	await wait(0.7)
	ranger.call("engage", elliot)
	await pelear([ranger], 11.5, 9.0)
	await wait(1.5)


## 4. PELEA CON EL LOBO (su sala de piedra del círculo rojo): Elliot, Jhon y Thomas. Termina en pleno combate.
func toma_lobo() -> void:
	await load_level(7, 10090.0, func(level: Node) -> void:
		quitar(level, ["Oleada19_Wolf2", "Oleada5_WolfWhite", "Oleada8_WolfWhite", "RangerWood2", "RangerWood"])
		GameSession.set_flag("thomas_se_une")
	)
	var lobo := lvl.get_node("Lobo") as Node2D
	await wait(0.4)
	lobo.call("taunt")
	await wait(1.0)
	lobo.call("engage", elliot)
	await pelear([lobo], 15.0)
	await wait(0.6)


## 5. HANSEL Y GRETEL (Cuento II, el bosque sin migas): Elliot, Jhon y Thomas contra el monstruo y los cuervos.
func toma_hyg() -> void:
	await load_level(10, 1830.0, func(level: Node) -> void:
		quitar(level, ["Cuervo1", "MonstruoBosque1"])
	)
	var rivales: Array = []
	for n in ["MonstruoBosque3", "Cuervo2", "Cuervo3"]:
		var e := lvl.get_node_or_null(n)
		if e != null:
			rivales.append(e)
			e.call("engage", elliot)
	await pelear(rivales, 12.0, 9.5)
	await wait(1.0)


# --- Papeles y objetos del juego sobre el escenario (sin ventanas ni marcos) ------------------------------------------
## Un periódico o anuncio del juego cae girando suavemente sobre la escena y se queda `hold` s. No espera.
func mostrar_papel(path: String, centro: Vector2, alto: float, giro: float, hold: float) -> void:
	var tex := ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(path)))
	var holder := Node2D.new()
	holder.position = centro + Vector2(0, -40)
	holder.rotation_degrees = giro - 9.0
	holder.modulate.a = 0.0
	_capa.add_child(holder)
	var sc: float = alto / float(tex.get_height())
	var sombra := Sprite2D.new()
	sombra.texture = tex
	sombra.scale = Vector2.ONE * sc
	sombra.position = Vector2(10, 14)
	sombra.modulate = Color(0, 0, 0, 0.45)
	holder.add_child(sombra)
	var papel := Sprite2D.new()
	papel.texture = tex
	papel.scale = Vector2.ONE * sc
	holder.add_child(papel)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(holder, "modulate:a", 1.0, 0.3)
	tw.tween_property(holder, "position", centro, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "rotation_degrees", giro, 0.55).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_interval(maxf(0.2, hold - 0.9))
	tw.chain().tween_property(holder, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(holder.queue_free)


## Objetos de la mochila (iconos del juego) flotando en fila sobre la escena. No espera.
func mostrar_objetos(paths: Array, y: float, alto: float, hold: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	var paso: float = vp.x * 0.62 / float(paths.size())
	for i in paths.size():
		var tex := ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(paths[i])))
		var s := Sprite2D.new()
		s.texture = tex
		s.scale = Vector2.ONE * (alto / float(tex.get_height()))
		var x: float = vp.x * 0.19 + paso * (i + 0.5)
		s.position = Vector2(x, y + 30.0)
		s.modulate.a = 0.0
		_capa.add_child(s)
		var tw := create_tween()
		tw.tween_interval(0.12 * i)
		tw.tween_property(s, "modulate:a", 1.0, 0.25)
		tw.parallel().tween_property(s, "position:y", y, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "position:y", y - 8.0, 0.8).set_trans(Tween.TRANS_SINE)
		tw.tween_property(s, "position:y", y, 0.8).set_trans(Tween.TRANS_SINE)
		tw.tween_interval(maxf(0.2, hold - 2.4 - 0.12 * i))
		tw.tween_property(s, "modulate:a", 0.0, 0.3)
		tw.tween_callback(s.queue_free)


## 6. MECÁNICAS: el trío quieto en el pueblo; caen el periódico y los anuncios del pueblo, Elliot bebe una poción y
## aparecen los objetos que se recogen en el camino (las imágenes del juego, sin ventanas).
func toma_mecanicas() -> void:
	await load_level(0, 2400.0, func(level: Node) -> void:
		quitar(level, ["WolfSolo1", "RangerWood"])
		sumar_companero(level, JHON, "Jhon")
		sumar_companero(level, THOMAS, "Thomas")
	)
	var vp := get_viewport().get_visible_rect().size
	await wait(0.3)
	mostrar_papel("res://assets/ui/tableros/periodico.png", Vector2(vp.x * 0.74, vp.y * 0.4), vp.y * 0.62, 4.0, 2.8)
	await wait(2.2)
	mostrar_papel("res://assets/ui/tableros/se_busca_caperucita.png", Vector2(vp.x * 0.7, vp.y * 0.42), vp.y * 0.6, -5.0, 2.4)
	await wait(1.1)
	mostrar_papel("res://assets/ui/tableros/desaparecida.png", Vector2(vp.x * 0.84, vp.y * 0.45), vp.y * 0.56, 6.0, 2.0)
	await wait(1.4)
	mostrar_papel("res://assets/ui/tableros/persona_perdida.png", Vector2(vp.x * 0.76, vp.y * 0.43), vp.y * 0.58, -3.0, 1.8)
	await wait(2.0)
	elliot.call("drink_potion", load("res://assets/ui/items/pocion_roja.png"), 1.3)
	mostrar_objetos(["res://assets/ui/items/pocion_roja.png", "res://assets/ui/items/pocion_azul.png", "res://assets/ui/items/pan.png", "res://assets/ui/items/pastel.png", "res://assets/ui/items/sello_azul.png", "res://assets/ui/items/mate.png"], vp.y * 0.26, 74.0, 3.4)
	await wait(3.6)


## 7a. STEPHY: ella sola en el claro del Cuento I, de pie sobre el camino (Elliot no aparece), con su GIF.
func toma_stephy() -> void:
	await load_level(7, 7330.0, func(level: Node) -> void:
		quitar(level, ["Jhon", "Thomas", "RangerWood2", "RangerWood", "Lobo", "Oleada19_Wolf2", "Oleada5_WolfWhite", "Oleada8_WolfWhite"])
		var st := level.get_node_or_null("Stephy")
		if st != null:
			st.set("dialogue_lines", [] as Array[String])
	, ["Stephy"])
	elliot.visible = false
	await wait(0.4)
	presentar("stephy", 4.2, "STEPHY", "No quiere ser vista", false, 5.4)
	await wait(5.8)

## 7b. LA ABUELITA: ella sola frente a su casa (Elliot no aparece), con su imagen. Sin frases del juego.
func toma_abuela() -> void:
	await load_level(5, 10460.0, func(level: Node) -> void:
		quitar(level, ["Enemigo19_Wolf1", "Jhon", "Thomas"])
		var ab := level.get_node_or_null("Abuelita")
		if ab != null:
			ab.set("dialogue_lines", [] as Array[String])
	, ["Abuelita"])
	elliot.visible = false
	await wait(0.4)
	presentar("res://assets/npc/AbuelitaCaperusita.png", 1.0, "LA ABUELITA", "", false, 5.4)
	await wait(5.8)