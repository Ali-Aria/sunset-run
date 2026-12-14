extends RefCounted
## All game systems sample the exact same 1 m centre-line survey that produced the road mesh.
const LENGTH := 14800.0
const STRIDE := 7
const SECTORS := [0.0, 2000.0, 3900.0, 5700.0, 7920.0, 10200.0, 12400.0, 13950.0, LENGTH]
const TITLES := ["盐风海崖", "冷杉山脊", "狭湾隧道", "赤霞大桥", "迎风高地", "月牙渔港", "流明海岬", "白塔之角"]
const NAMES := ["SALTWATER BEND","PINE RIDGE","NARROWS PASS","IRON SOUND","WINDWARD BLUFFS","CRESCENT BAY","CAPE LUMEN","BEACON POINT"]
var data: PackedFloat32Array

func _init() -> void:
	data = FileAccess.get_file_as_bytes("res://assets/road/route.bin").to_float32_array()
	assert(data.size() == 15601 * STRIDE)

func index(s: float) -> int:
	return clampi(floori(s) + 400, 0, 15599) * STRIDE

func value(s: float, component: int) -> float:
	var i := index(s) + component
	return lerpf(data[i], data[i + STRIDE], s - floorf(s))

func heading(s: float) -> float:
	return value(s,3)

func slope(s: float) -> float:
	return value(s,4)

func bend(s: float) -> float:
	return value(s,6)

func bank(s: float) -> float:
	return value(s,5)

func frame(s: float) -> Basis:
	return Basis.from_euler(Vector3(slope(s),-heading(s),bank(s)))

func pt(s: float, x := 0.0, h := 0.0) -> Vector3:
	var a := heading(s)
	return Vector3(value(s,0)+cos(a)*x, value(s,1)+bank(s)*x+h, value(s,2)+sin(a)*x)

func sector(s: float) -> int:
	var n := 0
	while n < TITLES.size()-1 and s >= SECTORS[n+1]:
		n += 1
	return n

func in_bore(s: float) -> float:
	return smoothstep(4559.0,4580.0,s) * (1.0 - smoothstep(5012.0,5031.0,s))

func damp(s:float) -> float:
	# The shaded part of Pine Ridge. Keep in sync with the wet surface in bitumen.
	return smoothstep(2080.,2290.,s)*(1.-smoothstep(3510.,3770.,s))

func crosswind(s:float) -> float:
	# Exposed spans between the bridge towers. Positive wind pushes to the right.
	if s<5990. or s>7590.:return 0.
	var open:=smoothstep(5990.,6120.,s)*(1.-smoothstep(7450.,7590.,s))
	return open*(.68*sin((s-5990.)*.014)+.32*sin((s-6036.)*.033))
