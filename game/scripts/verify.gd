extends SceneTree
const Road=preload("res://scripts/route.gd")
const Car=preload("res://scripts/vehicle.gd")
const DT=1./120.
var errors:=0
func check(yes:bool,msg:String)->void:
	if not yes:
		errors+=1
		print("FAIL ",msg)
	else:print("PASS ",msg)
func _initialize() -> void:
	var road:=Road.new()
	var sim:=Car.new(road)
	var dist_prev:=0.
	var max_drift:=0.
	var max_g:=0.
	var longest:=0.
	var sector:=-1
	var changes:=0
	var previous_gear:=1
	sim.set_tour(true)
	for i in 120*850:
		sim.advance(DT,0.,0.,0.,0.)
		if sim.gear!=previous_gear:
			changes+=1
			previous_gear=sim.gear
		if sim.s<dist_prev:longest+=DT
		dist_prev=sim.s
		max_drift=maxf(max_drift,absf(sim.offset-Car.LANE))
		max_g=maxf(max_g,absf(sim.side_g))
		var next:=road.sector(sim.s)
		if next!=sector:
			print("At %d m / %.1f s / %.1f km/h / %.2f m / G %.2f / %s"%[sim.s,sim.seconds,sim.speed*3.6,sim.offset,sim.side_g,Road.NAMES[next]])
			sector=next
		if sim.finished:break
	print("TOUR  /  %.2f s  /  peak %.2f km/h  /  max lane delta %.3f  /  max lateral %.3fg  /  %d shifts  /  collisions %d"%[sim.seconds,sim.top_kph,max_drift,max_g,changes,sim.impacts])
	check(sim.finished and sector==7,"All eight regions completed")
	check(sim.impacts==0 and max_drift<1.2,"Cruise holds lane")
	check(sim.seconds>300. and Road.LENGTH/(Car.TOP*1.06)>300.,"Minimum playtime exceeds five minutes even at the limiter")
	sim.restart()
	for i in 120*25:
		sim.advance(DT,1.,0.,0.,0.)
		if i%240==0:print("manual %d s  %.1f kph  %.2f m  %d  %.0f rpm"%[i/120,sim.speed*3.6,sim.offset,sim.gear,sim.rpm])
		if sim.speed>=100./3.6:
			print("0-100 km/h  %.3f s"%sim.seconds)
			break
	check(sim.speed>20.,"Accelerates with W")
	sim.teleport(6050.,100./3.6)
	for i in 120*8:
		sim.advance(DT,0.,1.,0.,0.)
		if sim.speed<.05:break
	print("100-0 km/h  %.3f m"%(sim.s-6050.))
	check(sim.s-6050.>29 and sim.s-6050.<55,"Full braking distance")
	for i in 184:sim.advance(DT,0.,1.,0.,0.)
	check(sim.gear==-1 and sim.speed<-.6,"Hold S after stopping to reverse")
	sim.teleport(6050.,30.)
	for i in 18:sim.advance(DT,0.,0.,1.,0.)
	for i in 120:sim.advance(DT,0.,0.,0.,0.)
	print("Turn tap 0.15s @108 -> offset %.2f heading %.3f"%[sim.offset,sim.yaw])
	check(sim.offset>Car.LANE+.15 and sim.offset<4.4,"Short steer tap")
	sim.restart()
	sim.teleport(6050.,30.)
	for i in 360:sim.advance(DT,1.,0.,-1.,0.)
	check(sim.impacts>0 and absf(sim.offset)<=Car.WALL and sim.speed<33.,"Guard rail contact and energy loss")
	sim.recover()
	check(sim.offset==Car.LANE and sim.yaw==0. and sim.resets==1,"Recovery keeps progress")
	sim.restart()
	check(not sim.finished and sim.impacts==0 and sim.seconds==0.,"Clean restart")
	print("VERIFICATION COMPLETE  failures ",errors)
	quit(errors)
