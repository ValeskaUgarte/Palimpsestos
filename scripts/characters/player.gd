extends CharacterBody2D

@export var speed: float = 160.0
@export var movement_acceleration: float = 1800.0
@export var movement_braking: float = 2400.0
var _locomotion: Vector2 = Vector2.ZERO
var _dead: bool = false
@export var punch_damage: int = 10
@export var kick_damage: int = 20          # la patada pega más fuerte
@export var combo_window: float = 0.6      # segundos que hay para encadenar el siguiente golpe
@export var combo_damage_bonus: int = 8    # daño extra en el 3er golpe del combo (el "finisher")
@export var jump_impulse: float = 800.0  # apex = v^2/(2g) = ~213 px (botón mantenido); vuelo = 2v/g = ~1.07 s
@export var jump_gravity: float = 1500.0
@export var jump_art_scale: float = 1.0
@export var jump_art_baseline: float = 0.0
## Velocidad de caída (px/s) a la que el salto llega al último fotograma de su clip. Igual que en el demo lateral (fall_speed_limit).
const JUMP_FALL_FRAME_SPEED: float = 900.0

# Modo compañero (ej: Jhon peleando junto a Elliot, según el guion)
# Activa esto en el Inspector de la instancia (NO en la escena base) para que
# este personaje deje de leer el teclado y en vez de eso siga a otro personaje
# y ataque solo a los enemigos cercanos. Así reutilizamos el mismo player.gd
# para un aliado controlado por IA sin duplicar todo el sistema de combate.
@export var is_companion: bool = false
@export var follow_target_path: NodePath      # normalmente el nodo "Elliot" del nivel
@export var companion_follow_offset: Vector2 = Vector2(-160, 30)
@export var companion_attack_range: float = 70.0
## --- Puesto de pelea del aliado (para que no se meta encima del enemigo y se vea la pelea) ---
## Distancia mínima (px) entre el aliado y el enemigo al pelear. Con enemigos grandes (size_multiplier, el Lobo)
## crece sola según el ancho de su cuerpo, sin pasar del alcance del golpe.
@export var companion_min_engage_distance: float = 120.0
## Espacio (px) que deja entre el borde del cuerpo del enemigo y él al pelear.
@export var companion_engage_gap: float = 70.0
## Desplazamiento vertical (px) de su puesto respecto a la línea del enemigo: un aliado un poco delante y el otro un poco
## detrás, para que no se tapen entre ellos.
@export var companion_engage_y_offset: float = 22.0
## true = el primer aliado pelea del lado CONTRARIO al de Elliot (lo rodean) y el segundo del lado de Elliot.
## false = cada uno pelea del lado en que ya está.
@export var companion_flank: bool = true
## Hasta qué distancia (en px) el compañero "ve" a un enemigo. Más lejos que esto no avanza solo.
@export var companion_detect_range: float = 520.0
## Si el personaje que juegas se aleja más que esto, el compañero se acerca aunque estés quieto.
@export var companion_leash: float = 700.0
## Separación extra (px) entre un compañero y el siguiente, para que no se amontonen.
@export var companion_spacing: float = 90.0
## Distancia mínima (px) al personaje que juegas: más cerca que esto se aparta aunque estés quieto.
@export var companion_min_distance: float = 110.0
## Distancia máxima cómoda (px): más lejos que esto se apura (camina más rápido) para alcanzarte.
@export var companion_max_distance: float = 420.0
## Qué tan rápido va cuando se apura (multiplica su velocidad).
@export var companion_hurry_multiplier: float = 1.35
## Si no está vacío, este compañero se queda quieto (mirando al jugador) hasta que exista esa bandera de GameSession.
## Sirve para encuentros de la historia: Thomas espera junto a la foto hasta que termina la conversación.
@export var companion_wait_for_flag: String = ""
## Distancia (px) antes de un obstáculo a la que el compañero salta.
@export var companion_jump_gap: float = 60.0
## --- Peleas contra JEFES (la Vieja, el Lobo, el Rey, la Reina...) y enemigos grandes ---
## true = los aliados se TURNAN: uno pelea junto a ti mientras el otro espera un poco más atrás, listo, y cambian cada
## companion_boss_turn_time segundos. Así cada uno pelea su parte y el jefe no queda tapado por tres cuerpos a la vez.
@export var companion_boss_turns: bool = false
@export var companion_boss_turn_time: float = 4.0
## Distancia extra (px) a la que espera su turno el aliado que no está peleando.
@export var companion_boss_wait_gap: float = 140.0
## Contra un jefe, el aliado se pone esta cantidad de px DETRÁS de la línea del jefe (más arriba en pantalla): se dibuja
## detrás de él y no tapa sus movimientos.
@export var companion_boss_lane_back: float = 0.0

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var hitbox: Area2D = $Hitbox
@onready var hitbox_shape: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var health: Node = $HealthComponent
@onready var hurtbox: Area2D = $Hurtbox

## Control aéreo del salto (1 = igual que en el suelo). Igual que el modo demo, el personaje responde más lento en el aire.
@export_range(0.2, 1.0, 0.05) var story_air_control: float = 0.75
## Tiempo (s) que se recuerda un salto pulsado un instante antes de poder ejecutarlo (durante un golpe o al caer).
@export var jump_buffer_time: float = 0.12
## Al soltar el botón en la subida, la velocidad vertical se multiplica por esto (salto corto / salto largo).
@export_range(0.1, 1.0, 0.05) var jump_cut_factor: float = 0.5
## --- Acciones de combate extra ---
## Correr: Shift (teclado) o L3 (mando). Multiplica la velocidad al caminar.
@export var run_speed_multiplier: float = 2.2
## Bloquear: L (teclado) o gatillo derecho RT (mando), mantenido. Fracción del daño que pasa al bloquear un golpe de frente.
@export_range(0.0, 1.0, 0.05) var block_damage_factor: float = 0.25
## Un golpe que quita al menos esto (o un golpe "fuerte" de un enemigo) derriba al personaje: cae al suelo y se levanta.
@export var knockdown_damage: int = 90
## Segundos que se queda en el suelo antes de levantarse.
@export var knockdown_hold: float = 0.65
## true = al caer por un golpe fuerte usa el tramo de la animación "death" (se veía como morir y algunos quedaban en el aire).
## false = recibe el golpe con la animación "hurt", sale despedido por el suelo y se reincorpora.
@export var knockdown_uses_death: bool = false
## --- Espacio entre cuerpos (ver CombatSpacing): el personaje no se mete dentro del enemigo ni lo tapa ---
## Espacio (px) que queda entre su dibujo y el del enemigo cuando están juntos.
@export var combat_spacing_gap: float = 14.0
## Cuánto sobresale su dibujo por delante / detrás de los pies (px). 0 = se mide solo del dibujo en reposo.
@export var body_front_override: float = 0.0
@export var body_back_override: float = 0.0
## --- GOLPE PODEROSO: se carga al pegar. Con la barra llena NO sale solo: lo activa el jugador ---
## Activarlo: tecla U, R3 del mando, Golpe + Patada a la vez, o tocar la barra de poder en el celular.
## La barra se ve arriba a la izquierda, bajo las de vida, energía y miedo (scripts/ui/hud.gd).
## Carga que suma cada golpe que conecta (el remate suma más).
@export var power_charge_per_hit: float = 12.0
@export var power_charge_finisher: float = 20.0
@export var power_charge_max: float = 100.0
## El golpe poderoso hace este múltiplo del daño del remate.
@export var power_damage_multiplier: float = 2.0
## Tiempo (s) entre Golpe y Patada para que cuenten como "a la vez" y activen el poder.
@export var power_combo_window: float = 0.25
## --- Giro rápido para seguir al enemigo ---
## Si no pulsas ninguna dirección al golpear y el enemigo quedó a tu espalda, Elliot se gira solo hacia él (distancia máx., px).
@export var aim_assist_range: float = 520.0
## Desde qué punto de la animación de un golpe (0 a 1) se puede cancelar la recuperación para girar o encadenar.
@export_range(0.3, 1.0, 0.05) var recovery_cancel_at: float = 0.7
## --- Empuje al recibir golpes (px/s; distancia = velocidad² / (2 × fricción)) ---
## Golpe normal: sin empuje. Golpe fuerte (derribo): sale despedido lejos.
@export var hit_push_light: float = 0.0
@export var hit_push_heavy: float = 420.0
@export var knockback_friction: float = 1300.0
## true = el jugador no controla al personaje (escenas: un enemigo grita, beber la poción...). Lo pone el juego.
var input_locked: bool = false
var is_blocking: bool = false
var _run_latched: bool = false
## CAMBIO: true mientras el personaje corre de verdad (Shift, o L3 del mando enganchado). Lo lee PlayerStatus
## (scripts/systems/player_status.gd) para subir el cansancio al correr.
var is_running: bool = false
const LOCOMOTION_CLIPS: Array[StringName] = [&"walk", &"run"]
## Compañero: true mientras se apura para alcanzar al personaje que juegas (se apaga recién al acercarse bien,
## así no alterna caminar/correr cuadro a cuadro justo en el límite de distancia).
var _companion_catching_up: bool = false
var _knockdown_start: int = 0   # cuadro de "death" desde el que empieza la caída (solo el tramo final)
var _knockdown_phase: int = 0  # 0 de pie · 1 cayendo · 2 en el suelo · 3 levantándose
var _knockdown_timer: float = 0.0
var _knockdown_frame: int = 0
var _heavy_incoming: bool = false
var _drink_time: float = 0.0
signal drink_finished
var _jump_buffer: float = 0.0
var _jump_cut_done: bool = false
var _jump_cut_armed: bool = false  # true solo cuando el salto lo inició el jugador con el botón (no por código ni IA)
var is_attacking: bool = false
var power_charge: float = 0.0
var active_hit_powerful: bool = false
var _power_requested: bool = false   # el jugador pidió el poder: el próximo golpe es el golpe poderoso
var _attack_pressed_at: int = -100000
var _kick_pressed_at: int = -100000
signal power_changed(charge: float, maximum: float)
var _body_front: float = 0.0
var _body_back: float = 0.0
var _body_measured: bool = false
var _push_fx_clock: float = 0.0
var facing: Vector2 = Vector2.RIGHT
var knockback: Vector2 = Vector2.ZERO
var _companion_attack_cooldown: float = 0.0
var _follow_side: float = -1.0  # lado en que se coloca detrás del líder (se actualiza cuando el líder camina)
var _leader_last_pos: Vector2 = Vector2.INF  # posición del líder en el cuadro anterior (para saber si camina)
var _leader_speed: float = 0.0               # velocidad REAL del líder (px/s), medida por su cambio de posición
var _ai_target_id: int = 0                   # enemigo que está atacando ahora
var _ai_target_hp: int = -1                  # su vida en el último golpe (para saber si el golpe sirvió)
var _ai_idle_swings: int = 0                 # golpes seguidos que no le quitaron vida
var _ai_ignore: Dictionary = {}              # enemigos que ignora un rato (id -> ms): no los alcanza
var _ai_watch: Node2D = null                 # enemigo dormido cercano (esperando su diálogo): se le mira, no se le ataca
var _engage_target_id: int = 0               # enemigo para el que se eligió el lado de pelea
var _engage_side: float = 0.0                # lado del enemigo donde pelea (-1 izquierda, 1 derecha)
var _engage_wait: float = 0.0                # segundos intentando llegar a su lado sin conseguirlo (si se traba, cambia de lado)
var _hurt_presentation_time: float = 0.0
var _damage_flash_id: int = 0
var jump_height: float = 0.0
var _render_pass: bool = false   # true solo dentro de _process: ahí la altura del salto se suaviza entre ticks de física
## Alto (en pantalla) de la figura de pie, solo para SpriteFrames sin character_height.
## El tamaño y los pies se editan en el recurso de animaciones (CharacterFrames: sprite_scale, animation_scale y
## animation_feet), no aquí ni en el código: el juego aplica esos números tal cual, iguales en todos los cuadros.
@export var standing_height: float = 310.0
## Animaciones en las que los pies se apoyan como en su primer cuadro (en vez de medirlos en cada cuadro).
## Útil cuando una hoja tiene cuadros mal medidos y el personaje parece hundirse o flotar (ej. la patada de Jhon).
@export var fixed_feet_clips: Array[StringName] = []
var _interaction_time: float = 0.0
var _swing_presented: bool = false
var _await_action_release: bool = false
var is_jumping: bool = false
var _hit_targets: Array[Area2D] = []
var _hit_actor_ids: Dictionary = {}
var _contact_active: bool = false
var _attack_progress: float = 0.0
var _attack_clip: StringName = &""
var _attack_duration: float = 0.5
var _fallback_elapsed: float = 0.0
const COMPANION_KICK_MAX_TIME: float = 0.5
## Golpes del personaje que controlas con clips de más de PLAYER_ATTACK_LONG s se aceleran hasta durar PLAYER_ATTACK_MAX_TIME.
## (Solo afecta a la patada de Jhon, de 2,5 s; los golpes de Elliot y Thomas quedan igual.)
const PLAYER_ATTACK_LONG: float = 1.5
const PLAYER_ATTACK_MAX_TIME: float = 0.9
var _fallback_attack: bool = false
var _damage_recoil: float = 0.0
var attack_phase: StringName = &"recovery"
const ATTACK_PROFILE = preload("res://scripts/characters/attack_profile.gd")
@export var attack_1_profile: Resource = preload("res://resources/combat/attack_1.tres")
@export var attack_2_profile: Resource = preload("res://resources/combat/attack_2.tres")
@export var finisher_profile: Resource = preload("res://resources/combat/finisher.tres")
@export var kick_profile: Resource = preload("res://resources/combat/kick.tres")
var _attack_profile: Resource
var _jump_velocity: float = 0.0
var _jump_elapsed: float = 0.0
var _visual_ground_position: Vector2
var _hurtbox_ground_position: Vector2
var _visual_ground_scale: Vector2
var _jump_anchor_y: float = 0.0

# --- Sistema de combo ---
# combo_step cuenta acciones encadenadas (1, 2, 3); se conserva el comportamiento incluso al fallar.
# Si combo_step llega a 3, el golpe se marca como "finisher" (bonus de daño) y se reinicia.
var combo_step: int = 0
var combo_timer: float = 0.0
var buffered_action: String = ""   # "attack" o "kick" que el jugador pulsó DURANTE la animación actual
var active_hit_finisher: bool = false
var active_hit_action: StringName = &"attack"
var active_hit_damage: int = 0     # daño del golpe que está activo ahora mismo en el hitbox


func _ready() -> void:
	_visual_ground_position = anim.position
	_visual_ground_scale = anim.scale
	_hurtbox_ground_position = hurtbox.position
	if is_companion:
		add_to_group("companion")
		add_to_group("party_actor")
	else:
		add_to_group("player")
		$Camera2D.make_current()  # solo el personaje que controla el jugador debe tomar la cámara
	health.died.connect(_on_died)
	hitbox_shape.disabled = true  # el hitbox arranca APAGADO
	hitbox.area_entered.connect(_on_hitbox_area_entered)
	hurtbox.add_to_group("player_hurtbox")
	anim.animation_finished.connect(_on_animation_finished)
	anim.frame_changed.connect(_on_attack_pose)
	anim.frame_changed.connect(_fit_pose)
	if anim.sprite_frames.get_meta("aligned_companion", false):
		_play_ground_animation("idle")
	# Diferido: espera a que el nivel termine de dimensionar y colocar a los actores.
	call_deferred("_measure_combat_body")

# Mide cuánto sobresale el dibujo en reposo por delante y por detrás de los pies (para no taparse con los enemigos).
func _measure_combat_body() -> void:
	if not is_inside_tree() or anim == null:
		return
	var front: float = body_front_override
	var back: float = body_back_override
	if front <= 0.0 or back <= 0.0:
		var measured: Vector2 = CombatSpacing.measure_body(self, anim, Callable(self, "_fit_pose"), facing.x)
		if measured != Vector2.ZERO:
			front = front if front > 0.0 else measured.x
			back = back if back > 0.0 else measured.y
	_body_front = front if front > 0.0 else CombatSpacing.DEFAULT_EXTENT
	_body_back = back if back > 0.0 else CombatSpacing.DEFAULT_EXTENT
	_body_measured = true

## Cuánto sobresale su dibujo hacia el lado donde está `world_x`.
func combat_extent_toward(world_x: float) -> float:
	if not _body_measured:
		return CombatSpacing.DEFAULT_EXTENT
	var toward: float = signf(world_x - ground_position().x)
	if toward == 0.0 or toward == signf(facing.x):
		return _body_front
	return _body_back

# Mueve respetando el espacio entre cuerpos: no atraviesa a los enemigos y se separa si empezó solapado.
func _spacing_slide() -> void:
	velocity.x = CombatSpacing.adjust_velocity_x(self, velocity.x, get_physics_process_delta_time())
	move_and_slide()


## Animación de escena (despertar, mirar alrededor...): mientras dura, el personaje no se mueve y nada la cambia.
var _cutscene_clip: StringName = &""


## Reproduce una animación de escena desde su primer cuadro (tamaño y pies del Inspector, como todas). false si no existe.
func play_cutscene_animation(clip: StringName) -> bool:
	if anim == null or not SpriteFit.has_clip(anim.sprite_frames, clip):
		return false
	_cutscene_clip = clip
	_locomotion = Vector2.ZERO
	velocity = Vector2.ZERO
	anim.speed_scale = 1.0
	anim.play(clip)
	anim.set_frame_and_progress(0, 0.0)
	_fit_pose()
	return true


## Termina la animación de escena y vuelve al reposo.
func end_cutscene_animation() -> void:
	_cutscene_clip = &""
	_play_ground_animation("idle")


func is_in_cutscene_animation() -> bool:
	return _cutscene_clip != &""


func _physics_process(delta: float) -> void:
	if _dead:return
	if _cutscene_clip != &"":
		velocity = Vector2.ZERO
		_locomotion = Vector2.ZERO
		return
	is_running = false  # CAMBIO: se recalcula más abajo, solo mientras corre de verdad
	_damage_recoil = move_toward(_damage_recoil, 0.0, delta * 0.8)
	anim.rotation = _damage_recoil
	if _await_action_release and not (Input.is_action_pressed("jump") or Input.is_action_pressed("attack") or Input.is_action_pressed("kick")):
		_await_action_release=false
	# Poder: se lee una vez por cuadro (anota cuándo se pulsaron Golpe y Patada para detectar "a la vez").
	var power_now: bool = not is_companion and not input_locked and _power_pressed() and power_ready() and not _await_action_release
	# Salto con buffer: el botón pulsado un instante antes (en pleno golpe o aturdimiento) no se pierde.
	if not is_companion and Input.is_action_just_pressed("jump") and not _await_action_release:
		_jump_buffer = jump_buffer_time
	else:
		_jump_buffer = maxf(0.0, _jump_buffer - delta)
	_update_jump(delta)
	_update_push_fx(delta)
	if _knockdown_phase > 0:
		_update_knockdown(delta)
		return
	if _drink_time > 0.0:
		_update_drink(delta)
		return
	if _interaction_time>0 and not is_jumping and not is_attacking:
		_interaction_time=maxf(0,_interaction_time-delta)
		if not Input.is_action_just_pressed("attack") and not Input.is_action_just_pressed("kick"):
			velocity=knockback
			_move_on_path()
			knockback=knockback.move_toward(Vector2.ZERO,knockback_friction*delta)
			return
		_interaction_time=0
	if _hurt_presentation_time > 0.0:
		_hurt_presentation_time = maxf(0.0, _hurt_presentation_time - delta)
		velocity = knockback
		_move_on_path()
		knockback = knockback.move_toward(Vector2.ZERO, knockback_friction * delta)
		if _hurt_presentation_time == 0.0 and not _hurt_clip_playing():
			_play_ground_animation("idle")
		return
	# Ventana de combo: si se acaba el tiempo sin encadenar, se reinicia el contador.
	if combo_timer > 0.0 and not is_attacking:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_step = 0

	if is_attacking:
		if _fallback_attack:
			_fallback_elapsed += delta
			_attack_progress = minf(_fallback_elapsed / _attack_duration, 1.0)
		else:
			_attack_progress = _attack_profile.clip_progress(anim)
		_refresh_attack_contact()
		if _attack_turn_and_cancel():
			return
		var advance: float = 0.0
		if not is_companion and _attack_progress >= 0.15 and _attack_progress < _attack_profile.contact_end:
			advance = _attack_profile.advance_pixels / maxf(_attack_duration * (_attack_profile.contact_end - 0.15), 0.01)
		velocity = knockback + Vector2(facing.x * advance, 0)
		_move_on_path()
		if _contact_active:
			for area in hitbox.get_overlapping_areas():
				_on_hitbox_area_entered(area)
		if _fallback_attack and _attack_progress >= 1.0:
			_end_attack()
			return
		knockback = knockback.move_toward(Vector2.ZERO, knockback_friction * delta)
		# NOTA IMPORTANTE: antes acá se hacía "return" sin leer más inputs.
		# Eso era lo que impedía los combos: cualquier tecla pulsada mientras
		# Elliot seguía en animación de golpe se perdía. Ahora la guardamos
		# en "buffered_action" y se dispara automáticamente en _end_attack().
		if not is_companion:
			if power_now:
				buffered_action = "power"
			elif Input.is_action_just_pressed("attack") and not _await_action_release:
				buffered_action = "attack"
			elif Input.is_action_just_pressed("kick") and not _await_action_release:
				buffered_action = "kick"
		return

	if is_companion:
		_companion_ai_step(delta)
		return
	if input_locked:
		# Escena en curso: el personaje se queda quieto (sin caminar, saltar ni golpear).
		_jump_buffer = 0.0
		buffered_action = ""
		is_blocking = false
		_locomotion = _locomotion.move_toward(Vector2.ZERO, movement_braking * delta)
		velocity = _locomotion + knockback
		_move_on_path()
		knockback = knockback.move_toward(Vector2.ZERO, knockback_friction * delta)
		if not is_jumping:
			_play_ground_animation("walk" if _locomotion.length() > 8.0 else "idle")
		return
	# Bloqueo: mientras se mantiene, el personaje se cubre (no camina) y los golpes de frente quitan mucho menos.
	if Input.is_action_pressed("block") and not is_jumping and not _await_action_release:
		if not is_blocking:
			is_blocking = true
			_locomotion = Vector2.ZERO
			_play_ground_animation("block")
		velocity = knockback
		_move_on_path()
		knockback = knockback.move_toward(Vector2.ZERO, knockback_friction * delta)
		var turn: float = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
		if absf(turn) > 0.5:
			facing = Vector2.LEFT if turn < 0.0 else Vector2.RIGHT
			anim.flip_h = facing.x < 0
		return
	elif is_blocking:
		is_blocking = false
		_play_ground_animation("idle")
	# Con is_jumping el buffer se conserva: al aterrizar el salto pulsado en el aire se ejecuta.
	if _jump_buffer > 0.0 and not _await_action_release and not is_jumping:
		_jump_buffer = 0.0
		# El corte de altura solo aplica si el botón sigue pulsado (un salto con el botón ya suelto sale completo).
		_jump_cut_armed = Input.is_action_pressed("jump")
		_begin_jump()
		_jump_cut_armed = false

	var input_vector := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		0.0  # movimiento en línea recta: solo adelante/atrás (sin subir ni bajar)
	).limit_length(1.0)

	var response: float = movement_braking if input_vector == Vector2.ZERO else movement_acceleration
	if _locomotion.dot(input_vector) < 0.0:
		response = movement_braking
	# El control aéreo se aplica al final: también al invertir la dirección en el aire.
	if is_jumping:
		response *= story_air_control
	# Correr: Shift o L3. Con el mando basta pulsar L3 una vez: sigue corriendo hasta que se detiene.
	if Input.is_action_just_pressed("run"):
		_run_latched = true
	if input_vector == Vector2.ZERO:
		_run_latched = false
	var running: bool = input_vector != Vector2.ZERO and (Input.is_action_pressed("run") or _run_latched)
	is_running = running  # CAMBIO: avisa a PlayerStatus para que correr suba el cansancio
	var top_speed: float = speed * PlayerStatus.speed_multiplier(self) * (run_speed_multiplier if running else 1.0)
	_locomotion = _locomotion.move_toward(input_vector * top_speed, response * (1.3 if running else 1.0) * delta)
	velocity = _locomotion + knockback
	_move_on_path()
	knockback = knockback.move_toward(Vector2.ZERO, knockback_friction * delta)

	# El giro es inmediato al pulsar la dirección (antes esperaba a que el personaje ya estuviera en marcha).
	if absf(input_vector.x) > 0.1 and not is_jumping:
		facing = Vector2.LEFT if input_vector.x < 0 else Vector2.RIGHT
		anim.flip_h = facing.x < 0
	if _locomotion.length() > 8.0:
		if absf(input_vector.x)>0.1:
			facing = Vector2.LEFT if input_vector.x<0 else Vector2.RIGHT
		if not is_jumping:
			_play_ground_animation("run" if running else "walk")
		if absf(facing.x) > 0.1:
			anim.flip_h = facing.x < 0
	else:
		# Quieto: si todavía se está viendo el golpe recibido, se deja terminar.
		if not is_jumping and not _hurt_clip_playing():
			_play_ground_animation("idle")
	if is_jumping:
		return

	if power_now:
		_do_power()
	elif Input.is_action_just_pressed("attack") and not _await_action_release:
		_do_hit("attack")
	elif Input.is_action_just_pressed("kick") and not _await_action_release:
		_do_hit("kick")


## true mientras se está viendo la animación "hurt" (golpe recibido) y todavía no termina.
func _hurt_clip_playing() -> bool:
	return is_instance_valid(anim) and anim.animation == &"hurt" and anim.is_playing() and not _dead


func _play_ground_animation(animation: StringName) -> void:
	# Ranura todavía sin sprites (0 frames): se usa la de respaldo (run -> walk -> idle, hurt -> idle...).
	# Así puedes ir agregando animaciones nuevas en el editor sin que el personaje desaparezca.
	var requested: StringName = animation
	animation = SpriteFit.resolve_clip(anim.sprite_frames, animation)
	if animation == &"":
		return
	if animation == &"interact" and anim.sprite_frames.has_meta("interact_art_scale"):
		anim.scale=_visual_ground_scale*float(anim.sprite_frames.get_meta("interact_art_scale"))
		anim.position=_visual_ground_position
		anim.position.y=$CollisionShape2D.position.y+12-float(anim.sprite_frames.get_meta("interact_art_baseline"))*anim.scale.y
	elif anim.sprite_frames.get_meta("aligned_companion", false):
		var ratio: float = anim.sprite_frames.get_meta(String(animation) + "_art_scale", 1.0)
		anim.scale = _visual_ground_scale * ratio
		anim.position = _visual_ground_position
		anim.position.y = $CollisionShape2D.position.y + 12.0 - 200.0 * anim.scale.y
	elif animation == &"walk" and anim.sprite_frames.has_meta("walk_art_scale"):
		var ratio: float = anim.sprite_frames.get_meta("walk_art_scale", 1.0)
		var baseline: float = anim.sprite_frames.get_meta("walk_art_baseline", 158.0)
		anim.scale = _visual_ground_scale * ratio
		anim.position = _visual_ground_position
		anim.position.y = $CollisionShape2D.position.y + 12.0 - baseline * anim.scale.y
	else:
		anim.scale = _visual_ground_scale
		anim.position = _visual_ground_position
	# Velocidad de la animación: la que pusiste en el panel SpriteFrames (FPS), sin cambios por código.
	anim.speed_scale = 1.0
	if requested == &"run" and animation == &"walk":
		# Solo si el personaje NO tiene hoja de correr: la caminata se reproduce más rápido para que se note.
		anim.speed_scale = 1.7
	# La reacción al golpe ("hurt") se ve a los FPS del editor, entera: antes se aceleraba hasta 4 veces y no se alcanzaba
	# a ver. El aturdimiento sigue siendo corto; el resto de la animación se termina de ver si el jugador no se mueve.
	# Al pasar de caminar a correr (o al revés) se conserva el punto del paso en que iba: si se reinicia en el
	# cuadro 0 en cada cambio, el personaje (sobre todo el compañero que se apura) se ve cortado y a saltos.
	var step_phase: float = -1.0
	if anim.animation != animation and anim.animation in LOCOMOTION_CLIPS and animation in LOCOMOTION_CLIPS:
		var previous_count: int = anim.sprite_frames.get_frame_count(anim.animation)
		if previous_count > 0:
			step_phase = (float(anim.frame) + anim.frame_progress) / float(previous_count)
	anim.play(animation)
	if step_phase >= 0.0:
		var count: int = anim.sprite_frames.get_frame_count(animation)
		if count > 0:
			anim.frame = int(step_phase * count) % count
	# Caminar y correr nunca quedan detenidos en un cuadro (p. ej. tras un salto o una caída, que pausan el sprite).
	# Que la animación se repita o no se decide en el panel SpriteFrames (botón de bucle), no aquí.
	if animation in LOCOMOTION_CLIPS and not anim.is_playing():
		anim.play(animation)
	_apply_companion_pose()
	_fit_pose()


func _apply_companion_pose() -> void:
	if not anim.sprite_frames.get_meta("aligned_companion", false):
		return
	var texture: Texture2D = anim.sprite_frames.get_frame_texture(anim.animation, anim.frame)
	if texture != null and texture.has_meta("pose_art_scale"):
		anim.scale = _visual_ground_scale * float(texture.get_meta("pose_art_scale"))
	else:
		anim.scale = _visual_ground_scale * float(anim.sprite_frames.get_meta(String(anim.animation) + "_art_scale", 1.0))
	anim.position.y = $CollisionShape2D.position.y + 12.0 - 200.0 * anim.scale.y
	if texture != null and texture.has_meta("clip_right_below") and anim.material == null:
		var mask := ShaderMaterial.new()
		mask.shader = load("res://assets/shaders/companion_atlas_mask.gdshader")
		anim.material = mask
	if anim.material is ShaderMaterial:
		anim.material.set_shader_parameter("clip_right_below", texture.get_meta("clip_right_below", Vector2(2,2)))
		anim.material.set_shader_parameter("clip_left_above", texture.get_meta("clip_left_above", Vector2(-1,-1)))


func _move_on_path() -> void:
	_spacing_slide()
	var path := get_parent().get_node_or_null("WalkablePath")
	if path != null:
		var foot: Vector2 = ground_position()
		var constrained: Vector2 = path.constrain_foot(foot, 26.0)
		global_position += constrained - foot
		if not is_equal_approx(constrained.y, foot.y):
			knockback.y = 0.0


# Suma carga al golpe poderoso y avisa cuando queda lista (la barra del HUD la muestra; no se usa sola).
func _add_power_charge(amount: float) -> void:
	var was_full: bool = power_charge >= power_charge_max
	power_charge = minf(power_charge + amount, power_charge_max)
	if power_charge >= power_charge_max and not was_full:
		AudioLandscape.cue(&"finisher_hit", ground_position())
	power_changed.emit(power_charge, power_charge_max)


func power_ready() -> bool:
	return power_charge >= power_charge_max


# true el cuadro en que el jugador pide el poder: tecla/botón "power", o Golpe y Patada casi a la vez.
func _power_pressed() -> bool:
	var now: int = Time.get_ticks_msec()
	if Input.is_action_just_pressed("attack"):
		_attack_pressed_at = now
	if Input.is_action_just_pressed("kick"):
		_kick_pressed_at = now
	if InputMap.has_action("power") and Input.is_action_just_pressed("power"):
		return true
	var window_ms: int = int(power_combo_window * 1000.0)
	var both: bool = absi(_attack_pressed_at - _kick_pressed_at) <= window_ms
	var fresh: bool = Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("kick")
	if both and fresh:
		_attack_pressed_at = -100000
		_kick_pressed_at = -100000
		return true
	return false


## Lanza el golpe poderoso si la barra está llena (lo usa también el botón táctil de la barra).
func activate_power() -> bool:
	if is_companion or _dead or not power_ready():
		return false
	if is_attacking:
		buffered_action = "power"
		return true
	_do_power()
	return true


func _do_power() -> void:
	_power_requested = true
	combo_step = 2  # el golpe que sigue es el remate (finisher): animación fuerte y derriba
	_do_hit("attack")
	_power_requested = false


func _process(_delta: float) -> void:
	_render_pass = true
	_hold_jump_air_frame()
	_fit_pose()
	_render_pass = false


# Ajusta tamaño, pies y centrado de CADA frame (metadatos fit_* de los spritesheets),
# para que todos los movimientos mantengan la misma altura de personaje y apoyen en el mismo punto.
# Altura (en coordenadas locales) donde apoyan los pies; el modo lateral la sobrescribe.
func _foot_line() -> float:
	return ($CollisionShape2D as CollisionShape2D).position.y + 12.0


func _fit_pose() -> void:
	if not is_instance_valid(anim) or anim.sprite_frames == null or not anim.sprite_frames.has_animation(anim.animation):
		return
	var texture: Texture2D = anim.sprite_frames.get_frame_texture(anim.animation, anim.frame)
	if texture == null:
		return
	# Tamaño parejo editable en el propio SpriteFrames (CharacterFrames: character_height / animation_scale).
	var hf: Dictionary = SpriteFit.height_fit(anim.sprite_frames, anim.animation, anim.frame)
	if not hf.is_empty():
		var hside: float = -1.0 if anim.flip_h else 1.0
		var hscale: float = float(hf["scale"])
		var shift: Vector2 = hf["shift"]
		var baseline: float = float(hf["baseline"])
		anim.scale = Vector2.ONE * hscale
		anim.position.x = _visual_ground_position.x + (float(hf["offset_x"]) * hscale + shift.x) * hside
		anim.position.y = _foot_line() - baseline * hscale + shift.y - _visual_jump_height()
		return
	# SpriteFrames sin character_height: UNA escala para todas las animaciones ('standing_height' sobre el alto del
	# primer cuadro de walk/idle). Solo la posición (pies y centrado) se ajusta por animación.
	var measured: Dictionary = SpriteFit.metrics(texture)
	var first: Dictionary = SpriteFit.metrics(anim.sprite_frames.get_frame_texture(anim.animation, 0))
	var size_height: float = SpriteFit.size_reference_height(anim.sprite_frames, anim.animation)
	if measured.is_empty() or first.is_empty() or size_height <= 0.0:
		return
	var fit_scale: float = standing_height / size_height
	var fit_baseline: float = float(measured["bottom"]) - float(measured["h"]) * 0.5
	# Animaciones de fixed_feet_clips: los pies del PRIMER cuadro para toda la animación (si se miden cuadro a
	# cuadro el personaje sube y baja; en la patada de Jhon se hundía en el suelo).
	if anim.animation in fixed_feet_clips:
		fit_baseline = float(first["bottom"]) - float(first["h"]) * 0.5
	var fit_offset_x: float = -(float(first["cx"]) - float(first["w"]) * 0.5)
	var side: float = -1.0 if anim.flip_h else 1.0
	anim.scale = Vector2.ONE * fit_scale
	anim.position.x = _visual_ground_position.x + fit_offset_x * fit_scale * side
	var foot_y: float = _foot_line() - fit_baseline * fit_scale
	anim.position.y = foot_y - _visual_jump_height()


# Altura del salto para DIBUJAR. La física avanza a 60 ticks/s, pero la pantalla puede dibujar a 120/144 Hz:
# entre dos ticks se estima la altura con la misma parábola, así el sprite sube y baja sin escalones.
# Solo se usa en _process (_render_pass); la lógica (obstáculos, hurtbox) sigue leyendo jump_height tal cual.
func _visual_jump_height() -> float:
	if not is_jumping:
		return 0.0
	if not _render_pass or jump_height <= 0.0:
		return jump_height
	var ahead: float = Engine.time_scale / float(maxi(Engine.physics_ticks_per_second, 1)) * Engine.get_physics_interpolation_fraction()
	return maxf(jump_height + _jump_velocity * ahead - 0.5 * jump_gravity * ahead * ahead, 0.0)


func _begin_jump() -> void:
	if is_jumping or is_attacking or health.current_health <= 0:
		return
	is_jumping = true
	_jump_velocity = jump_impulse
	_jump_elapsed = 0.0
	_jump_cut_done = not _jump_cut_armed
	if SpriteFit.has_clip(anim.sprite_frames, "jump"):
		anim.scale = _visual_ground_scale * jump_art_scale
		var ground_shape := $CollisionShape2D as CollisionShape2D
		_jump_anchor_y = ground_shape.position.y + 12.0 - jump_art_baseline * anim.scale.y
		anim.position.y = _jump_anchor_y
		# El salto se reproduce de corrido, con los FPS y el bucle que tiene en el panel SpriteFrames (no se elige el
		# cuadro por código: así se ve fluido, como en el editor).
		anim.speed_scale = 1.0
		anim.play("jump")
		# Empieza en el impulso (el cuadro antes de despegar en el dibujo): la agachada previa se veía mientras ya subía.
		var air: Vector2i = _jump_air_frames()
		anim.set_frame_and_progress(maxi(air.x - 1, 0), 0.0)
		_fit_pose()
	else:
		# Sin clip de salto propio (0 frames): pose de respaldo (idle) durante todo el vuelo; nunca T-pose ni oculto.
		_play_ground_animation("jump")


## Cuadros del salto con el dibujo en el aire (de frame_feet["jump"] del SpriteFrames). (-1, -1) si no los tiene.
func _jump_air_frames() -> Vector2i:
	if anim.sprite_frames is CharacterFrames:
		return (anim.sprite_frames as CharacterFrames).air_frames(&"jump")
	return Vector2i(-1, -1)


## Mientras sigue en el aire, el salto se queda en su último cuadro de vuelo (los de aterrizar son para el suelo).
func _hold_jump_air_frame() -> void:
	if not is_jumping or not is_instance_valid(anim) or anim.animation != &"jump":
		return
	var air: Vector2i = _jump_air_frames()
	if air.y >= 0 and anim.frame > air.y:
		anim.set_frame_and_progress(air.y, 0.0)


func _update_jump(delta: float) -> void:
	if not is_jumping:
		return
	_hold_jump_air_frame()
	_jump_elapsed += delta
	# Altura variable: soltar el botón durante la subida acorta el salto (el modo demo ya lo hacía).
	if not is_companion and not _jump_cut_done and _jump_velocity > 0.0 and not Input.is_action_pressed("jump"):
		_jump_velocity *= jump_cut_factor
		_jump_cut_done = true
	# Altura independiente del plano del camino: jamás atraviesa sus paredes.
	jump_height += _jump_velocity * delta - 0.5 * jump_gravity * delta * delta
	_jump_velocity -= jump_gravity * delta
	if jump_height <= 0.0 and _jump_velocity < 0.0:
		jump_height = 0.0
		is_jumping = false
		anim.position = _visual_ground_position
		anim.scale = _visual_ground_scale
		hurtbox.position = _hurtbox_ground_position
		_play_ground_animation("idle")
	else:
		hurtbox.position = _hurtbox_ground_position + Vector2(0, -jump_height)
		# La animación "jump" avanza sola con los FPS y el bucle del panel SpriteFrames (sin elegir cuadros por código).
		# _fit_pose() es la ÚNICA que coloca el sprite (escala, pies y altura). Antes _update_jump (física) y
		# _fit_pose (dibujo) le daban posiciones distintas al mismo sprite en cada cuadro.
		_fit_pose()
	var shadow := get_node_or_null("GroundShadow") as Node2D
	if shadow != null:
		var height_ratio: float = clampf(jump_height / 100.0, 0.0, 1.0)
		shadow.scale = Vector2.ONE * lerpf(1.0, 0.7, height_ratio)
		shadow.modulate.a = lerpf(1.0, 0.6, height_ratio)


func _do_hit(action: String) -> void:
	if _dead or is_jumping or _hurt_presentation_time > 0.0:return
	is_attacking = true
	_interaction_time = 0.0
	_locomotion = Vector2.ZERO
	_hit_targets.clear()
	_hit_actor_ids.clear()
	_contact_active = false
	_swing_presented = false
	buffered_action = ""
	combo_step += 1
	active_hit_finisher = combo_step >= 3
	active_hit_action = StringName(action)
	combo_timer = combo_window
	active_hit_damage = (punch_damage if action == "attack" else kick_damage) + (combo_damage_bonus if active_hit_finisher else 0)
	# Habilidad, combo, cansancio y miedo del personaje que controla el jugador (los compañeros no cambian).
	active_hit_damage = PlayerStatus.damage_out(active_hit_damage, self, active_hit_finisher)
	# GOLPE PODEROSO (más daño, derriba al enemigo): solo cuando el jugador lo activa con la barra llena
	# (activate_power). Los compañeros, que maneja la IA, lo siguen usando solos en su remate.
	active_hit_powerful = false
	var wants_power: bool = _power_requested or (is_companion and active_hit_finisher)
	if wants_power and power_charge >= power_charge_max:
		active_hit_powerful = true
		active_hit_damage = int(round(active_hit_damage * power_damage_multiplier))
		power_charge = 0.0
		power_changed.emit(power_charge, power_charge_max)
	_attack_profile = kick_profile if action == "kick" else (finisher_profile if active_hit_finisher else (attack_2_profile if combo_step == 2 else attack_1_profile))
	# Companions retain their current cadence, poses and reach.
	if is_companion:
		_attack_profile = ATTACK_PROFILE.new()
		_attack_profile.animation = StringName(action)
		_attack_profile.fallback_animation = StringName(action)
		var legacy_frame: int = int(anim.sprite_frames.get_meta(action + "_contact_frame", 2))
		var count: int = maxi(anim.sprite_frames.get_frame_count(action), 1)
		_attack_profile.contact_start = float(legacy_frame) / count
		_attack_profile.contact_end = float(legacy_frame + 1) / count
		_attack_profile.swing_at = float(maxi(legacy_frame - 1, 0)) / count
		_attack_profile.hit_cue = &"finisher_hit" if active_hit_finisher else (&"kick_hit" if action == "kick" else &"attack_hit")
		_attack_profile.impact_strength = 1.8 if active_hit_finisher else (1.2 if action == "kick" else 0.7)
		# Las patadas de los acompañantes traen clips largos (hasta 2.5 s); se aceleran para no dejarlos inmóviles.
		if action == "kick" and SpriteFit.has_clip(anim.sprite_frames, "kick"):
			var natural: float = _attack_profile.clip_duration(anim.sprite_frames, &"kick")
			_attack_profile.playback_speed = maxf(1.0, natural / COMPANION_KICK_MAX_TIME)
	_face_for_attack()
	anim.flip_h = facing.x < 0
	# Combat is horizontal even when walking in depth or approaching diagonally.
	facing = Vector2.LEFT if anim.flip_h else Vector2.RIGHT
	if is_companion:
		hitbox.position = facing * 40
	else:
		var rectangle := RectangleShape2D.new()
		rectangle.size = _attack_profile.hitbox_size
		hitbox_shape.shape = rectangle
		hitbox_shape.position = Vector2.ZERO
		var offset: Vector2 = _attack_profile.hitbox_offset
		hitbox.position = $CollisionShape2D.position + Vector2(offset.x * facing.x, 12 + offset.y)
	hitbox_shape.set_deferred("disabled", true)
	_attack_clip = _attack_profile.animation
	if not SpriteFit.has_clip(anim.sprite_frames, _attack_clip):
		_attack_clip = _attack_profile.fallback_animation
	_fallback_attack = not SpriteFit.has_clip(anim.sprite_frames, _attack_clip) or anim.sprite_frames.get_frame_count(_attack_clip) == 0
	_attack_progress = 0.0
	_fallback_elapsed = 0.0
	attack_phase = &"windup"
	if _fallback_attack:
		_attack_duration = 0.5
		_play_ground_animation(&"idle")
		push_warning("%s: REQUIERE ANIMACIÓN %s; contacto temporal con anticipación segura." % [name, _attack_clip])
	else:
		_attack_duration = _attack_profile.clip_duration(anim.sprite_frames, _attack_clip)
		# Golpes con hojas muy largas (la patada de Jhon dura 2,5 s): se aceleran para que no dejen al personaje clavado.
		if not is_companion and _attack_duration > PLAYER_ATTACK_LONG:
			_attack_profile = _attack_profile.duplicate()
			_attack_profile.playback_speed *= _attack_duration / PLAYER_ATTACK_MAX_TIME
			_attack_duration = PLAYER_ATTACK_MAX_TIME
		_play_ground_animation(_attack_clip)
		anim.speed_scale = _attack_profile.playback_speed
		anim.set_frame_and_progress(0, 0.0)
		_on_attack_pose()
	if active_hit_finisher:
		combo_step = 0
		combo_timer = 0.0


# Hacia dónde se golpea: 1) hacia donde pulsas; 2) si no pulsas nada, hacia el enemigo cercano que quedó a tu espalda.
# Así el golpe (y los golpes encadenados del combo) siempre salen hacia el enemigo aunque te haya pasado de largo.
func _face_for_attack() -> void:
	if is_companion or input_locked:
		return
	var axis: float = _attack_input_axis()
	if absf(axis) > 0.3:
		facing = Vector2.LEFT if axis < 0.0 else Vector2.RIGHT
		return
	var best: Node2D = null
	var best_distance: float = aim_assist_range
	for other in CombatSpacing.opponents_of(self):
		if not CombatSpacing.is_solid(other) or absf(other.ground_position().y - ground_position().y) > CombatSpacing.LANE_DEPTH:
			continue
		var distance: float = absf(other.ground_position().x - ground_position().x)
		if distance < best_distance:
			best_distance = distance
			best = other
	if best != null:
		var side: float = signf(best.ground_position().x - ground_position().x)
		if side != 0.0:
			facing = Vector2.LEFT if side < 0.0 else Vector2.RIGHT

# Dirección horizontal pulsada (-1, 0, 1). El modo lateral la redefine con sus propios controles.
func _attack_input_axis() -> float:
	return Input.get_axis("move_left", "move_right")

# Coloca la zona de golpe del ataque según hacia dónde mira. El modo lateral la redefine.
func _place_attack_hitbox() -> void:
	if is_companion or _attack_profile == null:
		return
	var offset: Vector2 = _attack_profile.hitbox_offset
	hitbox.position = $CollisionShape2D.position + Vector2(offset.x * facing.x, 12 + offset.y)

# Mientras golpeas: si pulsas hacia el otro lado puedes girar en la preparación y en la recuperación del golpe
# (no en el instante del contacto) y, pasada cierta parte de la recuperación, cancelarla para girar o encadenar.
# Devuelve true si cortó el ataque.
func _attack_turn_and_cancel() -> bool:
	if is_companion or input_locked:
		return false
	var axis: float = _attack_input_axis()
	var wants_turn: bool = absf(axis) > 0.5 and signf(axis) != signf(facing.x)
	if wants_turn and attack_phase != &"contact":
		facing = Vector2.LEFT if axis < 0.0 else Vector2.RIGHT
		anim.flip_h = facing.x < 0
		_place_attack_hitbox()
	var cancel_from: float = maxf(recovery_cancel_at, _attack_profile.contact_end + 0.05)
	if attack_phase == &"recovery" and _attack_progress >= cancel_from and (buffered_action != "" or absf(axis) > 0.5):
		_end_attack()
		return true
	return false

func _on_attack_pose() -> void:
	_apply_companion_pose()
	if is_attacking and not _fallback_attack and anim.animation == _attack_clip:
		_attack_progress = _attack_profile.clip_progress(anim)
		_refresh_attack_contact()


func _refresh_attack_contact() -> void:
	if not is_attacking:return
	if _attack_progress >= _attack_profile.swing_at and not _swing_presented:
		_swing_presented = true
		AudioLandscape.cue(_attack_profile.swing_cue, ground_position())
	var start: float = clampf(_attack_profile.contact_start, 0.0, 0.99)
	var end: float = clampf(_attack_profile.contact_end, start + 0.001, 1.0)
	attack_phase = &"windup" if _attack_progress < start else (&"contact" if _attack_progress < end else &"recovery")
	var active: bool = attack_phase == &"contact"
	if active != _contact_active:
		_contact_active = active
		hitbox_shape.set_deferred("disabled", not active)


func _on_hitbox_area_entered(area: Area2D) -> void:
	if not is_attacking or not _contact_active or hitbox_shape.disabled or area in _hit_targets or area.get_parent().get_instance_id() in _hit_actor_ids:
		return
	if area.is_in_group("enemy_hurtbox"):
		if area.has_method("take_damage"):
			_hit_targets.append(area)
			_hit_actor_ids[area.get_parent().get_instance_id()] = true
			if area.has_method("receive_combat_hit"):
				# power: 1 golpe normal · 1.6 patada · 2 remate del combo. Los fuertes mandan lejos al enemigo.
				var hit_power: float = 3.0 if active_hit_powerful else (2.0 if active_hit_finisher else (1.6 if active_hit_action == &"kick" else 1.0))
				area.receive_combat_hit(active_hit_damage, ground_position(), active_hit_finisher, hit_power)
				if not active_hit_powerful:
					_add_power_charge(power_charge_finisher if active_hit_finisher else power_charge_per_hit)
			else:
				area.take_damage(active_hit_damage, ground_position())
			var contact: Vector2 = hitbox_shape.global_position
			var receiver_shape := area.get_node_or_null("CollisionShape2D") as CollisionShape2D
			if receiver_shape != null:
				contact = contact.lerp(receiver_shape.global_position, 0.5)
			AudioLandscape.cue(&"finisher_hit" if active_hit_finisher else _attack_profile.hit_cue, contact)
			# Contacto confirmado: tinta/material, hit-stop y micro shake en el punto de impacto.
			# La fuerza escala con el daño para que el finisher del combo se sienta más fuerte.
			var impact_axis: Vector2 = _attack_profile.impact_direction
			impact_axis.x *= facing.x
			CombatFX.hit_impact(contact, 2.8 if active_hit_powerful else (1.8 if active_hit_finisher else _attack_profile.impact_strength), impact_axis)

# Fin de recuperación del clip real; encadena el input retenido sin pausa adicional.
func _end_attack() -> void:
	if not is_attacking:
		return
	is_attacking = false
	_contact_active = false
	attack_phase = &"recovery"
	anim.speed_scale = 1.0
	combo_timer = minf(combo_window, _attack_duration * 1.2) if combo_step > 0 else 0.0
	# Diferido: a veces termina dentro de un aviso de física (al empezar un diálogo) y Godot no deja cambiarlo ahí.
	hitbox_shape.set_deferred("disabled", true)
	hitbox.position = Vector2.ZERO

	# Si el jugador pulsó "attack" o "kick" mientras terminaba la animación,
	# lo encadenamos ya mismo: esto es lo que arma el combo.
	if buffered_action != "":
		var next_action := buffered_action
		if next_action == "power":
			_do_power()
		else:
			_do_hit(next_action)


func _on_animation_finished() -> void:
	if is_attacking and anim.animation == _attack_clip:
		_end_attack()


## Golpe fuerte de un enemigo (lo llama el hurtbox): si no se bloquea, derriba al personaje.
func take_heavy_hit(amount: int, from_position: Vector2 = Vector2.INF) -> void:
	_heavy_incoming = true
	take_damage(amount, from_position)
	_heavy_incoming = false


func take_damage(amount: int, from_position: Vector2 = Vector2.INF) -> void:
	if _dead:return
	# En el suelo o levantándose no recibe más golpes (no se le puede rematar en el aire).
	if _knockdown_phase > 0:return
	var direction: float = -1.0 if facing.x >= 0.0 else 1.0
	if from_position != Vector2.INF and not is_zero_approx(ground_position().x - from_position.x):
		direction = signf(ground_position().x - from_position.x)
	# Bloqueo de frente: pasa solo una parte del daño, retrocede un poco y no se interrumpe.
	var blocked: bool = is_blocking and (from_position == Vector2.INF or signf(from_position.x - ground_position().x) == signf(facing.x))
	if blocked:
		amount = maxi(1, int(round(amount * block_damage_factor)))
	# El sello de guardia reduce el daño que recibe el personaje que controla el jugador.
	health.take_damage(PlayerStatus.damage_in(amount, self))
	if blocked:
		AudioLandscape.cue(&"impact", ground_position())
		CombatFX.hit_impact(ground_position() + Vector2(facing.x * 50.0, -150.0), 0.5)
		knockback = Vector2(direction * 140.0, 0.0)
		if _dead:return
		return
	AudioLandscape.cue(&"damage" if is_companion else &"player_hurt",ground_position())
	if _dead:return
	if _heavy_incoming or amount >= knockdown_damage:
		_begin_knockdown(direction)
		return
	# El impacto empuja lateralmente sobre el suelo, nunca eleva al actor.
	if from_position != Vector2.INF:
		knockback = Vector2(direction * hit_push_light, 0.0)
	# Recoil is visual only: never raises the body or grants invulnerability.
	if not is_companion:
		_damage_recoil = 0.05 * (-1.0 if knockback.x < 0 else 1.0)
		if not is_attacking and not is_jumping:
			_hurt_presentation_time = 0.26 if SpriteFit.has_clip(anim.sprite_frames, "hurt") else 0.14
			_play_ground_animation("hurt" if SpriteFit.has_clip(anim.sprite_frames, "hurt") else "idle")
	# Un golpe recibido no interrumpe un ataque activo ni deja su hitbox abierto.
	if is_companion and not is_attacking and not is_jumping and SpriteFit.has_clip(anim.sprite_frames, "hurt"):
		_hurt_presentation_time = 0.32
		_play_ground_animation("hurt")
	_damage_flash_id += 1
	var flash_id: int = _damage_flash_id
	anim.modulate = Color(1, 0.62, 0.55) if GamePreferences.flashes else Color.WHITE
	await get_tree().create_timer(0.12, false).timeout
	if is_instance_valid(anim) and flash_id == _damage_flash_id:
		anim.modulate = Color.WHITE


# --- Caída por golpe fuerte: cae hasta quedar en el suelo (animación "death" hasta knockdown_frame), espera y se levanta
# reproduciendo esos mismos cuadros al revés. Si no tiene animación de muerte, usa "hurt" un rato más largo.
func _begin_knockdown(direction: float) -> void:
	if is_attacking:
		is_attacking = false
		_contact_active = false
		buffered_action = ""
		hitbox_shape.set_deferred("disabled", true)
	is_blocking = false
	_hurt_presentation_time = 0.0
	_locomotion = Vector2.ZERO
	knockback = Vector2(direction * hit_push_heavy, 0.0)
	_knockdown_phase = 1
	_damage_recoil = 0.0
	anim.rotation = 0.0
	CombatFX.hit_impact(ground_position() + Vector2(0, -140), 1.6)
	if knockdown_uses_death and SpriteFit.has_clip(anim.sprite_frames, &"death"):
		var count: int = anim.sprite_frames.get_frame_count(&"death")
		var target: int = count / 2
		if anim.sprite_frames is CharacterFrames and (anim.sprite_frames as CharacterFrames).knockdown_frame >= 0:
			target = (anim.sprite_frames as CharacterFrames).knockdown_frame
		_knockdown_frame = clampi(target, 1, count - 1)
		# Solo el tramo final de "death" (caer de espaldas y quedar en el suelo): no se ve como morir.
		var start: int = _knockdown_frame / 2
		if anim.sprite_frames is CharacterFrames and (anim.sprite_frames as CharacterFrames).knockdown_start_frame >= 0:
			start = (anim.sprite_frames as CharacterFrames).knockdown_start_frame
		_knockdown_start = clampi(start, 0, _knockdown_frame - 1)
		anim.play(&"death")
		anim.speed_scale = 1.8
		anim.set_frame_and_progress(_knockdown_start, 0.0)
		_fit_pose()
	else:
		_knockdown_frame = -1
		_knockdown_timer = knockdown_hold + 0.3
		_play_ground_animation("hurt")


func _update_knockdown(delta: float) -> void:
	velocity = knockback
	_move_on_path()
	knockback = knockback.move_toward(Vector2.ZERO, knockback_friction * 0.85 * delta)
	match _knockdown_phase:
		1:
			# Sin caída con "death": la animación "hurt" se ve entera mientras sale despedido (antes se pausaba en el
			# cuadro 0 y el personaje retrocedía quieto); al terminar queda en su último cuadro un momento.
			if _knockdown_frame < 0:
				var last: int = anim.sprite_frames.get_frame_count(anim.animation) - 1
				if not anim.is_playing() or anim.frame >= last:
					anim.pause()
					_knockdown_phase = 2
					_knockdown_timer = knockdown_hold * 0.5
			elif anim.frame >= _knockdown_frame:
				anim.pause()
				_knockdown_phase = 2
				if _knockdown_frame >= 0:
					_knockdown_timer = knockdown_hold
		2:
			_knockdown_timer -= delta
			if _knockdown_timer <= 0.0:
				if _knockdown_frame < 0:
					_end_knockdown()
				else:
					_knockdown_phase = 3
					anim.speed_scale = 2.0
					anim.play_backwards(&"death")
		3:
			if anim.frame <= _knockdown_start or not anim.is_playing():
				_end_knockdown()


# Estela de polvo mientras el personaje sale despedido por un golpe fuerte.
func _update_push_fx(delta: float) -> void:
	if absf(knockback.x) < 360.0 or _dead:
		_push_fx_clock = 0.0
		return
	_push_fx_clock -= delta
	if _push_fx_clock <= 0.0:
		_push_fx_clock = 0.05
		CombatFX.skid_dust(ground_position(), signf(knockback.x), clampf(absf(knockback.x) / 650.0, 0.6, 1.5))

func _end_knockdown() -> void:
	_knockdown_phase = 0
	anim.speed_scale = 1.0
	_play_ground_animation("idle")


func is_knocked_down() -> bool:
	return _knockdown_phase > 0


# --- Beber una poción: el personaje se detiene, levanta el frasco y bebe; al terminar emite drink_finished. ---
func drink_potion(potion_texture: Texture2D = null, duration: float = 1.3, bottle_size: float = 46.0) -> void:
	if _dead or _drink_time > 0.0:
		return
	_drink_time = duration
	_locomotion = Vector2.ZERO
	is_blocking = false
	anim.flip_h = facing.x < 0
	_play_ground_animation("drink")
	if potion_texture != null:
		var bottle := Sprite2D.new()
		bottle.texture = potion_texture
		var size: float = maxf(potion_texture.get_width(), potion_texture.get_height())
		bottle.scale = Vector2.ONE * (bottle_size / maxf(size, 1.0))
		bottle.z_index = 1
		bottle.position = Vector2(facing.x * 34.0, $CollisionShape2D.position.y - 150.0)
		bottle.modulate.a = 0.0
		add_child(bottle)
		var t := create_tween()
		t.tween_property(bottle, "modulate:a", 1.0, 0.15)
		t.parallel().tween_property(bottle, "position:y", bottle.position.y - 70.0, duration * 0.3)
		t.tween_property(bottle, "rotation", facing.x * 2.1, duration * 0.35)
		t.tween_interval(duration * 0.2)
		t.tween_property(bottle, "modulate:a", 0.0, 0.15)
		t.tween_callback(bottle.queue_free)
	AudioLandscape.cue(&"clue", ground_position())


func _update_drink(delta: float) -> void:
	velocity = knockback
	_move_on_path()
	knockback = knockback.move_toward(Vector2.ZERO, knockback_friction * delta)
	# Leve inclinación hacia atrás mientras bebe (se lee el gesto aunque el dibujo sea una sola pose).
	anim.rotation = -0.06 * facing.x * sin(clampf(1.0 - _drink_time / 1.3, 0.0, 1.0) * PI)
	_drink_time = maxf(0.0, _drink_time - delta)
	if _drink_time <= 0.0:
		anim.rotation = 0.0
		_play_ground_animation("idle")
		drink_finished.emit()


# --- IA del compañero (solo corre si is_companion = true) ---
# REGLAS:
# 1) Solo avanza por su cuenta si DETECTA un enemigo vivo (dentro de companion_detect_range, medido desde él o
#    desde el personaje que juegas). Va hasta quedar a su alcance, alineado, y lo golpea con el mismo _do_hit().
#    Si 3 golpes seguidos no le quitan vida (no lo alcanza), deja ese enemigo 8 segundos en vez de golpear al aire.
# 2) Si no hay enemigos cerca, solo sigue al personaje indicado en "follow_target_path" MIENTRAS ese personaje
#    camina. Si se detiene, el compañero también se detiene donde está (salvo que quede más lejos que
#    companion_leash: entonces se acerca).
# 3) Cada compañero se coloca a una distancia distinta detrás del personaje (companion_spacing).
func _companion_ai_step(delta: float) -> void:
	if _companion_attack_cooldown > 0.0:
		_companion_attack_cooldown -= delta
	if companion_wait_for_flag != "" and not GameSession.has_flag(companion_wait_for_flag):
		# Esperando su encuentro: quieto, mirando hacia el jugador.
		velocity = knockback
		if not is_jumping:
			_play_ground_animation("idle")
			var watched := get_node_or_null(follow_target_path) as Node2D
			if watched != null and absf(watched.global_position.x - global_position.x) > 40.0:
				facing = Vector2.LEFT if watched.global_position.x < global_position.x else Vector2.RIGHT
				anim.flip_h = facing.x < 0
		_move_on_path()
		knockback = knockback.move_toward(Vector2.ZERO, knockback_friction * delta)
		return

	var leader := get_node_or_null(follow_target_path) as Node2D
	# Velocidad real del líder: se mide por cuánto cambió su posición (más fiable que leer su "velocity").
	var leader_dir_x := 0.0
	if leader:
		var lead_pos: Vector2 = leader.ground_position()
		if _leader_last_pos != Vector2.INF and delta > 0.0:
			_leader_speed = lerpf(_leader_speed, lead_pos.distance_to(_leader_last_pos) / delta, 0.4)
			leader_dir_x = lead_pos.x - _leader_last_pos.x
		_leader_last_pos = lead_pos
	var leader_moving := _leader_speed > 25.0

	var target := _find_nearest_enemy()
	var move_target_pos: Vector2 = ground_position()
	var should_move := false
	var hurry := false

	if target:
		var me := ground_position()
		var tp: Vector2 = target.ground_position()
		var dx := tp.x - me.x
		var dy := tp.y - me.y
		# Puesto de pelea propio: a una distancia según el tamaño visible del enemigo (no encima de su dibujo),
		# de un lado del enemigo y un poco delante o detrás de su línea, distinto para cada aliado.
		var engage_slot := _companion_slot()
		var reach := _companion_reach_to(target)
		var standoff: float = minf(maxf(companion_min_engage_distance, _enemy_half_width(target) + companion_engage_gap), reach - 20.0)
		var engage_side := _companion_engage_side(target, engage_slot, leader)
		# Jefe o enemigo grande: espera su turno un poco más atrás (sin dejar de mirarlo) y pelea en la línea de detrás.
		var big_enemy: bool = _is_big_enemy(target)
		var waiting_turn: bool = big_enemy and companion_boss_turns and not _my_boss_turn()
		if waiting_turn:
			standoff += companion_boss_wait_gap
		var on_side: bool = signf(me.x - tp.x) == engage_side
		# No logra rodearlo (pared, borde del tramo): tras 2,5 s pelea del lado en que está.
		_engage_wait = 0.0 if (on_side or absf(dx) > standoff * 2.0) else _engage_wait + delta
		if _engage_wait > 2.5:
			_engage_side = signf(me.x - tp.x) if me.x != tp.x else -engage_side
			engage_side = _engage_side
			on_side = true
			_engage_wait = 0.0
		if not waiting_turn and absf(dx) <= minf(standoff + 25.0, reach - 5.0) and absf(dy) <= 45.0 and on_side and not is_jumping:
			# Al alcance y alineado: se queda y ataca.
			facing = Vector2(signf(dx) if dx != 0.0 else facing.x, 0.0)
			anim.flip_h = facing.x < 0
			_play_ground_animation("idle")
			velocity = knockback
			_move_on_path()
			knockback = knockback.move_toward(Vector2.ZERO, knockback_friction * delta)
			if _companion_attack_cooldown <= 0.0:
				_companion_attack_cooldown = combo_window + 0.5
				_companion_register_swing(target)
				_do_hit("attack")
			return
		# Todavía no está en su puesto: va hasta él (a su lado, nunca encima del enemigo).
		var engage_y: float = companion_engage_y_offset if engage_slot % 2 == 0 else -companion_engage_y_offset
		if big_enemy and companion_boss_lane_back > 0.0:
			engage_y = -companion_boss_lane_back
		move_target_pos = Vector2(tp.x + engage_side * standoff, tp.y + engage_y)
		should_move = me.distance_to(move_target_pos) > 8.0
		if waiting_turn and not should_move and not is_jumping:
			# Esperando su turno: quieto, de frente al jefe.
			facing = Vector2(signf(dx) if dx != 0.0 else facing.x, 0.0)
			anim.flip_h = facing.x < 0
		hurry = me.distance_to(move_target_pos) > maxf(standoff * 2.0, companion_attack_range * 4.0)
	elif leader:
		if leader_moving and absf(leader_dir_x) > 0.2:
			_follow_side = -signf(leader_dir_x)  # se coloca detrás de hacia donde camina
		var slot := _companion_slot()
		var back := absf(companion_follow_offset.x) + companion_spacing * slot
		var side_y := companion_follow_offset.y + (20.0 if slot % 2 == 1 else 0.0)
		var lead_ground: Vector2 = leader.ground_position()
		move_target_pos = lead_ground + Vector2(_follow_side * back, side_y)
		var gap: float = ground_position().distance_to(lead_ground)
		var too_far: bool = gap > companion_max_distance
		var too_close: bool = gap < companion_min_distance
		var off_slot: bool = ground_position().distance_to(move_target_pos) > 24.0
		# Se mueve si el personaje camina, si quedó lejos o si lo está pisando (para dejarle su espacio).
		should_move = off_slot and (leader_moving or too_far or too_close)
		# Se apura al quedar lejos y sigue apurado hasta acercarse bien (histéresis): sin esto cambia
		# entre caminar y correr en cada cuadro justo en el límite y la animación se ve cortada.
		if too_far:
			_companion_catching_up = true
		elif gap < lerpf(companion_min_distance, companion_max_distance, 0.5) or not should_move:
			_companion_catching_up = false
		# Si el personaje que juegas corre, el compañero también corre (no camina detrás hasta quedar lejos).
		var leader_running: bool = _leader_speed > speed * 1.25
		hurry = _companion_catching_up or (leader_running and should_move)

	if not should_move:
		velocity = knockback
		if not is_jumping:
			_play_ground_animation("idle")
			# Quieto frente a un enemigo que espera su diálogo (Ranger, Lobo): lo mira de frente.
			if target == null and is_instance_valid(_ai_watch) and absf(_ai_watch.ground_position().x - ground_position().x) > 40.0:
				facing = Vector2.LEFT if _ai_watch.ground_position().x < ground_position().x else Vector2.RIGHT
				anim.flip_h = facing.x < 0
			# Quieto y sin enemigos: mira hacia el personaje que juegas.
			elif target == null and leader != null and absf(leader.global_position.x - global_position.x) > 40.0:
				facing = Vector2.LEFT if leader.global_position.x < global_position.x else Vector2.RIGHT
				anim.flip_h = facing.x < 0
	else:
		var dir := (move_target_pos - ground_position()).normalized()
		# Obstáculo (piedra, tronco) justo delante: salta antes de chocar.
		if _companion_obstacle_ahead(dir.x):
			_begin_jump()
		# Apurado corre al menos tan rápido como corre el jugador; si no, nunca lo alcanza y vuelve a quedar atrás.
		var hurry_multiplier: float = maxf(companion_hurry_multiplier, run_speed_multiplier * (1.1 if _companion_catching_up else 1.0))
		velocity = dir * speed * (hurry_multiplier if hurry else 1.0) + knockback
		# El giro solo cambia con una dirección clara (evita parpadeo al ajustar la posición).
		if absf(dir.x) > 0.25:
			facing = Vector2.LEFT if dir.x < 0.0 else Vector2.RIGHT
		if not is_jumping:
			# Cuando se apura para alcanzarte, corre (si tiene hoja de correr; si no, camina más rápido).
			_play_ground_animation("run" if hurry else "walk")
		anim.flip_h = facing.x < 0
	_move_on_path()
	knockback = knockback.move_toward(Vector2.ZERO, knockback_friction * delta)


# true si hay un obstáculo saltable (grupo "jump_obstacle") justo delante en la dirección en que camina.
func _companion_obstacle_ahead(dir_x: float) -> bool:
	if is_jumping or is_attacking or absf(dir_x) < 0.2:
		return false
	var foot_x: float = ground_position().x
	for obstacle in get_tree().get_nodes_in_group("jump_obstacle"):
		if not is_instance_valid(obstacle) or not (obstacle is Node2D):
			continue
		var dx: float = (obstacle as Node2D).global_position.x - foot_x
		if signf(dx) != signf(dir_x):
			continue
		var half: float = float(obstacle.call("_zone_half_width")) if obstacle.has_method("_zone_half_width") else 30.0
		var gap: float = absf(dx) - half
		# Solo si el salto alcanza para pasarlo por encima.
		var reachable: bool = float(obstacle.get("clear_height")) <= (jump_impulse * jump_impulse) / (2.0 * maxf(jump_gravity, 1.0)) - 8.0
		if reachable and gap <= companion_jump_gap and gap > -half:
			return true
	return false


# Lleva la cuenta de golpes que no sirvieron. Si son 3 seguidos, el enemigo se ignora 8 segundos.
func _companion_register_swing(target: Node2D) -> void:
	var hp := -1
	var health_node = target.get("health")
	if health_node != null:
		hp = int(health_node.current_health)
	var id := target.get_instance_id()
	if id == _ai_target_id and hp >= 0 and hp >= _ai_target_hp:
		_ai_idle_swings += 1
	else:
		_ai_idle_swings = 0
	_ai_target_id = id
	_ai_target_hp = hp
	if _ai_idle_swings >= 3:
		_ai_ignore[id] = Time.get_ticks_msec() + 8000
		_ai_idle_swings = 0
		_ai_target_id = 0


# Medio ancho (px) del cuerpo golpeable del enemigo (su Hurtbox, que level.gd agranda con size_multiplier y en el Lobo),
# descontando cuánto está corrida respecto a sus pies. Sin Hurtbox rectangular se usa un valor normal.
func _enemy_half_width(enemy: Node2D) -> float:
	var shape_node := enemy.get_node_or_null("Hurtbox/CollisionShape2D") as CollisionShape2D
	if shape_node == null or not (shape_node.shape is RectangleShape2D):
		return 55.0
	var half: float = (shape_node.shape as RectangleShape2D).size.x * 0.5 * absf(shape_node.global_scale.x)
	var shift: float = absf(shape_node.global_position.x - enemy.ground_position().x)
	return maxf(20.0, half - shift)


# Distancia horizontal (px) desde sus pies a la que su golpe todavía toca el cuerpo del enemigo:
# hitbox del aliado (sale 40 px hacia delante, ver _do_hit) + medio ancho del enemigo. Conservador.
func _companion_reach_to(enemy: Node2D) -> float:
	var hit_half: float = 60.0
	if hitbox_shape.shape is RectangleShape2D:
		hit_half = (hitbox_shape.shape as RectangleShape2D).size.x * 0.5
	var foot_shift: float = absf(global_position.x - ground_position().x)
	return maxf(60.0, 40.0 + hit_half - foot_shift + _enemy_half_width(enemy))


# Lado del enemigo (-1 izquierda, 1 derecha) donde pelea este aliado. Se decide una vez por enemigo (no cambia a mitad
# de la pelea): con companion_flank el aliado 0 rodea al enemigo hacia el lado contrario al de Elliot y el 1 se queda
# del lado de Elliot, así no se amontonan los tres en el mismo sitio.
func _companion_engage_side(enemy: Node2D, slot: int, leader: Node2D) -> float:
	var id := enemy.get_instance_id()
	if id == _engage_target_id and _engage_side != 0.0:
		return _engage_side
	_engage_target_id = id
	var enemy_x: float = enemy.ground_position().x
	var side: float = signf(ground_position().x - enemy_x)
	if side == 0.0:
		side = -facing.x if facing.x != 0.0 else -1.0
	if companion_flank and leader != null:
		var leader_side: float = signf(leader.ground_position().x - enemy_x)
		if leader_side != 0.0:
			side = -leader_side if slot % 2 == 0 else leader_side
	# Ese lado queda fuera del camino (el enemigo está contra el borde): pelea del otro lado.
	var path := get_parent().get_node_or_null("WalkablePath")
	if path != null and path.has_method("constrain_foot"):
		var wanted := Vector2(enemy_x + side * companion_min_engage_distance, enemy.ground_position().y)
		var placed: Vector2 = path.call("constrain_foot", wanted, 26.0)
		if absf(placed.x - wanted.x) > 30.0:
			side = -side
	_engage_side = side
	_engage_wait = 0.0
	return _engage_side


# Jefe (grupo "story_boss") o enemigo agrandado (size_multiplier) o de cuerpo muy ancho.
func _is_big_enemy(enemy: Node2D) -> bool:
	if enemy.is_in_group("story_boss"):
		return true
	if float(enemy.get("size_multiplier") if enemy.get("size_multiplier") != null else 1.0) >= 1.3:
		return true
	return _enemy_half_width(enemy) >= 120.0


# Contra un jefe los aliados se turnan: le toca a este aliado si su número coincide con el turno actual.
# Solo cuentan los aliados en pie; si queda uno solo, siempre es su turno.
func _my_boss_turn() -> bool:
	var alive: Array = []
	for c in get_tree().get_nodes_in_group("companion"):
		if is_instance_valid(c) and c.get("_dead") != true:
			alive.append(c)
	if alive.size() <= 1:
		return true
	alive.sort_custom(func(a: Node, b: Node) -> bool: return a.get_instance_id() < b.get_instance_id())
	var turn: int = int(float(Time.get_ticks_msec()) / 1000.0 / maxf(companion_boss_turn_time, 0.5)) % alive.size()
	return alive[turn] == self


# Número de compañero (0, 1, 2...) para repartir las posiciones detrás del personaje.
func _companion_slot() -> int:
	var slot := 0
	for c in get_tree().get_nodes_in_group("companion"):
		if c != self and is_instance_valid(c) and c.get_instance_id() < get_instance_id():
			slot += 1
	return slot


# Enemigo vivo más cercano que el compañero DETECTA: dentro de companion_detect_range de él o del personaje que juegas.
func _find_nearest_enemy() -> Node2D:
	var leader := get_node_or_null(follow_target_path) as Node2D
	var now := Time.get_ticks_msec()
	var nearest: Node2D = null
	var nearest_dist: float = INF
	_ai_watch = null
	var watch_dist: float = INF
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e):
			continue
		var dead_flag = e.get("_dead")  # puede ser null: se lee sin bool() para no dar error
		if dead_flag is bool and dead_flag:
			continue
		# Ignora enemigos que no se pueden golpear: escondidos o inactivos (emboscadas todavía dormidas).
		if e is CanvasItem and not (e as CanvasItem).is_visible_in_tree():
			continue
		if not e.can_process():
			continue
		# Enemigo dormido que espera su diálogo (encuentro con el Ranger o el Lobo): no se le ataca (lo despertaría
		# antes de tiempo), solo se le mira mientras hablan.
		var dormant_flag = e.get("dormant")
		if dormant_flag is bool and dormant_flag:
			var dw: float = ground_position().distance_to(e.ground_position())
			if leader:
				dw = minf(dw, leader.ground_position().distance_to(e.ground_position()))
			if dw <= companion_detect_range * 2.0 and dw < watch_dist:
				watch_dist = dw
				_ai_watch = e
			continue
		if int(_ai_ignore.get(e.get_instance_id(), 0)) > now:
			continue
		var d: float = ground_position().distance_to(e.ground_position())
		var d_leader: float = leader.ground_position().distance_to(e.ground_position()) if leader else INF
		if minf(d, d_leader) > companion_detect_range:
			continue
		# No se aleja a perseguir enemigos que están lejos del personaje que juegas.
		if leader != null and d_leader > companion_leash * 0.6 and d > companion_attack_range * 3.0:
			continue
		# Prioriza lo que amenaza al personaje que juegas, sin ignorar lo que tiene a su lado.
		var score: float = d + (d_leader * 0.6 if leader else 0.0)
		if score < nearest_dist:
			nearest_dist = score
			nearest = e
	return nearest


func ground_position() -> Vector2:
	return $CollisionShape2D.global_position + Vector2(0, 12)

func _on_died() -> void:
	if _dead:return
	_dead=true
	_knockdown_phase=0
	_drink_time=0.0
	is_blocking=false
	_contact_active=false
	CombatFX.death_burst(ground_position() + Vector2(0, -60), 0.8)
	_damage_recoil=0.0
	anim.rotation=0.0
	is_attacking=false
	buffered_action=""
	velocity=Vector2.ZERO
	_locomotion=Vector2.ZERO
	knockback=Vector2.ZERO
	is_jumping=false
	jump_height=0
	var has_death: bool = SpriteFit.has_clip(anim.sprite_frames, "death")
	_play_ground_animation("death" if has_death else "idle")
	hurtbox.position=_hurtbox_ground_position
	hitbox_shape.set_deferred("disabled",true)
	if not has_death:anim.pause()
	anim.modulate=Color(.4,.43,.45)
	AudioLandscape.cue(&"death",ground_position())
	if not is_companion:
		var party:=get_tree().get_first_node_in_group("party")
		if party!=null and party.on_active_died(self):
			remove_from_group("companion")
			$CollisionShape2D.set_deferred("disabled",true)
			$Hurtbox/CollisionShape2D.set_deferred("disabled",true)
			return
	if is_companion:
		remove_from_group("companion")
		$CollisionShape2D.set_deferred("disabled",true)
		$Hurtbox/CollisionShape2D.set_deferred("disabled",true)
		return
	_present_defeat()


## Cayó el último del grupo: se deja ver la caída completa (en cámara lenta), la imagen se oscurece despacio
## y recién entonces aparece la página de derrota (con fundido, sin corte brusco).
func _present_defeat() -> void:
	var level := get_parent()
	Engine.time_scale = 0.55
	if SpriteFit.has_clip(anim.sprite_frames, "death"):
		var frames: SpriteFrames = anim.sprite_frames
		var natural: float = float(frames.get_frame_count("death")) / maxf(frames.get_animation_speed("death"), 0.01)
		await get_tree().create_timer(minf(natural, 2.5) + 0.6, true, false, true).timeout
	else:
		await get_tree().create_timer(1.2, true, false, true).timeout
	Engine.time_scale = 1.0
	if not is_instance_valid(level) or not level.is_inside_tree():
		return
	var veil := CanvasLayer.new()
	veil.layer = 85
	veil.process_mode = Node.PROCESS_MODE_ALWAYS
	var black := ColorRect.new()
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.color = Color(0.01, 0.012, 0.018, 0.0)
	veil.add_child(black)
	level.add_child(veil)
	AudioLandscape.hush(0.2, 1.4)
	var fade := veil.create_tween()
	fade.tween_property(black, "color:a", 0.7, 1.4).set_trans(Tween.TRANS_SINE)
	await fade.finished
	if not is_instance_valid(level) or not level.is_inside_tree():
		return
	var page:=CanvasLayer.new()
	page.set_script(preload("res://scripts/ui/defeat_page.gd"))
	level.add_child(page)

func present_interaction(target: Vector2) -> void:
	if _dead or is_companion or is_attacking or is_jumping or not SpriteFit.has_clip(anim.sprite_frames, "interact"):return
	_interaction_time=0.20
	_locomotion=Vector2.ZERO
	anim.flip_h=target.x<ground_position().x
	facing = Vector2.LEFT if anim.flip_h else Vector2.RIGHT  # que el siguiente golpe salga hacia donde mira
	_play_ground_animation("interact")
