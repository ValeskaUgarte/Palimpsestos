extends SceneTree
## GENERADOR DEL CUENTO III (La Bella Durmiente · «Sol, Luna y Talía», Basile 1634).
## Crea las escenas scenes/levels/cuento3_*.tscn. Se usó para armarlas: desde entonces se editan en el editor
## de Godot como cualquier otra escena (si lo vuelves a correr, REEMPLAZA esas escenas y se pierden los cambios hechos a mano).
## Uso: godot --headless --path . -s tools/generar_cuento3.gd
##
## RECORRIDO (imágenes del autor en assets/escenas/cuento3/, mostradas tal cual, sin estirar):
##   01 bosque: el grupo despierta donde lo dejó el terremoto del Cuento II (nodo DespertarGrupo) → 02 casa de Talía
##   03 recibidor de Talía: comedor · hilandería · dormitorio (y derecho, la cocina de la casa).
##      Habitación de Talía: 1ª vez dormida; 2ª vez (nueve meses después) con Sol y Luna; 3ª vez el Rey vuelve (pelea).
##   Se sale de la casa por donde se entró → 07 camino → 08 patio del castillo → 09 recibidor del castillo: trono ·
##   salón comedor · cocina (la reina da la orden, el plato del cocinero) → festín → 13 patio de Sol y Luna (la hoguera).
## Las banderas del progreso de este cuento empiezan con bd3_.

const L := "res://scenes/levels/"
const S := "res://scenes/"
const PB := "res://assets/props/bella/"
const NB := "res://scenes/characters/npc/bella/"
const EB := "res://scenes/characters/enemies/bella/"
const FONDOS := "res://assets/escenas/cuento3/"
const PERGAMINO := "res://assets/ui/pack_gotico/obj_pergamino.png"
const AMB_BOSQUE := "res://resources/audio/bella_exterior.tres"  # el del bosque sin aullidos: no hay lobos en este cuento
const AMB_CASA := "res://resources/audio/hyg_house.tres"

var lv: Node2D
var W: float
var U: float
var Lo: float
var mid: float
var esc: float


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	# Con "-- patio" se rehace solo el patio de Sol y Luna.
	if OS.get_cmdline_user_args().has("patio"):
		escena_patio()
		print("CUENTO 3 GENERADO (solo patio)")
		quit()
		return
	escena_bosque()
	escena_casa()
	escena_recibidor()
	escena_comedor()
	escena_hilanderia()
	escena_dormitorio()
	escena_despertar()
	escena_cocina_casa()
	escena_camino()
	escena_patio_castillo()
	escena_recibidor_castillo()
	escena_trono()
	escena_cocina()
	escena_comedor_castillo()
	escena_patio()
	print("CUENTO 3 GENERADO")
	quit()


# ---------------------------------------------------------------------------------------------------------------
# PIEZAS COMUNES
# ---------------------------------------------------------------------------------------------------------------
## X en el mundo de un punto de la imagen de fondo (x en píxeles de la imagen). La imagen empieza en x = 0.
func px(image_x: float) -> float:
	return image_x * esc


## Y en el mundo de una fila de la imagen de fondo.
func ry(image_y: float) -> float:
	return -377.0 + image_y * esc


## Arma la escena. piso_arriba / piso_abajo: filas de la imagen entre las que camina el grupo (el suelo pintado).
func begin(scene_name: String, bg: String, interior: bool, title: String, sub: String, ambience: String,
		piso_arriba: float, piso_abajo: float) -> void:
	var tex: Texture2D = load(FONDOS + bg)
	# El alto de la imagen llena el alto de la cámara (796 px), con la misma escala en ancho y alto: no se deforma.
	esc = 796.0 / tex.get_height()
	W = floor(tex.get_width() * esc)
	U = ry(piso_arriba)
	Lo = minf(ry(piso_abajo), 390.0)
	mid = (U + Lo) * 0.5
	lv = Node2D.new()
	lv.name = scene_name
	lv.set_script(load("res://scripts/systems/level.gd"))
	lv.set("camera_bounds", Rect2(0, -400, W, 796))
	lv.set("ambience_profile", load(ambience))
	lv.set("interior", interior)
	var ground := ColorRect.new()
	ground.name = "Ground"
	ground.offset_left = -200; ground.offset_top = -420; ground.offset_right = W + 200; ground.offset_bottom = 440
	ground.color = Color(0.09, 0.06, 0.05)
	add(lv, ground)
	var fondo := Sprite2D.new()
	fondo.name = "Fondo0"
	fondo.texture = tex
	fondo.centered = false
	fondo.position = Vector2(200, 43)
	fondo.scale = Vector2(esc, esc)
	add(ground, fondo)
	var walls := Node2D.new(); walls.name = "Walls"; add(lv, walls)
	var wall_h := RectangleShape2D.new(); wall_h.size = Vector2(W + 400, 40)
	var wall_v := RectangleShape2D.new(); wall_v.size = Vector2(40, 1100)
	for spec in [["WallTop", Vector2(0, -400), wall_h, Vector2(W * 0.5, 0)], ["WallBottom", Vector2(0, 400), wall_h, Vector2(W * 0.5, 0)],
			["WallLeft", Vector2(-20, 0), wall_v, Vector2.ZERO], ["WallRight", Vector2(W + 20, 0), wall_v, Vector2.ZERO]]:
		var body := StaticBody2D.new(); body.name = spec[0]; body.position = spec[1]; body.collision_mask = 0
		add(walls, body)
		var cs := CollisionShape2D.new(); cs.name = "CollisionShape2D"; cs.shape = spec[2]; cs.position = spec[3]
		add(body, cs)
	var path := StaticBody2D.new()
	path.name = "WalkablePath"
	path.collision_mask = 0
	path.set_script(load("res://scripts/systems/walkable_path.gd"))
	path.set("upper_edge", PackedVector2Array([Vector2(-250, U), Vector2(W + 250, U)]))
	path.set("lower_edge", PackedVector2Array([Vector2(-250, Lo), Vector2(W + 250, Lo)]))
	add(lv, path)
	var entrada := Marker2D.new(); entrada.name = "Entrada"; entrada.position = Vector2(300, mid); add(lv, entrada)
	# Al volver desde la escena siguiente (por el borde derecho), el grupo aparece aquí.
	marca("DesdeAdelante", W - 330)
	_title = title
	_sub = sub


var _title := ""
var _sub := ""
## Fila donde quedan los pies de Elliot y los compañeros (cerca del borde de abajo del camino). Los PNJ se apoyan justo
## en su posición: para ponerlos a la misma altura que el grupo, y = pies() (o un poco menos: un poco más al fondo).
func pies() -> float:
	return Lo - 23.0


## Posiciones del grupo al empezar la escena (nombre → Vector2). Vacío = las de siempre.
var party_pos: Dictionary = {}


func marca(node_name: String, x: float) -> Marker2D:
	var m := Marker2D.new(); m.name = node_name; m.position = Vector2(x, mid); add(lv, m)
	return m


# Grupo, HUD, pausa y presentación: siempre al final (se dibujan encima).
func finish(file: String) -> void:
	# Las compuertas (FlagGate) van después de lo que muestran u ocultan: así sus nodos ya están listos cuando ellas
	# deciden (un enemigo se vuelve a anotar como enemigo en su propio _ready).
	for child in lv.get_children():
		if child.get_script() != null and String(child.get_script().resource_path).ends_with("flag_gate.gd"):
			lv.move_child(child, -1)
	# Dónde empieza el grupo (party_pos cambia esto en una escena: p. ej. tendidos separados en el despertar).
	var elliot := inst(S + "characters/player/Elliot.tscn", "Elliot", party_pos.get("Elliot", Vector2(300, mid)))
	var jhon := inst(S + "characters/player/Jhon.tscn", "Jhon", party_pos.get("Jhon", Vector2(150, mid + 20)))
	jhon.set("is_companion", true); jhon.set("follow_target_path", NodePath("../Elliot"))
	var thomas := inst(S + "characters/player/Thomas.tscn", "Thomas", party_pos.get("Thomas", Vector2(210, mid + 10)))
	thomas.set("is_companion", true); thomas.set("follow_target_path", NodePath("../Elliot"))
	inst(S + "ui/hud.tscn", "HUD", Vector2.INF)
	inst(S + "ui/pause_menu.tscn", "PauseMenu", Vector2.INF)
	var pres := inst(S + "ui/chapter_presentation.tscn", "ChapterPresentation", Vector2.INF)
	pres.set("chapter_title", _title)
	pres.set("chapter_subtitle", _sub)
	var packed := PackedScene.new()
	var err := packed.pack(lv)
	err = ResourceSaver.save(packed, L + file) if err == OK else err
	print(file, " ancho=", W, " piso=", U, "..", Lo, " err=", err)
	lv.free()
	party_pos = {}


func add(parent: Node, child: Node) -> Node:
	parent.add_child(child)
	child.owner = lv
	return child


func inst(path: String, node_name: String, pos: Vector2) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	node.name = node_name
	if pos != Vector2.INF and node is Node2D:
		(node as Node2D).position = pos
	add(lv, node)
	return node


func enemigo(file: String, node_name: String, x: float, dy := 0.0) -> Node:
	return inst(file if file.begins_with("res://") else EB + file, node_name, Vector2(x, mid + dy))


func rect(size: Vector2) -> RectangleShape2D:
	var r := RectangleShape2D.new(); r.size = size; return r


func area(node_name: String, script_path: String, pos: Vector2, props: Dictionary, shape: Shape2D = null, shape_pos := Vector2.ZERO) -> Area2D:
	var a := Area2D.new()
	a.name = node_name
	a.position = pos
	a.collision_layer = 0
	a.collision_mask = 2
	if script_path != "":
		a.set_script(load(script_path))
	for k in props:
		# Las listas de texto deben ser Array[String]: una lista sin tipo no se guarda (y el pergamino quedaba sin texto).
		var v = props[k]
		a.set(k, _sa(v) if v is Array and not (v as Array).is_typed() else v)
	add(lv, a)
	if shape != null:
		var cs := CollisionShape2D.new(); cs.name = "CollisionShape2D"; cs.shape = shape; cs.position = shape_pos
		add(a, cs)
	return a


# Charla al pasar por una X (StoryTrigger).
func charla(node_name: String, x: float, lines: Array, flag := "", requires := "") -> Area2D:
	var props := {"conversation_lines": _sa(lines)}
	if flag != "":
		props["sets_flag"] = flag
	if requires != "":
		props["requires_flag"] = requires
	return area(node_name, "res://scripts/systems/story_trigger.gd", Vector2(x, U - 20), props, rect(Vector2(140, 420)))


# Salida por el borde derecho.
func salida(next_file: String, arrive := "", node_name := "ChapterExit", facing := 1.0) -> Area2D:
	var props := {"next_scene_path": L + next_file}
	if arrive != "":
		props["arrive_at"] = arrive
		props["arrive_facing"] = facing
	return area(node_name, "res://scripts/systems/level_exit.gd", Vector2(W - 30, 20), props, rect(Vector2(60, 1000)))


# Salida por el borde izquierdo (volver): se llega al punto "arrive" de la otra escena, mirando según facing.
func volver(prev_file: String, arrive := "DesdeAdelante", facing := -1.0, node_name := "Volver") -> Area2D:
	return area(node_name, "res://scripts/systems/level_exit.gd", Vector2(30, 20), {
		"next_scene_path": L + prev_file, "arrive_at": arrive, "arrive_facing": facing}, rect(Vector2(60, 1000)))


# Puerta pintada en el fondo que se cruza con E (Interactuar) estando delante. x = posición en la imagen.
func puerta(node_name: String, image_x: float, next_file: String, arrive: String, hint: String, facing := 1.0) -> Area2D:
	return area(node_name, "res://scripts/systems/level_exit.gd", Vector2(px(image_x), mid), {
		"next_scene_path": L + next_file, "arrive_at": arrive, "arrive_facing": facing,
		"interact_to_enter": true, "door_hint": hint}, rect(Vector2(170, 300)))


# Mueble del escenario (se empuja un poco al golpearlo; no se rompe).
func mueble(node_name: String, tex: String, pos: Vector2, width: float, push := 6.0, breakable := false) -> Area2D:
	var a := Area2D.new()
	a.name = node_name; a.position = pos
	a.collision_layer = 0; a.collision_mask = 0; a.monitoring = false; a.monitorable = false
	a.set_script(load("res://scripts/systems/breakable_prop.gd"))
	a.set("texture", load(tex)); a.set("draw_width", width); a.set("breakable", breakable); a.set("push_distance", push)
	add(lv, a)
	return a


# Comida que se come / guarda con E. Si parent es un mueble, queda encima de él.
func comida(parent: Node, node_name: String, item: String, tex: String, pos: Vector2, width: float) -> Area2D:
	var a := Area2D.new()
	a.name = node_name; a.position = pos
	a.set_script(load("res://scripts/systems/food_item.gd"))
	a.set("item_id", item); a.set("texture", load(tex)); a.set("draw_width", width); a.set("reach", 150.0)
	add(parent, a)
	return a


# Adorno sobre un mueble (plato vacío, copa, candelabro...): solo dibujo.
func adorno(parent: Node, node_name: String, tex: String, pos: Vector2, width: float) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	var t: Texture2D = load(tex)
	sp.texture = t
	sp.centered = false
	var sc: float = width / t.get_width()
	sp.scale = Vector2(sc, sc)
	sp.position = pos - Vector2(width * 0.5, t.get_height() * sc)
	add(parent, sp)
	return sp


# Mesa larga con comida encima (banquete): devuelve la mesa.
func mesa_servida(node_name: String, x: float, width: float, platos: Array) -> Area2D:
	var mesa := mueble(node_name, PB + "banquete/mesa_larga.png", Vector2(x, U + 26), width, 1.0)
	var top := -105.0 * width / 780.0
	adorno(mesa, "Candelabro1", PB + "accesorios/candelabro.png", Vector2(-width * 0.35, top), 95.0)
	adorno(mesa, "Candelabro2", PB + "accesorios/candelabro.png", Vector2(width * 0.35, top), 95.0)
	for p in platos:
		if p[0] == "comida":
			comida(mesa, p[1], p[2], p[3], Vector2(p[4] * width, top), p[5])
		else:
			adorno(mesa, p[1], p[2], Vector2(p[3] * width, top), p[4])
	return mesa


# Figura quieta (imagen) apoyada con su base en pos: Talía tendida, Sol y Luna sentados, la pira.
# width = ancho en pantalla; voltear = espejo horizontal. parent = nodo donde va (por defecto el nivel).
func figura(node_name: String, tex: String, pos: Vector2, width: float, voltear := false, parent: Node = null) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	var t: Texture2D = load(tex)
	sp.texture = t
	sp.flip_h = voltear
	var sc: float = width / t.get_width()
	sp.scale = Vector2(sc, sc)
	sp.position = pos - Vector2(0, t.get_height() * sc * 0.5)
	add(parent if parent != null else lv, sp)
	return sp


## Talía tendida, del mismo largo que mide de pie (unos 300 px). La imagen tiene la cabeza a la izquierda.
func dormida(node_name: String, pos: Vector2, voltear := false, parent: Node = null) -> Sprite2D:
	return figura(node_name, "res://assets/characters/Talia/talia_dormida_sin_fondo.png", pos, 300.0, voltear, parent)


# Stephy: este cuento es el suyo (la lujuria). Aparece donde habla, sin pasearse lejos.
func stephy(pos: Vector2, lines: Array) -> Node:
	# Un poco más adelante que su posición: a la altura del grupo (si no, se veía flotando más arriba que los demás).
	var st := npc(S + "characters/npc/Stephy.tscn", "Stephy", pos + Vector2(0, minf(50.0, maxf(0.0, Lo - 20.0 - pos.y))), lines)
	var motion := st.get_node_or_null("Motion")
	if motion != null:
		lv.set_editable_instance(st, true)
		motion.set("wander_range", 40.0)
		motion.set("run_chance", 0.0)
	return st


# Deja a un PNJ mirando hacia un lado (1 derecha, -1 izquierda) aunque el grupo se acerque: así dos personajes que
# conversan se ven de frente. habla = true: mueve la boca todo el rato (le está hablando al otro).
func frente_a_frente(n: Node, lado: float, habla := false) -> void:
	var motion := n.get_node_or_null("Motion")
	if motion == null:
		return
	lv.set_editable_instance(n, true)
	motion.set("face_player", false)
	motion.set("idle_face_direction", lado)
	motion.set("wander_range", 0.0)
	if habla:
		motion.set("always_talk", true)


# Mesa que se rompe a patadas (4 golpes) y suelta algo escondido. Lo de encima se cae al primer golpe.
func escondite(mesa: Node, item: String) -> Node:
	mesa.set("breakable", true)
	mesa.set("hits_to_break", 4)
	mesa.set("drop_item", item)
	return mesa


# Sol o Luna (PNJ con su animación de caminar): pasean un poco alrededor de donde están (wander = px a cada lado).
func gemelo(node_name: String, pos: Vector2, wander := 60.0, parent: Node = null) -> Node:
	var n: Node = (load(NB + node_name + ".tscn") as PackedScene).instantiate()
	n.name = node_name
	(n as Node2D).position = pos
	add(parent if parent != null else lv, n)
	var motion := n.get_node_or_null("Motion")
	if motion != null:
		lv.set_editable_instance(n, true)
		motion.set("wander_range", wander)
	return n


func _np(paths: Array) -> Array[NodePath]:
	var out: Array[NodePath] = []
	for p in paths:
		out.append(NodePath(p))
	return out


func recoger(node_name: String, pos: Vector2, props: Dictionary) -> Area2D:
	return area(node_name, "res://scripts/systems/story_pickup.gd", pos, props)


# Pergamino que se lee con E (o el botón de Interactuar del mando).
func leer(node_name: String, x: float, lines: Array, key: String, icon := PERGAMINO, width := 56.0) -> Area2D:
	return recoger(node_name, Vector2(x, mid), {"lines": lines, "key": key, "icon_texture": load(icon), "draw_width": width})


func npc(path: String, node_name: String, pos: Vector2, lines: Array) -> Node:
	var n := inst(path, node_name, pos)
	n.set("dialogue_lines", _sa(lines))
	# Se puede volver a hablar con cualquiera (con E) las veces que se quiera: así no se pierde una instrucción.
	n.set("repeatable", true)
	return n


func compuerta(node_name: String, flag: String, show: Array, hide: Array) -> Node:
	var gate := Node.new()
	gate.name = node_name
	gate.set_script(load("res://scripts/systems/flag_gate.gd"))
	gate.set("flag", flag)
	gate.set("show_nodes", _np(show))
	gate.set("hide_nodes", _np(hide))
	add(lv, gate)
	return gate


# Velo oscuro sobre el fondo (la casa abandonada): aparece con una compuerta. Va detrás de los personajes.
func velo(node_name: String, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.name = node_name
	r.offset_left = -200; r.offset_top = -420; r.offset_right = W + 200; r.offset_bottom = 440
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add(lv, r)
	return r


func paso(action: int, props: Dictionary = {}) -> Resource:
	var st: Resource = load("res://scripts/systems/sequence_step.gd").new()
	st.set("action", action)
	for k in props:
		st.set(k, _sa(props[k]) if props[k] is Array else props[k])
	return st


func secuencia(node_name: String, steps: Array, props: Dictionary) -> Node:
	var n := Node.new()
	n.name = node_name
	n.set_script(load("res://scripts/systems/scripted_sequence.gd"))
	var typed: Array[SequenceStep] = []
	for st in steps:
		typed.append(st)
	n.set("steps", typed)
	for k in props:
		n.set(k, props[k])
	add(lv, n)
	return n


# Relato que se dice una sola vez al entrar (o cuando se cumple requires).
func relato(node_name: String, lines: Array, done_flag: String, requires := "") -> Node:
	var props := {"start_on_ready": requires == "", "done_flag": done_flag, "clear_radius": 0.0}
	if requires != "":
		props["start_at_x"] = 0.0
		props["requires_flag"] = requires
	return secuencia(node_name, [paso(DECIR, {"lines": lines})], props)


func _sa(lines: Array) -> Array[String]:
	var out: Array[String] = []
	for l in lines:
		out.append(String(l))
	return out


func _ta(paths: Array) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for p in paths:
		out.append(load(p))
	return out


# Acciones de SequenceStep
const DECIR := 0
const CAMINAR := 1
const MIRAR := 4
const ESPERAR := 5
const CAMARA := 8
const CAMARA_JUEGO := 9
const BANDERA := 11
const TITULO := 13
const PELEA := 14
const TEMBLOR := 15
const OCULTAR := 6
const MOSTRAR := 7
const FUNDIDO_NEGRO := 17
const VIAJAR := 18



# Tamaños de muebles respecto a los personajes (unos 315 px de alto): mesas de ~150 px de alto, sillas de ~200.
const MESA_BANQUETE := 1060.0   # mesa_larga del banquete (1686 × 246): 155 px de alto
const SILLA := 95.0             # silla (153 × 324): 200 px de alto
const TRONO := 140.0            # silla del rey (231 × 411): 250 px de alto
const MESA_COCINA := 520.0      # mesa larga de cocina (1122 × 309): 143 px de alto
const MESA_CHICA := 280.0       # mesa chica de cocina (561 × 315): 157 px de alto
const COMIDA := 1.3             # la comida y los adornos, un poco más grandes que antes


# Mesa de cocina con cosas encima. Las posiciones se escalan con el ancho de la mesa.
func mesa_cocina(node_name: String, x: float, cosas: Array, chica := false) -> Area2D:
	var width := MESA_CHICA if chica else MESA_COCINA
	var tex := PB + ("cocina/mesa_chica.png" if chica else "cocina/mesa_larga.png")
	var mesa := mueble(node_name, tex, Vector2(x, U + 22), width, 4.0)
	var k := width / (190.0 if chica else 360.0)
	var top := (-96.0 if chica else -100.0) * k
	for c in cosas:
		if c[0] == "comida":
			comida(mesa, c[1], c[2], c[3], Vector2(c[4] * k, top), c[5] * COMIDA)
		else:
			adorno(mesa, c[1], c[2], Vector2(c[3] * k, top), c[4] * COMIDA)
	return mesa


# Sillas alrededor de una mesa de banquete: la del señor (o del rey) a la izquierda.
func sillas(cx: float, ancho_mesa: float, cuantas: int) -> void:
	mueble("SillaSenor", PB + "banquete/trono.png", Vector2(cx - ancho_mesa * 0.5 - 40, U + 6), TRONO, 2.0)
	for i in cuantas:
		var sx := cx - ancho_mesa * 0.3 + i * ancho_mesa * 0.6 / maxf(cuantas - 1, 1)
		mueble("Silla%d" % (i + 1), PB + "banquete/silla.png", Vector2(sx, U + 4), SILLA, 4.0)


func platos_banquete(con_bandeja: bool) -> Array:
	var p := [
		["adorno", "PlatoVacio", PB + "accesorios/plato_vacio.png", -0.42, 95.0],
		["adorno", "Copa", PB + "accesorios/copa.png", -0.35, 30.0],
		["comida", "Asado", "asado_rey", PB + "accesorios/plato_asado.png", 0.0, 115.0],
		["comida", "PanFrutas", "pan_frutas", PB + "accesorios/plato_pan_frutas.png", 0.15, 125.0],
		["comida", "Jarra", "jarra_vino", PB + "accesorios/jarra.png", 0.26, 48.0]]
	if con_bandeja:
		p.append(["comida", "BandejaRey", "pollo_asado", PB + "accesorios/plato_pollo.png", -0.2, 140.0])
	return p


# ===============================================================================================================
# 01 · EL BOSQUE: el grupo despierta donde lo dejó el terremoto del Cuento II
# ===============================================================================================================
func escena_bosque() -> void:
	begin("Cuento3_Bosque", "bosque.png", true, "El bosque de los rosales",
		"Después del temblor, otra página.", AMB_BOSQUE, 360, 600)
	# El grupo cayó separado (no amontonado contra el borde): así la cámara del despertar los muestra uno por uno.
	(lv.get_node("Entrada") as Node2D).position.x = 580
	party_pos = {"Elliot": Vector2(580, mid), "Jhon": Vector2(260, mid + 15), "Thomas": Vector2(890, mid + 5)}
	# Stephy habla en el despertar; aquí no tiene líneas propias (si no, hablaría sola mientras están tendidos).
	# Los pies a la misma altura que los del grupo (los PNJ se apoyan en su posición; los jugadores, más abajo).
	stephy(Vector2(1150, pies()), [])
	var despertar := Node.new()
	despertar.name = "DespertarGrupo"
	despertar.set_script(load("res://scripts/systems/despertar_grupo.gd"))
	despertar.set("intro_lines", _sa([
		"La tierra dejó de temblar. La casa de dulces, el horno y el bosque del leñador quedaron atrás, hechos pedazos.",
		"Debajo de esas páginas había otro cuento, mucho más viejo: un gran señor, una hija llamada Talía y una astilla de lino."]))
	despertar.set("sleepers", _np(["../Elliot", "../Jhon", "../Thomas", "../Stephy"]))
	despertar.set("closing_lines", _sa([
		"Elliot-¿Qué... pasó? La casa de dulces se nos vino encima.",
		"Jhon-El terremoto. Se cayó todo... y nosotros con todo.",
		"Thomas-¿Y Mara? ¿Y Ethan?",
		"Stephy-No están. El temblor nos tiró en otra página. Esta la conozco: es la Bella Durmiente. La primera, la de Basile."]))
	add(lv, despertar)
	charla("E_Pagina", px(1150), ["Stephy-«...y nació al gran señor una hija, Talía. Los sabios dijeron que correría peligro por una astilla de lino.»",
		"Stephy-Así empieza. Me lo sé de memoria."])
	enemigo(EB + "Soldado.tscn", "Bandido1", px(1480))
	enemigo(EB + "Soldado.tscn", "Bandido2", px(1560), 30)
	recoger("Pan_b", Vector2(px(850), mid + 30), {"item_id": "pan", "key": "bd3_pan_bosque"})
	enemigo(EB + "SoldadoEscudo.tscn", "Bandido3", px(1750))
	enemigo(EB + "Soldado.tscn", "Bandido4", px(1850), 25)
	enemigo(EB + "SoldadoEscudo.tscn", "Bandido5", px(1950), -15)
	recoger("Pocion_b", Vector2(px(1600), mid + 30), {"item_id": "pocion", "key": "bd3_pocion_bosque"})
	charla("E_Muro", px(1950), ["Detrás del muro, una casa de piedra con las ventanas encendidas.",
		"Stephy-La casa del gran señor. Ahí vive Talía."])
	salida("cuento3_casa.tscn")
	finish("cuento3_bosque.tscn")


# ===============================================================================================================
# 02 · LA CASA DE TALÍA (afuera)
# ===============================================================================================================
func escena_casa() -> void:
	begin("Cuento3_Casa", "casa_talia.png", true, "La casa del gran señor",
		"Aquí no entra el lino.", AMB_BOSQUE, 470, 680)
	velo("Abandono", Color(0.05, 0.04, 0.12, 0.38))
	var door := 1000.0
	marca("DesdeRecibidor", px(door))
	npc(NB + "Senor.tscn", "Senor", Vector2(px(800), mid - 8),
		["Señor-Los sabios dicen que mi hija correrá peligro por una astilla de lino.",
		"Señor-Por eso en esta casa no entra nada que se hile."])
	charla("E_Senor", px(560), ["Señor-¡Revisen cada carreta! Si alguien trae lino o un huso, que se vaya por donde vino.",
		"Stephy-Su padre. En vez de explicarle a Talía qué es una rueca, se las esconde todas."])
	stephy(Vector2(px(400), mid + 5), ["Stephy-Una casa entera sin un solo hilo. Así se cría a alguien que no sabe de qué cuidarse."])
	charla("E_Bando", px(640), ["En la puerta, un bando del señor: «Prohibido entrar lino, cáñamo, ruecas y husos.»"])
	charla("E_Guardias", px(1150), ["«¡Alto! ¿Traen lino? ¡Revísenlos!»"])
	enemigo(EB + "SoldadoEscudo.tscn", "Guardia1", px(1250))
	enemigo(EB + "Soldado.tscn", "Guardia2", px(1360), 25)
	enemigo(EB + "Soldado.tscn", "Guardia3", px(1480), -15)
	recoger("Leche_c", Vector2(px(1150), mid + 30), {"item_id": "leche", "key": "bd3_leche_casa"})
	puerta("PuertaCasa", door, "cuento3_recibidor.tscn", "Entrada", "E · entrar a la casa")
	# Después del Rey: sus monteros vigilan la casa y el camino sigue hacia su castillo.
	enemigo(EB + "Soldado.tscn", "Montero1", px(1750))
	enemigo(EB + "SoldadoEscudo.tscn", "Montero2", px(1880), 25)
	charla("E_Todavia", px(1650), ["Elliot-Talía sigue adentro. No podemos irnos todavía."])
	charla("E_Camino", px(1650), ["Thomas-El rey volvió a su castillo, en la colina. Lo que falta del cuento pasa allá."], "", "bd3_rey_vencido")
	compuerta("CasaAbandonada", "bd3_rueca", ["../Abandono"], ["../Senor", "../E_Senor"])
	compuerta("ReyVencido", "bd3_rey_vencido", ["../Montero1", "../Montero2", "../E_Camino"], ["../E_Todavia"])
	salida("cuento3_camino.tscn").set("required_trigger", NodePath("../E_Camino"))
	volver("cuento3_bosque.tscn")
	finish("cuento3_casa.tscn")


# ===============================================================================================================
# 03 · EL RECIBIDOR DE TALÍA (comedor · hilandería · dormitorio; derecho, la cocina)
# ===============================================================================================================
const PUERTA_COMEDOR := 310.0
const PUERTA_HILANDERIA := 1080.0
const PUERTA_DORMITORIO := 1860.0

func escena_recibidor() -> void:
	begin("Cuento3_Recibidor", "recibidor_talia.png", true, "El recibidor de Talía",
		"Tres puertas. Detrás de una, alguien duerme.", AMB_CASA, 625, 715)
	lv.set("keep_chapter_exit_position", true)
	velo("Abandono", Color(0.05, 0.04, 0.12, 0.42))
	marca("DesdeComedor", px(PUERTA_COMEDOR))
	marca("DesdeHilanderia", px(PUERTA_HILANDERIA))
	marca("DesdeDormitorio", px(PUERTA_DORMITORIO))
	stephy(Vector2(px(620), mid), ["Stephy-Comedor, hilandería, dormitorio. Esta casa es un cuento con tres puertas."])
	relato("Llegada", ["Tres arcos: un comedor, un cuarto con paños colgados y un dormitorio. Derecho, la cocina.",
		"Stephy-En el cuarto del medio hila una vieja. Talía la hizo subir."], "bd3_recibidor")
	puerta("PuertaComedor", PUERTA_COMEDOR, "cuento3_comedor.tscn", "Entrada", "E · entrar al comedor")
	puerta("PuertaHilanderia", PUERTA_HILANDERIA, "cuento3_hilanderia.tscn", "Entrada", "E · entrar a la hilandería")
	# El dormitorio: 1) después de la astilla, Talía dormida; 2) nueve meses después, Talía con Sol y Luna;
	# 3) cuando el rey vuelve, el Rey (pelea). Las puertas que están después en la escena reciben la E primero.
	charla("CerradaDormitorio", px(PUERTA_DORMITORIO), ["La habitación de Talía. La cama está vacía: Talía anda por la casa."])
	puerta("PuertaDormitorio", PUERTA_DORMITORIO, "cuento3_dormitorio.tscn", "Entrada", "E · entrar a la habitación de Talía")
	puerta("PuertaDespertar", PUERTA_DORMITORIO, "cuento3_despertar.tscn", "Entrada", "E · entrar a la habitación de Talía")
	relato("Abandono_r", ["El gran señor cierra la casa con llave y se va para no volver. Talía queda dormida en su cama.",
		"Pasan los años. Los rosales cubren las columnas."], "bd3_anos", "bd3_rueca")
	relato("ElRey", ["Un día, un rey de cacería sigue a su halcón hasta esta casa. Entra. Encuentra a Talía dormida.",
		"No la despierta. La toma dormida, como si fuera suya, y se va. Se olvida de ella.",
		"Stephy-Eso es lo que la versión bonita raspó.",
		"Nueve meses después, Talía, dormida, da a luz a dos niños. Uno le chupa el dedo, le saca la astilla... y ella despierta."],
		"bd3_nueve_meses", "bd3_dormitorio")
	enemigo(EB + "Soldado.tscn", "Montero1", px(1300))
	enemigo(EB + "SoldadoEscudo.tscn", "Montero2", px(1450), 20)
	relato("Regreso", ["Se oyen caballos. El rey se acordó de Talía y vuelve. Sube a su habitación.",
		"Stephy-Esta vez estamos aquí."], "bd3_regreso", "bd3_gemelos")
	charla("E_Salir", px(700), ["Thomas-El rey huyó a su castillo. Salgamos por donde entramos."], "", "bd3_rey_vencido")
	recoger("Pocion_r", Vector2(px(860), mid + 15), {"item_id": "pocion", "key": "bd3_pocion_recibidor"})
	charla("E_Placa", px(1560), ["Sobre el arco hay una placa: «Casa del gran señor. Aquí no entra lino.»",
		"Stephy-Alguien rayó debajo: «ni nadie que le explique por qué»."])
	compuerta("AbrirDormitorio", "bd3_rueca", ["../PuertaDormitorio", "../Abandono"], ["../CerradaDormitorio"])
	compuerta("Monteros", "bd3_dormitorio", ["../Montero1", "../Montero2"], [])
	compuerta("NueveMeses", "bd3_nueve_meses", ["../PuertaDespertar"], [])
	salida("cuento3_cocina_casa.tscn", "", "Cocina")
	volver("cuento3_casa.tscn", "DesdeRecibidor", 1.0, "ChapterExit")
	finish("cuento3_recibidor.tscn")


# ===============================================================================================================
# 04 · EL COMEDOR DE TALÍA: la profecía y la ventana
# ===============================================================================================================
func escena_comedor() -> void:
	begin("Cuento3_Comedor", "comedor_talia.png", true, "El comedor del gran señor",
		"Una mesa larga, una ventana, una vieja que pasa.", AMB_CASA, 630, 715)
	lv.set("keep_chapter_exit_position", true)
	velo("Abandono", Color(0.05, 0.04, 0.12, 0.42))
	puerta("ChapterExit", 210, "cuento3_recibidor.tscn", "DesdeComedor", "E · volver al recibidor")
	var cx := px(1560)
	sillas(cx, MESA_BANQUETE * 0.9, 3)
	# Se rompe a patadas y esconde una poción (lo de encima se cae al primer golpe).
	escondite(mesa_servida("Mesa", cx, MESA_BANQUETE * 0.9, platos_banquete(false)), "pocion_verde")
	npc(NB + "Senor.tscn", "Senor", Vector2(cx - MESA_BANQUETE * 0.45 - 130, mid - 6),
		["Señor-Lo que mi hija no conoce no la puede dañar."])
	charla("E_Profecia", px(520), ["El día en que nació Talía, su padre sentó aquí a los sabios. «Correrá peligro por una astilla de lino», dijeron.",
		"Thomas-Y él, en vez de enseñarle qué es el lino, lo prohibió."], "bd3_profecia")
	npc(NB + "Talia.tscn", "Talia", Vector2(px(900), mid - 10),
		["Talía-¿Qué es eso que lleva la vieja de la calle? Gira y gira, y lo que toca lo vuelve hilo."])
	charla("E_Ventana", px(1000), ["Talía, ya muchacha, mira por la ventana a una vieja que hila al pasar.",
		"Talía-¡Buena mujer, suba! Quiero ver eso de cerca.",
		"Stephy-La vieja sube al cuarto del medio. Talía va detrás."], "bd3_ventana")
	stephy(Vector2(px(420), mid), ["Stephy-Aquí empezó todo: un padre con miedo y unos sabios que hablaban de astillas."])
	charla("E_Retrato", px(2050), ["En la pared, un retrato: Talía de niña en las rodillas de su padre.",
		"Thomas-Abajo dice: «Que nunca sepa nada de lo que pueda dañarla»."])
	recoger("Pocion_c", Vector2(px(700), mid + 20), {"item_id": "pocion", "key": "bd3_pocion_comedor"})
	compuerta("CasaAbandonada", "bd3_rueca", ["../Abandono"], ["../Senor", "../Talia", "../E_Ventana"])
	volver("cuento3_recibidor.tscn", "DesdeComedor", 1.0)
	finish("cuento3_comedor.tscn")


# ===============================================================================================================
# 05 · LA HILANDERÍA (acertijos de la rueca; Talía se pincha)
# ===============================================================================================================
func escena_hilanderia() -> void:
	begin("Cuento3_Hilanderia", "hilanderia.png", true, "La hilandería",
		"Lo que no se nombra, no se aprende a temer.", AMB_CASA, 630, 715)
	lv.set("keep_chapter_exit_position", true)
	velo("Abandono", Color(0.05, 0.04, 0.12, 0.42))
	puerta("ChapterExit", 240, "cuento3_recibidor.tscn", "DesdeHilanderia", "E · volver al recibidor")
	var rx := px(1180)
	var rueca := inst(S + "props/bella/Rueca.tscn", "Rueca", Vector2(rx, U + 4))
	(rueca as Node2D).scale = Vector2(0.5, 0.5)
	mueble("Banquito", PB + "rueca/banquito.png", Vector2(rx - 150, U + 6), 95.0, 3.0)
	npc(S + "characters/npc/bella/Hilandera.tscn", "Hilandera", Vector2(rx - 140, U + 4),
		["Hilandera-Respóndeme tres cosas y te dejo hilar."])
	var riddle := area("RuecaAcertijo", "res://scripts/systems/spindle_riddle.gd", Vector2(rx - 40, U + 10), {
		"solved_flag": "bd3_rueca",
		"title": "La rueca de la hilandera",
		"panel_texture": load(PB + "hojas/rueca_banquito.png"),
		"riddle_cards": _ta([PB + "acertijo/laminas/lamina_1.png", PB + "acertijo/laminas/lamina_2.png", PB + "acertijo/laminas/lamina_3.png",
			PB + "acertijo/laminas/lamina_4.png", PB + "acertijo/laminas/lamina_5.png", PB + "acertijo/laminas/lamina_6.png", PB + "acertijo/laminas/lamina_7.png"]),
		"near_hint": "E · responder a la hilandera",
		"riddle_texts": _sa([
			"Tengo una rueda y no soy carro; tengo un pie y no camino; giro sin moverme y lo que toco lo vuelvo camino.",
			"Delgado en las puntas y panzón al medio, bailo colgado de un hilo y engordo mientras giro.",
			"Fui flor azul en el campo; me golpearon, me peinaron y me tendieron al sol. Hoy soy pelo de vieja; mañana, tu sábana.",
			"Soy más pequeña que un grano de trigo y derribé a una dama; no tengo filo ni veneno: me escondí bajo una uña.",
			"La vieja me tuerce, las Parcas me cortan; si me sigues, sales del laberinto.",
			"Soy hermano de la muerte y no mato; cierro los ojos sin quitar la vida; quien me tiene no sabe que me tiene.",
			"El padre la prohibió en toda la casa, pero entró por la puerta del brazo de una vieja."]),
		"riddle_options": _sa(["Un molino|Una carreta|La rueca|Un reloj", "El huso|Un trompo|Una aguja|Un péndulo",
			"La lana|El lino|La seda|El algodón", "Una espina|Una aguja|Un alfiler|Una astilla de lino",
			"Una cadena|El camino|El hilo|Una cuerda", "La noche|El sueño|El olvido|El veneno",
			"La rueca|La muerte|Una carta|La lluvia"]),
		"riddle_answers": PackedInt32Array([2, 0, 1, 3, 2, 1, 0]),
		"success_lines": _sa(["Hilandera-Ahora hila tú.",
			"Talía toma el lino. Una astilla se le clava bajo la uña y cae al suelo, como muerta.",
			"Elliot-¡Respondimos todo bien!",
			"Thomas-El cuento ya estaba escrito. Su padre la llevará a su cama y cerrará la casa."]),
	}, null)
	npc(NB + "Talia.tscn", "Talia", Vector2(rx + 210, U + 8),
		["Talía-Nunca había visto nada girar así. ¿Me dejas probar?"])
	# Lo que pasa al pincharse va dentro de "Pinchazo": años después ya no está (Talía duerme en su cama).
	var pinchazo := Node2D.new(); pinchazo.name = "Pinchazo"; add(lv, pinchazo)
	dormida("TaliaDormida", Vector2(rx + 270, U + 36), false, pinchazo)
	riddle.set("hide_nodes", _np(["../Talia"]))
	riddle.set("reveal_nodes", _np(["../Pinchazo/TaliaDormida"]))
	stephy(Vector2(px(560), mid), ["Stephy-La vieja no es una bruja. Lo peligroso es lo que nadie le explicó a Talía."])
	charla("E_Hilandera", px(700), ["Junto a la rueca, una vieja hila. Talía la mira como si fuera magia.",
		"Thomas-En Basile no hay maldición. Solo una vieja, un huso... y una niña a la que nadie le explicó qué era."])
	charla("E_Estante", px(950), ["Jhon-Lana y cuero en los estantes. Ni una hebra de lino."])
	recoger("Astilla", Vector2(rx + 120, U + 30), {"item_id": "astilla", "key": "bd3_astilla"})
	recoger("PocionVerde_h", Vector2(px(400), mid + 20), {"item_id": "pocion_verde", "key": "bd3_pocion_hilandera"})
	compuerta("Anos", "bd3_anos", ["../Abandono"], ["../Hilandera", "../Pinchazo", "../E_Hilandera"])
	volver("cuento3_recibidor.tscn", "DesdeHilanderia", 1.0)
	finish("cuento3_hilanderia.tscn")


# ===============================================================================================================
# 06 · EL DORMITORIO AZUL (la habitación de Talía)
# ===============================================================================================================
const CAMA_X := 1060.0
const CAMA_Y := 515.0

func habitacion(scene_name: String, title: String, sub: String) -> void:
	begin(scene_name, "dormitorio_azul.png", true, title, sub, AMB_CASA, 595, 690)
	lv.set("keep_chapter_exit_position", true)
	# Se sale volviendo (borde izquierdo, por donde se entró) al recibidor, frente a la puerta del dormitorio.
	volver("cuento3_recibidor.tscn", "DesdeDormitorio", -1.0, "ChapterExit")


# 1ª vez: Talía dormida en su cama, sola.
func escena_dormitorio() -> void:
	habitacion("Cuento3_Dormitorio", "La habitación de Talía", "Duerme. No está muerta.")
	dormida("TaliaDormida", Vector2(px(CAMA_X), ry(CAMA_Y)))
	charla("E_Dormida", px(560), ["Talía duerme en su cama, con las manos sobre el pecho. Así la dejó su padre.",
		"Thomas-Respira tan despacio que el polvo no se mueve.",
		"Stephy-Y la casa está cerrada. Nadie va a venir a cuidarla."], "bd3_dormitorio")
	leer("Carta", px(1640), ["Una carta del gran señor, nunca enviada: «Hija: te dejo todo lo tuyo, por si despiertas. Yo no puedo quedarme a verlo»."], "bd3_carta")
	stephy(Vector2(px(420), mid + 5), ["Stephy-Quédense cerca de ella. Aunque duerma. Sobre todo si duerme."])
	recoger("Pocion_d", Vector2(px(820), mid + 20), {"item_id": "pocion", "key": "bd3_pocion_dormitorio"})
	finish("cuento3_dormitorio.tscn")


# 2ª vez: Talía despierta con Sol y Luna. 3ª vez (cuando el rey vuelve): el Rey, y la pelea.
func escena_despertar() -> void:
	habitacion("Cuento3_Despertar", "Sol y Luna", "Nueve meses después.")
	npc(NB + "Talia.tscn", "Talia", Vector2(px(1330), pies() - 20),
		["Talía-Me dormí siendo una muchacha y desperté con dos hijos. Nadie me preguntó nada."])
	# Sol y Luna caminan cerca de su madre (con sus animaciones de caminar).
	gemelo("Sol", Vector2(px(1150), pies() - 10), 70.0)
	gemelo("Luna", Vector2(px(1230), pies()), 70.0)
	secuencia("Gemelos", [
		paso(DECIR, {"lines": ["Talía está despierta junto a la cama. Sobre la colcha, dos bebés.",
			"Talía-Desperté y estaban aquí. Al niño le puse Sol; a la niña, Luna.",
			"Stephy-No sabe lo que le hicieron. Y ya tiene que cuidar a dos."]}),
	], {"start_on_ready": false, "start_at_x": 0.0, "done_flag": "bd3_gemelos", "clear_radius": 0.0})
	var rey := inst(EB + "Rey.tscn", "Rey", Vector2(px(1750), mid))
	rey.set("dormant", true)
	rey.set("arena_min_x", 150.0)
	rey.set("arena_max_x", W - 150.0)
	secuencia("Encuentro", [
		paso(CAMARA, {"target": NodePath("../Rey"), "seconds": 1.2, "zoom": 1.1}),
		paso(DECIR, {"lines": ["Rey-Talía. Volví, como te prometí. Y estos son mis hijos.",
			"Talía-¿Tus hijos? ¿Quién eres tú?",
			"Stephy-El que entró mientras dormías.",
			"Rey-En este cuento ella es mía. Así está escrito. Apártense.",
			"Elliot-¡Talía, saca a los niños de aquí!"]}),
		# Talía toma a Sol y Luna y se alejan de la pelea, hacia la puerta (a la izquierda), y salen.
		paso(CAMINAR, {"actor": NodePath("../Sol"), "x": px(150), "speed": 150.0, "wait_until_done": false}),
		paso(CAMINAR, {"actor": NodePath("../Luna"), "x": px(190), "speed": 150.0, "wait_until_done": false}),
		paso(CAMINAR, {"actor": NodePath("../Talia"), "x": px(230), "speed": 170.0}),
		paso(OCULTAR, {"actor": NodePath("../Sol"), "seconds": 0.4}),
		paso(OCULTAR, {"actor": NodePath("../Luna"), "seconds": 0.4}),
		paso(OCULTAR, {"actor": NodePath("../Talia"), "seconds": 0.4}),
		paso(CAMARA_JUEGO, {"seconds": 0.8}),
		paso(PELEA, {"actor": NodePath("../Rey")}),
	], {"start_on_ready": false, "start_at_x": 0.0, "requires_flag": "bd3_regreso", "clear_radius": 0.0})
	var fin := Node.new()
	fin.name = "FinRey"
	fin.set_script(load("res://scripts/systems/defeat_dialogue.gd"))
	fin.set("enemy_path", NodePath("../Rey"))
	fin.set("delay", 1.2)
	fin.set("finish_flag", "bd3_rey_vencido")
	fin.set("lines", _sa(["El rey retrocede hasta el balcón y huye a su castillo.",
		"Stephy-En el libro nadie lo detuvo. Lo llamaron «recoger los frutos del amor»."]))
	add(lv, fin)
	# EL MENSAJERO: por qué los niños (y después Talía) terminan en el castillo. Talía vuelve con Sol y Luna; entra el
	# secretario con una carta «del rey» (la dictó la reina, celosa) y se lleva a los niños. A Talía la mandarán buscar.
	var secretario := npc(NB + "Secretario.tscn", "Secretario", Vector2(px(150), pies() - 10),
		["Secretario-Órdenes del rey. Yo solo las llevo."])
	(secretario as Node2D).visible = false
	secuencia("Mensajero", [
		paso(ESPERAR, {"seconds": 0.6}),
		paso(MOSTRAR, {"actor": NodePath("../Talia"), "seconds": 0.5}),
		paso(MOSTRAR, {"actor": NodePath("../Sol"), "seconds": 0.5}),
		paso(MOSTRAR, {"actor": NodePath("../Luna"), "seconds": 0.5}),
		paso(CAMINAR, {"actor": NodePath("../Sol"), "x": px(1150), "speed": 110.0, "wait_until_done": false}),
		paso(CAMINAR, {"actor": NodePath("../Luna"), "x": px(1230), "speed": 110.0, "wait_until_done": false}),
		paso(CAMINAR, {"actor": NodePath("../Talia"), "x": px(1330), "speed": 120.0}),
		paso(MIRAR, {"actor": NodePath("../Talia"), "x": -1.0}),
		paso(DECIR, {"lines": ["Talía vuelve con Sol y Luna en brazos. Detrás de ella sube un hombre con el sello del rey."]}),
		paso(MOSTRAR, {"actor": NodePath("../Secretario"), "seconds": 0.5}),
		paso(CAMINAR, {"actor": NodePath("../Secretario"), "x": px(1020), "speed": 110.0}),
		paso(MIRAR, {"actor": NodePath("../Secretario"), "x": 1.0}),
		paso(DECIR, {"lines": ["Secretario-Vengo de parte del rey. Quiere conocer a sus hijos. Me manda a llevárselos al castillo.",
			"Talía-¿El rey? ¿El mismo que entró aquí sin preguntar?",
			"Secretario-El mismo. Y a usted también la mandarán buscar. Esta noche hay cena en el castillo.",
			"Talía-Son sus hijos... Si él los llama, no puedo negarme.",
			"Stephy-Esa carta no la escribió el rey. El rey habla dormido: «Talía, Sol, Luna». Y su esposa lo escucha.",
			"Thomas-La reina. Celosa de una muchacha que ni siquiera eligió nada."]}),
		paso(CAMINAR, {"actor": NodePath("../Sol"), "x": px(150), "speed": 110.0, "wait_until_done": false}),
		paso(CAMINAR, {"actor": NodePath("../Luna"), "x": px(190), "speed": 110.0, "wait_until_done": false}),
		paso(CAMINAR, {"actor": NodePath("../Secretario"), "x": px(230), "speed": 110.0}),
		paso(OCULTAR, {"actor": NodePath("../Sol"), "seconds": 0.4}),
		paso(OCULTAR, {"actor": NodePath("../Luna"), "seconds": 0.4}),
		paso(OCULTAR, {"actor": NodePath("../Secretario"), "seconds": 0.4}),
		paso(DECIR, {"lines": ["Jhon-Se llevó a los niños. Y esta noche vienen por ella.",
			"Elliot-Al castillo. Antes que ellos."]}),
	], {"start_on_ready": false, "start_at_x": 0.0, "requires_flag": "bd3_rey_vencido", "done_flag": "bd3_mensajero", "clear_radius": 0.0})
	compuerta("Regreso", "bd3_regreso", ["../Rey"], [])
	stephy(Vector2(px(560), mid + 5), ["Stephy-Mírala. Despertó sola, con dos hijos y sin saber de quién."])
	finish("cuento3_despertar.tscn")


# ===============================================================================================================
# LA COCINA DE LA CASA (derecho desde el recibidor)
# ===============================================================================================================
func escena_cocina_casa() -> void:
	begin("Cuento3_CocinaCasa", "cocina_real.png", true, "La cocina de la casa",
		"El fogón nunca coció nada de lino.", AMB_CASA, 605, 715)
	lv.set("keep_chapter_exit_position", true)
	velo("Abandono", Color(0.05, 0.04, 0.12, 0.42))
	mesa_cocina("MesaTrabajo", px(700), [
		["adorno", "Tabla", PB + "cocina/tabla_cortar.png", -100.0, 95.0],
		["adorno", "BolMasa", PB + "cocina/bol_masa.png", 10.0, 80.0],
		["comida", "PanMesa", "pan", PB + "cocina/pan.png", 120.0, 60.0],
		["adorno", "Verduras", PB + "cocina/verduras.png", -160.0, 70.0]])
	escondite(mesa_cocina("MesaChica", px(1700), [
		["adorno", "Olla", PB + "cocina/olla.png", -42.0, 70.0],
		["comida", "PanRebanado", "pan", PB + "cocina/pan_rebanado.png", 40.0, 64.0]], true), "leche")
	mueble("SacoHarina", PB + "cocina/saco_harina.png", Vector2(px(1950), U + 30), 110.0, 10.0, true).set("drop_item", "pan")
	charla("E_ListaCocina", px(1150), ["Thomas-Hasta los paños son de lana. Si llega un huso a esta cocina, va derecho al fuego."])
	enemigo(EB + "Soldado.tscn", "Montero_k", px(1300))
	enemigo(EB + "SoldadoEscudo.tscn", "Montero_k2", px(1450), 20)
	compuerta("CasaAbandonada", "bd3_rueca", ["../Abandono", "../Montero_k", "../Montero_k2"], [])
	recoger("Pocion_kc", Vector2(px(1000), mid + 15), {"item_id": "pocion", "key": "bd3_pocion_cocina_casa"})
	volver("cuento3_recibidor.tscn", "DesdeAdelante", -1.0, "ChapterExit")
	finish("cuento3_cocina_casa.tscn")


# ===============================================================================================================
# 07 · EL CAMINO AL CASTILLO
# ===============================================================================================================
func escena_camino() -> void:
	begin("Cuento3_Camino", "camino_castillo.png", true, "El camino al castillo",
		"El rey habla dormido. Dice tres nombres.", AMB_BOSQUE, 590, 705)
	stephy(Vector2(px(420), mid), ["Stephy-Esta parte me la sé de memoria. Ojalá no."])
	relato("Suenos", ["En su castillo, el rey dice en sueños: «Talía... Sol... Luna». La reina lo oye, y los celos no la dejan dormir.",
		"Le pagó al secretario para saber adónde iba el rey de cacería. Le dictó la carta «del rey» que se llevó a los niños.",
		"Stephy-No los quiere conocer: quiere que el cocinero los cocine y que el rey se los coma sin saberlo.",
		"Thomas-Y después, la hoguera para Talía. ¡Rápido, al castillo!"], "bd3_camino")
	enemigo(EB + "Soldado.tscn", "Montero1", px(800))
	enemigo(EB + "SoldadoEscudo.tscn", "Montero2", px(950), 30)
	enemigo(EB + "Soldado.tscn", "Montero3", px(1450))
	enemigo(EB + "SoldadoEscudo.tscn", "Montero4", px(1560), 25)
	enemigo(EB + "Soldado.tscn", "Montero5", px(1700), -10)
	recoger("Pocion_ca", Vector2(px(1250), mid + 25), {"item_id": "pocion", "key": "bd3_pocion_camino"})
	recoger("Pan_ca", Vector2(px(1850), mid + 25), {"item_id": "pan", "key": "bd3_pan_camino"})
	salida("cuento3_patio_castillo.tscn")
	volver("cuento3_casa.tscn")
	finish("cuento3_camino.tscn")


# ===============================================================================================================
# 08 · EL PATIO DEL CASTILLO (portón con E)
# ===============================================================================================================
const PORTON := 1668.0

func escena_patio_castillo() -> void:
	begin("Cuento3_PatioCastillo", "patio_castillo.png", true, "El patio del castillo",
		"Guardias en cada puerta.", AMB_BOSQUE, 430, 650)
	lv.set("keep_chapter_exit_position", true)
	marca("DesdeCastillo", px(PORTON))
	charla("E_Patio", px(560), ["«¡Nadie entra! Órdenes de la reina.»"])
	enemigo(EB + "SoldadoEscudo.tscn", "Guardia1", px(1050))
	enemigo(EB + "Soldado.tscn", "Guardia2", px(1180), 30)
	enemigo(EB + "Soldado.tscn", "Guardia3", px(1320), -20)
	enemigo(EB + "SoldadoEscudo.tscn", "Guardia4", px(1460), 15)
	recoger("Pocion_pc", Vector2(px(860), mid + 25), {"item_id": "pocion", "key": "bd3_pocion_patio_castillo"})
	charla("E_Edicto", px(1990), ["En el muro, un edicto: «Por orden de la reina: que nadie pregunte al rey adónde va de cacería.»",
		"Thomas-Ella ya sabe adónde va."])
	puerta("ChapterExit", PORTON, "cuento3_recibidor_castillo.tscn", "Entrada", "E · entrar al castillo")
	volver("cuento3_camino.tscn")
	finish("cuento3_patio_castillo.tscn")


# ===============================================================================================================
# 09 · EL RECIBIDOR DEL CASTILLO (trono · salón comedor · cocina): las tres puertas abiertas
# ===============================================================================================================
const PUERTA_TRONO := 385.0
const PUERTA_SALON := 1085.0
const PUERTA_COCINA := 1790.0

func escena_recibidor_castillo() -> void:
	begin("Cuento3_RecibidorCastillo", "recibidor_castillo.png", true, "El recibidor del castillo",
		"Huele a laurel desde la cocina.", AMB_CASA, 610, 715)
	lv.set("keep_chapter_exit_position", true)
	marca("DesdeTrono", px(PUERTA_TRONO))
	marca("DesdeSalon", px(PUERTA_SALON))
	marca("DesdeCocina", px(PUERTA_COCINA))
	stephy(Vector2(px(700), mid), ["Stephy-La cocina es la de la derecha. Ahí están los niños."])
	relato("Llegada", ["Tres puertas: el salón del trono, el salón comedor y la cocina. Desde la cocina llegan voces.",
		"Stephy-Es la reina. Está dando órdenes."], "bd3_recibidor_castillo")
	enemigo(EB + "Soldado.tscn", "Guardia1", px(1350))
	enemigo(EB + "SoldadoEscudo.tscn", "Guardia2", px(1500), 20)
	puerta("PuertaTrono", PUERTA_TRONO, "cuento3_trono.tscn", "Entrada", "E · entrar al salón del trono")
	puerta("PuertaSalon", PUERTA_SALON, "cuento3_comedor_castillo.tscn", "Entrada", "E · entrar al salón comedor")
	puerta("PuertaCocina", PUERTA_COCINA, "cuento3_cocina.tscn", "Entrada", "E · entrar a la cocina")
	charla("E_Hoguera", px(1500), ["Por la ventana se ve humo en el patio de atrás: están apilando leña.",
		"Stephy-La hoguera. Al patio se sale por la cocina."], "", "bd3_festin")
	recoger("Pocion_rc", Vector2(px(900), mid + 15), {"item_id": "pocion", "key": "bd3_pocion_recibidor_castillo"})
	volver("cuento3_patio_castillo.tscn", "DesdeCastillo", -1.0, "ChapterExit")
	finish("cuento3_recibidor_castillo.tscn")


# ===============================================================================================================
# 10 · EL SALÓN DEL TRONO (el rey espera la cena; el secretario)
# ===============================================================================================================
func escena_trono() -> void:
	begin("Cuento3_Trono", "salon_trono.png", true, "El salón del trono",
		"Todo se compra, hasta la lealtad de un secretario.", AMB_CASA, 640, 715)
	lv.set("keep_chapter_exit_position", true)
	puerta("ChapterExit", 175, "cuento3_recibidor_castillo.tscn", "DesdeTrono", "E · volver al recibidor")
	# El rey junto al trono y el secretario frente a él, conversando (se miran; el secretario le habla).
	var rey_x := px(1175)
	var rey := npc(NB + "ReyNPC.tscn", "Rey", Vector2(rey_x, U + 40),
		["Rey-La reina dice que esta noche cenaremos algo especial. Está de buen humor. Hace años que no lo estaba."])
	frente_a_frente(rey, -1.0)
	var secretario := npc(NB + "Secretario.tscn", "Secretario", Vector2(rey_x - 210, U + 46),
		["Secretario-La reina me pagó para saber adónde iba el rey de cacería. Yo solo escribo lo que me dictan."])
	frente_a_frente(secretario, 1.0, true)
	charla("E_Secretario", rey_x - 520, ["Secretario-La reina me dictó una carta en nombre del rey: «Traigan a los niños». Y se los llevó al cocinero.",
		"Jhon-¿Y el rey no sabe nada?",
		"Secretario-El rey nunca sabe nada. Por eso es rey."], "bd3_secretario")
	enemigo(EB + "SoldadoEscudo.tscn", "Guardia_t1", px(1500))
	enemigo(EB + "Soldado.tscn", "Guardia_t2", px(1640), 20)
	enemigo(EB + "Soldado.tscn", "Guardia_t3", px(1800), -10)
	stephy(Vector2(px(380), mid), ["Stephy-Ahí está, esperando su cena. Tranquilo, como siempre."])
	recoger("Mate_t", Vector2(px(800), mid + 15), {"item_id": "mate", "key": "bd3_mate_trono"})
	volver("cuento3_recibidor_castillo.tscn", "DesdeTrono", 1.0)
	finish("cuento3_trono.tscn")


# ===============================================================================================================
# 12 · LA COCINA REAL: la reina da la orden; los niños, a punto de ser cocinados; el plato del cocinero
# ===============================================================================================================
func escena_cocina() -> void:
	begin("Cuento3_Cocina", "cocina_real.png", true, "La cocina real",
		"Al cocinero se le parte el corazón.", AMB_CASA, 605, 715)
	lv.set("keep_chapter_exit_position", true)
	marca("DesdePatio", px(2030))
	puerta("ChapterExit", 145, "cuento3_recibidor_castillo.tscn", "DesdeCocina", "E · volver al recibidor")
	# La reina, de frente al cocinero, le da la orden; él la escucha mirándola.
	var reina := npc(NB + "ReinaNPC.tscn", "Reina", Vector2(px(860), U + 40),
		["Reina-Tiernos, con laurel y cebolla. Y que el rey coma de lo suyo."])
	frente_a_frente(reina, 1.0)
	var cocinero := npc(NB + "Cocinero.tscn", "Cocinero", Vector2(px(1060), U + 44),
		["Cocinero-Dos cabritos, laurel y cebolla, las verduras alrededor y la bandeja de ave encima. Así la reina no lo nota.",
		"Cocinero-Arma tú el plato en la mesa de la derecha. A mí me tiemblan las manos."])
	frente_a_frente(cocinero, -1.0)
	# Sol y Luna, junto al fogón, a punto de ser cocinados: caminan un poco, asustados (el cocinero los esconde
	# al armar el plato).
	var ninos := Node2D.new(); ninos.name = "Ninos"; add(lv, ninos)
	gemelo("Sol", Vector2(px(1250), U + 60), 45.0, ninos)
	gemelo("Luna", Vector2(px(1330), U + 70), 45.0, ninos)
	secuencia("Orden", [
		paso(CAMARA, {"target": NodePath("../Reina"), "seconds": 1.0, "zoom": 1.1}),
		paso(DECIR, {"lines": ["Reina-Cocinero: estos dos niños, tiernos, con laurel y cebolla. Servidos en la bandeja del rey.",
			"Cocinero-Majestad... son niños.",
			"Reina-Son de una campesina que mi esposo visita de cacería. Que coma de lo suyo y no lo sepa.",
			"Reina-Y cuando termine la cena, que traigan a la madre. Para ella habrá hoguera."]}),
		# La reina sale de la cocina; el cocinero se queda mirando a los niños.
		paso(CAMINAR, {"actor": NodePath("../Reina"), "x": px(150), "speed": 120.0}),
		paso(OCULTAR, {"actor": NodePath("../Reina"), "seconds": 0.4}),
		paso(MIRAR, {"actor": NodePath("../Cocinero"), "x": 1.0}),
		paso(DECIR, {"lines": ["La reina sale. El cocinero mira a los niños y se le parte el corazón."]}),
		paso(CAMARA_JUEGO, {"seconds": 0.6}),
	], {"start_on_ready": false, "start_at_x": px(350), "done_flag": "bd3_orden", "clear_radius": 0.0})
	charla("E_Receta", px(900), ["Cocinero-No puedo. Los escondo con mi mujer, en el patio de atrás, y cocino dos cabritos.",
		"Cocinero-Cabritos, laurel y cebolla, verduras, y encima la bandeja de ave. Ármenlo ustedes en la mesa de la derecha."], "", "bd3_orden")
	escondite(mesa_cocina("MesaTrabajo", px(560), [
		["adorno", "Tabla", PB + "cocina/tabla_cortar.png", -100.0, 95.0],
		["adorno", "Cuchilla", PB + "cocina/cuchilla.png", -100.0, 70.0],
		["adorno", "Carnes", PB + "cocina/carnes.png", 20.0, 130.0],
		["comida", "PanMesa", "pan", PB + "cocina/pan.png", 120.0, 60.0],
		["adorno", "Verduras", PB + "cocina/verduras.png", -160.0, 70.0]]), "pocion")
	mesa_cocina("MesaChica", px(1560), [
		["adorno", "Olla", PB + "cocina/olla.png", -42.0, 70.0],
		["adorno", "Laurel", PB + "cocina/cebollas_laurel.png", 40.0, 72.0]], true)
	leer("Receta", px(1350), ["La receta del cocinero, escrita sobre la orden de la reina, con «niños» raspado:",
		"1. Dos cabritos.  2. Laurel y cebolla.  3. Verduras del huerto.  4. La bandeja de ave encima."], "bd3_receta")
	area("PlatoDelRey", "res://scripts/systems/combination_lock.gd", Vector2(px(1560), U + 20), {
		"solved_flag": "bd3_cocina",
		"title": "La bandeja del rey",
		"instructions": "Arma el plato como dice el cocinero: cabritos, laurel y cebolla, verduras, y la bandeja de ave encima.",
		"symbol_textures": _ta([PB + "cocina/carnes.png", PB + "cocina/pan.png", PB + "cocina/verduras.png",
			PB + "cocina/cebollas_laurel.png", PB + "cocina/bol_harina.png", PB + "cocina/pollo_asado.png"]),
		"symbol_names": _sa(["Dos cabritos", "Pan", "Verduras del huerto", "Laurel y cebolla", "Harina", "Bandeja de ave"]),
		"solution": PackedInt32Array([0, 3, 2, 5]),
		"fail_text": "El cocinero huele el plato y palidece: «Así no. La reina lo va a notar».",
		"success_lines": _sa(["El cocinero cubre la bandeja. Huele a ave asada. Nada delata a dos niños.",
			"Cocinero-Los niños ya van con mi mujer al patio de atrás. Lleven la bandeja al salón comedor."]),
		"near_hint": "E · armar la bandeja del rey",
		"prop_texture": load(PB + "cocina/pollo_asado.png"),
		"prop_width": 120.0,
		"hide_nodes": _np(["../Ninos", "../Reina"]),
	})
	mueble("SacoHarina", PB + "cocina/saco_harina.png", Vector2(px(380), U + 30), 110.0, 10.0, true).set("drop_item", "pan")
	enemigo(EB + "Soldado.tscn", "Pinche", px(1850))
	enemigo(EB + "Soldado.tscn", "Pinche2", px(1950), 20)
	recoger("Pocion_k", Vector2(px(1750), mid + 15), {"item_id": "pocion", "key": "bd3_pocion_cocina"})
	# La puerta del fondo da al patio de atrás (el de Sol y Luna).
	puerta("PuertaPatio", 2030, "cuento3_patio.tscn", "Entrada", "E · salir al patio de atrás")
	compuerta("PlatoListo", "bd3_cocina", [], ["../Ninos", "../Reina", "../E_Receta"])
	volver("cuento3_recibidor_castillo.tscn", "DesdeCocina", 1.0)
	finish("cuento3_cocina.tscn")


# ===============================================================================================================
# 11 · EL SALÓN COMEDOR DEL CASTILLO: el festín («Come, que de lo tuyo comes»)
# ===============================================================================================================
func escena_comedor_castillo() -> void:
	begin("Cuento3_ComedorCastillo", "comedor_castillo.png", true, "El festín del rey",
		"Come, que de lo tuyo comes.", AMB_CASA, 600, 715)
	lv.set("keep_chapter_exit_position", true)
	puerta("ChapterExit", 135, "cuento3_recibidor_castillo.tscn", "DesdeSalon", "E · volver al recibidor")
	var cx := px(1380)
	sillas(cx, MESA_BANQUETE, 3)
	mesa_servida("MesaBanquete", cx, MESA_BANQUETE, platos_banquete(true))
	# El rey y la reina no están hasta que la cena sale de la cocina: entonces el rey llega caminando desde el salón del
	# trono (por la puerta de la izquierda) y la reina entra desde la cocina (derecha) y va hasta él.
	var silla_rey := cx - MESA_BANQUETE * 0.5 - 150
	var rey := npc(NB + "ReyNPC.tscn", "Rey", Vector2(px(135), U + 40),
		["Rey-Este cordero está tierno. ¿Dónde están mis... ? No. Nada."])
	(rey as Node2D).visible = false
	var reina := npc(NB + "ReinaNPC.tscn", "Reina", Vector2(W - 160, U + 46),
		["Reina-Come, esposo mío. Come, que de lo tuyo comes."])
	(reina as Node2D).visible = false
	frente_a_frente(rey, 1.0)
	frente_a_frente(reina, -1.0)
	stephy(Vector2(px(380), mid), ["Stephy-Mírenlo comer. Los que toman lo que quieren siempre comen tranquilos."])
	charla("E_Esperan", px(450), ["La mesa está puesta para el rey, pero todavía no hay cena.",
		"Thomas-La cena sale de la cocina. Ahí están los niños."], "", "")
	secuencia("Banquete", [
		paso(CAMARA, {"x": cx, "seconds": 1.2, "zoom": 1.05}),
		paso(MOSTRAR, {"actor": NodePath("../Rey"), "seconds": 0.5}),
		paso(DECIR, {"lines": ["El rey baja del salón del trono a cenar."]}),
		paso(CAMINAR, {"actor": NodePath("../Rey"), "x": silla_rey, "speed": 170.0}),
		paso(MIRAR, {"actor": NodePath("../Rey"), "x": 1.0}),
		paso(MOSTRAR, {"actor": NodePath("../Reina"), "seconds": 0.5}),
		paso(CAMINAR, {"actor": NodePath("../Reina"), "x": silla_rey + 190, "speed": 230.0}),
		paso(MIRAR, {"actor": NodePath("../Reina"), "x": -1.0}),
		paso(CAMARA, {"x": silla_rey + 95, "seconds": 1.0, "zoom": 1.15}),
		paso(DECIR, {"lines": ["La reina trae ella misma la bandeja del rey y se la deja delante.",
			"Reina-Come, esposo mío. Come, que de lo tuyo comes.",
			"Thomas-(bajo) Cree que le sirvió a sus hijos. Son cabritos.",
			"Reina-Y ahora, que traigan a la del campo. Que enciendan la hoguera en el patio de atrás.",
			"Los guardias salen por el pasillo de servicio, hacia el patio de atrás.",
			"Stephy-Van por Talía. ¡Detrás de ellos, por la derecha!"]}),
		paso(CAMARA_JUEGO, {"seconds": 0.6}),
	], {"start_on_ready": false, "start_at_x": px(450), "requires_flag": "bd3_cocina", "done_flag": "bd3_festin", "clear_radius": 0.0})
	compuerta("PlatoListo", "bd3_cocina", [], ["../E_Esperan"])
	recoger("PocionAzul_f", Vector2(px(2050), mid + 15), {"item_id": "pocion_azul", "key": "bd3_pocion_festin"})
	# Después del festín: por el pasillo de servicio (borde derecho) se llega directo al patio de la hoguera.
	salida("cuento3_patio.tscn", "", "AlPatio")
	charla("E_AlPatio", W - 260, ["Stephy-El patio de atrás. La hoguera. ¡Rápido!"], "", "bd3_festin")
	compuerta("HaciaLaHoguera", "bd3_festin", ["../AlPatio"], [])
	volver("cuento3_recibidor_castillo.tscn", "DesdeSalon", 1.0)
	finish("cuento3_comedor_castillo.tscn")


# ===============================================================================================================
# 13 · EL PATIO DE SOL Y LUNA: los niños escondidos; después del festín, la hoguera y la Reina → fin del cuento
# ===============================================================================================================
func escena_patio() -> void:
	begin("Cuento3_Patio", "patio_sol_luna.png", true, "El patio de Sol y Luna",
		"Una prenda. Un grito. Otra prenda. Otro grito.", AMB_CASA, 490, 680)
	marca("DesdeCocinaR", 300)
	# La pira, apilada contra el muro (recortada del patio antiguo).
	figura("Pira", PB + "hoguera/pira.png", Vector2(px(1150), U + 4), 380.0)
	# Sol y Luna, escondidos junto a la leña con la mujer del cocinero.
	# Caminan de a poco cerca de la leña (NPC con su animación de caminar).
	var ninos := Node2D.new(); ninos.name = "Ninos"; add(lv, ninos)
	gemelo("Sol", Vector2(px(560), pies() - 70), 60.0, ninos)
	gemelo("Luna", Vector2(px(650), pies() - 60), 60.0, ninos)
	# La mujer del cocinero (una aldeana) cuida a Sol y Luna en el patio de atrás, después de que el cocinero los esconde.
	var mujer: Node = (load(S + "characters/npc/NPC_Vecina.tscn") as PackedScene).instantiate()
	mujer.name = "MujerCocinero"
	# La aldeana tiene los pies 122 px más abajo que su posición (su dibujo): quedan junto a los niños.
	(mujer as Node2D).position = Vector2(px(470), pies() - 75 - 122 * 0.85)
	# El dibujo de la aldeana es más grande que el de Talía: a la misma altura que ella.
	(mujer as Node2D).scale = Vector2.ONE * 0.85
	add(ninos, mujer)
	mujer.set("dialogue_lines", _sa(["Mujer del cocinero-Shh. Aquí detrás de la leña nadie los ve. Mi marido me los trajo envueltos en el delantal.",
		"Mujer del cocinero-Si la reina pregunta, aquí solo hay leña y una vieja tonta."]))
	mujer.set("speaker_label", "Mujer del cocinero")
	mujer.set("repeatable", true)
	frente_a_frente(mujer, 1.0)
	charla("E_Escondidos", px(450), ["Detrás de la leña, la mujer del cocinero esconde a Sol y Luna.",
		"Stephy-Vivos. Eso es lo único que importa ahora."], "", "bd3_cocina")
	charla("E_Antes", px(800), ["El patio está vacío. Contra el muro, alguien apila leña.",
		"Thomas-La bandeja tiene que llegar al comedor primero."])
	npc(NB + "Talia.tscn", "Talia", Vector2(px(1000), pies() - 10),
		["Talía-Si grito más fuerte, quizá me oiga alguien."])
	charla("E_Hoguera", px(820), ["Traen a Talía de los brazos hasta la hoguera.",
		"Talía-Déjenme quitarme la ropa antes. Es de seda: no merece arder.",
		"Con cada prenda que se quita, Talía grita, para que alguien la oiga."], "bd3_patio", "bd3_festin")
	var reina := inst(EB + "Reina.tscn", "Reina", Vector2(px(1500), mid - 25))
	reina.set("dormant", true)
	# La reina no entra al rincón de la puerta, donde Talía protege a los niños.
	reina.set("arena_min_x", px(420))
	reina.set("arena_max_x", W - 150.0)
	secuencia("Pelea", [
		paso(CAMARA, {"target": NodePath("../Reina"), "seconds": 1.2, "zoom": 1.1}),
		paso(DECIR, {"lines": ["Reina-Mi esposo comió de lo suyo. Ahora el fuego comerá de lo mío.",
			"Elliot-Los niños están vivos. El cocinero te engañó.",
			"Stephy-Y ella no te quitó nada. Te lo quitó él.",
			"Elliot-¡Talía, llévate a los niños! ¡Al rincón, lejos de ella!",
			"Talía-¡Sol, Luna, conmigo! Detrás de mí."]}),
		# Talía lleva a Sol, Luna y la mujer del cocinero al rincón junto a la puerta (izquierda, fuera de la pelea) y
		# se queda delante de ellos, de frente a la reina, protegiéndolos hasta que termina el combate.
		paso(CAMINAR, {"actor": NodePath("../Ninos/MujerCocinero"), "x": px(80), "speed": 160.0, "wait_until_done": false}),
		paso(CAMINAR, {"actor": NodePath("../Ninos/Sol"), "x": px(140), "speed": 160.0, "wait_until_done": false}),
		paso(CAMINAR, {"actor": NodePath("../Ninos/Luna"), "x": px(185), "speed": 160.0, "wait_until_done": false}),
		paso(CAMINAR, {"actor": NodePath("../Talia"), "x": px(260), "speed": 190.0}),
		paso(MIRAR, {"actor": NodePath("../Talia"), "x": 1.0}),
		paso(MIRAR, {"actor": NodePath("../Ninos/Sol"), "x": 1.0}),
		paso(MIRAR, {"actor": NodePath("../Ninos/Luna"), "x": 1.0}),
		paso(MIRAR, {"actor": NodePath("../Ninos/MujerCocinero"), "x": 1.0}),
		paso(CAMARA_JUEGO, {"seconds": 0.8}),
		paso(PELEA, {"actor": NodePath("../Reina")}),
	], {"start_on_ready": false, "start_at_x": px(650), "requires_flag": "bd3_patio", "clear_radius": 0.0})
	var fin := Node.new()
	fin.name = "Final"
	fin.set_script(load("res://scripts/systems/defeat_dialogue.gd"))
	fin.set("enemy_path", NodePath("../Reina"))
	fin.set("delay", 1.4)
	fin.set("finish_flag", "bd3_reina_vencida")
	fin.set("lines", _sa(["La reina cae junto a la hoguera que mandó encender."]))
	add(lv, fin)
	# DESENLACE: llega el rey, el cocinero le muestra a los niños, Sol y Luna van con su madre → fin del capítulo.
	var rey_final := npc(NB + "ReyNPC.tscn", "ReyFinal", Vector2(px(300), pies() - 15), [])
	(rey_final as Node2D).visible = false
	var cocinero_final := npc(NB + "Cocinero.tscn", "CocineroFinal", Vector2(px(470), pies()), [])
	(cocinero_final as Node2D).visible = false
	secuencia("Desenlace", [
		paso(ESPERAR, {"seconds": 0.8}),
		paso(MOSTRAR, {"actor": NodePath("../ReyFinal"), "seconds": 0.8}),
		paso(CAMARA, {"target": NodePath("../ReyFinal"), "seconds": 1.2, "zoom": 1.05}),
		paso(DECIR, {"lines": ["El rey entra al patio, atraído por los gritos.",
			"Rey-¿Quién mandó encender esta hoguera? ¿Dónde están mis hijos?",
			"La reina, de rodillas, le escupe la verdad: le dio de comer a sus propios hijos."]}),
		paso(MOSTRAR, {"actor": NodePath("../CocineroFinal"), "seconds": 0.6}),
		paso(DECIR, {"lines": ["Cocinero-¡Majestad! Los niños están vivos. Los escondí con mi mujer. Usted comió cabrito."]}),
		# Terminada la pelea, Talía sale del rincón con los niños y vuelven al medio del patio, junto al rey y al cocinero.
		paso(MOSTRAR, {"actor": NodePath("../Talia"), "seconds": 0.4}),
		paso(MOSTRAR, {"actor": NodePath("../Ninos/Sol"), "seconds": 0.4}),
		paso(MOSTRAR, {"actor": NodePath("../Ninos/Luna"), "seconds": 0.4}),
		paso(MOSTRAR, {"actor": NodePath("../Ninos/MujerCocinero"), "seconds": 0.4}),
		paso(CAMINAR, {"actor": NodePath("../Talia"), "x": px(760), "speed": 130.0, "wait_until_done": false}),
		paso(CAMINAR, {"actor": NodePath("../Ninos/MujerCocinero"), "x": px(560), "speed": 120.0, "wait_until_done": false}),
		paso(CAMINAR, {"actor": NodePath("../Ninos/Sol"), "x": px(700), "speed": 125.0, "wait_until_done": false}),
		paso(CAMINAR, {"actor": NodePath("../Ninos/Luna"), "x": px(820), "speed": 125.0}),
		paso(MIRAR, {"actor": NodePath("../Talia"), "target": NodePath("../ReyFinal")}),
		paso(DECIR, {"lines": ["Sol y Luna caminan hasta su madre.",
			"El rey manda echar al fuego a la reina y al secretario. Premia al cocinero. Se casa con Talía.",
			"Thomas-Basile termina así: «A quien tiene suerte, el bien le llega aunque duerma».",
			"Talía-Yo no tuve suerte. Tuve un cocinero. Y a ustedes, que me escucharon gritar.",
			"Stephy-Y al final la casan con él. Como si eso lo arreglara."]}),
	], {"start_on_ready": false, "start_at_x": 0.0, "requires_flag": "bd3_reina_vencida", "done_flag": "bd3_desenlace", "clear_radius": 0.0})
	# Al terminar el desenlace se abre una salida que cubre todo el patio: lleva al fin del capítulo.
	area("FinCapitulo", "res://scripts/systems/level_exit.gd", Vector2(W * 0.5, 20), {"next_scene_path": "res://scenes/cinematics/final_cuento3.tscn"}, rect(Vector2(W + 400, 1000)))
	compuerta("Cierre", "bd3_desenlace", ["../FinCapitulo"], [])
	stephy(Vector2(px(380), mid), ["Stephy-Talía no espera a que la rescaten: grita para ganar tiempo."])
	enemigo(EB + "Soldado.tscn", "Verdugo1", px(1750))
	enemigo(EB + "SoldadoEscudo.tscn", "Verdugo2", px(1880), 20)
	recoger("Pocion_p", Vector2(px(450), mid + 25), {"item_id": "pocion", "key": "bd3_pocion_patio"})
	recoger("PocionAmarilla_p", Vector2(px(1950), mid + 15), {"item_id": "pocion_amarilla", "key": "bd3_pocion_patio2"})
	compuerta("NinosEscondidos", "bd3_cocina", ["../Ninos"], [])
	compuerta("Festin", "bd3_festin", ["../Talia", "../Reina"], ["../E_Antes"])
	volver("cuento3_cocina.tscn", "DesdePatio", -1.0)
	var fallback := salida("chapter_end.tscn")
	fallback.set("required_enemy", NodePath("../Reina"))
	finish("cuento3_patio.tscn")
