extends SceneTree
const Game=preload("res://scenes/drive.tscn")
const Book=preload("res://scripts/roadbook.gd")
var game:Node
var failures:=0
var dest:=ProjectSettings.globalize_path("res://../tests/driving/")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(dest)
	call_deferred("run")

func check(ok:bool,title:String) -> void:
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",title)

func tap(code:Key) -> void:
	for press in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=press
		Input.parse_input_event(e)
		Input.flush_buffered_events()

func capture(title:String) -> void:
	for j in 5:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg(dest+title+".jpg",.965)==OK,title)

func jump(n:int,q:float,v:float) -> void:
	game.book.reset(n)
	game.sim.restart()
	game.sim.active=true
	game.sim.teleport(q,v)
	game.hud.welcome=0.
	game.hud.sector=n
	game.hud.notify_time=0.
	game.hud.section_time=0.
	game.vehicles.reset()
	game.last_impacts=0
	game.draw_car(.016,true)

func run() -> void:
	game=Game.instantiate()
	root.add_child(game)
	current_scene=game
	var b:Book=game.book
	var v=game.sim
	b.collection=0
	b.enabled=true
	for j in 18:await process_frame
	tap(KEY_ESCAPE)
	tap(KEY_6)
	check(game.hud.book_selection==5 and not v.active,"Number previews destination only")
	await capture("option")
	tap(KEY_ESCAPE)
	check(game.hud.mode==1 and game.hud.book_selection==-1,"Cancel keeps current drive")
	tap(KEY_RIGHT)
	tap(KEY_DOWN)
	check(game.hud.book_selection==1,"Pad navigation actions")
	tap(KEY_ENTER)
	check(b.practice==1 and v.s==2000. and not v.active and game.hud.mode==0,"Practice starts before damp section")
	tap(KEY_J)
	check(not b.enabled,"Book prompts off")
	tap(KEY_J)
	check(b.enabled,"Book prompts on")
	jump(0,189.,28.)
	await capture("first")
	check(b.state==Book.State.LIVE and b.visible_at(v),"First challenge opens")
	tap(KEY_P)
	var distance:float=b.value
	for j in 16:await process_frame
	check(b.value==distance,"Photo mode freezes scoring")
	tap(KEY_P)
	tap(KEY_R)
	for j in 8:await process_frame
	check(b.state==Book.State.MISSED,"R invalidates this stamp")
	jump(1,2339.,27.)
	await capture("pines")
	jump(2,4559.,26.)
	for j in 193:await process_frame
	await capture("pace")
	check(b.state==Book.State.LIVE and b.value>60.,"Speed held in tunnel")
	tap(KEY_C)
	for j in 10:await process_frame
	check(v.pilot and not b.visible_at(v) and b.state==Book.State.SKIPPED,"Cruise hides and voids active challenge")
	jump(3,6019.,30.)
	for j in 166:await process_frame
	await capture("wind")
	check(absf(v.wind)>.25,"Wind affects bridge")
	jump(5,10683.,14.)
	await capture("park_in")
	jump(5,10710.,0.)
	v.offset=3.18
	v.previous_offset=v.offset
	for j in 45:await process_frame
	await capture("park")
	for j in 23:await process_frame
	check(b.earned==32 and b.collection==32,"Parking stamp awarded")
	await capture("stamp")
	tap(KEY_ESCAPE)
	await capture("book")
	game.hud.book_selection=6
	tap(KEY_ENTER)
	check(b.earned==0 and b.collection==32 and b.practice==6,"Practice preserves collection")
	jump(7,14489.,16.)
	for j in 6:await process_frame
	await capture("approach")
	v.teleport(14798.,15.)
	for j in 177:await process_frame
	check(v.finished and game.hud.mode==2 and b.earned==128 and b.collection==160,"Finish speed stamp")
	await capture("beacon")
	tap(KEY_RIGHT)
	check(game.hud.book_selection==7,"Finish book accessible")
	tap(KEY_ESCAPE)
	tap(KEY_ENTER)
	check(b.practice<0 and b.earned==0 and b.collection==160 and v.s==0.,"Full restart keeps only collection")
	print("ROADBOOK UI DONE ",failures," failures.")
	game.shutdown()
