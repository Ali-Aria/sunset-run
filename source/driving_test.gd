extends SceneTree
## No rendering, no saves. Exercise the optional challenges against live 120 Hz dynamics.
const Road=preload("res://scripts/route.gd")
const Car=preload("res://scripts/vehicle.gd")
const Book=preload("res://scripts/roadbook.gd")
const DT:=1./120.
var errors:=0
var road:=Road.new()
var car:=Car.new(road)
var book:=Book.new()
var traffic:=preload("res://scripts/traffic.gd").new()
var audio:=preload("res://scripts/acoustics.gd").new()

func check(ok:bool,label:String) -> void:
	if not ok:errors+=1
	print("PASS " if ok else "FAIL ",label)

func _initialize() -> void:
	traffic.sim=car
	traffic.sound=audio
	var steer:=0.
	var gas:=0.
	var brake:=0.
	var hand:=0.
	var logged:=0
	for i in 120*800:
		if i%14==0:
			# Same discrete keys as manual_test, different pedal decisions per landmark.
			var s:=car.s
			var v:=car.speed
			var look:=maxf(6.3,v*.66)
			var line:=3.29 if s>10603. and s<10792. else Car.LANE
			var feed:=(car.offset-line)+(car.yaw+car.lateral/maxf(v,4.))*look+.13*look*car.rate-.35*road.bend(s+v*.24)*look*look
			steer=-signf(feed) if absf(feed)>.32 and v>1. else .0
			var target:=26.8
			if s>10410. and s<10820.:target=16.
			if s>12037. and s<13565.:target=39.5
			if s>14620.:target=15.
			hand=0.
			gas=1. if v<target else 0.
			brake=1. if v>target+1.8 else 0.
			if s>9090. and s<9640.:
				gas=0.
				brake=0.
			if s>10731. and book.index==5 and book.state==Book.State.LIVE:
				gas=0.
				brake=1. if v>.21 else 0.
				hand=1.
		car.advance(DT,gas,brake,steer,hand)
		traffic.step(DT)
		if car.impact_age==0.:print("Contact at %.2f m, offset %.2f, speed %.2f, yaw %.2f"%[car.s,car.offset,car.speed,car.yaw])
		book.step(car,DT,hand)
		if book.state>=Book.State.STAMPED and logged==book.index:
			print("TASK ",logged+1," / ",book.state,"  s ",car.s,"  x ",car.offset,"  ",book.message)
			logged+=1
		if car.finished:break
	print("DRIVE %.2f s / impacts %d / stamps %d"%[car.seconds,car.impacts,book.count_stamps(book.earned)])
	check(car.finished and car.impacts==0,"Manual keyboard pacing completes the road without impacts")
	check(book.earned==255 and book.collection==255,"All eight stamps achievable in one drive")
	book.reset()
	car.restart()
	traffic.reset()
	check(book.collection==255 and book.earned==0,"Restart retains collection only")
	car.set_tour(true)
	for i in 120*600:
		car.advance(DT,0.,0.,0.,0.)
		traffic.step(DT)
		book.step(car,DT,0.)
		if car.finished:break
	check(car.finished and car.impacts==0 and book.earned==0,"Cruise earns no stamps and reaches beacon")
	book.reset()
	car.restart()
	car.active=true
	car.previous_s=189.
	car.s=192.
	book.step(car,DT,0.)
	car.s=197.
	book.step(car,DT,0.)
	for i in 200:
		car.s=191. if i%2 else 197.
		book.step(car,DT,0.)
	check(absf(book.value-7.)<.001,"Reversing cannot earn the same metre twice")
	car.recover()
	book.step(car,DT,0.)
	check(book.state==Book.State.MISSED,"Recovery invalidates the current challenge")
	book.reset()
	car.restart()
	car.teleport(189.9,27.)
	car.active=true
	car.advance(DT,1.,0.,0.,0.)
	book.step(car,DT,0.)
	car.strike_car(-1.,1.71,46.)
	book.step(car,DT,0.)
	check(book.state==Book.State.MISSED,"Contact invalidates the current challenge")
	var after_crash:=car.speed
	car.teleport(6000.,27.)
	car.strike_car(1.,.12,46.)
	check(car.speed>after_crash+12. and car.rate<0.,"Clipped wing retains forward speed and imparts yaw")
	car.restart()
	car.teleport(4700.,27.)
	car.active=true
	car.offset=Car.WALL
	car.rail_contact(DT,.4)
	var graze:=car.speed
	var force:=car.impact_force
	for j in 240:
		car.advance(DT,0.,0.,1.,0.)
	check(car.impacts==1 and car.scrape>.3 and car.speed<graze-2.,"Continuous rail contact counts once with drag")
	car.teleport(4700.,27.)
	car.offset=-Car.WALL
	car.rail_contact(DT,-8.)
	check(car.speed<graze-8. and car.impact_force>force+.5 and car.yaw>0.,"Hard strike rebounds and transfers more energy")
	car.teleport(10718.,19.)
	car.offset=Car.WALL
	car.rail_contact(DT,2.)
	check(car.impact_kind==Car.Contact.KERB,"Town kerb uses a different material")
	var stuck:=0
	for speed:float in [0.,5.,12.,25.,39.]:
		for side in range(16,44,2):
			car.restart()
			traffic.reset()
			car.active=true
			car.teleport(4650.,speed)
			car.offset=-.1*side
			car.seconds=(175.+6870.-car.s-36.)/traffic.lead_speed
			for i in 120*5:
				car.advance(DT,0.,0.,0.,0.)
				traffic.step(DT)
			if traffic.collisions>1 or traffic.distance(0,car.s)>-5.:
				print("BLOCKED speed ",speed," offset ",-.1*side," hits ",traffic.collisions)
				stuck+=1
	check(stuck==0,"70 oncoming encounters clear without repeated damage")
	traffic.free()
	audio.free()
	print("DRIVING TEST DONE ",errors," failures.")
	quit(errors)
