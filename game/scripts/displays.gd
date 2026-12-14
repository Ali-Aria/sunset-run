extends Node2D
## Both LCDs are rendered into physical meshes in the dashboard, including the live route.
const Road = preload("res://scripts/route.gd")
var route: Road
var odo := false
var s := 0.0
var speed := 0
var gear := 1
var elapsed := 0.0
var pilot := false
var offset := 1.86
var sans := SystemFont.new()
var mono := SystemFont.new()
const PAPER:=Color("ffe7ba")
const AMBER:=Color("ffa449")
const MUTED:=Color("acbbb7")
func _ready() -> void:
	sans.font_names=PackedStringArray(["Bahnschrift","Arial"])
	sans.font_weight=650
	mono.font_names=PackedStringArray(["Consolas","Cascadia Mono","Arial"])
	mono.font_weight=600
func txt(text:String,x:float,y:float,size:int,col:=PAPER,font:Font=null,align:=HORIZONTAL_ALIGNMENT_LEFT,width:=-1) -> void:
	if not font:
		font=sans
	draw_string(font,Vector2(x,y),text,align,width,size,col)
func _draw() -> void:
	if route==null:
		return
	var g:="N" if gear==0 else "R" if gear<0 else str(gear)
	if odo:
		draw_rect(Rect2(0,0,384,144),Color("100e0f"))
		draw_rect(Rect2(8,12,94,120),Color("df8527"),false,5)
		txt(g,8,111,106,AMBER,sans,HORIZONTAL_ALIGNMENT_CENTER,94)
		txt(str(speed),102,112,119,PAPER,mono,HORIZONTAL_ALIGNMENT_RIGHT,262)
		return
	var sector:=route.sector(s)
	var left:=maxf(0.,route.LENGTH-s)
	draw_rect(Rect2(0,0,768,400),Color("0e141b"))
	draw_rect(Rect2(0,0,306,400),Color("202b2a"))
	var a:=route.heading(s)
	var origin:=route.pt(s)
	var path:=PackedVector2Array()
	for i in range(-14,48):
		var p:=route.pt(s+i*10)-origin
		path.append(Vector2(151+clampf(p.x*cos(a)+p.z*sin(a),-119.,113.)*.66,279-i*9.8))
	var sea:=path.duplicate()
	for i in sea.size():
		sea[i].x-=55+19*sin((s+i*10)*.021)+9*cos((s+i*10)*.067)
	sea.append(Vector2(-142,-200))
	sea.append(Vector2(-142,480))
	draw_colored_polygon(sea,Color("16303e"))
	for i in 6:
		draw_line(Vector2(i*61,0),Vector2(i*61,400),Color(1.,.98,.8,.06),2)
	for i in 8:
		draw_line(Vector2(0,i*61),Vector2(306,i*61),Color(1.,.98,.8,.06),2)
	draw_polyline(path,Color("090d14"),30,true)
	draw_polyline(path,Color("e88333"),15,true)
	var here:=Vector2(151+offset*1.4,275)
	draw_circle(here,39.,Color("162432"))
	draw_circle(here,36.,Color("ca6c2b"),false,4.,true)
	draw_colored_polygon(PackedVector2Array([here+Vector2(0,-31),here+Vector2(-21,22),here+Vector2(0,11),here+Vector2(21,22)]),Color("fff3d8"))
	draw_rect(Rect2(306,0,462,400),Color("10161c"))
	draw_line(Vector2(308,0),Vector2(308,400),Color("625240"),3)
	txt("ROUTE   17",340,63,43,AMBER)
	txt("%02d/08"%(sector+1),604,61,39,MUTED,mono)
	txt(route.NAMES[sector],340,126,39,PAPER)
	draw_line(Vector2(340,150),Vector2(726,150),Color("3a4041"),3.)
	txt("%.1f"%(left/1000.) if left>=999.5 else str(roundi(left)),333,260,118,Color("fff3d7"),mono)
	txt("km" if left>=999.5 else "m",624,260,49,MUTED)
	draw_rect(Rect2(340,294,381,10),Color("394141"))
	draw_rect(Rect2(340,294,maxf(4.,381.*s/route.LENGTH),10),AMBER)
	txt("%02d:%02d" % [int(elapsed/60.),int(elapsed)%60],337,370,51,PAPER,mono)
	txt("AUTO" if pilot else ("D  "+g if gear>0 else g),554,369,45,AMBER,sans,HORIZONTAL_ALIGNMENT_RIGHT,166)
