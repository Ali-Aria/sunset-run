extends Node
## Secondary views use the main scene. The cabin and the sea are masked out to avoid feedback.
const Coast=preload("res://scripts/coast.gd")
const Cabin=preload("res://scripts/cockpit.gd")
var coast:Coast
var car:Cabin
var mirror_view:SubViewport
var mirror_eye:Camera3D
var lacquer_view:SubViewport
var lacquer_eye:Camera3D
var paint:ShaderMaterial
var reduced:=false
var use_water:=true
var use_hood:=true
var last_water:=false
var last_hood:=false
var sky_env:Environment
var hover:=0.
var still:=0.

func view_of(label:String,dims:Vector2i,mask:int,cutoff:float) -> SubViewport:
	var vp:=SubViewport.new()
	vp.name=label
	vp.size=dims
	vp.gui_disable_input=true
	vp.positional_shadow_atlas_size=0
	vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	vp.mesh_lod_threshold=5.
	add_child(vp)
	var cam:=Camera3D.new()
	cam.name="Eye"
	cam.near=.4
	cam.far=cutoff
	cam.cull_mask=mask
	cam.environment=sky_env
	vp.add_child(cam)
	cam.current=true
	return vp

func configure(world:Coast,cabin:Cabin) -> void:
	coast=world
	car=cabin
	sky_env=coast.env.duplicate()
	sky_env.glow_enabled=false
	sky_env.ssao_enabled=false
	sky_env.ssr_enabled=false
	sky_env.sky=coast.env.sky
	car.driver.cull_mask=15
	mirror_view=view_of("Sea",Vector2i(480,270),16,4800.)
	mirror_eye=mirror_view.get_node("Eye")
	lacquer_view=view_of("Lacquer",Vector2i(512,288),1,480.)
	lacquer_eye=lacquer_view.get_node("Eye")
	lacquer_eye.fov=68.
	var fy:=.5/tan(deg_to_rad(lacquer_eye.fov*.5))
	coast.sea_shader.set_shader_parameter("reflection",mirror_view.get_texture())
	paint=coast.shader("coachwork",{"surroundings":lacquer_view.get_texture(),"projection_scale":Vector2(fy*9./16.,fy)})
	for obj in car.clip.find_children("*","MeshInstance3D",true,false):
		for i in obj.mesh.get_surface_count():
			if obj.mesh.surface_get_material(i).resource_name=="Coral lacquer" and obj.name=="Chassis":
				obj.set_surface_override_material(i,paint)

func follow(dt:float,dist:float,instant:bool,aspect:float) -> void:
	var dry:=dist>1910. and dist<5120.
	var water:=use_water and not reduced and not dry
	var hood:=use_hood and not reduced
	sky_env.ambient_light_energy=coast.env.ambient_light_energy
	sky_env.tonemap_exposure=coast.env.tonemap_exposure
	if water!=last_water or instant:
		coast.sea_shader.set_shader_parameter("reflected",water)
		last_water=water
	if hood!=last_hood or instant:
		paint.set_shader_parameter("use_capture",hood)
		last_hood=hood
	if water:
		var t:=car.driver.global_transform
		var flip:=Basis.from_scale(Vector3(1.,-1.,1.))
		t.origin.y=-t.origin.y
		t.basis=flip*t.basis*flip
		mirror_eye.global_transform=t
		mirror_eye.fov=car.driver.fov
		var size:=Vector2i(clampi(roundi(270.*aspect),263,740),270)
		if mirror_view.size!=size:mirror_view.size=size
		mirror_view.render_target_update_mode=SubViewport.UPDATE_ONCE
	if hood:
		lacquer_eye.global_transform=car.global_transform*Transform3D(Basis(Vector3.RIGHT,.322),Vector3(.35,-.183,-1.49))
		paint.set_shader_parameter("world_to_capture",lacquer_eye.global_basis.transposed())
		lacquer_view.render_target_update_mode=SubViewport.UPDATE_ONCE
