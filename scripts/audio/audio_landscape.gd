extends Node
var bank: PalimFoleyBank = preload("res://resources/audio/foley_bank.tres")
var profile: PalimAmbienceProfile = preload("res://resources/audio/forest.tres")
var _loop: AudioStreamPlayer
var _event: AudioStreamPlayer
var _timer: Timer
var _last_event: int = -1
var _music: Array[AudioStreamPlayer] = []
var _music_gain: Array[float] = [0.0,0.0]
var _music_slot: int = 0
var _music_tween: Tween
var _music_source: AudioStream = null  # pista pedida (la que suena es una copia con bucle)
var shutting_down: bool = false
# Capas extra del perfil (viento, lluvia, aullidos), todas en el bus Ambient.
var _wind: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _howl: AudioStreamPlayer
var _howl_timer: Timer
var _last_howl: int = -1
# Lluvia por zonas: 0 = no llueve donde está la cámara, 1 = lluvia plena (lo informa forest_atmosphere.gd).
var _rain_amount: float = 0.0
var _thunder: AudioStreamPlayer
var _thunder_timer: Timer
var _last_thunder: int = -1
## Se emite al caer un rayo (antes de que llegue el sonido del trueno): el ambiente dibuja el relámpago.
signal thunder_struck
func _ready() -> void:
	_loop=AudioStreamPlayer.new()
	_loop.add_to_group("palim_audio_voice")
	_loop.bus="Ambient"
	add_child(_loop)
	_event=AudioStreamPlayer.new()
	_event.add_to_group("palim_audio_voice")
	_event.bus="Ambient"
	add_child(_event)
	_wind=_ambient_voice()
	_rain=_ambient_voice()
	_howl=_ambient_voice()
	_howl_timer=Timer.new()
	_howl_timer.one_shot=true
	add_child(_howl_timer)
	_howl_timer.timeout.connect(_howl_event)
	_thunder=_ambient_voice()
	_thunder_timer=Timer.new()
	_thunder_timer.one_shot=true
	add_child(_thunder_timer)
	_thunder_timer.timeout.connect(_thunder_event)
	for slot in 2:
		var voice := AudioStreamPlayer.new()
		voice.bus = "Music"
		voice.add_to_group("palim_audio_voice")
		add_child(voice)
		_music.append(voice)
	_timer=Timer.new()
	_timer.one_shot=true
	add_child(_timer)
	_timer.timeout.connect(_ambient_event)
func set_profile(value: PalimAmbienceProfile) -> void:
	if shutting_down:return
	if _hush_tween:_hush_tween.kill()
	_duck=1.0
	_loop.stop()
	_timer.stop()
	_stop_layers()
	if value == null:return
	profile=value
	if profile.loop:
		_loop.stream=profile.loop.duplicate()
		if _loop.stream is AudioStreamWAV:
			_loop.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			_loop.stream.loop_end=int(_loop.stream.get_length()*_loop.stream.mix_rate)
		_loop.volume_db=profile.volume_db
		_loop.play()
	if not profile.events.is_empty():_schedule()
	_start_layers()

# ---------------------------------------------------------------------------------------------
# CAPAS EXTRA: viento, lluvia y aullidos al azar (si el perfil no los tiene, no suenan).
# ---------------------------------------------------------------------------------------------
func _ambient_voice() -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.bus="Ambient"
	voice.add_to_group("palim_audio_voice")
	add_child(voice)
	return voice

# Copia del sonido que se repite sin fin (WAV, OGG o MP3).
func _looped(stream: AudioStream) -> AudioStream:
	var copy = stream.duplicate()
	if copy is AudioStreamWAV:
		copy.loop_mode=AudioStreamWAV.LOOP_FORWARD
		copy.loop_end=int(copy.get_length()*copy.mix_rate)
	elif copy is AudioStreamOggVorbis or copy is AudioStreamMP3:
		copy.loop=true
	return copy

func _stop_layers() -> void:
	for voice in [_wind,_rain,_howl,_thunder]:
		if voice:voice.stop()
	if _howl_timer:_howl_timer.stop()
	if _thunder_timer:_thunder_timer.stop()
	_rain_amount=0.0

func _start_layers() -> void:
	if profile == null:return
	if profile.wind_loop:
		_wind.stream=_looped(profile.wind_loop)
		_wind.volume_db=profile.wind_volume_db+linear_to_db(_duck)
		_wind.play()
	if profile.rain_loop:
		_rain.stream=_looped(profile.rain_loop)
	if profile.rain_everywhere:_rain_amount=1.0
	_apply_rain()
	if not profile.howl_streams().is_empty():_schedule_howl()

## Intensidad de la lluvia donde está la cámara (0 a 1). La lluvia y los truenos suenan solo si llueve en pantalla.
func set_rain_amount(value: float) -> void:
	if shutting_down or profile == null:return
	if profile.rain_everywhere:value=1.0
	if absf(value-_rain_amount)<0.002 and (value>0.01)==_rain.playing:return
	_rain_amount=clampf(value,0.0,1.0)
	_apply_rain()

func _apply_rain() -> void:
	if profile == null or _rain == null:return
	if profile.rain_loop != null and _rain_amount>0.01:
		_rain.volume_db=profile.rain_volume_db+linear_to_db(maxf(_rain_amount*_duck,0.0001))
		if not _rain.playing:_rain.play()
	elif _rain.playing:
		_rain.stop()
	# Truenos solo con lluvia fuerte.
	if not profile.thunder.is_empty() and _rain_amount>0.5:
		if _thunder_timer.is_stopped():_thunder_timer.start(randf_range(profile.thunder_min_interval*0.4,profile.thunder_min_interval))
	elif _rain_amount<0.3 and not _thunder_timer.is_stopped():
		_thunder_timer.stop()

func _thunder_event() -> void:
	if shutting_down or profile == null or profile.thunder.is_empty() or _rain_amount<0.3:return
	var index: int = randi_range(0,profile.thunder.size()-1)
	if profile.thunder.size()>1 and index==_last_thunder:index=(index+1)%profile.thunder.size()
	_last_thunder=index
	thunder_struck.emit()
	# El sonido llega un poco después del relámpago.
	await get_tree().create_timer(randf_range(0.25,1.1),false).timeout
	if shutting_down or profile == null or index>=profile.thunder.size():return
	_thunder.stream=profile.thunder[index]
	_thunder.pitch_scale=randf_range(0.9,1.08)
	_thunder.volume_db=profile.thunder_volume_db+linear_to_db(maxf(_duck,0.0001))
	_thunder.play()
	_thunder_timer.start(randf_range(profile.thunder_min_interval,maxf(profile.thunder_min_interval,profile.thunder_max_interval)))

func _schedule_howl() -> void:
	_howl_timer.start(randf_range(profile.howl_min_interval,maxf(profile.howl_min_interval,profile.howl_max_interval)))

func _howl_event() -> void:
	if shutting_down or profile == null:return
	var streams: Array[AudioStream] = profile.howl_streams()
	if streams.is_empty():return
	var index: int = randi_range(0,streams.size()-1)
	if streams.size()>1 and index==_last_howl:index=(index+1)%streams.size()
	_last_howl=index
	_howl.stream=streams[index]
	_howl.pitch_scale=1.0+randf_range(-profile.howl_pitch_variation,profile.howl_pitch_variation)
	_howl.volume_db=profile.howl_volume_db+linear_to_db(_duck)
	_howl.play()
	_schedule_howl()
func _schedule() -> void:
	_timer.start(randf_range(profile.minimum_interval,maxf(profile.minimum_interval,profile.maximum_interval)))
func _ambient_event() -> void:
	if not profile.events.is_empty():
		var index: int = randi_range(0,profile.events.size()-1)
		if profile.events.size()>1 and index==_last_event:index=(index+1)%profile.events.size()
		_last_event=index
		_event.stream=profile.events[index]
		_event.volume_db=profile.volume_db-3+linear_to_db(_duck)
		_event.play()
		_schedule()
var _hush_tween: Tween
var _duck: float = 1.0
func hush(amount: float = 0.25, duration: float = 0.8) -> void:
	if _hush_tween: _hush_tween.kill()
	_hush_tween=create_tween()
	_hush_tween.tween_method(_duck_volume,_duck,clampf(amount,0.01,1.0),0.2)
	_hush_tween.tween_interval(duration)
	_hush_tween.tween_method(_duck_volume,clampf(amount,0.01,1.0),1.0,0.5)
func _duck_volume(value: float) -> void:
	_duck=value
	_loop.volume_db=profile.volume_db+linear_to_db(value)
	_event.volume_db=profile.volume_db-3+linear_to_db(value)
	if profile.wind_loop:_wind.volume_db=profile.wind_volume_db+linear_to_db(value)
	if profile.rain_loop and _rain.playing:_rain.volume_db=profile.rain_volume_db+linear_to_db(maxf(value*_rain_amount,0.0001))
	if _howl.playing:_howl.volume_db=profile.howl_volume_db+linear_to_db(value)
func cue(id: StringName, location: Vector2 = Vector2.INF) -> void:
	if shutting_down:return
	var stream: AudioStream = bank.interactions.get(id)
	if stream == null: return
	var sound
	if location == Vector2.INF:
		sound=AudioStreamPlayer.new()
		sound.process_mode=Node.PROCESS_MODE_ALWAYS
	else:
		sound=AudioStreamPlayer2D.new()
		sound.global_position=location
	sound.bus="UI" if location == Vector2.INF else "SFX"
	sound.stream=stream
	sound.add_to_group("palim_audio_voice")
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()

func _process(_delta: float) -> void:
	for slot in _music.size():
		if _music[slot].playing:
			_music[slot].volume_db = -16 + linear_to_db(maxf(_music_gain[slot] * _duck,0.0001))

## gain: volumen relativo (1 = normal; los niveles usan uno más bajo, música de fondo tenue).
func set_music(stream: AudioStream, gain: float = 1.0) -> void:
	if shutting_down: return
	# La misma pista ya sonando (p. ej. al pasar de una escena a otra): sigue sin reiniciarse; solo ajusta el volumen.
	if stream != null and _music_source == stream and _music[_music_slot].playing:
		if _music_tween: _music_tween.kill()
		_music_tween = create_tween()
		_music_tween.tween_method(_set_music_gain.bind(_music_slot), _music_gain[_music_slot], gain, 0.6)
		return
	_music_source = stream
	if _music_tween: _music_tween.kill()
	if stream == null:
		for slot in _music.size():
			_music[slot].stop()
			_music[slot].stream = null
			_music_gain[slot] = 0
		return
	var old: int = _music_slot
	_music_slot = (old + 1) % 2
	var incoming: AudioStreamPlayer = _music[_music_slot]
	incoming.stop()
	incoming.stream = stream
	if incoming.stream is AudioStreamWAV:
		incoming.stream = stream.duplicate()
		incoming.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		incoming.stream.loop_end = int(stream.get_length()*stream.mix_rate)
	_music_gain[_music_slot] = 0
	incoming.volume_db = -80
	incoming.play()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_method(_set_music_gain.bind(_music_slot),0.0,gain,.6)
	_music_tween.tween_method(_set_music_gain.bind(old),_music_gain[old],0.0,.6)
	_music_tween.chain().tween_callback(func():_music[old].stop();_music[old].stream=null)

## Apaga la música con un fundido (ej. al terminar una cinemática y entrar al nivel).
func fade_out_music(seconds: float = 1.2) -> void:
	if shutting_down: return
	if _music_tween: _music_tween.kill()
	var slot: int = _music_slot
	if not _music[slot].playing: return
	_music_tween = create_tween()
	_music_tween.tween_method(_set_music_gain.bind(slot), _music_gain[slot], 0.0, maxf(seconds, 0.05))
	_music_tween.tween_callback(func(): _music[slot].stop(); _music[slot].stream = null)

func _set_music_gain(value: float, slot: int) -> void:
	_music_gain[slot] = value

func shutdown() -> void:
	shutting_down=true
	if _music_tween: _music_tween.kill()
	_timer.stop()
	_howl_timer.stop()
	if _thunder_timer:_thunder_timer.stop()
	if _hush_tween:_hush_tween.kill()
	for voice in get_tree().get_nodes_in_group("palim_audio_voice"):
		voice.stop()
		voice.stream=null
