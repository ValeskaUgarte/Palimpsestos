extends SceneTree
# Lista los nodos de un nivel (ruta en los argumentos de usuario) con su script y su X.
func _initialize() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var lvl: Node = load(path).instantiate()
	for c in lvl.get_children():
		var s: Script = c.get_script()
		var sp := s.resource_path.get_file() if s != null else ""
		var x := ""
		if c is Node2D:
			x = str((c as Node2D).position)
		print("%s | %s | %s | %s" % [c.name, c.get_class(), sp, x])
	lvl.free()
	quit(0)
