extends SceneTree
## Revisa que ninguna escena o recurso que SÍ se exporta use archivos de carpetas excluidas del APK / EXE
## (export_presets.cfg → exclude_filter). Si pasa, en el celular esa escena no carga (así quedó cerrada la hilandería).
## Uso: godot --headless --path . -s tests/export_excluded_refs.gd

func _initialize() -> void:
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	var filters: Array = []
	for section in presets.get_sections():
		if section.ends_with(".options") or not presets.has_section_key(section, "exclude_filter"):
			continue
		if str(presets.get_value(section, "platform", "")) in ["Android", "Windows Desktop"]:
			for part in str(presets.get_value(section, "exclude_filter", "")).split(",", false):
				if not filters.has(part.strip_edges()):
					filters.append(part.strip_edges())
	var failures: Array = []
	_scan("res://", filters, failures)
	for line in failures:
		print("FALLA ", line)
	print("referencias a archivos excluidos: ", failures.size())
	quit(1 if failures.size() > 0 else 0)


func _excluded(path: String, filters: Array) -> bool:
	var relative := path.trim_prefix("res://")
	for filter in filters:
		if relative.match(filter):
			return true
	return false


func _scan(dir_path: String, filters: Array, failures: Array) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		if sub.begins_with("."):
			continue
		_scan(dir_path.path_join(sub), filters, failures)
	for file in dir.get_files():
		if not (file.ends_with(".tscn") or file.ends_with(".tres") or file.ends_with(".gd")):
			continue
		var path := dir_path.path_join(file)
		if _excluded(path, filters):
			continue
		var text := FileAccess.get_file_as_string(path)
		var at := text.find("res://")
		while at >= 0:
			var end := at
			while end < text.length() and not text[end] in ["\"", "'", ")", " ", "\n"]:
				end += 1
			var ref := text.substr(at, end - at)
			if _excluded(ref, filters) and not ref.ends_with("/"):
				failures.append(path + " → " + ref)
			at = text.find("res://", end)
