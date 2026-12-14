extends SceneTree
## Input integration test. Run from the checkout with --script res://scripts/playtest.gd.
const GAME=preload("res://scenes/drive.tscn")
var game:Node
var issues:=0
var dest:="res://../tests/input"
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dest))
	call_deferred("run")
func test(val:bool,name:String) -> void:
	if not val:issues+=1
	print("CHECK ",name," ", "PASS" if val else "FAIL")
func key(code:Key,on:=true) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.physical_keycode=code
	ev.pressed=on
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
func tap(code:Key) -> void:
	key(code)
	key(code,false)
func physics(ticks:int) -> void:
	for i in ticks:await physics_frame
func capture(title:String) -> void:
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	var result:=root.get_texture().get_image().save_png(dest+"/"+title+".png")
	test(result==OK,"Capture "+title)
func run() -> void:
	game=GAME.instantiate()
	root.add_child(game)
	current_scene=game
	game.sound.muted=true
	var v=game.sim
	await physics(46)
	await capture("01_start")
	test(v.speed==0 and v.s==0,"Start stationary")
	key(KEY_W)
	await physics(410)
	test(v.speed>11 and v.gear>=1,"W accelerates")
	key(KEY_D)
	await physics(34)
	key(KEY_D,false)
	var x:float=v.offset
	await physics(22)
	test(v.offset>1.92 and v.offset>x,"Right steer")
	key(KEY_A)
	await physics(37)
	key(KEY_A,false)
	key(KEY_W,false)
	await physics(15)
	await capture("02_corner")
	var before:float=v.speed
	key(KEY_SPACE)
	await physics(99)
	key(KEY_SPACE,false)
	test(v.speed<before-2.1,"Handbrake")
	key(KEY_S)
	await physics(356)
	test(v.speed<-.1 and v.gear==-1,"Brake then reverse")
	await capture("03_reverse")
	key(KEY_S,false)
	tap(KEY_R)
	await physics(6)
	test(v.resets==1 and absf(v.offset-1.89)<.12,"Recover")
	tap(KEY_C)
	await physics(230)
	test(v.speed>3 and v.pilot,"Cruise")
	tap(KEY_ESCAPE)
	await physics(4)
	await capture("04_pause")
	var d:float=v.s
	await physics(38)
	test(game.hud.mode==1 and v.s==d,"Pause time")
	tap(KEY_ENTER)
	await physics(39)
	test(game.hud.mode==0 and v.s>d,"Resume by Enter")
	key(KEY_A)
	await physics(14)
	key(KEY_A,false)
	test(not v.pilot,"Steer cancels cruise")
	v.teleport(6032.,27.)
	tap(KEY_P)
	await physics(5)
	tap(KEY_B)
	await physics(5)
	test(game.hud.mode==3 and game.hud.photo_bars,"Photo mode")
	await capture("05_photo")
	tap(KEY_P)
	tap(KEY_T)
	tap(KEY_M)
	tap(KEY_F)
	await physics(6)
	test(not game.vehicles.on and game.hud.music and not v.assist,"T M F settings")
	tap(KEY_F4)
	await physics(18)
	test(game.low_quality and root.scaling_3d_scale<1.,"Low graphics")
	tap(KEY_F4)
	test(not game.low_quality,"Return to full graphics")
	tap(KEY_H)
	var fast:bool=game.args.has("fastfinish")
	v.teleport(14794.,40.9 if fast else 19.)
	await physics(666 if fast else 405)
	test(v.finished and game.hud.mode==2,"Cross finish")
	test(v.speed<.1,"Vehicle stopped at beacon")
	await capture("06_finish")
	tap(KEY_ENTER)
	await physics(21)
	test(not v.finished and not v.active and v.s==0.,"Restart from finish")
	await capture("07_again")
	print("PLAYTEST DONE ",issues," failures.")
	game.shutdown()
