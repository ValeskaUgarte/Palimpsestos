extends "res://scripts/trailer/trailer_director.gd"
## TRÁILER "EL LADO OSCURO DEL RELATO" (modo historia). Escena: scenes/trailer/trailer_historia.tscn
## Se graba con:  Godot --path <proyecto> --write-movie build/trailer.avi --fixed-fps 30 res://scenes/trailer/trailer_historia.tscn
## Usa solo escenarios, personajes y peleas del modo historia (nada de la demo) y los GIF de "Trailer Palimpsestos"
## (convertidos en assets/trailer/gifs/<nombre>/).
## AJUSTE DE TIEMPOS: SECCION_FIN dice en qué segundo de la voz termina cada parte. Si una parte debe empezar antes o
## después de una frase del audio, cambia solo ese número.

const VOZ := preload("res://assets/audio/narracion/El_lado_oscuro_del_relato.mp3")
const GIFS := "res://assets/trailer/gifs/%s/%s.tres"
const SECCION_FIN := {
	"pueblo": 22.0,
	"caperucita": 34.0,
	"ranger": 50.0,
	"puzzles": 62.0,
	"abuela": 74.0,
	"personajes": 87.0,
	"lobo": 101.0,
	"batallas": 110.0,
	"cuento2": 118.0,
	"encuentro": 128.0,
	"cierre": 138.4,
}
const TEX_C3 := preload("res://assets/escenarioCaperusita003.png")
const TEX_LENADOR := preload("res://assets/escenas/cuento2/casa_lenador.png")
const MARA := preload("res://scenes/characters/npc/hyg/Mara.tscn")
const HANSEL := preload("res://scenes/characters/npc/hyg/Hansel.tscn")
const GRETEL := preload("res://scenes/characters/npc/hyg/Gretel.tscn")
const PORTRAIT := "res://assets/characters/%s"

var _gif_layer: CanvasLayer


# --- La voz del tráiler --------------------------------------------------------------------------
func start_narration() -> void:
	_voice = AudioStreamPlayer.new()
	_voice.stream = VOZ
	add_child(_voice)
	_voice.play()
	_narr_t = 0.0
	_narr_on = true
	if _music:
		create_tween().set_ignore_time_scale(true).tween_property(_music, "volume_db", -20.0, 1.0)


func _process(delta: float) -> void:
	if _narr_on:
		_narr_t += delta


# --- GIF animados en pantalla ------------------------------------------------------------------
## Muestra un GIF (convertido) con marco dorado, entra con fundido, se queda "hold" segundos y sale. No espera.
func gif(id: String, hold: float, center := Vector2(640, 340), height := 520.0) -> void:
	if _gif_layer == null:
		_gif_layer = CanvasLayer.new()
		_gif_layer.layer = 2
		add_child(_gif_layer)
	var frames := load(GIFS % [id, id]) as SpriteFrames
	if frames == null:
		return
	var holder := Node2D.new()
	holder.position = center
	holder.modulate.a = 0.0
	_gif_layer.add_child(holder)
	var tex: Texture2D = frames.get_frame_texture(&"default", 0)
	var sc: float = height / float(tex.get_height())
	var size := Vector2(tex.get_width(), tex.get_height()) * sc
	var frame := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.04, 0.03, 0.92)
	style.border_color = Color(0.78, 0.6, 0.32)
	style.set_border_width_all(4)
	style.set_corner_radius_all(10)
	frame.add_theme_stylebox_override("panel", style)
	frame.position = -size * 0.5 - Vector2(10, 10)
	frame.size = size + Vector2(20, 20)
	holder.add_child(frame)
	var anim := AnimatedSprite2D.new()
	anim.sprite_frames = frames
	anim.scale = Vector2.ONE * sc
	holder.add_child(anim)
	anim.play(&"default")
	holder.scale = Vector2.ONE * 0.94
	var t := create_tween().set_ignore_time_scale(true).set_parallel(true)
	t.tween_property(holder, "modulate:a", 1.0, 0.35)
	t.tween_property(holder, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
	t.chain().tween_interval(maxf(hold, 0.4))
	t.chain().tween_property(holder, "modulate:a", 0.0, 0.35)
	t.chain().tween_callback(holder.queue_free)


## Plano "solo GIF" sobre fondo oscuro (para las escenas que no tienen pelea en el juego).
func gif_shot(id: String, hold: float, title := "", height := 600.0) -> void:
	clear_world()
	var dark := ColorRect.new()
	dark.color = Color(0.05, 0.035, 0.03)
	dark.size = Vector2(5000, 3000)
	dark.position = Vector2(-2500, -1500)
	world.add_child(dark)
	cam.position = Vector2.ZERO
	cam.zoom = Vector2.ONE
	ov.fade_to(0.0, 0.3)
	gif(id, hold, Vector2(640, 350), height)
	if title != "":
		ov.show_caption(title, hold)
	await wait(hold + 0.6)


func portrait(path: String) -> Texture2D:
	return load(PORTRAIT % path) as Texture2D


## Fondo de un nivel del modo historia con su posición y escala del juego.
func story_bg(tex: Texture2D, pos: Vector2, scale_v: Vector2, centered := true, flip := false) -> void:
	var sky := ColorRect.new()
	sky.color = Color(0.1, 0.08, 0.07)
	sky.size = Vector2(30000, 2000)
	sky.position = Vector2(pos.x - 15000, -1000)
	sky.z_index = -200
	world.add_child(sky)
	var bg := Sprite2D.new()
	bg.texture = tex
	bg.position = pos
	bg.scale = scale_v
	bg.centered = centered
	bg.flip_h = flip
	bg.z_index = -100
	world.add_child(bg)


## Personaje de la historia (NPC) que camina hasta una X.
func npc_walk(n: Node2D, x: float, speed := 150.0) -> void:
	var motion := n.get_node_or_null("Motion")
	if motion != null and motion.has_method("walk_to"):
		motion.call("walk_to", x, speed)


func end_section(name: String) -> void:
	await until(SECCION_FIN[name] - 0.5)
	ov.fade_to(1.0, 0.45)
	await wait(0.5)


# --- Guion --------------------------------------------------------------------------------------
func _run() -> void:
	music("music_forest", -6.0)
	start_narration()
	await shot_pueblo()
	await shot_caperucita()
	await shot_ranger_historia()
	await shot_puzzles()
	await shot_abuela()
	await shot_personajes()
	await shot_lobo()
	await shot_batallas()
	await shot_cuento2()
	await shot_encuentro()
	await shot_cierre()
	await wait(0.5)
	get_tree().quit()


## 1. EL PUEBLO: Elliot camina; Jhon llega corriendo, luego Thomas; Ethan los espera a la salida.
func shot_pueblo() -> void:
	clear_world()
	story_bg(TEX_VILLAGE, Vector2(2473.7, -31.2), Vector2(3.71, 3.665))
	var ethan := npc(ETHAN, Vector2(2650, VILLAGE_FOOT_Y), -1.0)
	_walkers.clear()
	var el := hero(ELLIOT, Vector2(-520, VILLAGE_FOOT_Y + 14))
	hero_play(el, &"walk")
	cam.position_smoothing_enabled = false
	cam.zoom = Vector2.ONE * 1.02
	cam.position = Vector2(el.global_position.x + 160.0, 10)
	ov.fade_to(0.0, 1.0)
	await walk_along(el, 150.0, 1.5)
	ov.show_card(portrait("elliot/Elliot.png"), "ELLIOT", "Llegó a la página equivocada", true, 2.6)
	gif("elliot_risa", 2.6, Vector2(330, 300), 360)
	await walk_along(el, 150.0, 4.0)
	var jh := hero(JHON, Vector2(cam.position.x - 820.0, VILLAGE_FOOT_Y - 6))
	_walkers.append({"node": jh, "offset": 170.0, "running": false})
	ov.show_card(portrait("John/Jhon.png"), "JHON", "Un hombre de números, perdido entre cuentos", false, 2.6)
	gif("jhon_duelo", 2.6, Vector2(950, 300), 360)
	await walk_along(el, 150.0, 4.6)
	var th := hero(THOMAS, Vector2(cam.position.x - 820.0, VILLAGE_FOOT_Y + 34))
	_walkers.append({"node": th, "offset": 330.0, "running": false})
	ov.show_card(portrait("Thomas/Thomas.png"), "THOMAS", "Busca a la familia de una vieja foto", true, 2.6)
	gif("thomas_grito", 2.6, Vector2(330, 300), 360)
	await walk_along(el, 150.0, 4.4)
	# Ethan, a la salida del pueblo.
	ov.show_card(portrait("ethan/Ethan.png"), "ETHAN", "Detective. Nadie llega aquí por casualidad.", false, 2.8)
	gif("ethan_detective", 2.8, Vector2(950, 300), 360)
	await walk_along(el, 150.0, maxf(SECCION_FIN["pueblo"] - 0.7 - _narr_t, 0.5))
	ov.fade_to(1.0, 0.6)
	await walk_along(el, 150.0, 0.7)
	_walkers.clear()
	ethan.queue_free()


## 2. CAPERUCITA: recoge flores, el lobo acecha, ella se gira.
func shot_caperucita() -> void:
	var step: float = (SECCION_FIN["caperucita"] - _narr_t) / 3.0
	await gif_shot("cap_flores", step - 0.7)
	await gif_shot("lobo_acecho", step - 0.7)
	await gif_shot("cap_giro", step - 0.9)
	await end_section("caperucita")


## 3. EL RANGER: el trío camina y se detiene, el Ranger los increpa y pelea con Elliot.
func shot_ranger_historia() -> void:
	clear_world()
	story_bg(TEX_A12, Vector2(9488.7, -22.3), Vector2.ONE * 3.8389)
	var party := party_at(8300.0, 275.0)
	var el: Node2D = party[0]
	cam.position_smoothing_enabled = false
	cam.position = Vector2(8500, 0)
	cam.zoom = Vector2.ONE
	ov.fade_to(0.0, 0.4)
	gif("trio_marcha", 2.2, Vector2(980, 260), 330)
	await group_walk(el, [party[1], party[2]], 8800.0, 170.0)
	gif("trio_alto", 1.8, Vector2(300, 260), 330)
	await wait(0.6)
	# El Ranger los increpa.
	var rg := foe(RANGER, Vector2(9250, 275 + 30), 90.0)
	move_cam(cam.position, Vector2(9150, -20), 1.0, 1.25, 1.2)
	rg.call("taunt")
	gif("ranger_apunta", 2.4, Vector2(980, 300), 380)
	ov.say_quote("Ranger Wood", "¡Este bosque no perdona a los de afuera!", 2.0, -1)
	await wait(2.6)
	move_cam(cam.position, Vector2(9000, 10), 1.25, 1.0, 0.8)
	foe_play(rg, &"walk")
	var charge := create_tween().set_ignore_time_scale(true)
	charge.tween_property(rg, "global_position:x", rg.global_position.x - 250.0, 0.8)
	await wait(0.8)
	foe_play(rg, &"idle")
	await heavy_blocked(el, rg)
	await strike(el, rg, &"attack_1", 0.9)
	await strike(el, rg, &"kick", 1.1)
	var dur := hero_play(el, &"finisher")
	sfx("swing")
	await wait(dur * 0.5)
	CombatFX.hit_impact(impact_point(rg, 10), 1.8, Vector2.RIGHT)
	sfx("impact_heavy")
	ov.flash(Color.WHITE, 0.5, 0.3)
	await foe_knockdown(rg, 0.8)
	hero_play(el, &"idle")
	await end_section("ranger")


## 4. LOS PUZZLES: el cofre (Elliot se agacha, gira los carretes, lo abre) y la rueda de la cueva.
func shot_puzzles() -> void:
	var step: float = (SECCION_FIN["puzzles"] - _narr_t) / 4.0
	await gif_shot("cofre_acerca", step - 0.6, "El cofre de los cilindros")
	await gif_shot("cofre_carretes", step - 0.6)
	await gif_shot("cofre_abre", step - 0.6)
	await gif_shot("rueda", step - 0.8, "La roca de la cueva")
	await end_section("puzzles")


## 5. LA ABUELA: la casa del bosque, la abuelita que espera y una pelea en grupo.
func shot_abuela() -> void:
	clear_world()
	story_bg(TEX_HOUSE, Vector2(8680.5, -76.6), Vector2(4.5807, 4.9152))
	var abuela := npc(ABUELITA, Vector2(9300, 262), -1.0)
	var party := party_at(8700.0, 268.0)
	cam.position_smoothing_enabled = false
	cam.position = Vector2(9050, -10)
	ov.fade_to(0.0, 0.4)
	move_cam(Vector2(9200, -20), Vector2(9050, 0), 1.25, 1.0, 3.0)
	ov.say_quote("La Abuelita", "Pasen... la cena ya está lista.", 2.4, -1)
	gif("cap_festin", 3.0, Vector2(330, 300), 380)
	await wait(3.4)
	abuela.queue_free()
	# Pelea en grupo: los tres contra dos lobos.
	music("music_combat", -5.0)
	var w1 := foe(WOLFWHITE, Vector2(9250, 280), 100.0)
	var w2 := foe(WOLF3, Vector2(9450, 300), 100.0)
	var el: Node2D = party[0]
	var jh: Node2D = party[1]
	var th: Node2D = party[2]
	hero_play(jh, &"run")
	var dash := create_tween().set_ignore_time_scale(true)
	dash.tween_property(jh, "global_position:x", 9080.0, 0.6)
	await wait(0.6)
	hero_play(jh, &"idle")
	await strike(el, w1, &"attack_1", 0.9)
	await strike(jh, w1, &"kick", 1.2)
	await strike(th, w2, &"attack", 1.3)
	await foe_knockdown(w2, 0.4)
	await strike(el, w1, &"finisher", 1.8, true)
	await end_section("abuela")


## 6. LOS DEMÁS PERSONAJES: Stephy, Mara, Jenny y Caperucita.
func shot_personajes() -> void:
	var list := [
		["stephy", "Stephy/Stephy.png", "STEPHY", "No quiere ser vista"],
		["mara", "Mara/Mara.png", "MARA", "Guarda las versiones que nadie quiere leer"],
		["jenny", "Jenny/Jenny.png", "JENNY", "Todavía no conoce su cuento"],
		["cap_giro", "Caperucita/Caperucita.png", "CAPERUCITA", "Conoce su cuento de memoria"],
	]
	var step: float = (SECCION_FIN["personajes"] - _narr_t) / float(list.size())
	for i in list.size():
		var item: Array = list[i]
		clear_world()
		var dark := ColorRect.new()
		dark.color = Color(0.06, 0.04, 0.035)
		dark.size = Vector2(5000, 3000)
		dark.position = Vector2(-2500, -1500)
		world.add_child(dark)
		ov.fade_to(0.0, 0.3)
		var right: bool = i % 2 == 0
		ov.show_card(portrait(item[1]), item[2], item[3], right, step - 1.0)
		gif(item[0], step - 1.0, Vector2(380 if right else 900, 340), 520)
		await wait(step - 0.4)
		ov.fade_to(1.0, 0.3)
		await wait(0.35)
	await end_section("personajes")


## 7. EL LOBO FINAL: su increpación (GIF) y la pelea en su claro.
func shot_lobo() -> void:
	music("music_boss", -4.0)
	await gif_shot("lobo_rugido", 2.4)
	clear_world()
	story_bg(TEX_C3, Vector2(25, -47), Vector2(6.018, 3.4372), false)
	var lobo := foe(LOBO, Vector2(2350, 340), 150.0)
	var party := party_at(2000.0, 330.0)
	var el: Node2D = party[0]
	var jh: Node2D = party[1]
	cam.position_smoothing_enabled = false
	ov.fade_to(0.0, 0.4)
	move_cam(Vector2(2300, 0), Vector2(2200, 10), 1.2, 1.0, 2.0)
	lobo.call("taunt")
	gif("lobo_risa", 2.2, Vector2(330, 280), 340)
	ov.say_quote("El Lobo", "Siempre llego primero... y siempre encuentro la mesa puesta.", 2.4, -1)
	await wait(2.6)
	ov.flash(Color(1, 0.25, 0.15), 0.6, 0.4)
	foe_play(lobo, &"attack")
	await wait(1.0)
	foe_play(lobo, &"idle")
	await strike(jh, lobo, &"attack", 1.0)
	await strike(el, lobo, &"attack_1", 1.2)
	await heavy_blocked(el, lobo)
	var dur := hero_play(el, &"finisher")
	sfx("swing")
	await wait(dur * 0.5)
	CombatFX.hit_impact(impact_point(lobo, 10), 2.0, Vector2.RIGHT)
	sfx("impact_heavy")
	sfx("finisher")
	ov.flash(Color.WHITE, 0.85, 0.45)
	foe_play(lobo, &"hurt")
	move_cam(cam.position, cam.position + Vector2(80, -10), 1.0, 1.3, 1.0, Tween.EASE_OUT)
	await end_section("lobo")


## 8. MÁS BATALLAS: Thomas solo, y los tres en guardia contra el gnomo y los lobos del camino.
func shot_batallas() -> void:
	music("music_combat", -5.0)
	clear_world()
	story_bg(TEX_A13, Vector2(16226, -155), Vector2(3.33385, 4.2753))
	var th := hero(THOMAS, Vector2(15900, 300))
	var gn := foe(GNOMO, Vector2(16120, 300), 90.0)
	cam.position_smoothing_enabled = false
	cam.position = Vector2(16010, 0)
	ov.fade_to(0.0, 0.3)
	ov.show_plate("THOMAS", "Golpea primero", false, 1.8)
	await strike(th, gn, &"attack", 1.2)
	await strike(th, gn, &"kick", 1.3, true)
	ov.fade_to(1.0, 0.25)
	await wait(0.3)
	clear_world()
	story_bg(TEX_A12, Vector2(9488.7, -22.3), Vector2.ONE * 3.8389)
	var party := party_at(10300.0, 275.0)
	var w1 := foe(WOLF1, Vector2(10520, 290), 100.0)
	var w2 := foe(WOLF2, Vector2(10700, 270), 100.0)
	cam.position = Vector2(10400, 0)
	ov.fade_to(0.0, 0.3)
	gif("trio_guardia", 2.0, Vector2(960, 250), 300)
	await strike(party[1], w1, &"kick", 1.1)
	await strike(party[0], w2, &"attack_2", 1.0)
	await strike(party[2], w1, &"attack", 1.4, true)
	await strike(party[0], w2, &"finisher", 1.8, true)
	await end_section("batallas")


## 9. ADELANTO DEL CUENTO II: Hansel y Gretel.
func shot_cuento2() -> void:
	music("music_forest", -6.0)
	clear_world()
	story_bg(TEX_LENADOR, Vector2(0, -400), Vector2.ONE * 1.92, false, true)
	var hansel := npc(HANSEL, Vector2(1500, 262), 1.0)
	var gretel := npc(GRETEL, Vector2(2100, 258), -1.0)
	cam.position_smoothing_enabled = false
	cam.position = Vector2(1800, -20)
	cam.zoom = Vector2.ONE * 1.1
	ov.fade_to(0.0, 0.5)
	ov.show_caption("Próximamente · Cuento II: Hansel y Gretel", 5.0)
	npc_walk(hansel, 1740.0, 220.0)
	npc_walk(gretel, 1860.0, 220.0)
	await wait(2.4)
	gif("hyg_padres", 3.6, Vector2(640, 260), 360)
	await end_section("cuento2")


## 10. EL ENCUENTRO: de ambos costados llegan todos y se juntan al centro.
func shot_encuentro() -> void:
	clear_world()
	story_bg(TEX_VILLAGE, Vector2(2473.7, -31.2), Vector2(3.71, 3.665))
	var center := 1500.0
	var el := hero(ELLIOT, Vector2(center - 900, 289))
	var jh := hero(JHON, Vector2(center - 1060, 270))
	var th := hero(THOMAS, Vector2(center - 1220, 305))
	var right := [
		npc(ETHAN, Vector2(center + 900, 280), -1.0),
		npc(STEPHY, Vector2(center + 1050, 300), -1.0),
		npc(MARA, Vector2(center + 1200, 262), -1.0),
		npc(CAPERUCITA, Vector2(center + 1340, 290), -1.0),
	]
	cam.position_smoothing_enabled = false
	cam.position = Vector2(center, -10)
	cam.zoom = Vector2.ONE * 0.78
	ov.fade_to(0.0, 0.5)
	var dur := 4.2
	for pair in [[el, center - 130], [jh, center - 290], [th, center - 450]]:
		hero_play(pair[0], &"walk")
		create_tween().set_ignore_time_scale(true).tween_property(pair[0], "global_position:x", pair[1], dur)
	var goals := [center + 130, center + 270, center + 410, center + 550]
	for i in right.size():
		npc_walk(right[i], goals[i], (absf(right[i].global_position.x - goals[i])) / dur)
	move_cam(cam.position, Vector2(center, 0), 0.78, 0.95, dur)
	await wait(dur)
	for h in [el, jh, th]:
		hero_play(h, &"idle")
	await wait(1.0)
	gif("trio_lee", 3.2, Vector2(640, 250), 380)
	await end_section("encuentro")


## 11. CIERRE: el libro pasa de mano en mano, se cierra... y PALIMPSESTOS.
func shot_cierre() -> void:
	clear_world()
	ov.parchment.visible = true
	for l in ov.title_lines:
		l.modulate.a = 0.0
	ov.logo.modulate.a = 0.0
	ov.fade_to(0.0, 0.5)
	sfx("page_turn", -3.0)
	gif("libro_cierre", 4.6, Vector2(640, 330), 560)
	await wait(5.2)
	sfx("page_turn")
	ov.logo.scale = Vector2.ONE * 0.92
	var t := create_tween().set_ignore_time_scale(true).set_parallel(true)
	t.tween_property(ov.logo, "modulate:a", 1.0, 1.2)
	t.tween_property(ov.logo, "scale", Vector2.ONE * 1.05, 5.0)
	await until(SECCION_FIN["cierre"])
	_narr_on = false
	await wait(1.0)
	ov.fade_to(1.0, 1.4)
	if _music:
		create_tween().set_ignore_time_scale(true).tween_property(_music, "volume_db", -60.0, 1.4)
	await wait(1.6)
