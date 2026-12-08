extends Sprite2D
## Dibujo que gira sobre su centro (la rueda de la rueca). Velocidad en vueltas por segundo; 0 = quieta.
@export var turns_per_second: float = 0.35
## true = gira solo cuando hay un diálogo abierto o el jugador está cerca (la vieja hila mientras habla).
@export var spin_always: bool = true


func _process(delta: float) -> void:
	if spin_always or DialogueManager.visible:
		rotation += TAU * turns_per_second * delta
