extends SceneTree

func _initialize() -> void:
	var icon:=FileAccess.get_file_as_string("res://assets/crest.svg")
	var sizes:=[16,24,32,48,64,128,256]
	var images:=[]
	var out:=FileAccess.open("res://assets/crest.ico",FileAccess.WRITE)
	out.store_16(0)
	out.store_16(1)
	out.store_16(sizes.size())
	var offset:=6+sizes.size()*16
	for width in sizes:
		var im:=Image.new()
		im.load_svg_from_string(icon,4.)
		im.resize(width,width,Image.INTERPOLATE_LANCZOS)
		var png:=im.save_png_to_buffer()
		images.append(png)
		out.store_8(int(width)%256)
		out.store_8(int(width)%256)
		out.store_8(0)
		out.store_8(0)
		out.store_16(1)
		out.store_16(32)
		out.store_32(png.size())
		out.store_32(offset)
		offset+=png.size()
	for buf in images:out.store_buffer(buf)
	out.close()
	quit()
