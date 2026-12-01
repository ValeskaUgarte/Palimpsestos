class_name CinematicShot
extends Resource
## UN PLANO DE CINEMÁTICA (intro, final...). Se crea en el Inspector del CinematicPlayer, dentro de la lista "shots".
## Cada plano muestra una animación (SpriteFrames hecho con tools/gif_to_frames.py) o una imagen fija,
## con un texto de narración, sonido opcional, fundidos y un zoom/paneo lento (Ken Burns).

@export_group("Imagen")
## Animación de cuadros PNG (sale de convertir un GIF). Si está vacía se usa "still".
@export var frames: SpriteFrames
## Animación del SpriteFrames que se reproduce. Vacío = la primera que tenga.
@export var animation: StringName = &"default"
## Cuadros por segundo. 0 = usa la velocidad guardada en el SpriteFrames (la del GIF).
@export_range(0.0, 60.0, 0.5) var fps_override: float = 0.0
## true = la animación vuelve a empezar mientras dura el plano. false = se queda en el último cuadro.
@export var loop_frames: bool = true
## Imagen fija (se usa si no hay "frames").
@export var still: Texture2D
## Cubrir = llena la pantalla (recorta bordes). Contener = se ve entera (con fondo a los lados).
@export_enum("Cubrir pantalla", "Contener") var fit: int = 0
## Color del fondo detrás de la imagen (se ve con "Contener").
@export var background_color: Color = Color(0.02, 0.016, 0.022, 1)

@export_group("Tiempo")
## Segundos que dura el plano, fundidos incluidos. 0 = automático (lo que tarde la animación o la lectura del texto).
@export_range(0.0, 60.0, 0.1) var duration: float = 6.0
## Segundos de fundido desde negro al empezar el plano.
@export_range(0.0, 5.0, 0.05) var fade_in: float = 0.8
## Segundos de fundido a negro al terminar el plano.
@export_range(0.0, 5.0, 0.05) var fade_out: float = 0.8

@export_group("Texto")
## Narración del plano (puede tener varias líneas). Vacío = sin texto.
@export_multiline var text: String = ""
@export_enum("Abajo", "Centro", "Arriba") var text_position: int = 0
## Letras por segundo (efecto máquina de escribir). 0 = el texto entero aparece con un fundido.
@export_range(0.0, 120.0, 1.0) var text_speed: float = 38.0
## Segundos que espera el texto antes de empezar a aparecer (desde el inicio del plano).
@export_range(0.0, 10.0, 0.05) var text_delay: float = 0.5

@export_group("Sonido")
## Sonido o voz del plano (opcional).
@export var audio: AudioStream
@export_range(-40.0, 6.0, 0.5) var audio_volume_db: float = 0.0
## true = el sonido se corta al pasar al plano siguiente.
@export var stop_audio_at_end: bool = true

@export_group("Movimiento (Ken Burns)")
## Activa un zoom/paneo lento durante el plano.
@export var ken_burns: bool = false
## Zoom al empezar y al terminar (1 = tamaño normal).
@export_range(1.0, 2.0, 0.01) var zoom_from: float = 1.0
@export_range(1.0, 2.0, 0.01) var zoom_to: float = 1.08
## Desplazamiento en píxeles de pantalla al empezar y al terminar (ej. (-40, 0) mueve la imagen a la izquierda).
@export var pan_from: Vector2 = Vector2.ZERO
@export var pan_to: Vector2 = Vector2.ZERO


## Animación que se usa (la indicada, o la primera del SpriteFrames). "" si no hay cuadros.
func animation_name() -> StringName:
	if frames == null:
		return &""
	if animation != &"" and frames.has_animation(animation) and frames.get_frame_count(animation) > 0:
		return animation
	for anim in frames.get_animation_names():
		if frames.get_frame_count(anim) > 0:
			return anim
	return &""


## Cuadros por segundo efectivos de la animación.
func frames_per_second() -> float:
	if fps_override > 0.0:
		return fps_override
	var anim := animation_name()
	if anim == &"":
		return 10.0
	var speed := frames.get_animation_speed(anim)
	return speed if speed > 0.0 else 10.0


## Segundos que tarda una vuelta completa de la animación (0 si no hay).
func animation_length() -> float:
	var anim := animation_name()
	if anim == &"":
		return 0.0
	var total := 0.0
	for index in frames.get_frame_count(anim):
		total += frames.get_frame_duration(anim, index)
	return total / frames_per_second()


## Duración real del plano: la exportada, o una automática si es 0.
func total_duration() -> float:
	if duration > 0.0:
		return maxf(duration, fade_in + fade_out + 0.1)
	var reading := 0.0
	if not text.is_empty():
		var typing := float(text.length()) / text_speed if text_speed > 0.0 else 0.8
		reading = text_delay + typing + 2.5 + float(text.length()) * 0.03
	return maxf(maxf(animation_length(), reading), 3.0) + fade_out
