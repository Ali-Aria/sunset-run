extends Node3D
const Screens=preload("res://scripts/displays.gd")
const Road=preload("res://scripts/route.gd")
var road:Road
var driver:Camera3D
var wheel:Node3D
var rpm_hand:Node3D
var speed_hand:Node3D
var clip:Node3D
var rear_camera:Camera3D
var rear_view:SubViewport
var dash_view:SubViewport
var digit_view:SubViewport
var nav:Screens
var digits:Screens
var dashboard_time:=0.
var elapsed:=0.
var fov:=60.0
var pitch:=-4.3
var mirrors:=true
var zoom:=0.
var look:=Vector2.ZERO
var extra_look:=0.
var road_glance:=0.
var head_pitch:=0.
var head_roll:=0.
var head_shift:=Vector3.ZERO
var recoil:=Vector3.ZERO
var recoil_angles:=Vector3.ZERO
var seat:=Vector3(0.,.029,.018)
var mirror_t:=0.
var projectors:Array[SpotLight3D]=[]
var rim_target:=0.
var lcds:={}
var mesh_mats:={}
var filtered_speed:=0.
var filtered_rpm:=900.

func _ready() -> void:
	name="Cockpit"
	driver=Camera3D.new()
	driver.name="DriverEye"
	driver.near=.027
	driver.far=5250.
	add_child(driver)
	driver.current=true
	for side:float in [-1.,1.]:
		var lamp:=SpotLight3D.new()
		add_child(lamp)
		lamp.position=Vector3(.35+.663*side,-.609,-2.24)
		lamp.rotation=Vector3(-.058,side*-.032,0.)
		lamp.spot_angle=21.
		lamp.spot_angle_attenuation=1.49
		lamp.spot_range=51.
		lamp.spot_attenuation=.91
		lamp.light_color=Color("ffefd7")
		lamp.light_specular=.22
		lamp.light_cull_mask=9
		lamp.shadow_enabled=false
		projectors.append(lamp)
	var prop:=CameraAttributesPractical.new()
	prop.dof_blur_near_enabled=false
	driver.attributes=prop
	create_screens()
	clip=load("res://assets/auto/vela.glb").instantiate()
	add_child(clip)
	wheel=clip.find_child("Steering",true,false)
	rpm_hand=clip.find_child("RPMNeedle",true,false)
	speed_hand=clip.find_child("VelocityNeedle",true,false)
	for child in clip.find_children("*","MeshInstance3D",true,false):
		customize(child)
	print("Vela S3  /  ",mesh_mats.keys())

func configure(r:Road) -> void:
	road=r
	nav.route=r
	digits.route=r
	nav.queue_redraw()
	digits.queue_redraw()

func screen(tex:Texture2D,energy:float,mirror:=false,wing:=false) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/screen.gdshader")
	mat.set_shader_parameter("display",tex)
	mat.set_shader_parameter("energy",energy)
	mat.set_shader_parameter("rear",mirror)
	mat.set_shader_parameter("wing",wing)
	return mat

func display(w:int,h:int) -> SubViewport:
	var vp:=SubViewport.new()
	vp.size=Vector2i(w,h)
	vp.disable_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	vp.gui_disable_input=true
	add_child(vp)
	return vp

func create_screens() -> void:
	dash_view=display(768,400)
	nav=Screens.new()
	dash_view.add_child(nav)
	digit_view=display(384,144)
	digits=Screens.new()
	digits.odo=true
	digit_view.add_child(digits)
	rear_view=SubViewport.new()
	rear_view.name="RearView"
	rear_view.size=Vector2i(512,198)
	rear_view.render_target_update_mode=SubViewport.UPDATE_ONCE
	rear_view.gui_disable_input=true
	rear_view.positional_shadow_atlas_size=0
	add_child(rear_view)
	rear_camera=Camera3D.new()
	rear_camera.near=.5
	rear_camera.far=1350.
	rear_camera.fov=33.
	rear_camera.cull_mask=5
	rear_view.add_child(rear_camera)
	rear_camera.current=true
	lcds={"OdoScreen":screen(digit_view.get_texture(),1.35),
		"Roadbook":screen(dash_view.get_texture(),.91),
		"RearGlass":screen(rear_view.get_texture(),.58,true),
		"WingGlass":screen(rear_view.get_texture(),.6,true,true),
		"PassengerGlass":screen(rear_view.get_texture(),.62,true,true)}
	lcds["PassengerGlass"].set_shader_parameter("passenger",true)
	for k in ["Speed","Tacho","Fuel","Temp"]:
		var file:String = "tach" if k=="Tacho" else k.to_lower()
		lcds[k+"Face"]=screen(load("res://assets/auto/"+file+".png"),.87)

func customize(obj:MeshInstance3D) -> void:
	obj.layers=2
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.lod_bias=8.
	for i in obj.mesh.get_surface_count():
		var mat:=obj.mesh.surface_get_material(i) as StandardMaterial3D
		if not mat:
			continue
		var id:=mat.resource_name
		if not mesh_mats.has(id):
			if lcds.has(id):
				mesh_mats[id]=lcds[id]
			else:
				var sub:=mat.duplicate() as StandardMaterial3D
				sub.cull_mode=BaseMaterial3D.CULL_DISABLED
				if id in ["Nappa Nero","Nappa Graphite","Grip perforated","Hide Oxide"]:
					sub.normal_enabled=true
					sub.normal_texture=load("res://assets/pbr/brown_leather_nor_gl_1k.jpg")
					sub.normal_scale=.43
					sub.uv1_triplanar=true
					sub.uv1_scale=Vector3.ONE*3.9
					sub.roughness=.61
				mesh_mats[id]=sub
		obj.set_surface_override_material(i,mesh_mats[id])

func update_view(dt:float,s:float,speed:float,gear:int,rpm:float,offset:float,rack:float,seconds:float,pilot:bool,instant:=false) -> void:
	elapsed+=dt
	dashboard_time+=dt
	mirror_t+=dt
	var a:=1. if instant else 1.-exp(-dt*14.)
	for lamp in projectors:
		lamp.light_energy=.69+5.2*road.in_bore(s+9.)
	filtered_speed=lerpf(filtered_speed,absf(speed)*3.6,a)
	filtered_rpm=lerpf(filtered_rpm,rpm,a)
	speed_hand.rotation.z=deg_to_rad(132.-264.*filtered_speed/200.)
	rpm_hand.rotation.z=deg_to_rad(132.-264.*filtered_rpm/8000.)
	rim_target=lerpf(rim_target,-rack*13.52,a)
	wheel.rotation.z=rim_target
	if instant or dashboard_time > .05:
		for d in [digits,nav]:
			d.speed=roundi(filtered_speed)
			d.gear=gear
			d.elapsed=seconds
			d.pilot=pilot
			d.s=s
			d.offset=offset
			d.queue_redraw()
		digit_view.render_target_update_mode=SubViewport.UPDATE_ONCE
		dash_view.render_target_update_mode=SubViewport.UPDATE_ONCE
		dashboard_time=0.
	if mirrors and (instant or mirror_t>.027):
		rear_camera.global_transform=global_transform*Transform3D(Basis.from_euler(Vector3(-.06,PI,0)),Vector3(.35,-.074,2.41))
		rear_view.render_target_update_mode=SubViewport.UPDATE_ONCE
		mirror_t=0.
	driver.position=seat+head_shift+recoil
	driver.fov=fov+minf(absf(speed)*.06,2.65)-zoom*10.5
	driver.rotation=Vector3(deg_to_rad(pitch)+head_pitch+look.y,look.x+extra_look+road_glance,head_roll)+recoil_angles
