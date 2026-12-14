extends SceneTree
## Extract the notices embedded in the installed engine used to build this binary.
func _initialize() -> void:
	var f:=FileAccess.open("res://../source/Godot-LICENSE.txt",FileAccess.WRITE)
	f.store_line(Engine.get_license_text())
	f.close()
	f=FileAccess.open("res://../source/Godot-thirdparty.txt",FileAccess.WRITE)
	for component in Engine.get_copyright_info():
		f.store_line("\n"+component.name+"\n")
		for item in component.parts:
			for line in item.copyright:f.store_line("Copyright "+line)
			f.store_line("License: "+item.license)
	var licenses:=Engine.get_license_info()
	for key in licenses:
		f.store_line("\n\n"+key+"\n")
		f.store_line(licenses[key])
	f.close()
	print(licenses.size()," built-in license records.")
	quit()
