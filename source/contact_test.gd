extends SceneTree
## Integration test for collisions using the actual scene, fixed 60 fps and 120 Hz physics.
const Stage=preload("res://scenes/drive.tscn")
const Car=preload("res://scripts/vehicle.gd")
var game:Node
var failures:=0
var dest:=ProjectSettings.globalize_path("res://../tests/driving")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(dest)
	call_deferred("run")

func check(ok:bool,label:String) -> void:
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)

func capture(title:String) -> void:
	await RenderingServer.frame_post_draw
	var err:=root.get_texture().get_image().save_jpg(dest+"/"+title+".jpg",.96)
	check(err==OK,"Frame "+title)

func run() -> void:
	game=Stage.instantiate()
	root.add_child(game)
	current_scene=game
	game.testing=true
	game.hud.welcome=0.
	game.hud.show_ui=false
	var v:Car=game.sim
	for j in range(3):
		v.restart()
		game.last_impacts=0
		game.vehicles.reset()
		game.fragments.clear()
		var front:=j==2
		v.teleport([6110.,4670.,6360.][j],31.)
		v.active=true
		if front:
			v.offset=-2.84
			v.seconds=(175.+6870.-v.s-42.)/game.vehicles.lead_speed
		else:
			v.offset=2.21 if j==0 else -2.2
			v.yaw=.214 if j==0 else -.24
		game.draw_car(.02,true)
		var seen:=false
		for i in 112:
			await process_frame
			if not seen and v.impacts>0:
				seen=true
				check(v.impact_kind==(Car.Contact.CAR if front else Car.Contact.RAIL),"Contact type")
				print("Hit ",j," side ",v.impact_side," force ",v.impact_force," speed ",v.speed," offset ",v.offset)
				check(v.offset< -2. if front else absf(v.offset)>4.2,"No position jump")
				check(game.fragments.shards.size()>0,"Burst created")
				for n in 26:
					await process_frame
					if n in [2,5,9,16,24]:
						await capture("hit%d_%02d"%[j,n])
		check(seen and v.impacts==1,"Single incident")
		check(game.fragments.shards.is_empty(),"Fragments expired")
		if front:
			check(game.vehicles.distance(0,v.s)<-4.8,"Oncoming vehicle clears the driver")
	print("CONTACT TEST DONE ",failures," failures.")
	game.shutdown()
