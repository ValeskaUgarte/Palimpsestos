extends SceneTree
## PUZZLE DE LA COCINA (cuento 3): recorta las piezas de assets/ui/acertijos/cocina/hoja_cocina.png.
## Uso: godot --headless --path . -s tools/recortar_cocina.gd
## Cada pieza sale en su PNG (fondo transparente; el resplandor de color de la hoja se quita).
const D := "res://assets/ui/acertijos/cocina/"
const PAD := 4
const PIEZAS := {
	"receta": Rect2i(20, 96, 256, 392),
	"horno_1": Rect2i(280, 4, 346, 528),
	"horno_2": Rect2i(636, 4, 320, 528),
	"horno_3": Rect2i(964, 4, 344, 528),
	"termometro": Rect2i(1356, 96, 156, 400),
	"bandeja": Rect2i(52, 560, 440, 140),
	"crudo_res": Rect2i(32, 724, 160, 116),
	"crudo_pollo": Rect2i(236, 712, 232, 132),
	"crudo_pescado": Rect2i(484, 708, 208, 128),
	"crudo_manzana": Rect2i(724, 724, 104, 112),
	"crudo_zanahoria": Rect2i(844, 712, 164, 132),
	"crudo_perejil": Rect2i(1048, 728, 112, 108),
	"crudo_queso": Rect2i(1212, 740, 112, 96),
	"crudo_cabrito": Rect2i(1376, 728, 128, 104),
	"plato_res": Rect2i(28, 860, 220, 136),
	"plato_pollo": Rect2i(276, 860, 236, 148),
	"plato_pescado": Rect2i(544, 864, 236, 144),
	"plato_manzana": Rect2i(812, 860, 204, 144),
	"plato_cabrito": Rect2i(1052, 860, 224, 136),
	"plato_zanahoria": Rect2i(1296, 868, 216, 128),
}


func _initialize() -> void:
	var sheet := Image.load_from_file(ProjectSettings.globalize_path(D + "hoja_cocina.png"))
	sheet.convert(Image.FORMAT_RGBA8)
	var full := Rect2i(Vector2i.ZERO, sheet.get_size())
	for key in PIEZAS:
		var rect: Rect2i = (PIEZAS[key] as Rect2i).grow(PAD).intersection(full)
		var piece := sheet.get_region(rect)
		for y in piece.get_height():
			for x in piece.get_width():
				var c := piece.get_pixel(x, y)
				c.a = clampf((c.a - 0.5) / 0.4, 0.0, 1.0)
				piece.set_pixel(x, y, c)
		piece.save_png(ProjectSettings.globalize_path(D + key + ".png"))
	print("COCINA RECORTADA: ", PIEZAS.size(), " piezas")
	quit()
