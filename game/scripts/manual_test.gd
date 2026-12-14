extends SceneTree
const Road=preload("res://scripts/route.gd")
const Vehicle=preload("res://scripts/vehicle.gd")
const DT=1./120.
func _initialize() -> void:
	var r:=Road.new()
	for style in range(6):
		var sim:=Vehicle.new(r)
		var ticks: int=[14,19,26,19,14,19][style]
		var steer:=.0
		var gas:=1.
		var brake:=0.
		var presses:=0
		var worst:=0.
		var avg_error:=0.
		var count:=0
		var left_lane:=0.
		var kt:=0.
		var last_hit:=0
		for i in range(120*990):
			if i%ticks==0:
				var v:=sim.speed
				var look:=maxf(6.3,v*.66)
				var heading:=sim.yaw+sim.lateral/maxf(v,4.)
				var shape:=r.bend(sim.s+v*.24)
				var feed:=(sim.offset-Vehicle.LANE)+heading*look+.13*look*sim.rate-.35*shape*look*look
				var aim:=-signf(feed) if absf(feed)>.32 else .0
				if aim!=steer and aim!=0.:presses+=1
				steer=aim
				gas=1.
				brake=0.
				if style<3:
					var cruise:=26.8
					gas=1. if v<cruise else 0.
					brake=1. if v>cruise+2. else 0.
				if style==4:steer=0.
				if style==5:sim.assist=false
			sim.advance(DT,gas,brake,steer,0.)
			if sim.impacts>last_hit:
				last_hit=sim.impacts
				if last_hit<=5:print("wall %d at %.1f (%d kph)"%[last_hit,sim.s,sim.speed*3.6])
			if sim.offset<.72 or sim.offset>3.03:left_lane+=DT
			worst=maxf(worst,absf(sim.offset-Vehicle.LANE))
			avg_error+=absf(sim.offset-Vehicle.LANE)
			count+=1
			if sim.finished or style==4 and sim.s>2000.:break
		print("Keyboard %d  step %d ms  done %.1f s  hits %d  peak %.2f km/h  mean error %.3f m  lane %.2f%%  key presses %d / min"%[style,roundi(ticks/120.*1000.),sim.seconds,sim.impacts,sim.top_kph,avg_error/count,100.-left_lane/sim.seconds*100.,roundi(presses*60./sim.seconds)])
	quit()
