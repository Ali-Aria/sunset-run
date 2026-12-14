extends Node3D
## Civil structures, islands and settlements in route coordinates, instanced per district.
const Road=preload("res://scripts/route.gd")
const Coast=preload("res://scripts/coast.gd")
var road:Road
var coast:Coast
var rng:=RandomNumberGenerator.new()
var batches:={}
var palette:={}
var pieces:={}
var group_name:=""
var group_radius:=1900.
var anchor:Node3D
var turbines:Array[Node3D]=[]
var windsocks:Array[Node3D]=[]
var beacon:Node3D
var lantern:MeshInstance3D
var beacon_lens:StandardMaterial3D
var lamps:Array[OmniLight3D]=[]
var ships:Array=[]
var birds:=preload("res://scripts/terns.gd").new()
var time:=0.

func create(c:Coast) -> void:
	coast=c
	road=c.road
	name="Landmarks"
	rng.seed=27971
	palette={
		"iron":c.std("8f3521",.46,.41), "paint":c.std("cc4b25",.49,.31),
		"rim":c.std("e77945",.41,.48),"shade":c.std("55261c",.52,.4),
		"foot":c.concrete("a69c91",2.7),"pier":c.concrete("c8b9a0",2.2),
		"ivory":c.std("e2d8bc",.67,.15),"stone":c.std("998a78",.79,.05),
		"wire":c.std("4a4541",.42,.58),"aluminum":c.std("a6a29b",.4,.69),
		"lead":c.std("2c3135",.47,.28),"brown":c.std("57382b",.78,.1),
		"guard":c.std("898781",.51,.41), "black":c.std("161b1e",.45,.17),
		"traffic":c.std("ff3314",.3,.11,2.6), "sodium":c.std("ffb364",.36,.22,3.1),
		"white":c.std("f9eee0",.27,.18,1.7),"green":c.std("32f48a",.24,.11,1.8),
		"amber":c.std("ec941c",.44,.16,.21),"marine":c.std("223943",.28,.44),
		"zinc":c.std("565d5e",.32,.7),"window":c.std("40515a",.138,.46),
		"yellow":c.std("e4ae63",.68,.1),"steel":c.std("526a76",.7,.2),
		"sail":c.std("e5d5b1",.86,.02),"roof":c.std("6a3b2a",.78,.086),
		"sage":c.std("729088",.62,.07),"ceramic":c.std("d0bf9b",.63,.03),
		"chalk":c.std("e9dfcb",.71,.06),"red":c.std("9c2a22",.51,.12),
		"turquoise":c.std("417c81",.54,.1),"cyan":c.std("78f5ff",.42,.16,1.38)}
	for key in ["chalk","ceramic","sage","steel","ivory","iron","turquoise","roof","red","zinc","marine"]:
		var pc:Color=palette[key].albedo_color.srgb_to_linear()
		for suffix in ["Wall","Tiles","Mortar"]:
			palette[key+suffix]=c.shader("siding",{"pigment":Vector3(pc.r,pc.g,pc.b),"slate":suffix=="Tiles","plaster":suffix=="Mortar","dye":c.PBR+"breakup.png","stone":c.PBR+"concrete_wall_004_diff_1k.jpg"})
	causeway()
	iron_sound()
	bridge_wind()
	viaduct()
	tunnel()
	utility_lines()
	wind_farm()
	village()
	lighthouse()
	fleet()
	add_child(birds)
	birds.populate(road)

func begin(tag:String,radius:=1650.,parent:Node3D=null) -> void:
	batches={}
	pieces={}
	group_name=tag
	group_radius=radius
	anchor=parent if parent else self
func done() -> void:
	var root:=Node3D.new()
	root.name=group_name
	anchor.add_child(root)
	for k in batches:
		var data:Array=batches[k]
		if data.is_empty():continue
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=pieces[k]
		mm.instance_count=data.size()
		for j in data.size():mm.set_instance_transform(j,data[j])
		var body:=MultiMeshInstance3D.new()
		body.name=k.replace(":","_")
		body.multimesh=mm
		if group_name in ["Offshore","Harbour Buoys","Windward","Rotor","Beacon Point","Saltwater Arch","Lumen Causeway"] or group_name.begins_with("Iron Sound"):
			body.layers=17
		body.visibility_range_end=group_radius
		if k.begins_with("small") or k.begins_with("light") or k.ends_with(":traffic") or k.ends_with(":wire") or k.ends_with(":white"):
			body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(body)
	batches={}
	pieces={}
func place(kind:String,id:String,p:Vector3,rot:Basis,scale:Vector3) -> void:
	var key:=kind+":"+id
	if not batches.has(key):
		batches[key]=[]
		var m:Mesh
		if kind=="gable":
			var st:=SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for side:float in [-1.,1.]:
				var corners:=[Vector3(-.5,0.,.49*side),Vector3(0.,1.,.49*side),Vector3(.5,0.,.49*side)]
				for i in ([0,1,2] if side>0. else [0,2,1]):
					st.set_normal(Vector3(0.,0.,side))
					st.add_vertex(corners[i])
			st.set_material(palette[id])
			m=st.commit()
		elif kind in ["box","small","light"]:
			m=BoxMesh.new()
		elif kind=="ball":
			var ball:=SphereMesh.new()
			ball.radial_segments=12
			ball.rings=5
			m=ball
		else:
			var tube:=CylinderMesh.new()
			tube.top_radius=.5
			tube.bottom_radius=.5
			tube.height=1.
			tube.radial_segments=8 if kind=="rod" else 20
			tube.rings=1
			if kind=="taper":tube.top_radius=.31
			if kind=="cone":tube.top_radius=.017
			m=tube
		if m is PrimitiveMesh:m.material=palette[id]
		pieces[key]=m
	batches[key].append(Transform3D(rot*Basis.from_scale(scale),p))
func box(p:Vector3,dims:Vector3,id:String,yaw:=0.,roll:=0.,pitch:=0.,kind:="box") -> void:
	place(kind,id,p,Basis.from_euler(Vector3(pitch,yaw,roll)),dims)
func cyl(p:Vector3,width:float,h:float,id:String,kind:="column") -> void:
	place(kind,id,p,Basis.IDENTITY,Vector3(width,h,width))
func beam(a:Vector3,b:Vector3,w:float,id:String,thickness:=-1.,kind:="box") -> void:
	var delta:=b-a
	if delta.length_squared()<.00001:return
	var dir:=delta.normalized()
	var aux:=Vector3.FORWARD if absf(dir.z)<.975 else Vector3.RIGHT
	var side:=dir.cross(aux).normalized()
	var forward:=side.cross(dir).normalized()
	var mat:=Basis(side,dir,forward)
	place(kind,id,(a+b)*.5,mat,Vector3(w,delta.length()+.006,w if thickness<0. else thickness))
func rod(a:Vector3,b:Vector3,w:float,id:String) -> void:
	beam(a,b,w,id,w,"rod")
func at(s:float,x:float,h:float) -> Vector3:
	return road.pt(s,x,h)
func block(s:float,x:float,h:float,w:float,height:float,length:float,id:String,yaw_offset:=0.,roll:=0.,pitch:=0.) -> void:
	box(at(s,x,h),Vector3(w,height,length),id,-road.heading(s)+yaw_offset,roll,pitch)
func plank(s1:float,x1:float,h1:float,s2:float,x2:float,h2:float,w:float,id:String,d:=-1.) -> void:
	beam(at(s1,x1,h1),at(s2,x2,h2),w,id,d)
func cable(s1:float,x1:float,h1:float,s2:float,x2:float,h2:float,w:float,id:String) -> void:
	rod(at(s1,x1,h1),at(s2,x2,h2),w,id)
func road_lamp(s:float,x:float,h:float,bent:=true) -> void:
	var d:=-signf(x)
	var end:=x+d*(2.48 if bent else .57)
	cable(s,x,-.31,s,x,h-.62,.148,"zinc")
	cable(s,x,.0,s,x,1.2,.232,"lead")
	cable(s,x,h-.62,s,x+.19*d,h-.18,.139,"zinc")
	cable(s,x+.19*d,h-.18,s,x+.57*d,h,.126,"zinc")
	cable(s,x+.57*d,h,s,end,h+.13,.096,"zinc")
	block(s,end+.11*d,h+.12,1.16,.186,.402,"lead")
	block(s,end+.11*d,h+.014,.897,.042,.327,"sodium")

func tunnel() -> void:
	begin("Narrows Portal",1060.)
	for s:float in [4560.,5030.]:
		var sign_dir:=1. if s==4560. else -1.
		for side:float in [-1.,1.]:
			block(s,side*7.84,3.09,3.45,9.86,3.45,"pier")
			block(s,side*6.49,1.62,.71,4.61,4.12,"foot")
			block(s-1.72*sign_dir,side*7.98,3.44,3.29,.31,.34,"ivory")
			block(s-1.72*sign_dir,side*7.98,4.07,3.29,.72,.39,"stone")
			block(s,side*8.44,9.72,3.44,.73,3.86,"pier")
			block(s-1.93*sign_dir,side*6.38,2.52,.61,3.11,.23,"amber")
			for j in 7:
				block(s-2.12*sign_dir,side*6.38,1.13+j*.456,.57,.18,.042,"black",.0,-side*.48)
			for j in 8:
				var q:=s-sign_dir*(3.+j*2.)
				block(q,side*8.22,(7-j)*.395,2.74,(8-j)*.93+1.73,2.1,"stone")
		block(s,0.,9.76,19.73,3.42,3.64,"pier")
		block(s,0.,11.61,20.34,.51,4.33,"stone")
		block(s,0.,11.91,20.55,.16,4.48,"ivory")
		for i in 36:
			var a:=PI*float(i)/36.
			var b:=a+PI/36.
			plank(s-1.69*sign_dir,6.49*cos(a),2.76+5.65*sin(a),s-1.69*sign_dir,6.49*cos(b),2.76+5.65*sin(b),.82,"ivory",.68)
		block(s-1.91*sign_dir,0.,9.98,6.26,1.03,.25,"lead")
		for x in [-1.91,1.91]:
			block(s-1.94*sign_dir,x,6.53,1.4,1.03,.29,"black")
			for dx in [-.46,.46]:
				block(s-1.94*sign_dir,x+dx,7.63,.083,1.52,.124,"lead")
			block(s-2.1*sign_dir,x,6.52,.079,.72,.105,"green")
			for j in [-1.,1.]:
				block(s-2.1*sign_dir,x+.155*j,6.41,.094,.49,.079,"green",.0,-j*.75)
	for i in range(53):
		var s:=4561.+i*9.
		for side:float in [-1.,1.]:
			block(s,side*3.9,6.7,.48,.21,4.91,"lead",0.,side*.48)
			block(s,side*5.4,4.93,.145,.24,8.98,"wire")
			block(s,side*5.94,.91,.12,.121,.51,"sodium")
			if i%6==0:
				block(s,side*6.09,2.43,.221,3.09,1.64,"lead")
				block(s,side*5.942,2.34,.076,2.78,1.39,"turquoise")
				block(s,side*5.91,4.28,.41,.47,1.79,"green")
				block(s,side*5.841,2.1,.111,.38,.123,"aluminum")
			if i%8==2:
				for j in range(25):
					var u:=PI*float(j)/25.
					var v:=u+PI/25.
					plank(s,6.04*cos(u),2.78+5.18*sin(u),s,6.04*cos(v),2.78+5.18*sin(v),.113,"guard",.188)
	done()
	for i in 5:
		var l:=OmniLight3D.new()
		l.light_color=Color("ffb56f")
		l.light_energy=3.1
		l.omni_range=13.5
		l.omni_attenuation=.72
		l.shadow_enabled=false
		l.visible=false
		l.light_specular=.77
		add_child(l)
		lamps.append(l)

func utility_lines() -> void:
	for bounds in [[915,1867],[1975,3530],[3900,4320],[8060,10020],[10324,12112],[13860,14450]]:
		var start:int=bounds[0]
		var stop:int=bounds[1]
		var side:float=-1. if start in [1975,10324,13860] else 1.
		var x:=side*6.46
		var span:=46.
		begin("Telegraph %d"%start,920.)
		for i in range(int((stop-start)/span)):
			var d:=float(start)+span*i
			cyl(at(d,x,3.68),.242,12.16,"brown","taper")
			for y:float in [8.04,9.21]:
				block(d,x,y,2.73,.156,.155,"brown")
				for sign_dir:float in [-1.,1.]:
					plank(d,x, y-.84,d,x+sign_dir*.97,y-.089,.051,"zinc")
					cyl(at(d,x+sign_dir*1.12,y+.16),.118,.23,"ivory")
			if i%3==1:
				cyl(at(d,x+.25,6.75),.55,1.13,"zinc")
				cyl(at(d,x+.25,7.36),.64,.12,"aluminum")
			for k in 3:
				var wire_x:float=x+[1.12,-1.12,1.12][k]
				var height:float=9.43 if k<2 else 8.23
				if i>=int((stop-start)/span)-1:continue
				var a:=at(d,wire_x,height)
				var b:=at(d+span,wire_x,height)
				var prev:=a
				for j in range(1,9):
					var t:=j/8.
					var pt:=a.lerp(b,t)-Vector3.UP*(3.18*t*(1.-t))
					rod(prev,pt,.025 if k>0 else .033,"wire")
					prev=pt
		done()
	
func wind_farm() -> void:
	begin("Windward",2850.)
	for i in 22:
		var s:=8045.+i*85.5+rng.randf_range(-24.,24.)
		var side:=1. if i%4>1 else -1.
		var x:float=rng.randf_range(68.,192.)*side
		if i in [4,8,13,17]:x=rng.randf_range(-81.,-61.)
		var h:=rng.randf_range(59.,92.)+12. if side>0. else rng.randf_range(45.,79.)
		var p:=at(s,x,h)
		var yaw:=rng.randf_range(-.63,.77)
		var depth:=p.y+6.
		cyl(Vector3(p.x,depth*.5-6.,p.z),4.43,depth,"ivory","taper")
		cyl(Vector3(p.x,1.,p.z),8.47,6.21,"foot")
		cyl(Vector3(p.x,5.,p.z),5.15,3.7,"amber")
		box(p,Vector3(4.13,3.91,10.62),"chalk",yaw)
		cyl(p+Vector3.UP*2.29,.58,.57,"traffic")
		var hub:=Node3D.new()
		hub.name="Turbine%02d"%i
		add_child(hub)
		hub.position=p+Basis(Vector3.UP,yaw)*Vector3.BACK*5.52
		hub.rotation.y=yaw
		hub.set_meta("turns",rng.randf_range(.51,.716))
		hub.set_meta("phase",rng.randf_range(0.,6.28))
		turbines.append(hub)
	done()
	for hub in turbines:
		begin("Rotor",2650.,hub)
		var radius:=rng.randf_range(32.,43.)
		place("ball","ivory",Vector3.ZERO,Basis.IDENTITY,Vector3(4.9,4.9,5.43))
		for k in 3:
			var rot:=Basis(Vector3.FORWARD,TAU*k/3.)
			var root:=rot*Vector3(0.,1.81,0.)
			var joint:=rot*Vector3(0.,radius*.28,.47)
			var mid:=rot*Vector3(1.2,radius*.76,1.2)
			var last:=rot*Vector3(2.85,radius,1.38)
			beam(root,joint,2.04,"ivory",1.32)
			beam(joint,mid,1.82,"chalk",.76)
			beam(mid,last,.92,"ivory",.61)
			beam(last.lerp(mid,.28),last,.965,"paint",.65)
		done()

func causeway() -> void:
	begin("Saltwater Arch",2350.)
	var a:=452.
	for x:float in [-4.74,4.74]:
		for n in 2:
			var base:=a+190.*n
			for j in range(32):
				var u:=float(j)/32.
				var v:=float(j+1)/32.
				var h:=-5.-39.*pow(2.*u-1.,2)
				var h2:=-5.-39.*pow(2.*v-1.,2)
				plank(base+190.*u,x,h,base+190.*v,x,h2,1.41,"pier",1.75)
				if j%2==0:plank(base+190.*u,x,h,base+190.*u,x,-.69,.82,"pier",1.25)
	for s:float in [478.,642.,806.]:
		for side:float in [-1.,1.]:
			block(s,side*6.16,-24.8,2.8,52.,5.43,"pier")
			block(s,side*6.16,2.67,2.39,6.6,4.07,"pier")
			block(s,side*6.16,8.5,1.64,5.8,3.64,"pier")
			block(s,side*6.16,11.3,1.97,.54,3.79,"stone")
			block(s,side*6.16,12.12,1.39,1.24,2.31,"ivory")
			block(s,side*6.16,12.97,.715,.53,1.19,"sodium")
			for k in [-1.82,1.82]:
				block(s+k,side*6.16,7.91,.62,4.81,.114,"stone")
			for layer in [2.52,4.72,6.18,10.56]:block(s,side*6.16,layer,2.54 if layer<5.4 else 1.85,.19,4.12 if layer<5.4 else 3.79,"stone")
		block(s,0.,-3.1,14.,3.26,4.2,"pier")
	for x:float in [-5.64,5.64]:
		for i in range(95):
			var p:=a+4.*i
			block(p,x,.755,.28,1.04,.38,"pier")
			plank(p,x,1.245,p+4.,x,1.245,.131,"pier",.25)
			plank(p,x,.995,p+4.,x,.995,.059,"stone",.12)
	for i in range(9):road_lamp(a+28.+i*41.,-5.88 if i%2==0 else 5.88,7.95)
	done()

func iron_sound() -> void:
	# Steel suspension crossing. The suspender lengths follow a quadratic curve above the deck.
	var p0:=5940.
	var p1:=6280.
	var p2:=7320.
	var p3:=7660.
	for s:float in [p1,p2]:
		begin("Iron Sound Tower %d"%s,2940.)
		var water:=at(s,0.,0.).y
		block(s,0.,-water+3.,32.,8.,23.5,"foot")
		block(s,0.,-water+9.,26.,5.,19.,"pier")
		for side:float in [-1.,1.]:
			var x:=side*9.32
			block(s,x,-water*.5,6.62,water+3.,9.05,"iron")
			block(s,x,-.14,6.23,9.2,9.04,"shade")
			block(s,x,9.,5.59,18.2,7.42,"paint")
			for j in 5:
				var h:=18.+j*20.
				var w:=5.05-.42*j
				var ox:=x-side*.32*j
				block(s,ox,h+10.,w,20.1,w*1.25,"iron")
				for edge:float in [-1.,1.]:
					block(s+edge*w*.65,ox,h+10.,w*.96,20.1,.34,"paint")
					for dd:float in [-.39,.39]:
						block(s+edge*w*.69,ox+dd*w,h+10.,.24,20.1,.17,"rim")
				block(s,ox,h,w+.29,1.09,w*1.45,"shade")
				block(s,ox,h+.62,w+.4,.29,w*1.53,"paint")
				block(s,ox,h+1.01,w+.12,.24,w*1.37,"rim")
				block(s,ox-side*w*.515,h+10.,.18,19.35,.83,"shade")
			for k in range(4):block(s,x-side*2.83,float(k)*3.6+2.1,.215,2.9,.29,"rim")
			var crown:=x-side*1.28
			for j in 4:block(s,crown,118.5+j*.61,3.86-.48*j,.62,5.31-.62*j,"paint")
			cyl(at(s,crown,121.32),.71,.92,"traffic")
			cable(s,crown,120.8,s,crown,127.65,.09,"wire")
			block(s,crown,127.71,.23,.31,.23,"traffic")
		for h:float in [-23.,-5.,18.,38.,58.,78.,98.,115.]:
			var w:=18.95-maxf(0.,h-18.)*.017
			block(s,0.,h,w,1.58,4.18,"iron")
			for dz in [-2.33,2.33]:
				block(s+dz,0.,h,w,.44,.34,"paint")
				block(s+dz,0.,h+3.78,w,.5,.34,"paint")
				for j in 6:
					var ox:float=-w*.5+w*float(j)/6.
					var dx:float=ox+w/6.
					plank(s+dz,ox,h+.09,s+dz,dx,h+3.73,.25,"paint")
					plank(s+dz,ox,h+3.73,s+dz,dx,h+.09,.25,"iron")
		for dx in [-4.22,-1.89,1.89,4.22]:block(s,dx,16.94,.54,.45,1.06,"sodium")
		done()
	for idx in 3:
		var s0:float=[p0,p1,p2][idx]
		var s1:float=[p1,p2,p3][idx]
		var count:=int((s1-s0)/10.)
		begin("Iron Sound Span %d"%idx,2650.)
		for side:float in [-1.,1.]:
			var x:=side*6.47
			var prev:=Vector3.ZERO
			for k in range(count+1):
				var u:=float(k)/count
				var q:=lerpf(s0,s1,u)
				var factor:=pow(2.*u-1.,2.)
				if idx==0:factor=pow(u,1.61)
				if idx==2:factor=pow(1.-u,1.61)
				var h:=lerpf(9.56 if idx==1 else 1.5,118.7,factor)
				var cab:=at(q,x+side*1.59*factor,h)
				if k>0:
					rod(prev,cab,.88,"iron")
					rod(prev+Vector3.UP*.42,cab+Vector3.UP*.42,.148,"rim")
				prev=cab
				if k>=1 and k<count:
					rod(at(q,x,1.27),cab,.129,"iron")
					cyl(at(q,x,1.48),.36,1.37,"paint")
					cyl(cab,.74,1.26,"paint")
				if k==count:continue
				for d in range(5):
					var m:=q+2.*d
					block(m,side*5.83,.944,.103,1.94,.128,"zinc")
				for level in [.95,1.39,1.82]:plank(q,side*5.83,level,q+10.,side*5.83,level,.064,"guard",.071)
				plank(q,x,-.32,q+10.,x,-.32,1.25,"iron",.87)
				plank(q,x,-4.22,q+10.,x,-4.22,.49,"iron",.76)
				plank(q,x,-4.22,q+5.,x,-.69,.375,"paint")
				plank(q+5.,x,-.69,q+10.,x,-4.22,.375,"iron")
				if k%3==0:block(q,side*5.77,1.9,.247,.143,.445,"amber")
				if k%5==1:road_lamp(q,side*6.06,9.4)
		if idx!=1:
			var q:=s0 if idx==0 else s1
			for side in [-1.,1.]:
				block(q,side*8.66,-.47,5.9,19.3,24.1,"pier")
				block(q,side*8.66,9.14,6.23,1.14,24.37,"stone")
				block(q,side*8.66,9.84,4.5,.54,21.4,"lead")
		done()

func bridge_wind() -> void:
	# Mount a fabric sleeve on the upwind rail of each exposed span.
	begin("Iron Sound Wind",480.)
	var cloth:=[coast.std("ff531e",.85,.0,.15),coast.std("fff1d2",.87,.0,.08)]
	for mat in cloth:mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var rings:Array[CylinderMesh]=[]
	for j in 5:
		var ring:=CylinderMesh.new()
		ring.top_radius=.367-.046*(j+1)
		ring.bottom_radius=.367-.046*j
		ring.height=.534
		ring.radial_segments=16
		ring.cap_bottom=false
		ring.cap_top=false
		ring.material=cloth[j%2]
		rings.append(ring)
	for q:float in [6086.,6355.,6485.,6755.,7025.,7155.,7425.]:
		var wind:=road.crosswind(q)
		var x:=-5.82*signf(wind)
		cable(q,x,1.83,q,x,5.78,.087,"zinc")
		cyl(at(q,x,5.86),.124,.16,"sodium")
		var sock:=Node3D.new()
		sock.name="Windsock_%d"%int(q)
		sock.position=at(q,x,5.27)
		sock.rotation.y=-road.heading(q)
		sock.set_meta("distance",q)
		sock.set_meta("wind",wind)
		add_child(sock)
		windsocks.append(sock)
		for ring in rings:
			var panel:=MeshInstance3D.new()
			panel.mesh=ring
			sock.add_child(panel)
	done()

func update_wind(s:float) -> void:
	for sock in windsocks:
		var q:float=sock.get_meta("distance")
		sock.visible=absf(s-q)<366.
		if not sock.visible:continue
		var wind:float=sock.get_meta("wind")
		var tail:=Vector3.ZERO
		var phase:=q+time*(4.3+absf(wind)*1.7)
		for j in 5:
			var panel:=sock.get_child(j) as MeshInstance3D
			var sag:=.085+(.97-absf(wind))*.76+.032*j+.038*(j+1)*sin(phase-j*.88)
			panel.rotation=Vector3(0.,.046*(j+1)*cos(phase*.81-j*.64),-signf(wind)*(PI*.5+sag))
			var next:=tail+panel.basis.y*.49
			panel.position=(next+tail)*.5
			tail=next

func viaduct() -> void:
	var start:=12924.
	begin("Lumen Causeway",2360.)
	for i in range(4):
		var s:=start+94.+189.*i
		var side:float=1. if i%2==0 else -1.
		var x:=side*7.77
		# Keep the pier cap below the soffit, including across the bridge's grade.
		block(s,0.,-20.,10.46,35.,6.83,"pier")
		block(s,0.,-2.84,18.63,3.16,8.5,"foot")
		block(s,x,-.42,3.65,7.15,6.13,"pier")
		for direction in [-1.,1.]:
			plank(s+direction*2.,x,1.,s+direction*.64,x+side*4.73,58.,1.81,"ivory",1.71)
			for j in range(1,10):
				var low:float=s+direction*(11.+float(j)*8.48)
				var h:=22.+3.86*j
				cable(low,side*5.89,1.13,s+direction*(2.-h*.023),x+h*.081*side,h,.192,"aluminum")
				block(low,side*5.98,1.06,.58,1.71,.83,"ivory")
		block(s,x+side*4.73,58.,1.9,.71,3.18,"white")
		cyl(at(s,x+side*4.73,58.68),.43,.47,"traffic")
	for i in 18:road_lamp(start+15.+i*42.,-5.72 if i%2==0 else 5.72,7.28)
	done()

func house(p:Vector3,a:float,w:float,d:float,floors:int,clad:String,roof:String,porch:bool) -> void:
	var b:=Basis(Vector3.UP,a)
	var h:=3.22*floors+.35
	var front:=d*.5
	clad+="Wall"
	roof+="Tiles"
	box(p+b*Vector3(0,h*.5-1.63,0),Vector3(w,h+3.26,d),clad,a)
	box(p+Vector3.UP*.09,Vector3(w+.28,.52,d+.28),"foot",a)
	box(p+Vector3.UP*h,Vector3(w+.28,.33,d+.36),"ivory",a)
	var angle:=rng.randf_range(.31,.55)
	var rise:=w*.5*tan(angle)
	place("gable",clad,p+Vector3.UP*(h-.014),b,Vector3(w,rise,d))
	box(p+Vector3.UP*(h+rise+.195),Vector3(.21,.178,d+1.32),"lead",a)
	for sign_dir in [-1.,1.]:
		box(p+b*Vector3(w*.25*sign_dir,h+rise*.5+.082,0),Vector3((w*.5+.96)/cos(angle),.223,d+1.27),roof,a,-angle*sign_dir)
		box(p+b*Vector3(w*.25*sign_dir,h+rise*.5-.025,front+.57),Vector3((w*.5+.88)/cos(angle),.193,.21),"chalk",a,-angle*sign_dir)
		box(p+b*Vector3(w*.25*sign_dir,h+rise*.5-.025,-front-.57),Vector3((w*.5+.88)/cos(angle),.193,.21),"chalk",a,-angle*sign_dir)
		box(p+b*Vector3((w*.5+.47)*sign_dir,h-.23,0),Vector3(.16,.188,d+.92),"lead",a)
		box(p+b*Vector3((w*.5+.14)*sign_dir,h*.5,-front+.28),Vector3(.11,h-.21,.114),"lead",a)
		box(p+b*Vector3((w*.5+.115)*sign_dir,h-.41,-front+.28),Vector3(.63,.162,.15),"lead",a)
		box(p+b*Vector3(w*.5*sign_dir,h*.5,front),Vector3(.145,h,.151),"ivory",a)
		box(p+b*Vector3(w*.5*sign_dir,h*.5,-front),Vector3(.145,h,.151),"ivory",a)
		for i in floors:
			for z in [-.24,.24]:
				var f:=p+b*Vector3(sign_dir*w*.5,1.93+3.22*i,z*d)
				box(f,Vector3(.168,1.76,1.58),"ivory",a)
				box(f+sign_dir*b.x*.079,Vector3(.097,1.53,1.4),"window" if rng.randf()>.18 else "sodium",a)
				box(f+sign_dir*b.x*.17,Vector3(.057,1.52,.071),"ivory",a)
				box(f+sign_dir*b.x*.17+Vector3.UP*.13,Vector3(.061,.067,1.48),"ivory",a)
				box(f+sign_dir*b.x*.124+Vector3.DOWN*.92,Vector3(.352,.146,1.77),"chalk",a)
				box(f+sign_dir*b.x*.124+Vector3.UP*.92,Vector3(.28,.095,1.76),"ivory",a)
	box(p+b*Vector3(w*.242,h+rise*.59+.75,-d*.212),Vector3(.83,2.54,.92),"roof",a)
	box(p+b*Vector3(w*.242,h+rise*.59+2.,-d*.212),Vector3(1.03,.241,1.11),"stone",a)
	for story in floors:
		for col in [-1,0,1]:
			var x:float=w*.323*col
			var v:=story*3.22
			if col==0 and story==0:
				box(p+b*Vector3(0.,1.43,front+.061),Vector3(1.47,2.7,.218),"ivory",a)
				box(p+b*Vector3(0.,1.41,front+.168),Vector3(1.24,2.56,.15),"marine" if porch else "red",a)
				box(p+b*Vector3(0.,2.,front+.244),Vector3(.774,.78,.086),"window",a)
				continue
			var pt:=p+b*Vector3(x,v+1.97,front+.06)
			box(pt,Vector3(1.83,1.82,.233),"chalk",a)
			box(pt+b.z*.12,Vector3(1.63,1.64,.141),"sodium" if rng.randf()<.091 else "window",a)
			box(pt+b.z*.21,Vector3(.064,1.68,.06),"ivory",a)
			box(pt+b.z*.21,Vector3(1.67,.062,.057),"ivory",a)
			box(pt+Vector3.DOWN*.932,Vector3(1.97,.163,.424),"ivory",a)
			for sign_dir in [-1.,1.]:
				box(pt+b.x*(1.079*sign_dir),Vector3(.331,1.75,.079),"marine" if porch else "brown",a)
	if floors>1:box(p+Vector3.UP*3.51,Vector3(w+.11,.133,d+.156),"ivory",a)
	if porch:
		box(p+b*Vector3(0.,.21,front+1.22),Vector3(w+.2,.48,2.74),"stone",a)
		box(p+b*Vector3(0.,3.23,front+1.21),Vector3(w+.67,.19,2.98),roof,a,0.,.147)
		for i in 5:
			box(p+b*Vector3(w*(i-2)*.24,1.64,front+2.22),Vector3(.124,3.12,.124),"ivory",a)
		box(p+b*Vector3(0.,3.02,front+2.45),Vector3(w+.38,.28,.39),"ivory",a)
		for x in [-1.7,1.7]:box(p+b*Vector3(x,3.,front+.35),Vector3(.183,.45,.29),"sodium",a)
		
func village() -> void:
	var cladding:=["chalk","ceramic","sage","steel","ivory","iron","turquoise"]
	var roofs:=["roof","red","zinc","marine"]
	for i in range(5):
		begin("Crescent Bay %d"%i,1380.)
		for n in range(9):
			var s:=10577.+(i*9+n)*27.2
			for side:float in [-1.,1.]:
				if side<0. and (n%4==0 or rng.randf()<.48):continue
				var x:=side*rng.randf_range(14.9,23.3)
				var turn:=-road.heading(s)-side*PI*.5+rng.randf_range(-.095,.095)
				var floors:=rng.randi_range(1,3) if side>0 else 1
				house(at(s,x,-.08),turn,rng.randf_range(8.5,13.4),rng.randf_range(6.,10.94),floors,cladding[rng.randi()%7],roofs[rng.randi()%4],rng.randf()>.35)
				if n%4==1:
					block(s+3.,side*8.73,.69,.25,1.89,13.,"ivory")
					for k in 6:block(s-3.+k*2.4,side*8.71,.91,.32,1.97,.32,"stone")
				# Mailboxes, post and rail garden fences and narrow paths sit behind the pavement.
				if n%3==0:
					for step in range(8):
						block(s-6.+step*1.02,side*8.66,.52,.11,1.4,.112,"chalk")
					for y in [.44,.94]:block(s-2.45,side*8.66,y,.138,.119,7.38,"ivory")
				block(s+5.73,side*7.98,.603,.127,1.12,.118,"brown")
				block(s+5.73,side*7.89,1.22,.571,.31,.364,"steel" if n%2==0 else "red")
				block(s+5.73,side*7.89,1.434,.613,.078,.405,"lead")
				if n%3==2:
					block(s+6.52,side*7.78,.627,.63,.98,.61,"sage")
					block(s+6.52,side*7.78,1.136,.71,.13,.68,"lead")
			if n%2==0:road_lamp(s-4.,5.97,7.55)
			if n%4==0 and i>0 and i<4:
				var h:=-at(s,0.,0.).y
				block(s,-58.,h+1.15,57.,.74,5.68,"brown")
				for j in 9:
					for side in [-1.,1.]:cyl(at(s+2.17*side,-33.-6.25*j,h),.374,4.7,"brown","rod")
		done()
	begin("Harbour Buoys",1250.)
	for i in range(43):
		var s:=10680.+rng.randf()*889.
		var p:=at(s,-rng.randf_range(67.,236.),0.)
		p.y=.51
		box(p,Vector3(3.42,1.72,9.65),"ivory",.396)
		box(p+Vector3.UP*1.08,Vector3(2.43,1.33,4.89),"marine",.396)
		cyl(p+Vector3.UP*7.,.093,14.,"aluminum","rod")
		rod(p+Vector3.UP*13.,p+Vector3(1.,1.,4.),.035,"wire")
	done()

func lighthouse() -> void:
	begin("Beacon Point",2460.)
	var s:=14983.
	var p:=at(s,-24.,2.56)
	cyl(p-Vector3.UP*3.6,16.32,8.15,"pier")
	cyl(p+Vector3.UP*.92,13.51,1.56,"stone")
	cyl(p+Vector3.UP*14.02,11.1,25.1,"chalkMortar","taper")
	for i in 3:
		var height:=6.4+i*7.33
		cyl(p+Vector3.UP*height,11.23-.16*(height-3.57),3.62,"redMortar")
	for i in 7:
		var h:=2.75+i*3.5
		var z:=5.55-.086*(h-1.5)
		box(p+Vector3(0.,h,z),Vector3(.932,1.69,.26),"lead")
		box(p+Vector3(0.,h,z+.133),Vector3(.691,1.48,.11),"window")
		box(p+Vector3(z,h,0.),Vector3(.31,1.67,.94),"lead")
	cyl(p+Vector3.UP*26.41,8.41,1.34,"lead")
	cyl(p+Vector3.UP*27.38,10.57,.74,"red")
	cyl(p+Vector3.UP*28.29,6.06,1.67,"lead")
	cyl(p+Vector3.UP*30.97,4.91,4.13,"window")
	cyl(p+Vector3.UP*32.89,6.19,.47,"lead")
	cyl(p+Vector3.UP*34.24,6.49,2.6,"red","cone")
	cyl(p+Vector3.UP*36.11,.21,2.48,"lead")
	for i in range(20):
		var angle:=TAU*i/20.
		var v:=Vector3(sin(angle),0.,cos(angle))
		var w:=Vector3(sin(angle+.31416),0.,cos(angle+.31416))
		cyl(p+v*4.93+Vector3.UP*28.46,.097,1.51,"lead","rod")
		rod(p+v*4.93+Vector3.UP*29.15,p+w*4.93+Vector3.UP*29.15,.118,"lead")
		rod(p+v*4.93+Vector3.UP*28.51,p+w*4.93+Vector3.UP*28.51,.083,"lead")
		cyl(p+v*2.52+Vector3.UP*30.97,.118,3.83,"black","rod")
		for h in [27.,29.44,32.74]:rod(p+v*3.08+Vector3.UP*h,p+w*3.08+Vector3.UP*h,.132,"black")
	house(at(14914.,-26.,2.23),-.24,14.9,8.5,1,"ivory","roof",true)
	house(at(14816.,18.,.88),-.78,15.6,8.6,2,"chalk","red",true)
	for i in range(8):road_lamp(14608.+38.7*i,6.24,7.5)
	for i in range(5):
		var a:=14778.+i*4.2
		block(a,5.99,1.97,.125,4.21,.125,"lead")
		block(a,5.99,3.062,.132,1.36,1.77,"turquoise" if i%2==0 else "amber")
	done()
	beacon=Node3D.new()
	add_child(beacon)
	beacon.position=p+Vector3.UP*31.
	lantern=MeshInstance3D.new()
	beacon_lens=coast.std("ffda7e",.32,.15,7.)
	var lens:=SphereMesh.new()
	lens.radius=1.31
	lens.height=2.51
	lens.material=beacon_lens
	lantern.mesh=lens
	lantern.position=Vector3(0.,0.,2.1)
	lantern.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.add_child(lantern)

func fleet() -> void:
	begin("Offshore",2700.)
	var offsets:=[368.,1198.,1791.,5930.,6471.,6668.,7303.,8636.,9725.,11243.,11680.,12794.,13542.,14402.]
	for i in offsets.size():
		var s:float=offsets[i]
		var p:=at(s,-rng.randf_range(202.,379.),0.)
		p.y=1.72
		var rot:=rng.randf_range(-1.23,1.1)
		var b:=Basis(Vector3.UP,rot)
		var large:=i%3==1
		if large:
			box(p,Vector3(22.,7.6,128.),"marine",rot)
			box(p+Vector3.UP*4.18,Vector3(22.2,1.43,128.),"red",rot)
			for j in range(6):
				for k in range(3):
					var y:float=rng.randi_range(1,3)*2.57
					box(p+b*Vector3((k-1)*6.6,5.+.5*y,j*14.9-46.),Vector3(6.4,y,14.67),["ceramic","turquoise","iron","steel"][rng.randi()%4],rot)
			box(p+b*Vector3(0,11,41),Vector3(15.,14.,17.),"ivory",rot)
			box(p+b*Vector3(0,19,41),Vector3(20.,2.98,18.),"window",rot)
			box(p+b*Vector3(0,21,41),Vector3(21.,.71,18.9),"chalk",rot)
			cyl(p+b*Vector3(0.,26.,41.),.153,11.,"zinc","rod")
		else:
			box(p,Vector3(4.89,2.38,15.66),"ivory",rot)
			box(p+Vector3.UP*1.48,Vector3(3.77,1.19,7.59),"marine",rot)
			cyl(p+Vector3.UP*13.,.143,26.,"lead","rod")
			for j in 20:
				var depth:=9.91-j*.48
				box(p+b*Vector3(0.,3.45+1.086*j,depth*.5),Vector3(.094,1.102,depth),"sail",rot)
	done()

func update_drive(dt:float,s:float) -> void:
	time+=dt
	update_wind(s)
	birds.soar(dt,s)
	if s>5000. and s<12100.:
		for hub in turbines:
			hub.rotation.z=hub.get_meta("phase")+time*float(hub.get_meta("turns"))
	beacon.rotation.y=time*.92
	beacon_lens.emission_energy_multiplier=3.+11.*pow(maxf(0.,cos(time*.92)),16.)
	var base:=floorf(s/18.)*18.
	for i in lamps.size():
		var d:=base+i*18.-18.
		lamps[i].visible=d>4560. and d<5030. and absf(d-s)<64.
		if lamps[i].visible:
			lamps[i].position=at(d,0.,5.74)
			lamps[i].light_energy=3.*(1.-smoothstep(39.,59.,absf(s-d)))
