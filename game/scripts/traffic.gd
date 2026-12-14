extends Node3D
const Road=preload("res://scripts/route.gd")
const Car=preload("res://scripts/vehicle.gd")
const Audio=preload("res://scripts/acoustics.gd")
const COLORS:=["577a80","ece2c9","6e2630","b0b0ae","243c58","b26434","253239","bbb7a7","538782","5a3a37","c9cdd4","405369"]
const MODELS:=["fastback","touring","crossover"]
const START:=[175.,535.,1240.,1685.,2435.,2870.,3640.,4108.,4530.,5360.,6035.,6180.]
const CYCLE:=6870.
var road:Road
var sim:Car
var sound:Audio
var cars:Array[Node3D]=[]
var front:Array[Node3D]=[]
var rear:Array[Node3D]=[]
var headlamps:Array[SpotLight3D]=[]
var laybys:Array=[]
var on:=true
var lateral:PackedFloat32Array
var lead_speed:=20.53
var last_dist:PackedFloat32Array
var delay:PackedFloat32Array
var skid:PackedFloat32Array
var escape_side:PackedFloat32Array
var close_pass:=0.
var debug_distance:=-1.
var counter:=0
var collisions:=0
func _init() -> void:
	lateral.resize(START.size())
	last_dist.resize(START.size())
	delay.resize(START.size())
	skid.resize(START.size())
	escape_side.resize(START.size())
	reset()

func create(r:Road,v:Car,snd:Audio) -> void:
	road=r
	sim=v
	sound=snd
	var contact:=ShaderMaterial.new()
	contact.shader=preload("res://shaders/contact.gdshader")
	for i in START.size():
		var type:int=[0,2,1,0,2,1,2,1,0,1,2,0][i]
		var veh:Node3D=load("res://assets/auto/"+MODELS[type]+".glb").instantiate()
		veh.name="Oncoming_%02d"%i
		add_child(veh)
		for part in veh.find_children("*","MeshInstance3D",true,false):
			for j in part.mesh.get_surface_count():
				var m:StandardMaterial3D=part.mesh.surface_get_material(j)
				if m==null:continue
				if m.resource_name.begins_with("Coachwork"):
					var paint:StandardMaterial3D=m.duplicate()
					paint.albedo_color=Color(COLORS[i])
					paint.clearcoat_enabled=true
					paint.clearcoat=.67
					paint.clearcoat_roughness=.24
					paint.cull_mode=BaseMaterial3D.CULL_DISABLED
					part.set_surface_override_material(j,paint)
				elif m.resource_name=="Tint":m.cull_mode=BaseMaterial3D.CULL_DISABLED
		var shade:=MeshInstance3D.new()
		var plane:=PlaneMesh.new()
		plane.size=Vector2(2.59,5.58)
		plane.material=contact
		shade.mesh=plane
		shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shade.position.y=.024
		veh.add_child(shade)
		if not i in [2,6,9]:
			var stand:float=10577.+(1.5+i*3.87)*27.2
			# Leave the porches and the two footpaths clear.
			stand=10577.+(floorf((stand-10577.)/27.2)+.5)*27.2
			var side:float=1. if i%3!=1 else -1.
			park(veh,stand,side,i)
		var spot:=SpotLight3D.new()
		spot.position=Vector3(0.,.63,-2.52)
		spot.rotation.x=-.143
		spot.spot_range=16.
		spot.spot_angle=26.
		spot.spot_angle_attenuation=1.1
		spot.light_color=Color("ffdcad")
		spot.light_energy=4.5
		spot.light_specular=.52
		spot.spot_attenuation=.78
		spot.shadow_enabled=false
		spot.light_cull_mask=1
		veh.add_child(spot)
		headlamps.append(spot)
		cars.append(veh)
		front.append(veh.find_child("AxleFront*",true,false))
		rear.append(veh.find_child("AxleRear*",true,false))
		veh.visible=false
	update(0.,0.,true)

func park(original:Node3D,q:float,side:float,idx:int) -> void:
	var pad:=Node3D.new()
	pad.name="Layby_%02d"%idx
	add_child(pad)
	pad.transform=Transform3D(road.frame(q),road.pt(q,11.06*side,.145))
	var slab:=MeshInstance3D.new()
	var ground:=BoxMesh.new()
	ground.size=Vector3(5.66,1.03,7.54)
	var concrete:=StandardMaterial3D.new()
	concrete.albedo_color=Color("aaa197")
	concrete.albedo_texture=load("res://assets/pbr/concrete_wall_004_diff_1k.jpg")
	concrete.roughness=.95
	ground.material=concrete
	slab.mesh=ground
	slab.position.y=-.52
	pad.add_child(slab)
	var parked:=original.duplicate() as Node3D
	pad.add_child(parked)
	parked.rotation.y=.036*sin(q)+PI*(1. if idx%3==0 else .0)+(.87 if idx%2==1 else .0)
	for child in parked.find_children("*","MeshInstance3D",true,false):
		for j in child.mesh.get_surface_count():
			var m=child.mesh.surface_get_material(j)
			if m is StandardMaterial3D and m.emission_enabled:
				var off:StandardMaterial3D=m.duplicate()
				off.emission_enabled=false
				off.albedo_color=off.albedo_color.darkened(.41)
				child.set_surface_override_material(j,off)
	pad.visible=false
	laybys.append([q,pad])

func reset() -> void:
	delay.fill(0.)
	skid.fill(0.)
	escape_side.fill(0.)
	last_dist.fill(-500.)
	lateral.fill(-1.92)
	close_pass=0.
	collisions=0

func distance(i:int,s:float) -> float:
	if debug_distance>=0.:return debug_distance+float(i)*850.
	var start:float=START[i]-sim.seconds*lead_speed+delay[i]
	return fposmod(start-s+422.,CYCLE)-422.

func step(dt:float) -> void:
	if not on or not sim.active or sim.finished:return
	close_pass=maxf(0.,close_pass-dt)
	var closing:=maxf(7.,lead_speed+sim.speed)
	var trigger:=clampf(closing*.962,8.,64.)
	for i in START.size():
		var dist:=distance(i,sim.s)
		if skid[i]>0.:
			# Keep both noses apart while the other vehicle brakes and turns out.
			skid[i]=maxf(0.,skid[i]-dt)
			var drag:=lead_speed*dt*smoothstep(.34,1.48,skid[i])
			if dist>3.4 and dist<4.65 and absf(lateral[i]-sim.offset)<1.90:
				drag=maxf(drag,4.65-dist)
				# A stationary driver cannot create clearance by steering. Resolve
				# residual overlap progressively, even at zero wheel speed.
				if skid[i]<1.52:
					var away:=clampf(lateral[i]-escape_side[i]*2.06,-Car.WALL,Car.WALL)
					sim.offset=move_toward(sim.offset,away,dt*2.65)
			delay[i]+=drag
			dist+=drag
		if absf(dist)>110.:
			last_dist[i]=dist
			continue
		var side:=-1.92+.093*sin((sim.s+dist)*.014+float(i)*7.)
		if skid[i]>0.:
			var refuge:=-4.08 if escape_side[i]<0. else -.55
			lateral[i]=move_toward(lateral[i],lerpf(side,refuge,smoothstep(.0,.7,skid[i])),dt*5.3)
		else:
			if sim.offset<.03 and dist>=-6.:
				side-=smoothstep(.24,2.62,-sim.offset)*(1.-smoothstep(21.,75.,dist))*1.11
			lateral[i]=lerpf(lateral[i],side,1.-exp(-dt*5.44))
		if last_dist[i]>=trigger and dist<trigger and close_pass<=0.:
			close_pass=1.2
			sound.event("passing",minf(.88,.44+closing*.007),1.53)
		var dx:=lateral[i]-sim.offset-clampf(dist*.5,-1.7,1.7)*sin(sim.yaw)
		if absf(dist)<4.64 and absf(dx)<1.86 and skid[i]<=0.:
			collisions+=1
			var side_hit:=signf(dx) if absf(dx)>.24 else (-1. if sim.offset> -2.65 else 1.)
			# A strike already alongside cannot absorb frontal closing speed.
			var overlap:=(1.86-absf(dx))*smoothstep(1.4,4.2,dist)
			sim.strike_car(side_hit,overlap,closing)
			escape_side[i]=side_hit
			skid[i]=1.65
		last_dist[i]=dist

func update(_dt:float,s:float,instant:=false) -> void:
	visible=on
	if not on:return
	for site in laybys:site[1].visible=absf(site[0]-s)<243.
	for i in cars.size():
		var dist:=distance(i,s)
		var veh:=cars[i]
		var q:=s+dist
		if q< -312. or q>15150. or dist < -355. or dist>730.:
			veh.visible=false
			continue
		veh.visible=true
		if instant or absf(dist)<137. or counter%3==0:
			var spin:=escape_side[i]*.27*smoothstep(.32,1.53,skid[i])
			var pitch:=.048*skid[i]*sin((1.65-skid[i])*14.)*exp(-5.*(1.65-skid[i]))
			veh.transform=Transform3D(road.frame(q)*Basis.from_euler(Vector3(pitch,PI+spin,spin*.12)),road.pt(q,lateral[i],.014))
			front[i].rotation.x=fmod(q*2.86,TAU)
			rear[i].rotation.x=front[i].rotation.x
		headlamps[i].visible=absf(dist)<71.
		headlamps[i].light_energy=2.7+5.6*road.in_bore(q)
	counter+=1
