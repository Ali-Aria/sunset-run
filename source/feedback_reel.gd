extends SceneTree
## 60 Hz in-engine capture. Each cut starts from a setup on the road.
## After each setup the same inputs, controller, contact and audio code as the game run.
const Game=preload("res://scenes/drive.tscn")
const Car=preload("res://scripts/vehicle.gd")
var game:Node
var v:Car

func _initialize() -> void:
	call_deferred("run")

func key(code:Key,on:bool) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=on
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func cut(n:int,s:float,velocity:float,x:float,angle:=0.) -> void:
	for k in [KEY_A,KEY_D,KEY_S,KEY_W]:key(k,false)
	game.vehicles.reset()
	game.fragments.clear()
	game.last_impacts=0
	game.hud.section_time=0.
	game.hud.notify_time=0.
	game.hud.welcome=0.
	game.hud.sector=game.road.sector(s)
	game.hud.show_ui=n>=0
	game.book.reset(maxi(0,n))
	v.restart()
	v.assist=true
	v.teleport(s,velocity)
	v.active=true
	v.seconds=s/28.
	v.offset=x
	v.previous_offset=x
	v.yaw=angle
	v.previous_yaw=angle
	game.sound.old_pos=s
	game.sound.last_gear=v.gear
	game.draw_car(.001,true)

func run() -> void:
	game=Game.instantiate()
	root.add_child(game)
	current_scene=game
	v=game.sim
	game.book.enabled=true
	game.book.collection=0
	for j in 10:await process_frame
	for i in 1350:
		if game.hud.mode==1:game.hud.set_mode(0)
		match i:
			0:cut(2,4559.9,26.,Car.LANE)
			198:cut(3,6019.9,30.,Car.LANE)
			286:key(KEY_A,true)
			297:key(KEY_A,false)
			378:
				cut(-1,537.,30.,3.52,.032)
				v.assist=false
			442:key(KEY_D,true)
			509:
				key(KEY_D,false)
				key(KEY_A,true)
			522:key(KEY_A,false)
			588:cut(-1,4700.,33.,-.4,-.041)
			605:key(KEY_A,true)
			662:key(KEY_A,false)
			786:
				cut(-1,12958.,31.,-2.70)
				v.seconds=(175.+2.*6870.-v.s-78.)/game.vehicles.lead_speed
				game.draw_car(.001,true)
			996:cut(5,10694.,16.,3.27)
			1070:key(KEY_S,true)
		if i>1070 and v.speed<.2 and Input.is_key_pressed(KEY_S):key(KEY_S,false)
		if i%30==0 or v.impact_age<.016:
			print("reel ",i," / ",roundi(v.s)," m   %.2f km/h / %.2f x  hit %d %.2f rub %.2f  stamp %d"%[v.speed*3.6,v.offset,v.impacts,v.impact_force,v.scrape,game.book.earned])
		await process_frame
	game.shutdown()
