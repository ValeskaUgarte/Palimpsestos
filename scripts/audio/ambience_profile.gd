class_name PalimAmbienceProfile
extends Resource
@export_enum("forest", "stone", "wood", "dirt", "grass", "wet") var surface_type: String = "forest"
@export var loop: AudioStream
@export var events: Array[AudioStream] = []
@export_range(3,120) var minimum_interval: float = 12.0
@export_range(3,120) var maximum_interval: float = 32.0
@export_range(-40,0) var volume_db: float = -18.0

## CAPAS EXTRA (opcionales). Los sonidos van en assets/audio/ambiente/. Si una capa está vacía, simplemente no suena.
@export_group("Viento")
## Bucle de viento que suena siempre debajo del ambiente.
@export var wind_loop: AudioStream
@export_range(-40,6,0.5) var wind_volume_db: float = -16.0

@export_group("Lluvia")
## Bucle de lluvia. Suena SOLO donde llueve en pantalla (rain_zones del nivel) y con la misma intensidad.
@export var rain_loop: AudioStream
@export_range(-40,6,0.5) var rain_volume_db: float = -18.0
## true = la lluvia suena en todo el nivel aunque no tenga zonas de lluvia.
@export var rain_everywhere: bool = false
## Truenos que suenan al azar mientras llueve fuerte (con un relámpago en pantalla).
@export var thunder: Array[AudioStream] = []
@export_range(3,300) var thunder_min_interval: float = 14.0
@export_range(3,300) var thunder_max_interval: float = 38.0
@export_range(-40,6,0.5) var thunder_volume_db: float = -8.0

@export_group("Aullidos")
## Aullido que suena de vez en cuando (al azar entre el mínimo y el máximo).
@export var howl: AudioStream
## Más aullidos para que no se repita siempre el mismo (se elige uno al azar entre todos).
@export var howl_variants: Array[AudioStream] = []
@export_range(3,300) var howl_min_interval: float = 25.0
@export_range(3,300) var howl_max_interval: float = 60.0
@export_range(-40,6,0.5) var howl_volume_db: float = -12.0
## Variación de tono de cada aullido (0 = siempre igual; 0.08 = un poco más grave o agudo cada vez).
@export_range(0.0,0.3,0.01) var howl_pitch_variation: float = 0.08


## Todos los aullidos asignados (sin huecos vacíos).
func howl_streams() -> Array[AudioStream]:
	var result: Array[AudioStream] = []
	if howl != null:result.append(howl)
	for stream in howl_variants:
		if stream != null:result.append(stream)
	return result
