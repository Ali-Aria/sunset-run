extends Node3D
## Tile visibility, vegetation batching and the material library used along Route 17.
const Road = preload("res://scripts/route.gd")
const SUN_AZ := -0.485
const SUN_EL := 0.092
const TILE_COUNT := 78
const ENV := "res://assets/env/"
const PBR := "res://assets/pbr/"
var sun_vector := Vector3(sin(SUN_AZ)*cos(SUN_EL),sin(SUN_EL),-cos(SUN_AZ)*cos(SUN_EL))
var road: Road
var env: Environment
var light: DirectionalLight3D
var sea: MeshInstance3D
var sea_shader: ShaderMaterial
var sky_shader: ShaderMaterial
var mats := {}
var meshes := {}
var tiles := {}
var ranges := {}
var tree_settings := {}
var last_tile := -1
var focus := 0.0
var low_detail := false
var water_visible := true
var world_shift := Vector3.ZERO

func shader(file: String, params: Dictionary) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/"+file+".gdshader")
	for key in params:
		var value = params[key]
		if value is String and value.begins_with("res://"):
			value = load(value)
		sm.set_shader_parameter(key, value)
	return sm

func std(color: String, rough := .7, metallic := .0, glow := .0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.roughness = rough
	m.metallic = metallic
	if glow > 0:
		m.emission_enabled = true
		m.emission = Color(color)
		m.emission_energy_multiplier = glow
	return m

func solid(mesh: PrimitiveMesh, mat: Material) -> Mesh:
	mesh.material = mat
	return mesh

func create_world(r: Road) -> void:
	road = r
	environment()
	library()
	set_sector(0.0)
	
func environment() -> void:
	env = Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.radiance_size=Sky.RADIANCE_SIZE_256
	env.sky.process_mode=Sky.PROCESS_MODE_QUALITY
	sky_shader=shader("pacific_sky",{
		"sky_a":ENV+"qwantani_sunset_puresky_4k.hdr",
		"sky_b":ENV+"kloppenheim_06_puresky_4k.hdr",
		"bearing":SUN_AZ, "altitude":SUN_EL })
	env.sky.sky_material=sky_shader
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution=.73
	env.ambient_light_color=Color("ccd5e6")
	env.ambient_light_energy=.82
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.98
	env.tonemap_white=5.3
	env.glow_enabled=true
	env.glow_normalized=false
	env.glow_intensity=.126
	env.glow_strength=.74
	env.glow_bloom=.0
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold=1.2
	env.glow_hdr_scale=1.04
	env.glow_hdr_luminance_cap=3.5
	env.ssao_enabled=true
	env.ssao_radius=1.1
	env.ssao_intensity=1.62
	env.ssao_power=1.28
	env.ssao_detail=.61
	env.ssao_light_affect=.32
	env.fog_enabled=true
	env.fog_mode=Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color=Color("ceb6a9")
	env.fog_light_energy=.78
	env.fog_density=.00079
	env.fog_sun_scatter=.034
	env.fog_aerial_perspective=.11
	env.fog_sky_affect=.018
	var e:=WorldEnvironment.new()
	e.environment=env
	add_child(e)
	light=DirectionalLight3D.new()
	light.name="Last Sun"
	light.light_color=Color("ffbd82")
	light.light_energy=2.54
	light.light_specular=.61
	light.light_angular_distance=.55
	light.shadow_enabled=true
	light.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	light.directional_shadow_max_distance=209.
	light.directional_shadow_split_1=.042
	light.directional_shadow_split_2=.147
	light.directional_shadow_split_3=.413
	light.directional_shadow_blend_splits=true
	light.shadow_bias=.028
	light.shadow_normal_bias=1.24
	light.shadow_blur=1.0
	add_child(light)
	light.look_at(-sun_vector,Vector3.UP)
	sea=MeshInstance3D.new()
	sea.name="Pacific"
	sea.layers=4
	var plane:=PlaneMesh.new()
	plane.size=Vector2(16000.,16000.)
	sea_shader=shader("pacific",{"swell":PBR+"pacific.png","noise_tex":PBR+"breakup.png","sun_vec":sun_vector})
	sea.mesh=solid(plane,sea_shader)
	sea.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

func concrete(color: String, scale: float) -> StandardMaterial3D:
	var m:=std(color,.87)
	m.albedo_texture=load(PBR+"concrete_wall_004_diff_1k.jpg")
	m.uv1_triplanar=true
	m.uv1_scale=Vector3.ONE*scale
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m

func library() -> void:
	mats.asphalt=shader("bitumen",{
		"base_tex":PBR+"asphalt_02_diff_2k.jpg",
		"grit_tex":PBR+"asphalt_02_nor_gl_2k.jpg",
		"rough_tex":PBR+"asphalt_02_rough_2k.jpg",
		"noise_tex":PBR+"breakup.png","verge":PBR+"gravel_road_diff_1k.jpg"})
	mats.earth=shader("basalt",{
		"cliff":PBR+"cliff_side_diff_2k.jpg","rock":PBR+"rock_face_03_diff_2k.jpg",
		"detail":PBR+"rock_face_03_nor_gl_2k.jpg", "moor":PBR+"rocky_terrain_02_diff_2k.jpg",
		"meadow":PBR+"aerial_grass_rock_diff_2k.jpg","noise_tex":PBR+"breakup.png"})
	mats.isle=mats.earth.duplicate()
	mats.isle.set_shader_parameter("island",true)
	mats.rail=shader("steel",{"noise_tex":PBR+"breakup.png"})
	mats.paving=shader("paving",{"aggregate":PBR+"concrete_wall_004_diff_1k.jpg","noise_tex":PBR+"breakup.png"})
	mats.edging=concrete("b4aaa0",.64)
	mats.viaduct=concrete("c3bbae",.15)
	mats.bore=shader("tunnel",{"wall":PBR+"concrete_wall_004_diff_1k.jpg","noise_tex":PBR+"breakup.png"})
	mats.tunnel_strip=std("eb691c",.5,.08,.19)
	mats.tunnel_strip.cull_mode=BaseMaterial3D.CULL_DISABLED
	mats.post=std("696969",.53,.43)
	mats.signpole=std("878483",.37,.53)
	mats.catwhite=std("ffe0a3",.35,.13,.69)
	mats.catred=std("e23618",.3,.18,.8)
	mats.catgold=std("f7a531",.34,.18,.47)
	mats.tube=std("ffd091",.21,.12,4.)
	for key in ["post","catwhite","catred","catgold","signpole","tube"]:
		meshes[key]=solid(BoxMesh.new(),mats[key])
	ranges={"post":448.,"catgold":128.,"catwhite":242.,"catred":242.,"signpole":596.,"tube":660.}
	for n in 17:
		var key:String = ("sign"+str(n)) if n<9 else ("route"+str(n-9))
		meshes[key]=solid(QuadMesh.new(),shader("lamps",{"tex":"res://assets/signs/"+key+".png"}))
		ranges[key]=600.
	var scans = {"boulder":"namaqualand_boulder_06","stonewall":"coastal_cliff_02","reef":"coast_rocks_03"}
	for key in scans:
		var src:Node3D = load(ENV+scans[key]+".glb").instantiate()
		var body:MeshInstance3D=src.find_children("*","MeshInstance3D",true,false)[0]
		var mm:Mesh=body.mesh
		meshes[key]=mm
		for j in mm.get_surface_count():
			var m:=mm.surface_get_material(j) as StandardMaterial3D
			if m:
				m.cull_mode=BaseMaterial3D.CULL_DISABLED
				m.albedo_color=Color("b6b4a7")
				m.roughness=.9
		src.free()
	ranges.boulder=300.
	ranges.stonewall=630.
	ranges.reef=700.
	flora("fir0","fir_tree_01_0",945.,2,1.07)
	flora("fir1","fir_tree_01_1",945.,2,1.15)
	flora("fir2","fir_tree_01_2",945.,2,1.27)
	flora("fir3","fir_sapling_medium_0",818.,2,.86)
	flora("fir4","fir_sapling_medium_1",819.,2,.92)
	flora("forest0","fir_tree_01_0",1470.,2,1.)
	flora("forest1","fir_sapling_medium_0",1470.,2,.83)
	flora("cypress0","island_tree_01_0",655.,2,1.05)
	flora("broom0","shrub_02_0",172.,3,1.44)
	flora("shrub0","wild_rooibos_bush_0",272.,3,1.43)
	flora("fern0","fern_02_0",170.,3,1.12)
	flora("grass0","grass_medium_02_0",94.,3,2.6)
	sea_oats()

func sea_oats() -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng:=RandomNumberGenerator.new()
	rng.seed=196
	for i in 26:
		var direction:=rng.randf()*TAU
		var axis:=Vector3(sin(direction),0.,cos(direction))
		var root:=axis*rng.randf_range(.06,.293)
		var w:=Vector3(axis.z,0.,-axis.x)*rng.randf_range(.011,.031)
		var h:=rng.randf_range(.43,1.11)
		var lean:=axis*rng.randf_range(.063,.224)
		var bend:=root+lean*.51+Vector3.UP*h*.66
		var end:=root+lean*1.81+Vector3.UP*h
		var t:=Color(rng.randf(),0.,rng.randf())
		var points:=[root-w-Vector3.UP*.29,root+w-Vector3.UP*.29,bend+w*.48,bend-w*.48,end]
		for j in [0,3,2,0,2,1,3,4,2]:
			var p:Vector3=points[j]
			st.set_uv(Vector2(0.,maxf(0.,p.y/h)))
			st.set_normal(Vector3.UP)
			st.set_color(t)
			st.add_vertex(p)
		if i%6==0:
			t.g=1.
			for p in [end-w*.433-Vector3.UP*.101,end+w*.433-Vector3.UP*.101,end+Vector3.UP*.052+lean*.13]:
				st.set_color(t)
				st.set_uv(Vector2(0.,1.))
				st.set_normal(Vector3.UP)
				st.add_vertex(p)
	var mm:=st.commit()
	mats.reed=shader("sea_oats",{})
	mm.surface_set_material(0,mats.reed)
	meshes.reed=mm
	ranges.reed=96.

func flora(key:String,file:String,limit:float,slices:int,brightness:float) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tc:=[Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]
	for k in slices:
		var angle:=PI*k/float(slices)
		var axis:=Vector3(cos(angle),0.,sin(angle))
		for j in [0,2,1,0,3,2]:
			var pos:Vector3=axis*(tc[j].x-.5) + Vector3.UP*(1.-tc[j].y)
			st.set_uv(tc[j])
			st.set_normal(Vector3.UP)
			st.add_vertex(pos)
	var is_grass := key in ["grass0","broom0","fern0","shrub0"]
	var m:=shader("needles",{"leaves":ENV+file+".png","far_limit":limit,"threshold":.23 if is_grass else .32,
		"flexibility":.063 if is_grass else .011,"scale":brightness,
		"tint":Vector3(1.46,1.07,.63) if key in ["grass0","broom0"] else Vector3(.89,1.,.99)})
	var mm:=st.commit()
	mm.surface_set_material(0,m)
	meshes[key]=mm
	ranges[key]=limit

func read_id(f: FileAccess) -> String:
	return f.get_buffer(f.get_32()).get_string_from_ascii()

func build_tile(idx: int) -> void:
	var f:=FileAccess.open("res://assets/road/c%03d.bin"%idx,FileAccess.READ)
	if not f:
		push_error("Cannot load coastal tile %s"%idx)
		return
	var tile:=Node3D.new()
	tile.name="Coast_%02d"%idx
	for mi in f.get_32():
		var id:=read_id(f)
		var vc:=f.get_32()
		var ic:=f.get_32()
		var data:=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=f.get_buffer(vc*12).to_vector3_array()
		data[Mesh.ARRAY_NORMAL]=f.get_buffer(vc*12).to_vector3_array()
		data[Mesh.ARRAY_TEX_UV]=f.get_buffer(vc*8).to_vector2_array()
		if id=="earth":data[Mesh.ARRAY_TEX_UV2]=f.get_buffer(vc*8).to_vector2_array()
		data[Mesh.ARRAY_INDEX]=f.get_buffer(ic*4).to_int32_array()
		var am:=ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		am.surface_set_material(0,mats[id])
		var inst:=MeshInstance3D.new()
		inst.name=id
		inst.mesh=am
		if id=="isle":inst.layers=17
		if id in ["asphalt","edging","rail","tunnel_strip"]:
			inst.visibility_range_end=1240.
		if id in ["asphalt","edging","isle"]:
			inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.add_child(inst)
	for prop in f.get_32():
		var key:=read_id(f)
		var count:=f.get_32()
		var buf:=f.get_buffer(count*40).to_float32_array()
		if count==0 or not key in meshes:
			continue
		var inst:=MultiMeshInstance3D.new()
		inst.name=key
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=meshes[key]
		mm.instance_count=count
		for j in count:
			var i:=j*10
			var rotation:=Basis.from_euler(Vector3(buf[i+7],buf[i+6],buf[i+8]))
			rotation=rotation * Basis.from_scale(Vector3(buf[i+3],buf[i+4],buf[i+5]))
			mm.set_instance_transform(j,Transform3D(rotation,Vector3(buf[i],buf[i+1],buf[i+2])))
		inst.multimesh=mm
		if key.begins_with("forest"):inst.layers=17
		inst.visibility_range_end=ranges.get(key,480.)
		if key.begins_with("cat") or key in ["reed","grass0","broom0","shrub0","fern0","tube","forest0","forest1","reef"]:
			inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key in ["reed","grass0","broom0","fern0","shrub0","catgold","catwhite","catred","boulder","reef","signpole"]:
			inst.layers=8
		tile.add_child(inst)
	tiles[idx]=tile
	add_child(tile)
	f.close()

func set_sector(s: float) -> void:
	focus=s
	var idx:=clampi(floori((s+400.)*.005),0,TILE_COUNT-1)
	if idx==last_tile:
		return
	last_tile=idx
	for j in range(maxi(0,idx-5),mini(TILE_COUNT,idx+16)):
		if not j in tiles:
			build_tile(j)
	for j in tiles:
		tiles[j].visible = j>=idx-4 and j<=idx+14
	# Rebase the render transform in 200 m steps to preserve the submillimetre interior.
	var p:=road.pt(s)
	world_shift=Vector3(roundf(p.x/64.)*64.,0.,roundf(p.z/64.)*64.)
	position=-world_shift
	sea.position=world_shift
	mats.reed.set_shader_parameter("world_offset",Vector2(world_shift.x,world_shift.z))
	sea_shader.set_shader_parameter("sector_offset",Vector2(world_shift.x,world_shift.z))
