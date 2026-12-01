class_name SequenceStep
extends Resource
## UN PASO DE UNA ESCENA GUIONIZADA (ScriptedSequence). Se crea en el Inspector, dentro de la lista "steps".
## Las rutas (actor, target) se cuentan desde el nodo de la secuencia: un NPC hermano se escribe "../Padre".
##
##   DECIR          → muestra lines (formato "Personaje-texto"; sin guion = narrador) y espera a que se lean.
##   CAMINAR/CORRER → el actor va hasta la X del mundo "x" a "speed" px/s. Con wait_until_done = false los
##                    siguientes pasos empiezan mientras camina (así el padre y los niños caminan juntos).
##   ESPERAR_LLEGADA→ espera a que el actor termine su caminata.
##   MIRAR          → el actor mira hacia target (o hacia x: 1 derecha, -1 izquierda si no hay target).
##   ESPERAR        → pausa de "seconds" segundos.
##   OCULTAR/MOSTRAR→ esconde o muestra al actor (con fundido de "seconds").
##   CAMARA         → la cámara de la escena va hasta target (o hasta x) en "seconds", con acercamiento "zoom".
##   CAMARA_JUEGO   → la cámara vuelve a la del jugador.
##   ANIMACION      → el actor reproduce la animación "clip".
##   BANDERA        → marca la bandera "flag" del progreso (GameSession).
##   APARECER_GRUPO → aparecen Elliot y sus compañeros (si la secuencia los tenía ocultos).
##   TITULO         → escribe "lines[0]" en la presentación del capítulo (la línea de arriba).
##   PELEA          → el enemigo "actor" (dormido) despierta y va a atacar al grupo.
##   TEMBLOR        → la pantalla tiembla "seconds" segundos con fuerza "zoom" (px; ej. 18 = terremoto).
##   CAER           → el actor cae al suelo (animación "death" si la tiene; si no, se tumba).
##   FUNDIDO_NEGRO  → la pantalla se pone negra en "seconds" segundos (y se queda negra).
##   VIAJAR         → pasa a la escena "scene_path" (ej. el fin de capítulo).

enum Action { DECIR, CAMINAR, CORRER, ESPERAR_LLEGADA, MIRAR, ESPERAR, OCULTAR, MOSTRAR, CAMARA, CAMARA_JUEGO, ANIMACION, BANDERA, APARECER_GRUPO, TITULO, PELEA, TEMBLOR, CAER, FUNDIDO_NEGRO, VIAJAR }

@export var action: Action = Action.DECIR
@export var actor: NodePath
@export var lines: Array[String] = []
## CAMINAR/CORRER: X de destino en el mundo. MIRAR sin target: 1 = derecha, -1 = izquierda. CAMARA sin target: X a mirar.
@export var x: float = 0.0
@export var target: NodePath
@export var seconds: float = 1.0
@export var speed: float = 90.0
@export var wait_until_done: bool = true
@export var clip: StringName = &""
@export var flag: String = ""
## CAMARA: acercamiento respecto al encuadre normal del juego (1 = igual, 1.3 = más cerca).
@export var zoom: float = 1.0
## VIAJAR: escena de destino.
@export_file("*.tscn") var scene_path: String = ""
