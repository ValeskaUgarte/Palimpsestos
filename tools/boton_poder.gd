extends SceneTree
## BOTÓN TÁCTIL DEL PODER (el lobo), desde assets/ui/tactil/poder_original.png.
## Uso: godot --headless --path . -s tools/boton_poder.gd
## Saca poder.png (normal) y poder_pulsado.png (más oscuro), a 300 px como los otros botones.
const D := "res://assets/ui/tactil/"

func _initialize() -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(D + "poder_original.png"))
	img.convert(Image.FORMAT_RGBA8)
	img.resize(300, int(300.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path(D + "poder.png"))
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c.r * 0.6, c.g * 0.6, c.b * 0.6, c.a))
	img.save_png(ProjectSettings.globalize_path(D + "poder_pulsado.png"))
	print("BOTON PODER LISTO")
	quit()
