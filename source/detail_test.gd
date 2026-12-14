extends SceneTree
## Capture a real photo with the keyboard shortcut, and verify opt-in controls and contact response.
const Scene=preload("res://scenes/drive.tscn")
var game:Node
var failures:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,title:String)->void:
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",title)
func toggle(code:Key) -> void:
	for press in [true,false]:
		var ev:=InputEventKey.new()
		ev.pressed=press
		ev.keycode=code
		ev.physical_keycode=code
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
func run() -> void:
	game=Scene.instantiate()
	root.add_child(game)
	current_scene=game
	game.sound.muted=true
	for n in 8:await process_frame
	var car=game.sim
	car.teleport(1320.,28.)
	car.active=true
	car.offset=-2.52
	game.vehicles.debug_distance=4.45
	game.vehicles.update(.016,car.s,false)
	check(car.impacts==0,"Render cannot trigger a collision")
	game.vehicles.step(1./120.)
	check(car.impacts==1 and car.speed<10. and car.offset==-2.52,"Oncoming impact slows car without a lane teleport")
	game.vehicles.debug_distance=-1.
	game.vehicles.reset()
	car.teleport(5973.,28.)
	car.seconds=191.
	game.draw_car(.02,true)
	toggle(KEY_F2)
	check(not game.cinematic,"Lens bypass")
	toggle(KEY_F2)
	toggle(KEY_H)
	check(not game.hud.show_ui,"Hide driving prompts")
	toggle(KEY_ESCAPE)
	check(game.hud.mode==1 and game.hud.show_ui,"Pause menu restored when hidden")
	toggle(KEY_ESCAPE)
	toggle(KEY_P)
	var mouse:=InputEventMouseMotion.new()
	mouse.relative=Vector2(-34.,-44.)
	game._input(mouse)
	var scroll:=InputEventMouseButton.new()
	scroll.button_index=MOUSE_BUTTON_WHEEL_UP
	scroll.pressed=true
	game._input(scroll)
	toggle(KEY_B)
	var pos:float=car.s
	for n in 38:await process_frame
	check(car.s==pos and game.hud.mode==3,"Stationary scene in photo mode")
	check(game.car.look.x>.025 and game.car.zoom>.16 and game.hud.photo_bars,"Free look, zoom and scope")
	var dir:=ProjectSettings.globalize_path("res://../media/")
	var before:=DirAccess.get_files_at(dir)
	toggle(KEY_F12)
	for n in 15:await process_frame
	var file:=""
	for n in DirAccess.get_files_at(dir):
		if n.begins_with("SunsetRun_") and not before.has(n):file=n
	check(file!="" and not game.snapshot_busy and game.hud.visible,"F12 saves PNG and returns HUD")
	if file!="":
		var pic:=Image.load_from_file(dir+file)
		print("PHOTO ",file," ",pic.get_size())
		check(pic.get_pixel(822,18).get_luminance()<.065 and pic.get_pixel(422,207).get_luminance()>.17,"Image and 2.39:1 matte")
	toggle(KEY_P)
	for n in 15:await process_frame
	check(car.s>pos and game.hud.mode==0,"Back to drive without rewinding")
	toggle(KEY_ESCAPE)
	game.handle_menu("restart")
	check(not car.active and not car.finished and car.s==0 and car.impacts==0,"Restart clears the run")
	print("ADDITIONAL TESTS ",failures," failures.")
	game.shutdown()
