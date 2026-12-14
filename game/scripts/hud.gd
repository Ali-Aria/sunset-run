extends Control
## Screen furniture stays out of the drive. The full trip computer is in the dashboard mesh.
const Road=preload("res://scripts/route.gd")
const Vehicle=preload("res://scripts/vehicle.gd")
const Book=preload("res://scripts/roadbook.gd")
const WHITE:=Color("f6f2e9")
const PALE:=Color("b8c1c4")
const ACCENT:=Color("ffaf62")
const INK:=Color("0e141d")
const TEXT_DIM:=Color("acb8bd")
var cn:=SystemFont.new()
var bold:=SystemFont.new()
var roman:=SystemFont.new()
var mono:=SystemFont.new()
var sim:Vehicle
var book:Book
var book_selection:=-1
var book_rects:Array[Rect2]=[]
var book_confirm:=Rect2()
var book_expand:=Rect2()
var mode:=0
var selector:=0
var notify_text:=""
var notify_time:=0.
var welcome:=1.
var sector:=-1
var section_time:=0.
var auto_hint:=false
var show_ui:=true
var controller:=false
var showing_fps:=false
var fps:=0.
var quality:=1
var photo_bars:=false
var music:=false
var best:=0.
var full_lens:=true
var items:=[]
var rects:=[]
var elapsed:=0.
signal execute(command:String)
func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cn.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","DengXian"])
	cn.font_weight=400
	bold.font_names=cn.font_names
	bold.font_weight=700
	roman.font_names=PackedStringArray(["Bahnschrift","Segoe UI","Arial"])
	roman.font_weight=600
	mono.font_names=PackedStringArray(["Consolas","Cascadia Mono","monospace"])
	
func toast(message:String, duration:=2.2) -> void:
	notify_text=message
	notify_time=duration
	queue_redraw()

func set_mode(m:int) -> void:
	mode=m
	selector=0
	book_selection=-1
	book_rects.clear()
	book_expand=Rect2()
	rects.clear()
	match m:
		1:items=["resume","cruise","restart","quit"]
		2:items=["restart","quit"]
		_:items=[]
	queue_redraw()
	
func tick(dt:float) -> void:
	elapsed+=dt
	notify_time=maxf(0.,notify_time-dt)
	if not sim:return
	if mode==0:
		welcome=move_toward(welcome,1. if not sim.active else 0.,dt*2.06)
		var now:=sim.road.sector(sim.s)
		if now!=sector:
			sector=now
			if sector>0:section_time=4.1
		section_time=maxf(0.,section_time-dt)
	if showing_fps:fps=Engine.get_frames_per_second()
	queue_redraw()

func label(text:String,pos:Vector2,px:int,col:=WHITE,font:Font=null,alignment:=HORIZONTAL_ALIGNMENT_LEFT,width:=-1.) -> void:
	if not font:font=cn
	draw_string(font,pos,text,alignment,width,px,col)
func centered(text:String,x:float,y:float,px:int,col:=WHITE,font:Font=null) -> void:
	label(text,Vector2(x-600,y),px,col,font,HORIZONTAL_ALIGNMENT_CENTER,1200.)
func rect(r:Rect2,c:Color,rounding:=0,stroke:=0,border:=Color.WHITE) -> void:
	if rounding==0 and stroke==0:
		draw_rect(r,c)
		return
	var box:=StyleBoxFlat.new()
	box.bg_color=c
	box.set_corner_radius_all(rounding)
	box.set_border_width_all(stroke)
	box.border_color=border
	draw_style_box(box,r)
func keycap(x:float,y:float,key:String,what:String,alpha:float) -> float:
	var k:=maxf(33.,14.+mono.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x)
	rect(Rect2(x,y-25,k,34),Color(1.,1.,1.,.062*alpha),5,1,Color(1.,1.,1.,.5*alpha))
	centered(key,x+k*.5,y+1,21,Color(WHITE,alpha),mono)
	label(what,Vector2(x+k+11,y+1),20,Color(WHITE,alpha))
	return x+k+11+cn.get_string_size(what,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+36

func welcome_line() -> void:
	var a:=welcome
	if a<=0:return
	var h:=size.y-61.+(1.-a)*25.
	var content:=[["W","油门"],["S","刹车 / 倒车"],["A D","转向"],["C","自动巡航"],["Esc","菜单 / 路书"]]
	if controller:content=[["RT","油门"],["LT","刹车 / 倒车"],["LS","转向"],["Y","自动巡航"],["Menu","菜单 / 路书"]]
	var span:=0.
	for kv in content:
		span+=maxf(33.,14.+mono.get_string_size(kv[0],HORIZONTAL_ALIGNMENT_LEFT,-1,21).x)+11.+cn.get_string_size(kv[1],HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+36.
	span-=36.
	var x:=(size.x-span)*.5
	rect(Rect2(x-24,h-43,span+48,70),Color(INK,a*.78),11,1,Color(1,1,1,.12*a))
	for kv in content:
		x=keycap(x,h,kv[0],kv[1],a)

func intro_sector() -> void:
	if section_time<=0. or sector<1:return
	var fade:=minf(smoothstep(0.,.68,section_time),smoothstep(0.,.54,4.1-section_time))
	var x:=54.0-(1.-fade)*14.
	var y:=71.0
	for i in 24:
		rect(Rect2(x-65.+i*16.,y-80.,16.,176.),Color(.02,.04,.055,fade*(1.-i/24.)*.35))
	label("17    /    0%d      %s"%[sector+1,Road.NAMES[sector]],Vector2(x+1,y),20,Color(ACCENT,fade),roman)
	label(Road.TITLES[sector],Vector2(x,y+48),36,Color(WHITE,fade),bold)

func metric(x:float,y:float,value:String,title:String) -> void:
	label(title,Vector2(x,y),20,TEXT_DIM)
	label(value,Vector2(x,y+51),45,WHITE,roman)
	
func progress_bar(x:float,y:float,w:float) -> void:
	var ratio:=clampf(sim.s/Road.LENGTH,0.,1.)
	rect(Rect2(x,y,w,3),Color(1,1,1,.22))
	rect(Rect2(x,y,w*ratio,3),ACCENT)
	for mark in Road.SECTORS:
		var val:float=mark/Road.LENGTH
		draw_circle(Vector2(x+w*val,y+1.5),4.8,ACCENT if val<=ratio else PALE,true,-1.,true)
	draw_circle(Vector2(x+w*ratio,y+1.5),8.,WHITE,true,-1.,true)
	label("盐风海崖",Vector2(x,y+39),19,PALE)
	label("白塔之角",Vector2(x,y+39),19,PALE,null,HORIZONTAL_ALIGNMENT_RIGHT,w)

func stamp(p:Vector2,r:float,ink:Color) -> void:
	# Sunset and two ripples, drawn at the same scale as the enclosing postmark.
	draw_circle(p,r,ink,false,2.,true)
	draw_arc(p+Vector2(0.,r*.08),r*.44,PI,TAU,22,ink,2.,true)
	for j in 3:
		var dx:=Vector2.RIGHT*r*(.68-.14*j)
		var q:=p+Vector2.DOWN*r*(.08+j*.21)
		draw_line(q-dx,q+dx,ink,2.,true)
	for j in 5:
		var ray:=Vector2.UP.rotated((j-2)*.57)
		draw_line(p+ray*r*.56,p+ray*r*.75,ink,1.65,true)

func roadbook_cue() -> void:
	var i:=book.index
	var done:=book.state==Book.State.STAMPED
	var missed:=book.state==Book.State.MISSED
	var soon:=book.state==Book.State.AHEAD
	var fade:=smoothstep(0.,.43,book.timer) if done or missed else 1.
	if soon:fade=smoothstep(0.,16.,sim.s-Book.START[i]+Book.PREVIEW)
	var title:String=Book.TITLES[i]
	var tip:String=Book.GOALS[i]
	var tint:=ACCENT
	if done:
		title+="    ·    已盖章"
		tip="本程 %d 枚     /     已收藏 %d 枚"%[book.count_stamps(book.earned),book.count_stamps(book.collection)]
	elif missed:
		title+="    ·    未完成"
		tip="继续前进，或在暂停菜单选段练习"
		tint=PALE
	elif not soon and not book.valid:tint=Color("ffc79b")
	else:
		if not soon:tint=Color("9cddce")
	var x:=44.-(1.-fade)*18.
	var y:=39.
	var w:=448.
	var ink:=Color(tint,fade)
	rect(Rect2(x,y,w,143.),Color(.032,.058,.076,.82*fade),8,1,Color(1.,.94,.78,.13*fade))
	label("17   /   %02d"%(i+1),Vector2(x+20,y+40),20,ink,roman)
	label(title,Vector2(x+114,y+41),26,Color(WHITE,fade),bold)
	if done:stamp(Vector2(x+w-39,y+38),24.,ink)
	label(tip,Vector2(x+20,y+79),22,Color(WHITE,fade))
	label(book.cue(sim),Vector2(x+20,y+115),20,ink)
	if not done and not missed and not soon and i<6:
		label("余 %d m"%maxi(0,ceili(Book.END[i]-sim.s)),Vector2(x+20,y+115),19,Color(PALE,fade),cn,HORIZONTAL_ALIGNMENT_RIGHT,w-40.)
	rect(Rect2(x+20,y+130,w-40.,3.),Color(1,1,1,.24*fade))
	rect(Rect2(x+20,y+130,(w-40.)*book.fraction(),3.),ink)

func roadbook_menu(base:float) -> void:
	var x:=size.x*.937-566.
	var y:=base+121.
	var w:=566.
	var inset:=x+32.
	var line:=Color(1.,.94,.8,.19)
	var faint:=Color(.65,.73,.78,.4)
	var picking:=book_selection>=0
	book_rects.clear()
	rect(Rect2(x,y,w,840.),Color(.022,.040,.057,.915),10,1,line)
	label("R O U T E    1 7     /     L O G B O O K",Vector2(inset,y+49),19,ACCENT,roman)
	label("沿途印章",Vector2(inset,y+108),39,WHITE,bold)
	label("本程 %d    /    收藏 %d 枚"%[book.count_stamps(book.earned),book.count_stamps(book.collection)],Vector2(inset,y+105),22,PALE,cn,HORIZONTAL_ALIGNMENT_RIGHT,w-64.)
	draw_line(Vector2(inset,y+138),Vector2(x+w-32.,y+138),line,1.3,true)
	for i in Road.TITLES.size():
		var row:=y+153.+i*66.
		var area:=Rect2(x+17,row,w-34.,62.)
		book_rects.append(area)
		var saved:=bool(book.collection & (1<<i))
		var earned:=bool(book.earned & (1<<i))
		var selected:=book_selection==i
		if selected or area.has_point(get_local_mouse_position()):
			rect(area,Color(1.,.93,.82,.107 if selected else .049),4)
		if selected:rect(Rect2(x+17,row,3.,62.),ACCENT)
		var tint:=ACCENT if selected or earned else WHITE
		label("%02d"%(i+1),Vector2(inset,row+39),21,ACCENT if selected else PALE,mono)
		label(Road.TITLES[i],Vector2(inset+61,row+40),24,tint,bold)
		label(Book.TITLES[i],Vector2(inset+221,row+40),22,PALE)
		var p:=Vector2(x+w-57,row+31)
		if earned or saved:stamp(p,20.,ACCENT if earned else PALE)
		else:draw_circle(p,18.,faint,false,1.5,true)
		if earned:label("本程",Vector2(inset+374,row+38),18,ACCENT)
	draw_line(Vector2(inset,y+691),Vector2(x+w-32.,y+691),line,1.3,true)
	book_confirm=Rect2()
	if picking:
		label(Book.GOALS[book_selection],Vector2(inset,y+734),21,WHITE)
		book_confirm=Rect2(inset,y+759,w-64.,55.)
		rect(book_confirm,Color(1.,.74,.51,.13),5,1,Color(1.,.68,.38,.44))
		label("A" if controller else "ENTER",Vector2(inset+18,y+794),20,ACCENT,mono)
		label("结束本程，开始选段练习" if mode==1 and sim.active else "开始选段练习",Vector2(inset+112,y+795),21,WHITE)
	else:
		label("手动完成挑战，期间避免碰撞和复位。",Vector2(inset,y+739),21,WHITE)
		label("方向键向右选段，按 A 开始练习" if controller else "点击路段或按 1–8 选段，按 Enter 练习",Vector2(inset,y+790),20,ACCENT)

func menu() -> void:
	rects.clear()
	var end:=mode==2
	var base:=maxf(0.,(size.y-1080.)*.5)
	var x:=size.x*.063
	var wide:=size.x*.65
	var ink:=Color(.016,.032,.053,.952)
	var mist:=Color(.009,.019,.034,.055)
	var solid:=wide*.46
	var line:=Color(1.,.94,.8,.24)
	rect(Rect2(0.,0.,solid,size.y),ink)
	draw_polygon(PackedVector2Array([Vector2(solid,0.),Vector2(wide,0.),Vector2(wide,size.y),Vector2(solid,size.y)]),PackedColorArray([ink,mist,mist,ink]))
	rect(Rect2(wide,0.,size.x-wide,size.y),mist)
	draw_line(Vector2(x,base+330),Vector2(x+584,base+330),line,1.3,true)
	label("R O U T E    1 7       /       P A C I F I C     C O A S T",Vector2(x,base+130),21,ACCENT,roman)
	label("抵达白塔之角" if end else "暮湾",Vector2(x-5,base+237),77,WHITE,bold)
	var name:="SUNSET RUN    /    VELA  S3"
	if end:name="SUNSET RUN    /    14.8 KM    /    08 SECTORS"
	label(name,Vector2(x+2,base+294),28,PALE,roman)
	var subtitle:="%02d  %s    ·    %.1f / 14.8 km"%[sim.road.sector(sim.s)+1,Road.TITLES[sim.road.sector(sim.s)],clampf(sim.s*.001,0.,14.8)]
	if end:
		subtitle="已抵达  ·  使用过自动巡航" if sim.used_pilot else "已抵达  ·  全程手动驾驶"
		if book.practice>=0:subtitle="分段练习  ·  不计全程纪录"
		elif sim.resets>0:subtitle="已使用复位  ·  不计全程纪录"
		if best>0.:subtitle+="      最佳纯手动  %s"%clock_string(best)
	elif book.practice>=0:subtitle="练习  /  "+subtitle
	label(subtitle,Vector2(x,base+377),26,WHITE)
	progress_bar(x,base+410,584.)
	var start:=base+508.
	if end:
		metric(x,start+12,clock_string(sim.seconds),"练习用时" if book.practice>=0 else "行程用时")
		metric(x+219,start+12,"%.0f"%sim.top_kph,"最高时速  km/h")
		metric(x+460,start+12,str(sim.impacts),"碰撞次数")
		start+=153.
	var options:={"resume":"继续驾驶","cruise":"接管驾驶" if sim.pilot else "自动巡航","restart":"重新出发","quit":"退出游戏"}
	for j in items.size():
		var key:String=items[j]
		var y:=start+72.*j
		var selected:=j==selector and book_selection<0
		var box:=Rect2(x-2.,y,475.,62.)
		rects.append(box)
		if selected:
			rect(box,Color(1.,.93,.82,.105),5)
			rect(Rect2(x-2.,y,3.8,62.),ACCENT)
		label(options[key],Vector2(x+23,y+41),26,WHITE if selected else PALE,bold if selected else cn)
		if selected:
			label("A" if controller else "ENTER",Vector2(x+362,y+39),20,ACCENT,mono)
	if not end:
		label("R  回到车道       Q / E  侧看       P  摄影模式       F12  截图",Vector2(x,base+862),21,WHITE)
		label("F  转向辅助 %s     M  电台 %s     F2  镜头光效 %s"%[onoff(sim.assist),onoff(music),onoff(full_lens)],Vector2(x,base+906),20,PALE)
		label("F4  画质 %s      T  车流      N  静音      F11  全屏" % ("精细" if quality else "流畅"),Vector2(x,base+949),20,PALE)
		label("J  路书提示 %s    ·    手动驾驶盖章，巡航可自由观景"%onoff(book.enabled),Vector2(x,base+992),20,PALE)
	if not end or book_selection>=0:
		roadbook_menu(base)
	else:
		# Leave the lighthouse visible beside the final time.
		book_rects.clear()
		book_expand=Rect2(x,base+836.,584.,147.)
		var summary:="沿途印章    ·    本程 %d 枚    /    累计 %d 枚"%[book.count_stamps(book.earned),book.count_stamps(book.collection)]
		label(summary,Vector2(x,base+862.),22,WHITE)
		for i in 8:
			var p:=Vector2(x+21.+i*61.,base+910.)
			if book.collection & (1<<i):stamp(p,19.,ACCENT if book.earned & (1<<i) else PALE)
			else:draw_circle(p,17.,Color(PALE,.48),false,1.5,true)
		label("按方向键向右查看路书，选段练习" if controller else "点击印章或按 → 查看路书，选段练习",Vector2(x,base+968.),20,ACCENT)

func clock_string(sec:float)->String:
	return "%02d:%02d.%d"%[int(sec/60.),int(sec)%60,int(sec*10.)%10]

func onoff(v:bool)->String:
	return "开" if v else "关"

func _draw() -> void:
	if sim==null or not show_ui:return
	if mode in [1,2]:
		menu()
	elif mode==3:
		if notify_time<=0. and show_ui and elapsed<5.2:
			centered("鼠标环视  ·  滚轮变焦  ·  B  宽银幕  ·  F12  保存照片  ·  P  返回驾驶",size.x*.5,size.y-36.,21,WHITE)
	else:
		welcome_line()
		if book.visible_at(sim):roadbook_cue()
		else:intro_sector()
		if showing_fps:label("%d fps   %.1f km/h    %05d m"%[int(fps),sim.speed*3.6,roundi(sim.s)],Vector2(25,size.y-27),23,WHITE,mono)
	if notify_time>0. and not (mode in [1,2] and notify_text.contains("巡航")):
		var fade:=smoothstep(.0,.25,notify_time)
		var text_width:=maxf(160.,cn.get_string_size(notify_text,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+52.)
		var y:=size.y-(148. if welcome>.3 and mode==0 else 70.)
		rect(Rect2((size.x-text_width)*.5,y-37,text_width,56),Color(INK,.86*fade),9)
		centered(notify_text,size.x*.5,y,22,Color(WHITE,fade))

func on_input(ev:InputEvent) -> void:
	if not mode in [1,2] or items.is_empty():return
	if ev.is_action_pressed("ui_right"):
		book_selection=sim.road.sector(sim.s)
		return
	if ev.is_action_pressed("ui_left"):
		book_selection=-1
		return
	if ev is InputEventKey and ev.pressed and ev.keycode>=KEY_1 and ev.keycode<=KEY_8:
		book_selection=ev.keycode-KEY_1
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT:
		if book_selection<0 and book_expand.has_point(ev.position):
			book_selection=sim.road.sector(sim.s)
			return
		for i in book_rects.size():
			if book_rects[i].has_point(ev.position):
				book_selection=i
				return
		if book_selection>=0 and book_confirm.has_point(ev.position):
			execute.emit("practice")
			return
		book_selection=-1
	if book_selection>=0:
		if ev.is_action_pressed("ui_down"):book_selection=posmod(book_selection+1,8)
		if ev.is_action_pressed("ui_up"):book_selection=posmod(book_selection-1,8)
		if ev.is_action_pressed("ui_accept"):execute.emit("practice")
		return
	if ev is InputEventMouseMotion:
		for i in rects.size():
			if rects[i].has_point(ev.position):selector=i
	if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT:
		for i in rects.size():
			if rects[i].has_point(ev.position):
				selector=i
				execute.emit(items[i])
				return
	if ev.is_action_pressed("ui_down") or (ev is InputEventKey and ev.pressed and ev.keycode==KEY_S):
		selector=(selector+1)%items.size()
	if ev.is_action_pressed("ui_up") or (ev is InputEventKey and ev.pressed and ev.keycode==KEY_W):
		selector=posmod(selector-1,items.size())
	if ev.is_action_pressed("ui_accept"):
		execute.emit(items[selector])
