extends Node
## The six-cylinder bank follows the simulated crank, not road speed.
const Vehicle=preload("res://scripts/vehicle.gd")
const DIR:="res://assets/audio/"
const RPMS:=[900.,1700.,2700.,4100.,5600.]
var motors:Array[AudioStreamPlayer]=[]
var players:={}
var wave:=0.
var last_gear:=1
var pan:=AudioEffectPanner.new()
var room:AudioEffectReverb
var music_level:=0.
var muted:=false
var in_car:=1.
var old_pos:=.0
var bump_cd:=0.
var coast_timer:=0.
var master:=0.

func _ready() -> void:
	name="CabinAcoustics"
	AudioServer.add_bus()
	var bus:=AudioServer.bus_count-1
	AudioServer.set_bus_name(bus,"Vehicle")
	room=AudioEffectReverb.new()
	room.room_size=.69
	room.damping=.59
	room.spread=.91
	room.predelay_msec=64.
	room.predelay_feedback=.186
	room.dry=1.
	room.wet=.018
	AudioServer.add_bus_effect(bus,room)
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus+1,"Bodywork")
	AudioServer.set_bus_send(bus+1,"Vehicle")
	AudioServer.add_bus_effect(bus+1,pan)
	var limiter:=AudioEffectLimiter.new()
	limiter.ceiling_db=-1.65
	limiter.threshold_db=-2.
	AudioServer.add_bus_effect(0,limiter)
	for rpm in RPMS:
		motors.append(add("motor_%d"%int(rpm)))
	for key in ["wind","tyres","grip","coast","headlands","scrape","grind"]:
		players[key]=add(key)
	for key in ["clunk","passing","hit","rail","crush","stamp"]:
		players[key]=add(key,false)
	for key in ["scrape","grind","hit","rail","crush"]:players[key].bus=&"Bodywork"

func add(key:String,looped:=true) -> AudioStreamPlayer:
	var pl:=AudioStreamPlayer.new()
	pl.name=key
	var ogg:=key=="headlands"
	pl.stream=load(DIR+key+(".ogg" if ogg else ".wav"))
	pl.volume_db=-72.
	if not ogg:pl.bus=&"Vehicle"
	add_child(pl)
	if looped:
		if ogg:
			var snd:=pl.stream as AudioStreamOggVorbis
			snd.loop=true
		else:
			var snd:=pl.stream as AudioStreamWAV
			snd.loop_end=roundi(snd.get_length()*snd.mix_rate)
			snd.loop_mode=AudioStreamWAV.LOOP_FORWARD
		pl.play()
	return pl

func event(key:String,gain:float,pitch:=1.) -> void:
	if muted or not players.has(key):return
	var pl:AudioStreamPlayer=players[key]
	pl.pitch_scale=pitch
	pl.volume_db=linear_to_db(maxf(.0002,gain*in_car))
	pl.play()
	
func bed(key:String,level:float,pitch:float) -> void:
	var pl:AudioStreamPlayer=players[key]
	pl.pitch_scale=pitch
	pl.volume_db=linear_to_db(maxf(.00012,level*in_car*master))

func contact(sim:Vehicle) -> void:
	var strength:=sim.impact_force
	pan.pan=sim.impact_side*(.34 if sim.impact_kind==Vehicle.Contact.CAR else .71)
	var pitch:=1.18-.31*strength+.048*sin(wave*4.33)
	match sim.impact_kind:
		Vehicle.Contact.CAR:
			event("crush",.26+.68*strength,pitch)
			event("hit",.53*strength,.79)
		Vehicle.Contact.RAIL:
			event("rail",.16+.57*strength,pitch)
			if strength>.30:event("hit",.55*strength,.84)
		Vehicle.Contact.KERB:
			event("hit",.21+.60*strength,pitch*.82)

func update_drive(dt:float,sim:Vehicle,tunnel:float,music:bool,paused:bool) -> void:
	wave+=dt
	master=move_toward(master,0. if muted else 1.,dt*1.16)
	in_car=lerpf(in_car,.17 if paused else 1.,1.-exp(-dt*5.5))
	var gas:=sim.drive_input
	var v:=absf(sim.speed)
	var ratio:=clampf(v/41.,0.,1.)
	var duck:=1.-.78*sim.impact
	var rpm:=sim.rpm+sin(wave*3.17)*11.+sin(wave*8.21)*4.
	room.wet=.018+tunnel*.287
	var engine:=(.284+.39*gas+.083*smoothstep(1300.,5100.,rpm))*(1.-sim.shift_pulse*.385)
	for i in RPMS.size():
		var pl:=motors[i]
		var freq:float=RPMS[i]
		var amp:=1.
		if rpm<freq and i>0:amp=sin(smoothstep(RPMS[i-1],freq,rpm)*1.5707963)
		if rpm>=freq and i<4:amp=cos(smoothstep(freq,RPMS[i+1],rpm)*1.5707963)
		pl.pitch_scale=clampf(rpm/freq,.50,1.75)
		pl.volume_db=linear_to_db(maxf(.00012,amp*engine*in_car*master*duck))
	bed("tyres",(.19+.29*ratio+sim.rumble*.25)*smoothstep(.0,8.,v),.65+.56*ratio)
	bed("wind",(.04+.41*pow(ratio,1.51)+.46*absf(sim.wind))*(1.-tunnel*.61),.72+.41*ratio+.15*absf(sim.wind))
	var rub:=0. if paused else sim.scrape
	var stone:=sim.s>=10548. and sim.s<=11784.
	bed("scrape",0. if stone else rub*.68,.48+.71*ratio)
	bed("grind",rub*(.83 if stone else .30),.64+.59*ratio)
	bed("coast",(.12+.03*cos(wave*.594))*(1.-tunnel)*(.17+.83*(1.-smoothstep(3.,14.,v))),.94)
	bed("grip",(.47*sim.slip+maxf(0.,sim.brake_input-.72)*.56+sim.rumble*.11)*smoothstep(1.,8.,v),.87+.23*ratio+.021*sin(wave*13.))
	music_level=move_toward(music_level,.51 if music else 0.,dt*.39)
	players.headlands.volume_db=linear_to_db(maxf(.00012,music_level*(.86 if paused else 1.)*master*duck))
	if last_gear!=sim.gear and not paused and sim.active:
		event("clunk",.27+.16*gas,1.02+.07*sin(wave*.43))
	last_gear=sim.gear
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Vehicle"),muted)
	bump_cd=maxf(0.,bump_cd-dt)
	if bump_cd==0. and not paused:
		for d in [452.,832.,4560.,5030.,5940.,6280.,7320.,7660.,12924.,13680.]:
			if old_pos<d and sim.s>=d and sim.s-old_pos<5.:
				event("clunk",.24*ratio,.76)
				bump_cd=.5
	old_pos=sim.s

func stop_playback() -> void:
	for pl in get_children():
		if pl is AudioStreamPlayer:
			pl.stop()
			pl.stream=null
	motors.clear()
	players.clear()

func _exit_tree() -> void:
	var body:=AudioServer.get_bus_index("Bodywork")
	if body>0:AudioServer.remove_bus(body)
	var idx:=AudioServer.get_bus_index("Vehicle")
	if idx>0:AudioServer.remove_bus(idx)
