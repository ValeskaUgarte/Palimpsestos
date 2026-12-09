extends SceneTree
## LOGO DE VALKYRA STUDIO, desde la hoja con los logos (assets/ui/valkyra/logos_original.png).
## Uso: godot --headless --path . -s tools/logo_valkyra.gd
## Saca:
##   valkyra_sello.png  → el logo de Valkyra con los bordes desvanecidos (óvalo), para los créditos sobre el pergamino.
##   valkyra_icono.png  → cuadrado 512x512 con fondo negro y el logo dentro del círculo central: la pantalla de inicio
##                         de Android (12 o más) muestra el ícono del proyecto recortado en un círculo.
const D := "res://assets/ui/valkyra/"
## Parte de la hoja con el logo de Valkyra (en píxeles de la imagen).
const RECORTE := Rect2i(150, 470, 1240, 554)


func _initialize() -> void:
	var src := Image.load_from_file(ProjectSettings.globalize_path(D + "logos_original.png"))
	src.convert(Image.FORMAT_RGBA8)
	var logo := src.get_region(RECORTE)
	# Sello: óvalo que se desvanece hacia los bordes.
	var sello := logo.duplicate() as Image
	var w := sello.get_width()
	var h := sello.get_height()
	for y in h:
		for x in w:
			var dx := (float(x) - w * 0.5) / (w * 0.5)
			var dy := (float(y) - h * 0.5) / (h * 0.5)
			var r := sqrt(dx * dx + dy * dy)
			var c := sello.get_pixel(x, y)
			c.a = clampf((1.0 - r) / 0.3, 0.0, 1.0)
			sello.set_pixel(x, y, c)
	sello.save_png(ProjectSettings.globalize_path(D + "valkyra_sello.png"))
	# Ícono: fondo negro; el logo cabe en el círculo visible (2/3 del cuadro).
	var icono := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	icono.fill(Color(0, 0, 0, 1))
	var ancho := 380
	var alto := int(float(ancho) * float(logo.get_height()) / float(logo.get_width()))
	var chico := sello.duplicate() as Image
	chico.resize(ancho, alto, Image.INTERPOLATE_LANCZOS)
	icono.blend_rect(chico, Rect2i(Vector2i.ZERO, chico.get_size()), Vector2i((512 - ancho) / 2, (512 - alto) / 2))
	icono.save_png(ProjectSettings.globalize_path(D + "valkyra_icono.png"))
	print("LOGO LISTO ", logo.get_size())
	quit()
