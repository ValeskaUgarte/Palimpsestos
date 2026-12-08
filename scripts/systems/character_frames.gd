@tool
class_name CharacterFrames
extends SpriteFrames
## ANIMACIONES DE UN PERSONAJE (jugables, NPC, enemigos, aldeanos y animales).
##
## Es un SpriteFrames normal: se edita igual en el panel "SpriteFrames" de abajo. Al hacer clic en el recurso (en el
## Inspector, propiedad "Sprite Frames" del nodo de animación) aparecen estas propiedades. EL TAMAÑO Y LA POSICIÓN SE
## DECIDEN SOLO AQUÍ: el juego no mide ni corrige los dibujos, aplica estos números tal cual, igual en todos los cuadros.
##
##   sprite_scale      → tamaño del personaje entero (escala de los dibujos). Cambiarlo agranda o achica TODAS las
##                       animaciones a la vez.
##   animation_scale   → tamaño de cada animación respecto a sprite_scale (nombre → número, 1 = igual). Ej. si en la hoja
##                       de la patada el personaje está dibujado más chico, {"kick": 1.2} lo agranda solo en la patada.
##   animation_feet    → píxel de la hoja (dentro de un cuadro, contado desde su esquina superior izquierda) donde están
##                       los pies del personaje en cada animación (nombre → Vector2). Ese punto se apoya en el suelo.
##                       Si una animación se ve flotando, aumenta la Y; si se ve hundida, bájala.
##   frame_feet        → lo mismo pero cuadro por cuadro (nombre → lista de Vector2). Para la muerte (el cuerpo cae al
##                       suelo) y para hojas con cuadros recortados de distinto tamaño.
##   animation_offset  → corrimiento fino en píxeles de pantalla por animación (X positivo = hacia donde mira).
##   knockdown_start_frame → cuadro de "death" desde el que empieza la caída (solo se usa el tramo final)
##   knockdown_frame   → cuadro de la animación "death" en que queda en el suelo al caer por un golpe fuerte
##                       (cae hasta ese cuadro y se levanta). -1 = la mitad de la animación.
##
## Si sprite_scale es 0 se usa el ajuste antiguo (character_height).

## Tamaño del personaje entero (escala de todos los dibujos). 0 = ajuste antiguo con character_height.
@export_range(0.0, 10.0, 0.001, "or_greater") var sprite_scale: float = 0.0:
	set(value):
		sprite_scale = value
		emit_changed()
## Tamaño de cada animación respecto a sprite_scale (nombre de la animación → número). Las que no estén usan 1.
@export var animation_scale: Dictionary = {}:
	set(value):
		animation_scale = value
		emit_changed()
## Píxel de la hoja donde están los pies en cada animación (nombre → Vector2, dentro de un cuadro). Sin valor = centro
## abajo del cuadro.
@export var animation_feet: Dictionary = {}:
	set(value):
		animation_feet = value
		emit_changed()
## Pies cuadro por cuadro, solo para animaciones cuyos cuadros están recortados de distinto tamaño o donde el cuerpo
## baja al suelo (ej. "death"): nombre → lista de Vector2, uno por cuadro, en píxeles de ese cuadro. Si una animación
## está aquí, manda sobre animation_feet.
@export var frame_feet: Dictionary = {}:
	set(value):
		frame_feet = value
		emit_changed()
## Tamaño cuadro por cuadro (nombre → lista de números, 1 = igual), multiplicado sobre animation_scale. Sirve para
## animaciones donde el personaje CRECE o se encoge (ej. "transform" de la bruja: empieza del tamaño de la vieja y
## termina del tamaño del monstruo). Si la lista es más corta que la animación, los cuadros que faltan usan el último valor.
@export var frame_scale: Dictionary = {}:
	set(value):
		frame_scale = value
		emit_changed()
## Corrimiento fino en píxeles de pantalla por animación (nombre → Vector2). X positivo = hacia donde mira.
@export var animation_offset: Dictionary = {}:
	set(value):
		animation_offset = value
		emit_changed()
## Cuadro de "death" en que el personaje queda en el suelo al caer por un golpe fuerte (-1 = la mitad).
@export var knockdown_frame: int = -1
## Cuadro de la animación "death" desde el que EMPIEZA la caída por un golpe muy fuerte (-1 = automático: la mitad del camino
## hasta knockdown_frame). Solo se usa la parte final de "death" (caer de espaldas y quedar en el suelo): no se ve como morir.
## Al levantarse, los cuadros se reproducen al revés hasta este mismo cuadro.
@export var knockdown_start_frame: int = -1
## ENEMIGOS: cuadro de la animación "attack" en que el golpe pega (-1 = el tercero, como siempre).
## Los cuadros anteriores se reparten en la preparación y los siguientes en la recuperación; así un ataque puede
## tener 4 cuadros (preparación, preparación, golpe, recuperación) o muchos más (ej. el cuervo).
@export var attack_contact_frame: int = -1
## AJUSTE ANTIGUO (solo si sprite_scale es 0): alto en pantalla (px) de la figura de pie.
@export_range(0.0, 900.0, 1.0, "or_greater") var character_height: float = 0.0:
	set(value):
		character_height = value
		emit_changed()


func scale_of(animation: StringName) -> float:
	return float(animation_scale.get(String(animation), 1.0))


func offset_of(animation: StringName) -> Vector2:
	var value: Variant = animation_offset.get(String(animation), Vector2.ZERO)
	return value if value is Vector2 else Vector2.ZERO


## true si el tamaño y los pies vienen escritos en el Inspector (sprite_scale > 0).
func uses_editor_pose() -> bool:
	return sprite_scale > 0.0


## Cuadros de una animación (el salto) en que el dibujo está en el aire, según frame_feet: los pies más arriba que en el
## cuadro 0. Devuelve Vector2i(primero, último) o (-1, -1) si no tiene pies por cuadro.
func air_frames(animation: StringName = &"jump") -> Vector2i:
	var list: Variant = frame_feet.get(String(animation), null)
	if not (list is Array) or list.size() < 2 or not (list[0] is Vector2):
		return Vector2i(-1, -1)
	var ground: float = (list[0] as Vector2).y
	var first := -1
	var last := -1
	for i in list.size():
		if list[i] is Vector2 and (list[i] as Vector2).y < ground - 12.0:
			if first < 0:
				first = i
			last = i
	return Vector2i(first, last)


## Escala final de una animación (sprite_scale × animation_scale × frame_scale del cuadro, si lo hay).
func pose_scale(animation: StringName, frame: int = -1) -> float:
	return sprite_scale * scale_of(animation) * frame_scale_of(animation, frame)


## Multiplicador de tamaño de un cuadro (frame_scale). 1 si la animación no lo tiene.
func frame_scale_of(animation: StringName, frame: int) -> float:
	if frame < 0:
		return 1.0
	var list: Variant = frame_scale.get(String(animation), null)
	if not (list is Array or list is PackedFloat32Array or list is PackedFloat64Array) or list.size() == 0:
		return 1.0
	return float(list[mini(frame, list.size() - 1)])


## Pies de una animación en píxeles del cuadro (o el centro de abajo del cuadro si no hay valor).
## Si la animación tiene pies por cuadro (frame_feet), se usa el del cuadro pedido.
func feet_of(animation: StringName, frame_size: Vector2, frame: int = -1) -> Vector2:
	if frame >= 0:
		var list: Variant = frame_feet.get(String(animation), null)
		if (list is Array or list is PackedVector2Array) and frame < list.size() and list[frame] is Vector2:
			return list[frame]
	var value: Variant = animation_feet.get(String(animation), null)
	if value is Vector2:
		return value
	return Vector2(frame_size.x * 0.5, frame_size.y)
