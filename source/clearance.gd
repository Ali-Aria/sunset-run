extends SceneTree
## Check the path against the oriented bounds of every instanced civil structure.
## This runs with a real graphics device and --script <absolute path to this file>.
const Road=preload("res://scripts/route.gd")
const Coast=preload("res://scripts/coast.gd")
const Civil=preload("res://scripts/landmarks.gd")
var rd:=Road.new()
var way:=PackedVector3Array()
var edges:=PackedVector3Array()
var z_axis:=PackedFloat64Array()
var checked:=0
var total:=0
var failures:=0
var thin:={}

func _initialize() -> void:
	call_deferred("check")

func check()->void:
	var coast:=Coast.new()
	root.add_child(coast)
	coast.road=rd
	var features:=Civil.new()
	coast.add_child(features)
	features.create(coast)
	var calibration:=OS.get_cmdline_user_args().has("--calibrate")
	if calibration:
		features.begin("Calibration")
		features.block(13018.,0.,-15.,10.46,32.,6.83,"pier")
		features.done()
	for i in range(14911):
		way.append(rd.pt(i))
		edges.append(rd.pt(i,1.)-way[i])
		z_axis.append(-way[i].z)
	for obj in features.find_children("*","MultiMeshInstance3D",true,false):
		if obj.get_parent()==features.birds:continue
		var mm:MultiMesh=obj.multimesh
		var bound:=mm.mesh.get_aabb()
		for n in mm.instance_count:
			total+=1
			var pose:Transform3D=obj.global_transform*mm.get_instance_transform(n)
			var extent:=pose*bound
			if obj.get_parent().name=="Calibration":print("Test pier ",pose," world bounds ",extent)
			var start:=maxi(0,z_axis.bsearch(-extent.end.z-5.)-1)
			var last:=mini(14910,z_axis.bsearch(-extent.position.z+5.)+1)
			if absf(pose.basis.determinant())<.0000001:
				thin[str(obj.get_parent().name)+"/"+str(obj.name)]=true
				continue
			var inv:=pose.affine_inverse()
			var bad:=false
			for i in range(start,last+1):
				var p:=way[i]
				if p.x<extent.position.x-4.66 or p.x>extent.end.x+4.66 or p.y<extent.position.y-2.1 or p.y>extent.end.y+.14:continue
				checked+=1
				for j in range(-10,11):
					var pt:=p+edges[i]*(.44*j)
					for h:float in [.09,.41,.95,1.25,1.86]:
						if bound.has_point(inv*(pt+Vector3.UP*h)):
							print("WARNING ",obj.get_parent().name," ",obj.name," element ",n," at m ",i," offset ",j*.44," height ",h)
							failures+=1
							bad=true
							break
					if bad:break
				if bad:break
	if checked==0:push_error("Requires a rendering device to read instance transforms.")
	print("Zero-volume detail excluded ",thin)
	print("Scanned 14,911 cross-sections, ",total," structural instances, ",checked," candidates. Intersections ",failures)
	coast.queue_free()
	quit(0 if checked>0 and failures==(1 if calibration else 0) else 1)
