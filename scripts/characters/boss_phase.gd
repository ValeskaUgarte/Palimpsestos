class_name BossPhase
extends Resource
## UNA FASE DE UN JEFE (ver phased_boss.gd). Se crean en el Inspector del jefe, en la lista "phases":
## la primera es como empieza la pelea; cada una de las siguientes empieza con una TRANSFORMACIÓN cuando la vida del
## jefe baja a health_at. Todo lo que está vacío o en 1 deja el valor de la fase anterior.

## Vida (fracción de la máxima) en que empieza esta fase. La primera fase lo ignora.
@export_range(0.05, 0.95, 0.05) var health_at: float = 0.5
## Nombre en la barra de vida grande durante esta fase.
@export var title: String = ""
## Animaciones de esta fase (vacío = sigue con las de la fase anterior).
@export var frames: SpriteFrames
## Animación que se reproduce al transformarse (dentro de "frames"; vacío o inexistente = solo los efectos).
@export var transform_animation: StringName = &"transform"
## Tamaño del jefe en esta fase (1 = como lo dibujan sus animaciones). Durante la transformación crece o se encoge
## de a poco hasta este valor.
@export_range(0.3, 3.0, 0.01) var size_scale: float = 1.0
## Tinte permanente del dibujo en esta fase (blanco = sin tinte).
@export var tint: Color = Color.WHITE
## Color con que late mientras se transforma y color del humo que suelta.
@export var transform_tint: Color = Color(1.6, 0.45, 0.35)
@export var smoke_color: Color = Color(0.22, 0.03, 0.04, 0.85)
## Segundos de temblor antes de cambiar y segundos que dura el crecimiento (si no hay animación de transformación).
@export var tremble_time: float = 1.0
@export var grow_time: float = 1.6
## Multiplicadores respecto a la fase anterior.
@export var speed_multiplier: float = 1.0
@export var damage_multiplier: float = 1.0
@export var reach_multiplier: float = 1.0
## Embiste 1 de cada tantos ataques (0 = no cambia).
@export_range(0, 8) var charge_every: int = 0
## Frase del narrador (arriba de la pantalla) al empezar la fase.
@export var presentation_text: String = ""
## Diálogo al terminar la transformación ("Personaje-texto"; sin guion = narrador).
@export var lines: Array[String] = []
## Enemigos que llama al empezar la fase (p. ej. la guardia de la Reina) y cuántos de cada uno.
@export var summon_scenes: Array[PackedScene] = []
@export_range(0, 6) var summon_count: int = 0
