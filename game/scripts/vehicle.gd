extends RefCounted
## Fixed-step single-track dynamics. Metres, seconds, radians. +offset is to the right.
## Road position is a curvilinear coordinate, not a scripted animation.
const Road=preload("res://scripts/route.gd")
const TOP := 148.0/3.6
const REVERSE := -30.0/3.6
const MASS := 1480.
const INERTIA := 2350.0
const A := 1.19
const B := 1.44
const WB := A+B
const CF := 95500.0
const CR := 109500.0
const TYRE_RADIUS := .336
const DRIVE := 3.84
const RATIOS := [3.38,3.35,2.12,1.53,1.19,.972,.788]
const LANE := 1.89
const WALL := 4.40
const START_IDLE := 890.0
enum Contact { NONE, RAIL, KERB, CAR }
var road: Road
var s:=0.0
var offset:=LANE
var yaw:=0.0
var rate:=0.0
var speed:=0.0
var lateral:=0.0
var rpm:=START_IDLE
var gear:=1
var rack:=0.0
var steer:=0.0
var drive_input:=0.0
var brake_input:=0.0
var long_g:=0.0
var side_g:=0.0
var slip:=0.0
var rumble:=0.0
var impact:=0.0
var impact_side:=0.
var impact_kind:=Contact.NONE
var impact_age:=10.
var impact_force:=0.
var impact_speed:=0.
var scrape:=0.
var rail_side:=0.
var wind:=0.
var shift_pulse:=0.0
var impacts:=0
var resets:=0
var top_kph:=0.0
var seconds:=0.0
var active:=false
var finished:=false
var pilot:=false
var used_pilot:=false
var assist:=true
var off_lane:=0.0
var reverse_hold:=0.0
var shift_time:=0.0
var steer_hold:=0.
var hands_off:=0.
var last_side:=0
var previous_s:=0.0
var previous_offset:=LANE
var previous_yaw:=0.0
var previous_speed:=0.
var steering_wheel:=0.
var sample_time:=0.
var target_kph:=100.
var cruise_gain:=1.
var end_rollout:=0.
var recovery:=0.0
var stop_hold:=true

func _init(r:Road) -> void:
	road=r

func teleport(distance:float,velocity:=0.0) -> void:
	s=clampf(distance,0.,Road.LENGTH)
	offset=LANE
	yaw=0.
	speed=velocity
	previous_s=s
	previous_offset=offset
	previous_yaw=yaw
	previous_speed=speed
	lateral=0.
	rate=0.
	steer=0.
	rack=0.
	steering_wheel=0.
	gear=choose_gear(speed)
	rpm=maxf(START_IDLE,engine_speed(speed,gear))
	drive_input=0.
	brake_input=0.
	shift_time=0.
	shift_pulse=0.
	reverse_hold=0.
	long_g=0.
	side_g=0.
	rumble=0.
	slip=0.
	impact=0.
	impact_side=0.
	impact_kind=Contact.NONE
	impact_age=10.
	impact_force=0.
	impact_speed=0.
	scrape=0.
	rail_side=0.
	wind=0.
	steer_hold=0.
	hands_off=0.
	sample_time=0.
	stop_hold=absf(velocity)<.2

func recover() -> void:
	if finished:return
	teleport(s,clampf(speed*.48,0.,14.))
	recovery=1.
	if active:resets+=1

func restart() -> void:
	teleport(0.)
	impacts=0
	resets=0
	seconds=0.
	top_kph=0.
	active=false
	finished=false
	pilot=false
	used_pilot=false
	off_lane=0.
	end_rollout=0.
	recovery=0.
	
func engine_speed(v:float,g:int) -> float:
	return absf(v) * (60./(TAU*TYRE_RADIUS))*DRIVE * RATIOS[maxi(0,g)]
	
func choose_gear(v:float) -> int:
	if v<-.01:return -1
	for i in range(1,6):
		if engine_speed(v,i)<3950.:return i
	return 6

func shift(new_gear:int) -> void:
	gear=new_gear
	shift_time=.29
	shift_pulse=1.

func assistance_angle(k:float,v:float) -> float:
	var u:=maxf(v,1.)
	var understeer:=MASS/WB*(B/CF-A/CR)
	return (WB+understeer*u*u)*k

func tour_angle(v:float) -> float:
	# Track the same centreline as a human driver. Feed-forward is complemented
	# by a look-ahead heading correction, so it uses the same tyres and grip limits.
	var kd:=road.bend(s+v*.19)
	var curved:=assistance_angle(kd,v)
	var slip_goal:=kd*(B-MASS*A*v*v/(WB*CR))
	var ahead:=maxf(5.1,absf(v)*.69)
	var err:=offset-LANE+ahead*(yaw+slip_goal)
	var feed:=curved-assistance_angle(1.92*err/(ahead*ahead),v)
	feed-=.07*(rate-v*kd)
	return clampf(feed,-.546,.546)
	
func tour_speed() -> float:
	var vmax:=32.8*cruise_gain
	for j in 14:
		var ahead:=float(j)*13.
		var curve:=absf(road.bend(s+ahead))
		var safe:=sqrt(3.98/maxf(.0001,curve))
		vmax=minf(vmax,sqrt(safe*safe+2.*2.9*maxf(0.,ahead-19.)))
	if s>10220. and s<11850.:
		vmax=minf(vmax,23.7)
	if s>13750.:
		vmax=minf(vmax,27.)
	vmax=minf(vmax,sqrt(2.*2.8*maxf(0.,Road.LENGTH-s)+8.*8.))
	return maxf(8.,vmax)
	
func set_tour(on:bool) -> void:
	pilot=on and not finished
	if pilot:
		if gear<0:gear=1
		used_pilot=true
		target_kph=tour_speed()*3.6
		sample_time=0.
	
func drivetrain(dt:float,gas:float,brakes:float,e_brake:float) -> float:
	if gas>.02:stop_hold=false
	if speed<.11 and speed>-.125 and brakes>.3 and gas<.03:
		stop_hold=true
		reverse_hold+=dt
		if reverse_hold>.54 and gear>=0 and not pilot:
			gear=-1
			shift_time=.12
			stop_hold=false
	elif brakes<.1 or gas>.1:
		reverse_hold=0.
	if gear<0 and gas>.05 and speed>-.2:
		gear=1
		shift_time=.13
		speed=0.
	if gear<0:
		var tmp:=gas
		gas=brakes
		brakes=tmp
		if gas>.1:stop_hold=false
	elif speed<-.1 and brakes>.1:
		brakes=1.
	drive_input=move_toward(drive_input,gas,dt*(3.8 if gas>drive_input else 7.6))
	brake_input=move_toward(brake_input,brakes,dt*(6.5 if brakes>brake_input else 9.))
	shift_time=maxf(0.,shift_time-dt)
	shift_pulse=maxf(0.,shift_pulse-dt*3.15)
	var v:=absf(speed)
	var revs:=engine_speed(speed,gear)
	if shift_time<=0. and gear>0:
		var up:=lerpf(3200.,6050.,smoothstep(.18,1.,drive_input))
		if gear<6 and revs>up and (v<39.5 or gear<4 or drive_input<.79):
			shift(gear+1)
		elif gear>1 and (revs<1490. or (drive_input>.83 and revs<3000. and v<37.)) and engine_speed(speed,gear-1)<up-650.:
			shift(gear-1)
	var min_rpm:=START_IDLE+drive_input*maxf(0.,1.-v/9.)*1350.
	var target_rpm:=maxf(min_rpm,engine_speed(speed,gear))
	rpm=lerpf(rpm,target_rpm,1.-exp(-dt*(8.5 if shift_time>0. else 15.)))
	var torque:=lerpf(208.,274.,smoothstep(800.,3400.,rpm))*(1.-.256*smoothstep(4500.,6900.,rpm))
	var clutch:=1.-.81*sin(PI*clampf(shift_time/.29,0.,1.))
	var force:float=drive_input*torque*DRIVE*RATIOS[maxi(0,gear)]*.855*clutch/TYRE_RADIUS
	var throttle_limit:=1.-smoothstep(TOP-1.7,TOP,v)*.92
	force*=throttle_limit
	if gear<0:force=-force*.49
	var accel:=force/MASS
	accel-=sin(road.slope(s))*9.81
	var resistance:=.148+.000272*v*v+(.185+.000066*rpm)*(1.-drive_input)+.21*rumble
	var braking:=brake_input*9.96+e_brake*6.7
	var prev:=speed
	var driven:=speed+accel*dt
	speed=move_toward(driven,0.,(braking+resistance)*dt)
	if stop_hold and v<.21:speed=0.
	if gear>=0:speed=maxf(speed,0.)
	else:speed=minf(speed,0.)
	speed=clampf(speed,REVERSE,TOP)
	return (speed-prev)/dt
	
func steering(dt:float,command:float) -> void:
	var v:=absf(speed)
	var input_sign:=signi(roundi(command*64.))
	if input_sign==0:
		hands_off+=dt
		steer_hold=0.
	else:
		hands_off=0.
		steer_hold=steer_hold+dt if input_sign==last_side else 0.
	last_side=input_sign
	var relaxation:=8.0 if input_sign==0 else 5.6
	if command*steer<0.:relaxation=10.2
	steer=move_toward(steer,command,dt*relaxation)
	var desired:=0.
	if pilot:
		desired=tour_angle(maxf(0.,speed))
	else:
		var limit:=clampf(.528/(1.+.0149*v*v)+.012,.022,.54)
		var scaled:=steer*(.60+.40*absf(steer))
		desired=scaled*limit
		if assist and speed>3.:
			var help:=smoothstep(3.,14.,v)
			var k:=road.bend(s+v*.16)
			var ff:=assistance_angle(k,v)
			var near_center:=1.-smoothstep(.1,.8,absf(command))
			# Mild road camber/curvature compensation and natural self alignment.
			var weight:=.31+.19*near_center
			var align:=clampf(-yaw*5.65/maxf(v,9.),-limit*.41,limit*.41)
			desired+=help*(ff*weight+align*(.13+.87*near_center))
			if absf(offset)>3.70:
				desired-=help*signf(offset)*.25*limit*smoothstep(3.7,4.3,absf(offset))*near_center
	var response:=14.5 if pilot else (10.8 if absf(steer)<.12 else 8.9)
	rack=lerpf(rack,desired,1.-exp(-dt*response))
	steering_wheel=lerpf(steering_wheel,rack,1.-exp(-dt*21.))
	
func contact(kind:Contact,side:float,strength:float) -> void:
	impacts+=1
	impact_kind=kind
	impact_side=side
	impact_age=0.
	impact_force=clampf(strength,.10,1.)
	impact_speed=absf(speed)
	impact=impact_force

func strike_car(side:float,overlap:float,closing:float) -> void:
	# Longitudinal energy transfer grows with bumper overlap. A clipped wing
	# mirror should give a lateral shove without stopping the car.
	var nose:=smoothstep(.08,1.25,overlap)
	var force:=clampf((.22+.78*nose)*(.35+closing/67.),.18,1.)
	contact(Contact.CAR,side,force)
	speed*=lerpf(.90,.13,nose)*(.99-.09*force)
	lateral=clampf(lateral*.27-side*(1.5+force*2.3),-4.6,4.6)
	rate=rate*.21-side*(.18+force*.42)
	rack*=.34
	steer*=.45
	shift_time=maxf(shift_time,.19*nose)
	long_g=-force*1.14

func rail_contact(dt:float,side_speed:float) -> void:
	var side:=signf(offset)
	var gap:=WALL-absf(offset)
	if gap>.36 or side!=rail_side:rail_side=0.
	var rubbing:=0.
	if gap<=0.:
		offset=side*WALL
		var normal:=side*side_speed
		var v:=absf(speed)
		var fwd:=signf(speed)
		if normal>0. and active:
			var first:=rail_side==0.
			var hard:=smoothstep(.6,7.6,normal)
			if first:
				rail_side=side
				var kerb:=s>=10548. and s<=11784.
				contact(Contact.KERB if kerb else Contact.RAIL,side,.09+.09*normal+.004*v)
				speed*=1.-clampf(.019+.017*normal+.31*hard,.02,.72)
				rate=-side*fwd*(.025+.33*hard)
				steer*=.48
				rack*=.37
			# Resolve the normal component once. Sustained pressure produces
			# friction per second, independent of the physics or display rate.
			var rebound:=hard if first else 0.
			yaw=-side*fwd*.105*rebound
			lateral=-side*.68*rebound
			if not first:
				rate=move_toward(rate,0.,dt*4.)
				speed=move_toward(speed,0.,dt*(.85+.14*v))
			rubbing=smoothstep(.3,8.,v)*(.48+.52*clampf(v/TOP,0.,1.))
	scrape=lerpf(scrape,rubbing,1.-exp(-dt*(32. if rubbing>scrape else 10.)))

func advance(dt:float,gas:float,brakes:float,command:float,e_brake:float) -> void:
	previous_s=s
	previous_offset=offset
	previous_yaw=yaw
	previous_speed=speed
	impact_age+=dt
	impact=impact_force*exp(-impact_age*5.6)
	recovery=maxf(0.,recovery-dt)
	if finished:
		scrape=move_toward(scrape,0.,dt*8.)
		wind=0.
		speed=move_toward(speed,0.,dt*8.4)
		end_rollout+=dt
		s=minf(Road.LENGTH+112.,s+speed*dt)
		offset=move_toward(offset,LANE,dt*1.49)
		yaw=move_toward(yaw,0.,dt*.6)
		gear=choose_gear(speed)
		rpm=lerpf(rpm,maxf(START_IDLE,engine_speed(speed,gear)),1.-exp(-dt*4.6))
		steering_wheel=move_toward(steering_wheel,0.,dt*.57)
		drive_input=0.
		brake_input=1.
		long_g=move_toward(long_g,-.7 if speed>.5 else 0.,dt*2.)
		side_g=move_toward(side_g,0.,dt*2.)
		return
	if pilot and (absf(command)>.05 or brakes>.05 or gas>.05 or e_brake>.2):
		pilot=false
	if pilot:
		sample_time-=dt
		if sample_time<=0.:
			target_kph=tour_speed()*3.6
			sample_time=.097
		var want_acc:=(target_kph/3.6-speed)*1.66+9.81*sin(road.slope(s))+.46
		gas=clampf(want_acc/3.38,.0,.88)
		brakes=clampf(-want_acc/9.1,.0,.73)
		command=0.
	if not active and (gas>.01 or pilot or brakes>.1):
		active=true
	if active:seconds+=dt
	rumble=lerpf(rumble,smoothstep(3.04,3.65,absf(offset)),1.-exp(-dt*20.))
	var ax:=drivetrain(dt,gas,brakes,e_brake)
	steering(dt,command)
	var v:=absf(speed)
	var lateral_accel:=0.
	var change:=0.
	var grip:=(1.00-.26*rumble)*sqrt(maxf(.25,1.-pow(clampf(ax/11.,-.95,.95),2)))
	grip*=1.-(.105+.19*smoothstep(26.,39.,v))*road.damp(s)
	wind=road.crosswind(s)*smoothstep(6.,30.,v)
	var target_slip:=0.
	if speed>4.1:
		var front:=rack-atan2(lateral+A*rate,v)
		var rear:=-atan2(lateral-B*rate,v)
		var Fz_front:=MASS*clampf(9.81*B/WB-ax*.46/WB,3.6,7.75)
		var Fz_rear:=MASS*9.81-Fz_front
		var peak_f:=1.017*grip*Fz_front
		var peak_r:=1.085*grip*Fz_rear*(1.-e_brake*.54)
		var fyf:=peak_f*tanh(CF*front/peak_f)
		var fyr:=peak_r*tanh(CR*rear/peak_r)
		lateral_accel=(fyf*cos(rack)+fyr)/MASS-9.81*road.bank(s)+wind*1.85
		var angular_acc:=(A*fyf*cos(rack)-B*fyr)/INERTIA+wind*.32
		var stability:=maxf(0.,absf(lateral)-v*.115)
		angular_acc-=rate*stability*1.8
		change=clampf(angular_acc,-9.,9.)
		lateral+=dt*(lateral_accel-speed*rate)
		lateral=clampf(lateral,-v*.23,v*.23)
		rate=clampf(rate+change*dt,-1.7,1.7)
		target_slip=smoothstep(.048,.154,maxf(absf(front),absf(rear)))
	else:
		rate=lerpf(rate,speed*tan(rack)/WB,1.-exp(-dt*16.))
		lateral=lerpf(lateral,B*rate,1.-exp(-dt*16.))
		lateral_accel=speed*rate
	var ds:=(speed*cos(yaw)-lateral*sin(yaw))/maxf(.91,1.-road.bend(s)*offset)
	var side_speed:=speed*sin(yaw)+lateral*cos(yaw)
	offset+=side_speed*dt
	yaw+=dt*(rate-ds*road.bend(s))
	yaw=clampf(yaw,-.89,.89)
	s=clampf(s+ds*dt,0.,Road.LENGTH)
	if s<=0. and speed<0.:
		speed=0.
		gear=1
		reverse_hold=0.
	rail_contact(dt,side_speed)
	if absf(offset)>3. or offset<.68:off_lane+=dt
	slip=lerpf(slip,target_slip,1.-exp(-dt*13.))
	long_g=lerpf(long_g,clampf(ax/9.81,-1.1,.79),1.-exp(-dt*9.))
	side_g=lerpf(side_g,clampf(lateral_accel/9.81,-1.34,1.34),1.-exp(-dt*10.))
	top_kph=maxf(top_kph,speed*3.6)
	if s>=Road.LENGTH:
		finished=true
		pilot=false
		end_rollout=0.
