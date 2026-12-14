extends Node3D
## Coastal flocks. Each bird banks into a wind-driven arc, with gliding phases between wingbeats.
const Road=preload("res://scripts/route.gd")
var skybirds:Array=[]
var feathers:=ShaderMaterial.new()
var elapsed:=0.

func vertex(st:SurfaceTool,p:Vector3,c:Color) -> void:
	st.set_color(c)
	st.set_normal(Vector3.UP)
	st.add_vertex(p)

func quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color) -> void:
	for p in [a,b,c,c,d,a]:vertex(st,p,col)

func bird_mesh() -> Mesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length:=[-.393,-.273,-.228,-.143,.02,.155,.252,.35]
	var radius:=[.005,.029,.063,.058,.084,.067,.031,.014]
	for k in range(length.size()-1):
		for j in 8:
			var a:=TAU*j/8.
			var b:=TAU*(j+1)/8.
			var u:=Vector3(sin(a),cos(a),0.)
			var v:=Vector3(sin(b),cos(b),0.)
			var p:=Vector3(0.,maxf(.0,-length[k]*.194),length[k])
			var q:=Vector3(0.,maxf(.0,-length[k+1]*.194),length[k+1])
			quad(st,p+u*radius[k],p+v*radius[k],q+v*radius[k+1],q+u*radius[k+1],Color("cf8741") if k==0 else Color("e0e0df"))
	var profiles:=[Vector4(.039,.003,-.093,.146),Vector4(.243,.061,-.122,.151),
		Vector4(.382,.049,-.087,.139),Vector4(.536,.027,.017,.148),
		Vector4(.709,.014,.094,.186),Vector4(.841,.0,.2,.206)]
	for side:float in [-1.,1.]:
		for k in range(profiles.size()-1):
			var a:Vector4=profiles[k]
			var b:Vector4=profiles[k+1]
			var plume:=Color("d7d8de") if k<3 else Color("363e48")
			var v0:=Vector3(a.x*side,a.y,a.z)
			var v1:=Vector3(b.x*side,b.y,b.z)
			var v2:=Vector3(b.x*side,b.y-.009,b.w)
			var v3:=Vector3(a.x*side,a.y-.009,a.w)
			var m0:Vector3=lerp(v0,v3,.36)+Vector3.UP*.017
			var m1:Vector3=lerp(v1,v2,.36)+Vector3.UP*.017
			quad(st,v0,v1,m1,m0,plume)
			quad(st,m0,m1,v2,v3,plume.darkened(.12))
		quad(st,Vector3(0.,0.,.13),Vector3(.037*side,0.,.13),Vector3(.123*side,.029,.39),Vector3(0.,.027,.335),Color("e4e4e2"))
	feathers.shader=preload("res://shaders/tern.gdshader")
	st.set_material(feathers)
	return st.commit()

func populate(road:Road) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=81464
	var body:=bird_mesh()
	for s:float in [97.,473.,1282.,1695.,3667.,5391.,5837.,6213.,6720.,7255.,7740.,8332.,9105.,10017.,10752.,11070.,11670.,12318.,12720.,13255.,13911.,14389.,14883.]:
		var mm:=MultiMesh.new()
		mm.mesh=body
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.instance_count=6 if s<200. else rng.randi_range(3,10)
		var school:=MultiMeshInstance3D.new()
		school.layers=9
		school.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		school.multimesh=mm
		var h:=26. if s<200. else rng.randf_range(11.,34.)
		var lateral:=-41. if s<200. else rng.randf_range(-67.,-34.)
		school.position=road.pt(s,lateral,h)
		school.custom_aabb=AABB(Vector3(-74.,-27.,-74.),Vector3(148.,54.,148.))
		school.visible=false
		add_child(school)
		var positions:=[]
		var initial:=rng.randf_range(0.,TAU)
		for k in mm.instance_count:
			positions.append([Vector3(rng.randf_range(-12.,11.),rng.randf_range(-4.2,5.6),rng.randf_range(-13.,12.)),rng.randf_range(.92,1.31),initial+rng.randf_range(-.619,.91),rng.randf_range(15.4,27.3),rng.randf_range(.86,1.16)])
			mm.set_instance_custom_data(k,Color(rng.randf(),rng.randf(),0.,1.))
		skybirds.append([s,school,positions])

func soar(dt:float,s:float) -> void:
	elapsed+=dt
	feathers.set_shader_parameter("flight_time",elapsed)
	for flock in skybirds:
		var group:MultiMeshInstance3D=flock[1]
		group.visible=absf(s-flock[0])<355.
		if not group.visible:continue
		var mm:=group.multimesh
		for i in mm.instance_count:
			var data:Array=flock[2][i]
			var a:float=data[2]+elapsed*.422*data[4]
			var p:Vector3=data[0]+Vector3(cos(a)*data[3],2.17*sin(a*1.47)+.81*sin(3.5*a),sin(a)*data[3])
			var b:=Basis.from_euler(Vector3(.09*cos(a*1.47),PI-a,-.24+.13*sin(2.3*a)))
			mm.set_instance_transform(i,Transform3D(b.scaled(Vector3.ONE*data[1]),p))
