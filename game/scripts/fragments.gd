extends MultiMeshInstance3D
## Short-lived hot chips and flakes, in the road's floating-origin coordinates.
const Car=preload("res://scripts/vehicle.gd")
const LIMIT:=144
var rng:=RandomNumberGenerator.new()
var shards:Array[Chip]=[]
var carry:=0.

class Chip:
	var pos:Vector3
	var velocity:Vector3
	var up:Vector3
	var tint:Color
	var size:float
	var age:=0.
	var life:float
	var ground:Vector3
	var hot:bool

func _ready() -> void:
	name="ContactDebris"
	rng.seed=1712
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo=true
	var box:=BoxMesh.new()
	box.material=mat
	multimesh=MultiMesh.new()
	multimesh.mesh=box
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.instance_count=LIMIT
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clear()

func clear() -> void:
	shards.clear()
	carry=0.
	multimesh.visible_instance_count=0
	visible=false

func spray(car:Car,count:int,rubbing:=false) -> void:
	var hit_car:=not rubbing and car.impact_kind==Car.Contact.CAR
	var side:=car.rail_side if rubbing else car.impact_side
	var stone:=car.s>=10548. and car.s<=11784. and not hit_car
	var frame:=car.road.frame(car.s)
	var contact_x:=car.offset+side*.56 if hit_car else side*5.33
	var ground:=car.road.pt(car.s+2.38,contact_x)
	var strength:=car.scrape if rubbing else car.impact_force
	var v:=car.speed if rubbing else car.impact_speed
	for i in mini(count,LIMIT-shards.size()):
		var chip:=Chip.new()
		chip.up=frame.y
		chip.hot=not stone and rng.randf()>(.67 if hit_car else .14)
		chip.ground=ground
		var start_x:=rng.randf_range(-.65,.65) if hit_car else -side*.05
		var height:=.16 if stone else rng.randf_range(.62,.86)
		chip.pos=ground+frame*Vector3(start_x,height,rng.randf_range(-.22,.16))
		var vx:=rng.randf_range(-6.,6.) if hit_car else -side*rng.randf_range(.2,2.9)
		var vy:=rng.randf_range(1.,6.2)*(.69+.69*strength)
		var vz:=rng.randf_range(-7.,1.5)-car.speed*.52 if hit_car else -v*rng.randf_range(.63,1.06)
		chip.velocity=frame*Vector3(vx,vy,vz)
		chip.life=rng.randf_range(.16,.48) if chip.hot else rng.randf_range(.37,1.16)
		if chip.hot:
			chip.tint=Color(5.4,rng.randf_range(.68,2.9),.17)
			chip.size=rng.randf_range(.004,.010)
		else:
			chip.tint=Color(.22,.18,.14) if stone else [Color(.025,.024,.023),Color(.28,.30,.34),Color(.075,.05,.04),Color(.65,.59,.53)][i%4]
			chip.size=rng.randf_range(.005,.026)
		shards.append(chip)

func step(dt:float,car:Car) -> void:
	if car.rail_side!=0. and car.scrape>.08:
		carry+=dt*car.scrape*145.
		if carry>=1.:
			spray(car,floori(carry),true)
			carry-=floorf(carry)
	if shards.is_empty():
		if visible:clear()
		return
	visible=true
	for i in range(shards.size()-1,-1,-1):
		var c:=shards[i]
		c.age+=dt
		if c.age>c.life:
			shards.remove_at(i)
			continue
		c.velocity-=Vector3.UP*9.81*dt
		c.pos+=c.velocity*dt
		var h:=c.up.dot(c.pos-c.ground)
		if h<.02 and c.velocity.dot(c.up)<0.:
			c.pos+=c.up*(.02-h)
			c.velocity=c.velocity.bounce(c.up)*.37
	multimesh.visible_instance_count=shards.size()
	for i in shards.size():
		var c:=shards[i]
		var fade:=1.-smoothstep(.47,1.,c.age/c.life)
		var w:=c.size*maxf(.01,fade)
		var basis:=Basis.from_euler(Vector3(c.age*11.,i+c.age*22.,c.age*9.))
		var size:=Vector3(w*1.54,w*.24,w*.77)
		if c.hot:
			var dir:=c.velocity.normalized()
			basis=Basis.looking_at(dir,Vector3.RIGHT if absf(dir.y)>.98 else Vector3.UP)
			size=Vector3(w,w,w*minf(22.,4.+c.velocity.length()*.42))
		multimesh.set_instance_transform(i,Transform3D(basis*Basis.from_scale(size),c.pos))
		multimesh.set_instance_color(i,c.tint)
