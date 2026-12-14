extends Node3D
const Road=preload("res://scripts/route.gd")
const Coast=preload("res://scripts/coast.gd")
const Cabin=preload("res://scripts/cockpit.gd")
const PhysicsCar=preload("res://scripts/vehicle.gd")
const Hud=preload("res://scripts/hud.gd")
var sound:=preload("res://scripts/acoustics.gd").new()
var vehicles:=preload("res://scripts/traffic.gd").new()
var fragments:=preload("res://scripts/fragments.gd").new()
var reflections:=preload("res://scripts/reflections.gd").new()
var architecture:=preload("res://scripts/landmarks.gd").new()
var road:=Road.new()
var coast:=Coast.new()
var car:=Cabin.new()
var sim:=PhysicsCar.new(road)
var book:=preload("res://scripts/roadbook.gd").new()
var hud:=Hud.new()
var args:={}
var test_list:=[]
var frame:=0
var active:=false
var testing:=false
var clock:=0.0
var action_time:=0.0
var see:=Vector2.ZERO
var freelook:=false
var photo_zoom:=0.0
var last_mode:=0
var auto_requested:=false
var lens:ShaderMaterial
var lens_panel:ColorRect
var look_target:=Vector2.ZERO
var best:=0.
var prefs:=ConfigFile.new()
var gamepad:=-1
var last_impacts:=0
var measured_frames:=0
var test_log:FileAccess
var benchmark_frames:=[]
var snapshot_busy:=false
var cinematic:=true
var low_quality:=false
var vibration_time:=0.
var last_s:=0.
var smooth_y:=0.
var smooth_roll:=0.
var old_tour:=false
var control_cooldown:=0.
var tunnel:=0.
var relief:=0.
var effects_time:=0.
var bench_start:=0
var test_finished:=false
var next_checkpoint:=0.
var preview:RefCounted

func _ready() -> void:
	get_tree().auto_accept_quit=false
	var t:=Time.get_ticks_msec()
	for arg in OS.get_cmdline_user_args():
		var pair:=arg.trim_prefix("--").split("=",true,1)
		args[pair[0]]=pair[1] if pair.size()>1 else ""
	testing=args.has("capture") or args.has("benchmark") or args.has("run-test")
	prefs.load("user://tour.cfg")
	best=float(prefs.get_value("records","manual",.0))
	book.collection=int(prefs.get_value("records","stamps",0)) & 255
	book.enabled=prefs.get_value("options","roadbook",true)
	book.stamped.connect(on_stamp)
	load_control()
	add_child(coast)
	coast.create_world(road)
	coast.add_child(architecture)
	architecture.create(coast)
	add_child(car)
	car.configure(road)
	add_child(reflections)
	reflections.use_hood=not args.has("nohood")
	reflections.use_water=not args.has("nosea")
	reflections.configure(coast,car)
	setup_ui()
	add_child(sound)
	coast.add_child(vehicles)
	coast.add_child(fragments)
	vehicles.create(road,sim,sound)
	vehicles.on=not args.has("empty")
	vehicles.debug_distance=float(args.get("nearby","-1"))
	sound.muted=args.has("mute") or args.has("capture")
	if args.has("music"):hud.music=true
	if args.has("msaa4"):
		get_viewport().msaa_3d=Viewport.MSAA_4X
		get_viewport().screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	if args.has("taa"):
		get_viewport().use_taa=true
		get_viewport().msaa_3d=Viewport.MSAA_DISABLED
		get_viewport().screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	if args.has("capture"):
		test_list=Array(args.capture.split(","))
		jump_debug(float(test_list.pop_front()))
	if args.has("benchmark") or args.has("run-test"):
		sim.teleport(float(args.get("from","0")),float(args.get("speed","0")))
		sim.set_tour(true)
		sim.active=true
		bench_start=Time.get_ticks_msec()
		Engine.max_fps=int(args.get("cap","0"))
		if args.has("run-test"):
			DirAccess.make_dir_recursive_absolute(log_dir())
			test_log=FileAccess.open(log_dir()+"/drive_test.csv",FileAccess.WRITE)
			test_log.store_line("seconds,distance_m,km_h,offset,heading,gear,impacts,fps,frame_ms,draws")
	if args.has("reel") and testing and OS.has_feature("editor"):
		preview=load("res://scripts/reel.gd").new()
	if args.has("quiet"):hud.show_ui=false
	if args.has("low"):
		set_quality(true)
	if args.has("plain"):cinematic=false
	hud.full_lens=cinematic
	if args.has("ssr"):
		coast.env.ssr_enabled=true
		coast.env.ssr_max_steps=58
		coast.env.ssr_fade_in=.17
		coast.env.ssr_fade_out=1.91
		coast.env.ssr_depth_tolerance=.38
	if args.has("look"):see.x=deg_to_rad(float(args.look))
	if args.has("pitch"):car.pitch=float(args.pitch)
	if args.has("fov"):car.fov=float(args.fov)
	if args.has("zoom"):photo_zoom=float(args.zoom)
	if not testing:Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
	draw_car(.001,true)
	print("Sunset Run ready in ",Time.get_ticks_msec()-t," ms")
	active=true

func load_control() -> void:
	var pads:=Input.get_connected_joypads()
	gamepad=pads[0] if not pads.is_empty() else -1
	hud.controller=gamepad>=0
	if not Input.joy_connection_changed.is_connected(pad_change):
		Input.joy_connection_changed.connect(pad_change)
func pad_change(_id:int,_connected:bool) -> void:
	load_control()
	
func jump_debug(d:float) -> void:
	sim.teleport(d,float(args.get("speed","0")))
	sim.seconds=d/27.
	sim.active=d>0. or args.has("quiet")
	hud.welcome=0. if sim.active else 1.
	hud.sector=road.sector(d)
	hud.section_time=.0

func setup_ui() -> void:
	var layer:=CanvasLayer.new()
	layer.layer=4
	add_child(layer)
	lens_panel=ColorRect.new()
	lens_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lens_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lens=coast.shader("anamorphic",{"grime":Coast.PBR+"laminate.png"})
	lens_panel.material=lens
	layer.add_child(lens_panel)
	hud.sim=sim
	hud.book=book
	hud.best=best
	hud.execute.connect(handle_menu)
	layer.add_child(hud)
	
func set_quality(low:bool) -> void:
	low_quality=low
	reflections.reduced=low
	hud.quality=0 if low else 1
	get_viewport().msaa_3d=Viewport.MSAA_DISABLED if low else Viewport.MSAA_4X
	get_viewport().scaling_3d_scale=.78 if low else 1.
	coast.env.ssao_enabled=not low
	coast.light.directional_shadow_max_distance=111. if low else 209.
	coast.light.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if low else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	car.rear_view.size=Vector2i(336,128) if low else Vector2i(512,198)
	car.driver.cull_mask=7 if low else 15

func keys(a:Key,b:Key=KEY_NONE) -> float:
	return 1. if Input.is_key_pressed(a) or (b!=KEY_NONE and Input.is_key_pressed(b)) else 0.

func axis(idx:JoyAxis,zero:=.11) -> float:
	if gamepad<0:return 0.
	var val:=Input.get_joy_axis(gamepad,idx)
	return signf(val)*clampf((absf(val)-zero)/(1.-zero),0.,1.)

func _physics_process(dt:float) -> void:
	if not active or hud.mode!=0 or args.has("capture"):return
	var gas:=maxf(keys(KEY_W,KEY_UP),axis(JOY_AXIS_TRIGGER_RIGHT,.04))
	var brake:=maxf(keys(KEY_S,KEY_DOWN),axis(JOY_AXIS_TRIGGER_LEFT,.04))
	var left:=keys(KEY_A,KEY_LEFT)
	var right:=keys(KEY_D,KEY_RIGHT)
	var steer:=right-left
	if steer==0.:
		var a:=axis(JOY_AXIS_LEFT_X,.108)
		steer=a*(.69+.31*absf(a))
	var hand:=keys(KEY_SPACE)
	if gamepad>=0 and Input.is_joy_button_pressed(gamepad,JOY_BUTTON_A):hand=1.
	if testing or control_cooldown>0.:
		gas=0.
		brake=0.
		hand=0.
		steer=0.
	control_cooldown=maxf(0.,control_cooldown-dt)
	var was:=sim.pilot
	var done:=sim.finished
	sim.advance(dt,gas,brake,steer,hand)
	vehicles.step(dt)
	fragments.step(dt,sim)
	book.step(sim,dt,hand)
	if was and not sim.pilot and not sim.finished:
		hud.toast("已接管驾驶",1.7)
	if sim.impacts!=last_impacts:
		last_impacts=sim.impacts
		sound.contact(sim)
		fragments.spray(sim,roundi(4.+sim.impact_force*72.))
		vibration_time=.065+.21*sim.impact_force
		if gamepad>=0:Input.start_joy_vibration(gamepad,.21+.34*sim.impact_force,sim.impact_force,vibration_time)
	vibration_time=maxf(0.,vibration_time-dt)
	if gamepad>=0 and vibration_time<=0. and sim.scrape>.12:
		Input.start_joy_vibration(gamepad,sim.scrape*.38,.08,.09)
		vibration_time=.073
	if not done and sim.finished:
		on_finish()
	if sim.finished and sim.end_rollout>2.55 and sim.speed<=.04 and not testing:
		mode(2)

func can_save() -> bool:
	return not testing and not args.has("no-save") and not OS.get_cmdline_args().has("--script")

func on_stamp() -> void:
	if book.enabled:sound.event("stamp",.55)
	if can_save():
		prefs.set_value("records","stamps",book.collection)
		prefs.save("user://tour.cfg")

func on_finish() -> void:
	if book.practice<0 and not sim.used_pilot and sim.resets==0 and can_save() and (best<=0. or sim.seconds<best):
		best=sim.seconds
		prefs.set_value("records","manual",best)
		prefs.save("user://tour.cfg")
		hud.best=best
	if sim.finished and testing:
		print("COMPLETE: ",sim.seconds," s / impacts ",sim.impacts," peak ",sim.top_kph)

func draw_car(dt:float,instant:=false) -> void:
	var alpha:=1. if instant else Engine.get_physics_interpolation_fraction()
	var d:=lerpf(sim.previous_s,sim.s,alpha)
	var x:=lerpf(sim.previous_offset,sim.offset,alpha)
	var a:=lerpf(sim.previous_yaw,sim.yaw,alpha)
	var v:=lerpf(sim.previous_speed,sim.speed,alpha)
	coast.set_sector(d)
	architecture.update_drive(dt if hud.mode==0 else 0.,d)
	if sim.finished:
		architecture.beacon.rotation.y=lerp_angle(architecture.beacon.rotation.y,.283,smoothstep(.25,1.58,sim.end_rollout))
		architecture.beacon_lens.emission_energy_multiplier=7.
	vehicles.update(dt if hud.mode==0 else 0.,d,instant or hud.mode==3 or args.has("capture"))
	var k:=road.bend(d)
	var pace:=clampf(absf(v)/39.,0.,1.)
	var blend:=1. if instant else 1.-exp(-dt*8.2)
	# A short compression and damped return. The first movement is towards
	# the point of contact, with a stronger belt catch on frontal impacts.
	var t:=sim.impact_age
	var stroke:=sim.impact*1.36*sin(t*26.)
	var side:=sim.impact_side
	var frontal:=sim.impact_kind==PhysicsCar.Contact.CAR
	var kick:=stroke*side*(.48 if frontal else 1.)
	var lurch:=stroke*(1. if frontal else .48)
	var buzz:=sim.scrape*sin(clock*83.)+sim.impact*sin(t*92.)
	var rough:=.0042*pace*(.36+sim.rumble*1.43)
	var bump:=(sin(d*.573)+.57*sin(1.621*d)+.37*cos(3.194*d))*rough
	var road_pitch:=road.slope(d)
	var grade:=road.slope(d+2.)-road_pitch
	var vertical:=bump+.22*grade+.00034*sin(clock*44.)+.009*buzz
	var slow_roll:=.052*sim.side_g
	var squat:=.022*sim.long_g-bump*.51-.037*lurch
	smooth_y=lerpf(smooth_y,vertical,blend)
	smooth_roll=lerpf(smooth_roll,slow_roll,blend)
	var pavement:=road.frame(d)
	var body:=pavement*Basis(Vector3.UP,-a)*Basis.from_euler(Vector3(squat,0.,smooth_roll+.028*kick))
	var camera_base:=road.pt(d,x,0.)-coast.world_shift+pavement*Vector3(.0,.47,0.)
	var driver_offset:=body*Vector3(-.35,.745+smooth_y,.0)
	car.transform=Transform3D(body,camera_base+driver_offset)
	var head_move:=Vector3(-sim.side_g*.043,-bump*.51+.003*absf(sim.long_g),sim.long_g*.042)
	car.head_shift=car.head_shift.lerp(head_move,blend)
	car.head_pitch=lerpf(car.head_pitch,.010*sim.long_g+grade*.253-.013*sim.shift_pulse,blend)
	car.head_roll=lerpf(car.head_roll,-smooth_roll*.58-.24*road.bank(d),blend)
	car.recoil=Vector3(kick*.105,-.044*lurch+.007*buzz,-.122*lurch)
	car.recoil_angles=Vector3(-.064*lurch+.007*buzz,-.057*kick,-.083*kick)
	car.road_glance=lerpf(car.road_glance,clampf(-.35*k*maxf(0.,v)*.45-.17*sim.rate,-.112,.112),blend)
	if testing:
		car.look=see
	else:
		var shoulder:=keys(KEY_Q)-keys(KEY_E)
		var right_stick:=Vector2(-axis(JOY_AXIS_RIGHT_X),-axis(JOY_AXIS_RIGHT_Y))
		var goal:=Vector2(shoulder*.74+right_stick.x*.96,right_stick.y*.31)
		if hud.mode==3 and right_stick.length()>.01:
			see=(see+right_stick*dt*1.37).clamp(Vector2(-.93,-.316),Vector2(1.075,.266))
		if freelook or hud.mode==3:goal=see
		if sim.finished:
			var tower:=architecture.beacon.position-coast.world_shift-Vector3.UP*14.5
			var relative:=car.global_basis.transposed()*(tower-car.global_position)
			var azimuth:=atan2(-relative.x,-relative.z)
			var elevation:=atan2(relative.y,Vector2(relative.x,relative.z).length())
			goal=Vector2(clampf(azimuth+.29,.33,1.54),clampf(elevation+.014,.076,.51))*smoothstep(.0,2.15,sim.end_rollout)
		car.look=car.look.lerp(goal,1.-exp(-dt*10.2))
	car.zoom=lerpf(car.zoom,photo_zoom if hud.mode==3 or testing else keys(KEY_SHIFT),blend)
	car.update_view(dt,d,v,sim.gear,sim.rpm,x,sim.steering_wheel,sim.seconds,sim.pilot,instant)
	tunnel=road.in_bore(d)
	coast.light.light_energy=lerpf(2.54,.018,tunnel)
	coast.env.ambient_light_energy=lerpf(.82,.27,tunnel)
	coast.env.fog_density=lerpf(.00079,.0013,tunnel)
	coast.env.fog_light_energy=lerpf(.78,.18,tunnel)
	coast.env.tonemap_exposure=lerpf(.98,1.24,tunnel)
	var vp:=get_viewport().get_visible_rect().size
	reflections.follow(dt,d,instant,vp.x/vp.y)
	var point:=car.driver.global_position+coast.sun_vector*1000.
	var uv:=car.driver.unproject_position(point)/vp
	if car.driver.is_position_behind(point):uv=Vector2(-1.,-.4)
	lens.set_shader_parameter("sun_uv",uv)
	lens.set_shader_parameter("exposure_gate",1.-tunnel)
	lens.set_shader_parameter("aspect",vp.x/vp.y)
	lens.set_shader_parameter("time_s",effects_time)
	lens.set_shader_parameter("speed",pace if hud.mode!=3 else 0.)
	lens.set_shader_parameter("turn",sim.rate)
	lens.set_shader_parameter("impact",sim.impact if hud.mode==0 else 0.)
	lens.set_shader_parameter("hit_side",side*(.33 if frontal else 1.))
	lens.set_shader_parameter("dash",clampf(1.-absf(car.look.x)*2.5,0.,1.))
	lens.set_shader_parameter("horizon",.5+sin(deg_to_rad(car.pitch)+car.look.y)*.85)
	lens.set_shader_parameter("power",1. if cinematic else 0.)
	lens.set_shader_parameter("scope",maxf(0.,.5-.5*(vp.x/vp.y)/2.39) if hud.mode==3 and hud.photo_bars else 0.)
	lens_panel.visible=cinematic or (hud.mode==3 and hud.photo_bars)
	last_s=d

func mode(m:int) -> void:
	hud.set_mode(m)
	if m!=0 and gamepad>=0:Input.stop_joy_vibration(gamepad)
	if m in [1,2]:hud.show_ui=true
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if m in [1,2] else (Input.MOUSE_MODE_CAPTURED if m==3 else Input.MOUSE_MODE_HIDDEN)
	freelook=false
	if m==3:
		hud.elapsed=0.
		see=car.look
		photo_zoom=.0
	if m==0:
		see=Vector2.ZERO
		photo_zoom=0.
		control_cooldown=.117

func cruise() -> void:
	if sim.finished:return
	sim.set_tour(not sim.pilot)
	if sim.pilot:book.skip()
	control_cooldown=.29
	hud.toast("自动巡航已开启    ·    转向或踩踏板即可接管" if sim.pilot else "已接管驾驶",2.8)

func handle_menu(key:String) -> void:
	match key:
		"resume":mode(0)
		"cruise":
			mode(0)
			cruise()
		"restart","practice":
			var point:=hud.book_selection if key=="practice" else -1
			book.reset(point)
			sim.restart()
			vehicles.reset()
			fragments.clear()
			if point>=0:
				var begin:=maxf(Road.SECTORS[point],book.START[point]-360.)
				sim.teleport(begin)
			hud.sector=road.sector(sim.s)
			hud.welcome=1.
			hud.section_time=0.
			hud.notify_time=0.
			last_impacts=0
			mode(0)
			draw_car(.01,true)
			if point>=0:hud.toast("分段练习    ·    "+Road.TITLES[point]+"    /    "+book.TITLES[point],3.)
		"quit":shutdown()

func shutdown() -> void:
	if not is_inside_tree():return
	active=false
	sound.stop_playback()
	await get_tree().create_timer(.125,true,false,true).timeout
	get_tree().quit()

func _notification(what:int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		shutdown()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and active and not testing and hud.mode==0 and sim.active and not sim.finished:
		mode(1)

func _input(ev:InputEvent) -> void:
	if not active or testing:return
	if ev is InputEventKey and ev.echo:return
	if ev is InputEventKey or ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
		hud.controller=not ev is InputEventKey
	if ev is InputEventMouseMotion and (freelook or hud.mode==3):
		see.x=clampf(see.x-ev.relative.x*.0021,-.93,1.075)
		see.y=clampf(see.y-ev.relative.y*.0017,-.316,.266)
		return
	if ev is InputEventMouseButton:
		if ev.button_index==MOUSE_BUTTON_RIGHT and hud.mode==0:
			freelook=ev.pressed
			see=car.look if freelook else Vector2.ZERO
			Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if freelook else Input.MOUSE_MODE_HIDDEN
			return
		if ev.pressed and hud.mode==3:
			if ev.button_index==MOUSE_BUTTON_WHEEL_UP:photo_zoom=minf(2.75,photo_zoom+.21)
			if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN:photo_zoom=maxf(-.62,photo_zoom-.21)
	if (ev is InputEventKey or ev is InputEventJoypadButton) and ev.pressed:
		var key:int=ev.keycode if ev is InputEventKey else -1
		if ev is InputEventJoypadButton:
			match ev.button_index:
				JOY_BUTTON_START:key=KEY_ESCAPE
				JOY_BUTTON_Y:key=KEY_C
				JOY_BUTTON_X:key=KEY_R
				JOY_BUTTON_BACK:key=KEY_P
				JOY_BUTTON_B:key=KEY_ESCAPE
		match key:
			KEY_ESCAPE:
				if hud.mode in [1,2] and hud.book_selection>=0:
					hud.book_selection=-1
					return
				if hud.mode==3:mode(0)
				elif hud.mode==1:mode(0)
				elif hud.mode==2:handle_menu("restart")
				else:mode(1)
				return
			KEY_F11:
				var fs:=DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
				return
			KEY_F12:
				take_photo()
				return
			KEY_F2:
				cinematic=not cinematic
				hud.full_lens=cinematic
				hud.toast("镜头光效  "+hud.onoff(cinematic))
			KEY_F3:hud.showing_fps=not hud.showing_fps
			KEY_F4:
				set_quality(not low_quality)
				hud.toast("画质   /   "+("流畅" if low_quality else "精细"))
			KEY_F:
				sim.assist=not sim.assist
				hud.toast("转向辅助  "+hud.onoff(sim.assist))
			KEY_T:
				vehicles.on=not vehicles.on
				hud.toast("沿途车流  "+hud.onoff(vehicles.on))
			KEY_N:
				sound.muted=not sound.muted
				hud.toast("所有声音  "+hud.onoff(not sound.muted))
			KEY_M:
				hud.music=not hud.music
				hud.toast("暮湾电台  "+hud.onoff(hud.music))
			KEY_P:
				if hud.mode==3:mode(0)
				elif hud.mode==0 and not sim.finished:mode(3)
				return
			KEY_B:
				if hud.mode==3:hud.photo_bars=not hud.photo_bars
			KEY_C:
				if hud.mode==0:cruise()
			KEY_R:
				if hud.mode==0 and not sim.finished:
					sim.recover()
					fragments.clear()
					draw_car(.001,true)
					hud.toast("已回到右侧车道")
			KEY_H:
				if hud.mode==0 or hud.mode==3:hud.show_ui=not hud.show_ui
			KEY_J:
				book.enabled=not book.enabled
				hud.toast("路书提示  "+hud.onoff(book.enabled))
				if can_save():
					prefs.set_value("options","roadbook",book.enabled)
					prefs.save("user://tour.cfg")
	if hud.mode in [1,2]:
		hud.show_ui=true
		hud.on_input(ev)

func log_dir() -> String:
	return args.get("dest",ProjectSettings.globalize_path("res://../tests"))

func take_photo() -> void:
	if snapshot_busy:return
	snapshot_busy=true
	hud.visible=false
	await RenderingServer.frame_post_draw
	var pic:=get_viewport().get_texture().get_image()
	var path:=OS.get_executable_path().get_base_dir().path_join("照片")
	if OS.has_feature("editor"):path=ProjectSettings.globalize_path("res://../media")
	var base:="SunsetRun_%s_%05d.png"%[Time.get_datetime_string_from_system().replace(":","-"),roundi(sim.s)]
	DirAccess.make_dir_recursive_absolute(path)
	var err:=pic.save_png(path.path_join(base))
	if err!=OK:
		err=pic.save_png("user://"+base)
		path=ProjectSettings.globalize_path("user://")
	hud.visible=true
	hud.toast("照片已保存  ·  "+path if err==OK else "照片保存失败",2.8)
	snapshot_busy=false

func _process(delta: float) -> void:
	if not active:return
	effects_time+=delta
	if hud.mode==0:clock+=delta
	if hud.mode in [0,3]:
		var cut:bool=preview.cue(self,frame) if preview else false
		draw_car(delta,cut)
	hud.tick(delta)
	frame+=1
	sound.update_drive(delta,sim,tunnel,hud.music,hud.mode!=0)
	if testing:qa(delta)
	
func qa(delta:float) -> void:
	if args.has("capture") and frame==int(args.get("frames","16")):
		active=false
		await RenderingServer.frame_post_draw
		var dest:String=log_dir()+"/drive_%05d.png"%roundi(sim.s)
		var im:=get_viewport().get_texture().get_image()
		var err:=im.save_png(dest)
		print("CAPTURE ",sim.s," ",err," / ",im.get_size()," FPS ",Engine.get_frames_per_second()," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," triangles ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if test_list.is_empty():
			shutdown()
		else:
			jump_debug(float(test_list.pop_front()))
			draw_car(.001,true)
			frame=0
			active=true
	if args.has("benchmark") or args.has("run-test"):
		if frame>12:benchmark_frames.append(delta*1000.)
		if test_log and sim.s>=next_checkpoint and frame>32 and not snapshot_busy:
			save_checkpoint(roundi(next_checkpoint))
			next_checkpoint+=425.
		if test_log and floori(sim.seconds*2.)>measured_frames:
			test_log.store_line("%.2f,%.3f,%.2f,%.3f,%.3f,%d,%d,%d,%.2f,%d"%[sim.seconds,sim.s,sim.speed*3.6,sim.offset,sim.yaw,sim.gear,sim.impacts,Engine.get_frames_per_second(),delta*1000.,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
			measured_frames=floori(sim.seconds*2.)
			if measured_frames%10==0:test_log.flush()
		if (args.has("benchmark") and frame>=int(args.benchmark)) or (sim.finished and sim.end_rollout>.9):
			active=false
			benchmark_frames.sort()
			var n:=benchmark_frames.size()
			if n>0:print("PERF %.2f s  frames %d  median %.2f ms / p95 %.2f ms / p99 %.2f ms  at %.1f m  %.1f km/h"%[(Time.get_ticks_msec()-bench_start)*.001,frame,benchmark_frames[n/2],benchmark_frames[int(n*.95)],benchmark_frames[int(n*.99)],sim.s,sim.speed*3.6])
			if test_log:test_log.close()
			shutdown()

func save_checkpoint(distance:int) -> void:
	snapshot_busy=true
	await RenderingServer.frame_post_draw
	var im:=get_viewport().get_texture().get_image()
	im.save_jpg(log_dir()+"/check_%05d.jpg"%distance,.945)
	print("QA %d m / %s / %d FPS / %.1f km/h / %d contacts"%[distance,hud.clock_string(sim.seconds),Engine.get_frames_per_second(),sim.speed*3.6,sim.impacts])
	snapshot_busy=false
