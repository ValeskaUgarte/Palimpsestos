extends SceneTree
## LOGO DE VALKYRA STUDIO, desde la hoja con los logos (assets/ui/valkyra/logos_original.png).
## Uso: godot --headless --path . -s tools/logo_valkyra.gd
## El logo original trae un resplandor claro de fondo que lo hacía ilegible. Aquí se separa el dibujo (letras, ala,
## espada y cinta, que tienen detalle) del resplandor (liso), y el resplandor queda transparente.
## Saca:
##   valkyra_sello.png  → versión oscura, como tinta, para los créditos sobre el pergamino.
##   valkyra_icono.png  → cuadrado 512x512 negro con el logo claro: pantalla de inicio del celular (Android).
const D := "res://assets/ui/valkyra/"
## Parte de la hoja con el logo de Valkyra (en píxeles de la imagen).
const RECORTE := Rect2i(150, 470, 1240, 554)
## Detalle mínimo y pleno (desviación de brillo alrededor del píxel) para considerarlo dibujo.
const DETALLE_MIN := 0.035
const DETALLE_MAX := 0.08
## Gota de sangre del logo de Palimpsestos que asoma arriba del recorte (se borra).
const GOTA := Rect2i(520, 0, 280, 70)


func _blur(img: Image, factor: int) -> Image:
	var out := img.duplicate() as Image
	var w := img.get_width()
	var h := img.get_height()
	out.resize(maxi(1, w / factor), maxi(1, h / factor), Image.INTERPOLATE_BILINEAR)
	out.resize(w, h, Image.INTERPOLATE_BILINEAR)
	return out


func _initialize() -> void:
	var src := Image.load_from_file(ProjectSettings.globalize_path(D + "logos_original.png"))
	src.convert(Image.FORMAT_RGBA8)
	var logo := src.get_region(RECORTE)
	var w := logo.get_width()
	var h := logo.get_height()
	# Brillo y brillo² promediados en la vecindad → cuánto detalle hay alrededor de cada píxel.
	var lum := Image.create(w, h, false, Image.FORMAT_RGF)
	for y in h:
		for x in w:
			var l := logo.get_pixel(x, y).get_luminance()
			lum.set_pixel(x, y, Color(l, l * l, 0))
	var mean := _blur(lum, 6)
	var mask := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var m := mean.get_pixel(x, y)
			var detail := sqrt(maxf(0.0, m.g - m.r * m.r))
			var v := clampf((detail - DETALLE_MIN) / (DETALLE_MAX - DETALLE_MIN), 0.0, 1.0)
			var c := logo.get_pixel(x, y)
			# La cinta roja es más lisa: cuenta también por su color (solo donde hay algo de detalle, no en el halo rojo).
			if detail > DETALLE_MIN * 0.6:
				v = maxf(v, clampf((c.r - (c.g + c.b) * 0.5 - 0.12) / 0.1, 0.0, 1.0))
			if GOTA.has_point(Vector2i(x, y)):
				v = 0.0
			mask.set_pixel(x, y, Color(v, v, v))
	mask = _blur(mask, 3)
	var clean := logo.duplicate() as Image
	for y in h:
		for x in w:
			var c := clean.get_pixel(x, y)
			c.a = clampf(mask.get_pixel(x, y).r * 1.4, 0.0, 1.0)
			clean.set_pixel(x, y, c)
	# Sello para el pergamino: el mismo dibujo, oscurecido como tinta.
	var ink := clean.duplicate() as Image
	for y in h:
		for x in w:
			var c := ink.get_pixel(x, y)
			ink.set_pixel(x, y, Color(c.r * 0.38, c.g * 0.3, c.b * 0.26, c.a))
	ink.save_png(ProjectSettings.globalize_path(D + "valkyra_sello.png"))
	# Ícono de la pantalla de inicio: el celular lo recorta en un círculo (2/3 del cuadro); el logo cabe dentro.
	var icono := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	icono.fill(Color(0, 0, 0, 1))
	var ancho := 360
	var alto := int(float(ancho) * float(h) / float(w))
	var small := clean.duplicate() as Image
	small.resize(ancho, alto, Image.INTERPOLATE_LANCZOS)
	icono.blend_rect(small, Rect2i(Vector2i.ZERO, small.get_size()), Vector2i((512 - ancho) / 2, (512 - alto) / 2))
	icono.save_png(ProjectSettings.globalize_path(D + "valkyra_icono.png"))
	print("LOGO LISTO ", logo.get_size())
	quit()
