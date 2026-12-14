extends RefCounted
## One optional, independently scored stretch of road per district.
const Road=preload("res://scripts/route.gd")
const Car=preload("res://scripts/vehicle.gd")
const TITLES:=["沿崖起步","湿弯控速","隧道定速","横风守线","下坡滑行","渔港小憩","飞越海岬","从容抵达"]
const GOALS:=[
	"在右侧车道内行驶 500 m",
	"侧向力不超过 0.45 g，累计 900 m",
	"保持 85–105 km/h 行驶 350 m",
	"抵住阵风，在车道中央行驶 1 km",
	"松开油门和刹车，滑行 450 m",
	"靠右驶入蓝线区，停稳 1 秒",
	"在 23 秒内驶过斜拉桥",
	"以 45–65 km/h 通过终点"]
const START:=[190.,2340.,4560.,6020.,9090.,10710.,12924.,14490.]
const END:=[850.,3490.,5030.,7510.,10010.,10790.,13680.,Road.LENGTH]
const TARGET:=[500.,900.,350.,1000.,450.,1.,23.,1.]
const PREVIEW:=215.
enum State { AHEAD, LIVE, STAMPED, MISSED, SKIPPED }
var state:=State.AHEAD
var index:=0
var practice:=-1
var earned:=0
var collection:=0
var enabled:=true
var value:=0.
var valid:=false
var high_water:=0.
var timer:=0.
var message:=""
var before_hits:=0
var before_resets:=0
signal stamped

func reset(point:=-1) -> void:
	practice=point
	earned=0
	index=maxi(0,point)
	clear_stage()

func clear_stage() -> void:
	state=State.AHEAD
	value=0.
	valid=false
	high_water=0.
	timer=0.
	message=""

func count_stamps(mask:int) -> int:
	var n:=0
	for i in TITLES.size():
		if mask & (1<<i):n+=1
	return n

func result(ok:bool,why:String) -> void:
	state=State.STAMPED if ok else State.MISSED
	timer=3.75
	message=why
	if ok:
		earned |= 1<<index
		collection |= 1<<index
		stamped.emit()

func skip() -> void:
	if state==State.LIVE:state=State.SKIPPED

func step(car:Car,dt:float,hand:float) -> void:
	if not car.active or index>=START.size():return
	if state>=State.STAMPED:
		timer=maxf(0.,timer-dt)
		if timer<=0. and car.s>=END[index]:
			index+=1
			clear_stage()
		return
	var start:float=START[index]
	var end:float=END[index]
	if state==State.AHEAD:
		if car.s<start:return
		if car.pilot or car.previous_s>start+.5:
			state=State.SKIPPED
			return
		state=State.LIVE
		high_water=start
		before_hits=car.impacts
		before_resets=car.resets
	if car.pilot:
		skip()
		return
	if car.impacts!=before_hits or car.impact_age<dt*.51 or car.resets!=before_resets:
		result(false,"车辆已复位" if car.resets!=before_resets else "发生碰撞")
		return
	# Award each metre at most once, even after a reverse or a long stop.
	var distance:=maxf(0.,minf(car.s,end)-high_water)
	high_water+=distance
	var centre:=absf(car.offset-Car.LANE)
	var speed:=car.speed*3.6
	match index:
		0:valid=centre<=1.
		1:valid=absf(car.side_g)<=.45
		2:valid=speed>=85. and speed<=105.
		3:valid=centre<=.74
		4:valid=car.drive_input<.04 and car.brake_input<.04 and hand<.04 and car.gear>0
		5:
			valid=car.s>=start and car.s<=end and car.offset>=2.8 and absf(car.speed)<.25
			value=value+dt if valid else 0.
			if value>=1.-.00001:
				result(true,"已停稳，按 P 取景")
			elif car.s>=end:result(false,"已驶过蓝线区")
			return
		6:
			value+=dt
			valid=value<=TARGET[index]+.00001
			if car.s>=end or not valid:
				result(valid,"用时 %.1f 秒"%value if valid else "超过 23 秒")
			return
		7:
			valid=speed>=45. and speed<=65.
			value=clampf((car.s-start)/(end-start),0.,1.)
			if car.s>=end:result(valid,"过线 %.1f km/h"%speed)
			return
	if valid:value+=distance
	if car.s>=end:
		result(value>=TARGET[index],"达标 %d m  /  目标 %d m"%[floori(value),int(TARGET[index])])

func visible_at(car:Car) -> bool:
	if not enabled or car.pilot or index>=START.size() or not car.active:return false
	if state==State.AHEAD:return car.s>=START[index]-PREVIEW and car.s<=START[index]
	return state==State.LIVE or timer>0.

func fraction() -> float:
	if state==State.STAMPED:return 1.
	return clampf(value/TARGET[index],0.,1.)

func cue(car:Car) -> String:
	if state==State.AHEAD:return "前方 %d m"%ceili(START[index]-car.s)
	if state>=State.STAMPED:return message
	var speed:="%.0f km/h"%(car.speed*3.6)
	var meters:="%d / %d m"%[floori(value),int(TARGET[index])]
	if index<5 and value>=TARGET[index]:return "里程已达标，保持无碰撞"
	match index:
		0:return ("保持车道" if valid else "回到右车道")+"    "+meters
		1:return "%.2f g    "%absf(car.side_g)+meters
		2:return speed+"    "+meters
		3:
			var gust:="风弱" if absf(car.wind)<.15 else ("风向右" if car.wind>0. else "风向左")
			return gust+"    "+("保持" if valid else "回正")+"    "+meters
		4:return ("滑行中" if valid else "松开踏板")+"    "+meters
		5:
			if car.offset<2.8:return "向右靠近蓝线"
			if not valid:return "刹停后松开刹车"
			return "已停稳 %.1f 秒"%value
		6:
			if car.s>END[index]-170.:return "%.1f s    前方右弯，准备减速"%maxf(0.,23.-value)
			return "%.1f s    还剩 %d m"%[maxf(0.,23.-value),ceili(END[index]-car.s)]
		_:return speed+"    距终点 %d m"%ceili(END[index]-car.s)
