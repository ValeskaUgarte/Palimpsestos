extends Control
## REPRODUCTOR DE CINEMÁTICAS (intro y final del cuento). Todo se edita en el Inspector:
##   shots: lista de planos (CinematicShot) que se ven en orden, con fundidos entre ellos.
##   next_scene: escena que se abre al terminar (o al saltar la cinemática).
## Controles: tocar Aceptar/Interactuar (Enter, Espacio, E; A o B en el mando) completa el texto o pasa al plano siguiente.
## Mantenerlo apretado, o pulsar Esc / Start, salta toda la cinemática.
## Escenas: scenes/cinematics/intro.tscn y final.tscn son instancias de esta escena con sus propios planos.

signal finished

## Planos de la cinemática, en orden.
@export var shots: Array[CinematicShot] = []
## Escena que se abre al terminar. Vacío = no cambia de escena (solo emite "finished").
@export_file("*.tscn") var next_scene: String = ""
## Se puede saltar con Esc/Start o manteniendo Aceptar.
@export var skippable: bool = true
## Segundos que hay que mantener Aceptar/Interactuar para saltar todo.
@export_range(0.3, 5.0, 0.1) var hold_to_skip: float = 1.2
## Música de fondo durante la cinemática (opcional; se funde con la que estuviera sonando).
@export var music: AudioStream
## Ambiente (viento, lluvia, aullidos...) durante la cinemática (opcional). Vacío = se deja el que estuviera.
@export var ambience_profile: PalimAmbienceProfile
## Bus de audio de los sonidos de cada plano.
@export_enum("SFX", "Music", "Ambient", "UI") var shot_audio_bus: String = "SFX"
## Tamaño de letra de la narración (se multiplica por el tamaño de texto de las preferencias).
@export_range(12, 48, 1) var text_size: int = 24
## Intensidad del marco de tinta en los bordes.
@export_range(0.0, 0.5, 0.01) var edge_strength: float = 0.3

@onready var _background: ColorRect = $Background
@onready var _picture: TextureRect = $Stage/Picture
@onready var _fader: ColorRect = $Fader
@onready var _narration: Label = $Narration
@onready var _skip_hint: Label = $SkipHint
@onready var _hold_bar: ColorRect = $HoldBar
@onready var _voice: AudioStreamPlayer = $Voice

var _index: int = -1
var _shot: CinematicShot = null
var _time: float = 0.0
var _length: float = 1.0
var _anim: StringName = &""
var _frame: int = 0
var _frame_time: float = 0.0
var _anim_done: bool = false
var _text_forced: bool = false
var _hold: float = 0.0
## Aceptar solo cuenta si se apretó durante la cinemática (no el clic del menú que la abrió).
var _hold_armed: bool = false
var _elapsed: float = 0.0
var _hint_time: float = 0.0
var _ending: bool = false


func _ready() -> void:
	var frame_material := $Frame.material as ShaderMaterial
	if frame_material != null:
		# Cada instancia mantiene su propia intensidad.
		frame_material = frame_material.duplicate() as ShaderMaterial
		$Frame.material = frame_material
		frame_material.set_shader_parameter("edge_strength", edge_strength)
	_voice.bus = shot_audio_bus
	_narration.add_theme_font_size_override("font_size", int(text_size * GamePreferences.text_scale))
	_narration.text = ""
	_fader.color.a = 1.0
	_hold_bar.scale.x = 0.0
	_skip_hint.visible = skippable
	_skip_hint.text = "Mantén %s para saltar · %s omite" % [GamePreferences.hint_label("interact"), GamePreferences.hint_label("pause")]
	if music != null:
		AudioLandscape.set_music(music)
	if ambience_profile != null:
		AudioLandscape.set_profile(ambience_profile)
	_next_shot()


func _process(delta: float) -> void:
	if _ending:
		return
	_elapsed += delta
	_update_skip(delta)
	if _shot == null:
		return
	_picture.pivot_offset = _picture.size * 0.5
	_time += delta
	_update_frames(delta)
	_update_visuals()
	if _time >= _length:
		_next_shot()


# ---------------------------------------------------------------------------------------------
# PLANOS
# ---------------------------------------------------------------------------------------------
func _next_shot() -> void:
	if _shot != null and _shot.stop_audio_at_end:
		_voice.stop()
	_index += 1
	while _index < shots.size() and shots[_index] == null:
		_index += 1
	if _index >= shots.size():
		_finish()
		return
	_shot = shots[_index]
	_time = 0.0
	_length = _shot.total_duration()
	_text_forced = false
	_background.color = _shot.background_color
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if _shot.fit == 0 else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_anim = _shot.animation_name()
	_frame = 0
	_frame_time = 0.0
	_anim_done = false
	if _anim != &"":
		_picture.texture = _shot.frames.get_frame_texture(_anim, 0)
	else:
		_picture.texture = _shot.still
	_place_text(_shot.text_position)
	_narration.text = _shot.text
	_narration.visible_characters = 0 if _shot.text_speed > 0.0 else -1
	_narration.modulate.a = 0.0
	if _shot.audio != null:
		_voice.stream = _shot.audio
		_voice.volume_db = _shot.audio_volume_db
		_voice.play()
	_update_visuals()


func _update_frames(delta: float) -> void:
	if _anim == &"" or _anim_done:
		return
	var count := _shot.frames.get_frame_count(_anim)
	if count <= 1:
		return
	_frame_time += delta * _shot.frames_per_second()
	var changed := false
	while _frame_time >= _shot.frames.get_frame_duration(_anim, _frame):
		_frame_time -= _shot.frames.get_frame_duration(_anim, _frame)
		if _frame + 1 >= count:
			if not _shot.loop_frames:
				_anim_done = true
				break
			_frame = 0
		else:
			_frame += 1
		changed = true
	if changed:
		_picture.texture = _shot.frames.get_frame_texture(_anim, _frame)


func _update_visuals() -> void:
	# Fundido: negro al empezar y al terminar el plano.
	var veil := 0.0
	if _shot.fade_in > 0.0 and _time < _shot.fade_in:
		veil = 1.0 - _time / _shot.fade_in
	var out_start := _length - _shot.fade_out
	if _shot.fade_out > 0.0 and _time > out_start:
		veil = maxf(veil, (_time - out_start) / _shot.fade_out)
	_fader.color.a = clampf(veil, 0.0, 1.0)
	# Zoom/paneo lento (Ken Burns).
	if _shot.ken_burns:
		var k := smoothstep(0.0, 1.0, clampf(_time / maxf(_length, 0.01), 0.0, 1.0))
		var zoom := lerpf(_shot.zoom_from, _shot.zoom_to, k)
		_picture.scale = Vector2(zoom, zoom)
		_picture.position = _shot.pan_from.lerp(_shot.pan_to, k)
	else:
		_picture.scale = Vector2.ONE
		_picture.position = Vector2.ZERO
	# Texto: máquina de escribir o fundido; se apaga con el fundido de salida.
	if _shot.text.is_empty():
		_narration.modulate.a = 0.0
		return
	var text_time := _time - _shot.text_delay
	var text_alpha := clampf(text_time / 0.6, 0.0, 1.0)
	if _text_forced:
		text_alpha = 1.0
		_narration.visible_characters = -1
	elif _shot.text_speed > 0.0:
		var shown := int(maxf(text_time, 0.0) * _shot.text_speed)
		_narration.visible_characters = -1 if shown >= _shot.text.length() else shown
	if _shot.fade_out > 0.0 and _time > out_start:
		text_alpha = minf(text_alpha, 1.0 - (_time - out_start) / _shot.fade_out)
	_narration.modulate.a = clampf(text_alpha, 0.0, 1.0)


## Tocar Aceptar: primero completa el texto; si ya estaba completo, pasa al fundido de salida del plano.
func _advance() -> void:
	if _shot == null or _ending:
		return
	if not _shot.text.is_empty() and _narration.visible_characters != -1:
		_text_forced = true
		_time = maxf(_time, _shot.text_delay + 0.6)
		return
	_time = maxf(_time, _length - _shot.fade_out)


func _place_text(where: int) -> void:
	match where:
		1:
			_narration.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
			_narration.offset_top = -90
			_narration.offset_bottom = 90
			_narration.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		2:
			_narration.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			_narration.offset_top = 56
			_narration.offset_bottom = 196
			_narration.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_:
			_narration.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			_narration.offset_top = -200
			_narration.offset_bottom = -60
			_narration.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_narration.offset_left = 140
	_narration.offset_right = -140


# ---------------------------------------------------------------------------------------------
# SALTAR (teclado y mando)
# ---------------------------------------------------------------------------------------------
func _holding_accept() -> bool:
	return Input.is_action_pressed("ui_accept") or Input.is_action_pressed("interact")


func _update_skip(delta: float) -> void:
	var holding := _holding_accept()
	if not _hold_armed:
		# Se arma cuando se suelta lo que venía apretado desde el menú.
		_hold_armed = not holding
		holding = false
	if holding:
		_hold += delta
		_hint_time = 0.0
		if skippable and _hold >= hold_to_skip:
			skip()
	elif _hold > 0.0:
		# Los primeros 2 s no se adelanta: si se venía tocando "interactuar" para pasar el último diálogo de la escena,
		# esos toques se saltaban planos de la cinemática final sin querer.
		if _hold < 0.35 and _elapsed > 2.0:
			_advance()
		_hold = 0.0
	_hold_bar.scale.x = clampf(_hold / hold_to_skip, 0.0, 1.0) if skippable else 0.0
	# El aviso de "saltar" aparece al principio y cada vez que se toca algo; luego se apaga solo.
	_hint_time += delta
	_skip_hint.modulate.a = clampf(minf(_hint_time * 2.0, (5.0 - _hint_time) * 0.8), 0.0, 0.7)


func _unhandled_input(event: InputEvent) -> void:
	if _ending or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		# Evita que la misma pulsación que cerró el menú salte la cinemática al empezar.
		if skippable and _elapsed > 0.3:
			skip()
		return
	if event.is_pressed() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
		_hint_time = minf(_hint_time, 0.5)


## Salta lo que queda de la cinemática y pasa a la escena siguiente.
func skip() -> void:
	if _ending:
		return
	_voice.stop()
	_finish()


func _finish() -> void:
	if _ending:
		return
	_ending = true
	_shot = null
	_narration.text = ""
	_fader.color.a = 1.0
	_hold_bar.scale.x = 0.0
	_skip_hint.hide()
	# La música de la cinemática no sigue sonando dentro del nivel.
	if music != null:
		AudioLandscape.fade_out_music(1.4)
	finished.emit()
	if next_scene.is_empty():
		return
	if not ResourceLoader.exists(next_scene):
		push_error("Cinemática: no existe la escena siguiente " + next_scene)
		return
	# Si la página todavía está terminando de pasar (se saltó muy rápido), se espera a que termine.
	while ScenePages.busy:
		if not is_inside_tree():
			return
		await get_tree().process_frame
	ScenePages.travel(next_scene)
