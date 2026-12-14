extends RefCounted
## Local 60 fps capture cue sheet, for the editor only. The actual pilot drives every take.
const CUTS:=[
	[0.,0.,16.,0.,.0],
	[6.,1211.,26.,.055,.05],
	[12.,2190.,28.,.0,.0],
	[16.5,4320.,31.,.0,.0],
	[19.5,4902.,32.,.0,.0],
	[25.5,5834.,31.,0.,.0],
	[34.5,6821.,32.,.061,.09],
	[39.,7812.,30.,0.,.0],
	[43.5,10664.,23.,0.,.0],
	[48.,12826.,31.,0.,.0],
	[54.,14676.,25.,.047,.03]
]
var idx:=0
func cue(game:Node,frame:int) -> bool:
	var now:=frame/60.
	var changed:=false
	if idx<CUTS.size() and now>=CUTS[idx][0]:
		var clip:Array=CUTS[idx]
		game.sim.teleport(clip[1],clip[2])
		game.sim.seconds=clip[1]/29.36
		game.sim.set_tour(true)
		game.sim.active=true
		game.sound.old_pos=clip[1]
		game.sound.last_gear=game.sim.gear
		game.photo_zoom=clip[4]
		game.see=Vector2(clip[3],0.)
		print("REEL ",now," | ",clip[1]," m")
		idx+=1
		changed=true
	if idx==2:
		game.see.x=.038+.078*sin(PI*(now-6.)/6.)
	if idx==7:
		game.see.x=.07+.16*sin(PI*(now-34.5)/4.5)
	if idx==11:
		game.see.x=.047+.123*smoothstep(55.,60.,now)
		game.see.y=.042*smoothstep(55.,60.,now)
	return changed
