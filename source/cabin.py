"""The Vela S3 grand tourer. Metric, driver eye at the origin. +Y is the road.
Regenerate with Blender 5, --background --factory-startup --python source/cabin.py.
The original .blend keeps component groups, materials and steering pivots.
"""
import bpy, bmesh, math
from math import cos,sin,pi,sqrt,atan2,radians
from mathutils import Matrix,Vector,Euler
from pathlib import Path
base=Path(__file__).resolve().parent
out=base.parent/'game'/'assets'/'auto'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.unit_settings.system="METRIC"
def srgb(code):
    return [((v/255+.055)/1.055)**2.4 if v>10 else v/3294.6 for v in bytes.fromhex(code)]
def material(name,code,metal=0,rough=.43,glow=0):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*srgb(code),1)
    m.metallic=metal
    m.roughness=rough
    m.use_nodes=True
    bs=m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value=m.diffuse_color
    bs.inputs["Metallic"].default_value=metal
    bs.inputs["Roughness"].default_value=rough
    if glow:
        bs.inputs["Emission Color"].default_value=m.diffuse_color
        bs.inputs["Emission Strength"].default_value=glow
    return m
hide=material('Nappa Nero','23272b',0,.55)
hide2=material('Nappa Graphite','37383b',0,.56)
door=material('Hide Oxide','6c3320',0,.58)
pad=material('Grip perforated','151619',.04,.56)
rubber=material('EPDM','111317',0,.76)
dark=material('Inside seam','05070a',.02,.66)
poly=material('Bakelite','202227',.08,.32)
piano=material('Gloss black','0c0d10',.26,.16)
alloy=material('Satin aluminium','979591',.89,.36)
bright=material('Edge chrome','c8cbd0',.93,.155)
metal=material('Gunmetal','494d51',.8,.31)
gold=material('Champagne','c4a174',.79,.23)
red=material('Vermilion','b0260f',.26,.22)
ink=material('Screen print','f3e9d6',.02,.45,.38)
thread=material('Hand stitching','aa7454',.0,.67)
lamp=material('Incandescent','ff7d30',.05,.32,1.8)
scarlet=material('Needle','ff3113',0,.37,1.7)
shell=material('Coral lacquer','801b11',.47,.19)
mirror=material('Silvered','545961',.95,.06)
# Create geometric components without operator calls for each tiny detail.
class Part:
    def __init__(self,name,at=(0,0,0),rot=(0,0,0),parent=None):
        self.name=name;self.at=at;self.rot=rot;self.parent=parent
        self.verts=[];self.faces=[];self.mats=[];self.midx=[];self.smooth=[];self.uv=[]
    def add(self,pts,faces,m,smooth=False,uv=None):
        n=len(self.verts)
        self.verts.extend(pts)
        if m not in self.mats:self.mats.append(m)
        ix=self.mats.index(m)
        for i,f in enumerate(faces):
            self.faces.append(tuple(n+j for j in f))
            self.midx.append(ix);self.smooth.append(smooth if isinstance(smooth,bool) else smooth[i])
            self.uv.append(None if uv is None else [uv[j] for j in f])
    def finish(self):
        data=bpy.data.meshes.new(self.name)
        data.from_pydata(self.verts,[],self.faces)
        for m in self.mats:data.materials.append(m)
        tex=data.uv_layers.new(name='Surface') if any(self.uv) else None
        for i,p in enumerate(data.polygons):
            p.material_index=self.midx[i]
            p.use_smooth=self.smooth[i]
            if self.uv[i]:
                for l,t in zip(p.loop_indices,self.uv[i]):tex.uv[l].vector=t
        data.update()
        obj=bpy.data.objects.new(self.name,data)
        scene.collection.objects.link(obj)
        if self.parent:obj.parent=self.parent
        obj.location=self.at;obj.rotation_euler=self.rot
        return obj

def pivot(name,pos,rot=(0,0,0),parent=None):
    ob=bpy.data.objects.new(name,None);scene.collection.objects.link(ob)
    if parent:ob.parent=parent
    ob.location=pos;ob.rotation_euler=rot
    ob.empty_display_size=.05
    return ob

def loft(rows,m,loop=True,smooth=True,cap=False,reverse=False):
    n=len(rows[0]);fs=[];sm=[]
    for i in range(len(rows)-1):
        for j in range(n if loop else n-1):
            a=i*n+j;b=i*n+(j+1)%n
            fs.append([a,b,b+n,a+n]);sm.append(smooth)
    if cap:
        fs.extend([list(reversed(range(n))),list(range(n*(len(rows)-1),n*len(rows)))])
        sm.extend([False,False])
    if reverse:fs=[f[::-1] for f in fs]
    obj.add([p for row in rows for p in row],fs,m,sm)
def rounded(w,h,r,n=5):
    r=min(r,w/2-.000001,h/2-.000001)
    return [(sx*(w*.5-r)+r*cos((i+t/n)*pi/2),sz*(h*.5-r)+r*sin((i+t/n)*pi/2)) for i,(sx,sz) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))) for t in range(n+1)]
def block(pos,size,m,r=.001,bevel=.0005,rot=(0,0,0),detail=4):
    w,d,h=size
    a=Vector(pos);R=Euler(rot).to_matrix()
    b=min(d*.47,w*.47,h*.47,bevel)
    steps=[(-d/2, b),(-d/2+b*.28,b*.28),(-d/2+b,0),(d/2-b,0),(d/2-b*.28,b*.28),(d/2,b)] if b>.00001 else [(-d/2,0),(d/2,0)]
    rows=[[a+R@Vector((x,y,z)) for x,z in rounded(w-2*k,h-2*k,max(.00001,r-k),detail)] for y,k in steps]
    loft(rows,m,True,True,True,True)
def tube(pts,r,m,n=12,closed=False,cap=False):
    v=[Vector(p) for p in pts]
    rows=[];ax=None
    for i,p in enumerate(v):
        t=(v[(i+1)%len(v)]-v[i-1] if closed else v[min(i+1,len(v)-1)]-v[max(i-1,0)]).normalized()
        if ax is None:ax=t.orthogonal().normalized()
        ay=t.cross(ax).normalized()
        ax=ay.cross(t).normalized()
        rr=(r[i] if type(r) in [list,tuple] else r)
        rows.append([p+(ax*cos(j*2*pi/n)+ay*sin(j*2*pi/n))*rr for j in range(n)])
    if closed:rows.append(rows[0])
    loft(rows,m,True,True,cap)
def cyl(p,q,r,m,n=32,r2=None):
    tube([p,q],[r,r if r2==None else r2],m,n,False,True)
def circle(c,r,w,m,segs=96,n=10,start=0,end=2*pi):
    x,y,z=c
    tube([(x+r*cos(t),y,z+r*sin(t)) for t in [start+(end-start)*i/segs for i in range(segs+1)]],w,m,n)
def stitch(a,b,r=.0005,step=.006,m=thread):
    a=Vector(a);b=Vector(b)
    count=max(1,round((b-a).length/step))
    for i in range(count):cyl(a.lerp(b,(i+.04)/count),a.lerp(b,(i+.64)/count),r,m,5)
def window(c,w,h,m,r=.002,n=8):
    x,y,z=c
    points=rounded(w,h,r,n)
    obj.add([(x+a,y,z+b) for a,b in points],[list(range(len(points)))],m,False,[(a/w+.5,b/h+.5) for a,b in points])
def sweep(xs,section,m):
    # Section travels from the rear lip toward the windscreen. The outside faces up.
    loft([[(x,y,z) for y,z in section(x)] for x in xs],m,False,True,False,True)
def linear(a,b,n):
    return [a+(b-a)*i/n for i in range(n+1)]
def poly_prism(points,y,d,m):
    loft([[(x,y0,z) for x,z in points] for y0 in [y,y+d]],m,True,False,True,True)
def knob(x,y,z,r,d):
    cyl((x,y,z),(x,y-d,z),r,metal,48)
    circle((x,y-d+.001,z),r*.955,.00085,bright,56,8)
    cyl((x,y-d,z),(x,y-d-.001,z),r*.87,poly,48)
    for a in linear(0,pi*2,36)[:-1]:
        p=(x+r*cos(a),y-.002,z+r*sin(a))
        cyl(p,(p[0],y-d+.002,p[2]),.00053,alloy,5)
    block((x,y-d-.0018,z+r*.62),(.0012,.001,r*.34),ink,.0003,.0001,detail=1)

# Dashboard, stitched brow, scuttle and windscreen outlets
obj=Part('Dashboard')
xs=linear(-.55,1.24,88)
def arch(x):
    return .079*max(0,1-(abs(x)/.274)**5)**2+.018*max(0,1-((x-.407)/.204)**4)**2
def setback(x):
    return .608+.037*(x-.32)**2-.030*max(0,1-(x/.24)**2)
def edge(x):
    return -.216+arch(x)-.015*(x-.37)**2
def section(x):
    y=setback(x);z=edge(x)
    return [(y+.033,z-.021),(y+.012,z-.021),(y,z-.020),(y-.004,z-.016),(y-.003,z-.009),(y+.003,z-.003),(y+.016,z),(y+.058,z+.004),(y+.148,z+.003-arch(x)*.21),(y+.233,-.20+arch(x)*.29),(1.005-.13*(x-.35)**2,-.201),(1.126-.16*(x-.35)**2,-.23)]
sweep(xs,section,hide)
for dd in [.025,.029]:
    tube([(x,setback(x)+dd,edge(x)+.0019) for x in xs],.00052,rubber,6)
    for a,b in zip(xs,xs[1:]):
        stitch((a,setback(a)+dd,edge(a)+.0024),(b,setback(b)+dd,edge(b)+.0024),.00041,.0051)
tube([(x,setback(x)+.002,edge(x)-.005) for x in xs],.0016,hide2)
tube([(x,setback(x)+.002,edge(x)-.014) for x in xs],.00185,metal)
# Continuous lower kick panel and polished strip
block((.35,.824,-.462),(1.77,.294,.416),hide,.080,.044)
block((.359,.666,-.385),(1.75,.051,.093),door,.031,.012)
block((.353,.635,-.348),(1.747,.026,.008),alloy,.003,.002)
block((.35,.631,-.354),(1.75,.012,.002),piano,.0007,.0004)
for x in [-.354,.395,.895]:
    block((x,.899,-.191),(.335,.051,.011),rubber,.008,.003)
    for n in range(5):block((x,.882+n*.009,-.1848),(.31,.003,.002),poly,.0005,.0004,detail=1)
for s in [-1,1]:
    x=.35+s*.675
    block((x,.674,-.283),(.318,.091,.139),hide2,.026,.009)
    block((x,.619,-.278),(.251,.021,.092),metal,.018,.004)
    block((x,.609,-.278),(.238,.014,.084),dark,.014,.004)
    for j in range(7):
        z=-.309+j*.0104
        block((x,.601,z),(.216,.018,.0042),poly,.0018,.0013,rot=(-.16,0,0),detail=2)
        block((x,.591,z+.0012),(.213,.0016,.0011),metal,.0004,.0002,detail=1)
    for j in range(-3,4):block((x+j*.028,.598,-.278),(.002,.011,.076),poly,.0006,.0004,detail=2)
    block((x,.588,-.278),(.032,.014,.011),metal,.004,.0015)
    block((x,.581,-.277),(.026,.002,.004),bright,.001,.0005)
for x in [.067,.58]:
    cyl((x,.946,-.206),(x,.946,-.192),.018,rubber)
    cyl((x,.946,-.195),(x,.946,-.188),.009,metal)
    tube([(x,.946,-.188),(x-.043,1.012,-.172),(x-.22,1.022,-.172),(x-.305,1.013,-.178)],.0044,poly)
    tube([(x+i,1.018-.28*(i+.244)**2,-.176-.14*(i+.262)**2) for i in linear(-.505,-.003,14)],.0053,rubber,8)
obj.finish()

# Two analog instruments set deeply into the binnacle. Faces and needles in separate planes.
cluster=pivot('Binnacle',(0,.699,-.261),(-.185,0,0))
obj=Part('InstrumentTray',parent=cluster)
block((0,.013,0),(.46,.082,.207),rubber,.067,.012)
block((0,-.022,0),(.442,.019,.181),dark,.056,.007)
for i,x in enumerate([-.078,.078]):
    r=.071
    cyl((x,-.024,0),(x,-.045,0),r+.008,poly,96,r+.005)
    circle((x,-.044,0),r+.003,.0029,metal)
    circle((x,-.046,0),r+.0013,.00115,bright)
    cyl((x,-.046,0),(x,-.047,0),r,dark,96)
    circle((x,-.048,0),r-.0035,.0014,gold)
    circle((x,-.0495,0),r-.0046,.00055,piano)
    window((x,-.0482,0),.133,.133,material(('TachoFace','SpeedFace')[i],'0a1118'),.06649,25)
    # needle base
    cyl((x,-.050,0),(x,-.055,0),.0081,metal,48,.0067)
    cyl((x,-.055,0),(x,-.0567,0),.0061,piano,40,.0058)
    circle((x,-.0562,0),.0057,.00049,bright,36)
    for a in [-pi*.75,-pi*.25,pi*.25,pi*.75]:
        xx=x+.079*cos(a);zz=.079*sin(a)
        cyl((xx,-.032,zz),(xx,-.034,zz),.0028,metal,16)
        block((xx,-.034,zz),(.0036,.0006,.0006),dark,.0001,.0001,(0,a,0),1)
for i,x in enumerate([-.181,.181]):
    circle((x,-.039,0),.026,.002,metal,56)
    window((x,-.041,0),.050,.050,material(('FuelFace','TempFace')[i],'111111'),.02499,16)
    for j in range(3):
        block((x+(j-1)*.013,-.034,-.041),(.009,.003,.0045),[metal,lamp,metal][j],.0011,.0004)
obj.finish()
for i,x in enumerate([-.078,.078]):
    obj=Part(('RPMNeedle','VelocityNeedle')[i],(x,-.052,0),parent=cluster)
    poly_prism([(-.0026,-.018),(.0026,-.018),(.00083,.058),(-.00083,.058)],-.0006,.0015,scarlet)
    poly_prism([(-.00072,.006),(.00072,.006),(.00034,.058),(-.00034,.058)],-.00082,.0001,lamp)
    obj.finish()
obj=Part('Odometer',(.078,-.0553,-.033),parent=cluster)
window((0,0,0),.060,.0225,material('OdoScreen','151617'),.0021)
obj.finish()

# Driver-oriented centre stack, real-time map and clock
console=pivot('CentreStack',(.388,.642,-.298),(-.14,0,-.158))
obj=Part('Navigation',parent=console)
block((0,.041,-.048),(.341,.121,.267),hide,.035,.014)
block((0,-.019,-.006),(.322,.018,.164),metal,.019,.006)
block((0,-.027,-.006),(.316,.012,.157),piano,.017,.004)
block((0,-.034,.001),(.243,.006,.130),rubber,.010,.002)
window((0,-.0376,.001),.236,.123,material('Roadbook','182332'),.006)
for sign in [-1,1]:
    x=.138*sign
    knob(x,-.034,-.040,.015,.014)
    for j in range(3):
        z=.041-j*.023
        block((x,-.035,z),(.027,.006,.019),poly,.003,.001)
        for k in range(j+1):block((x,-.0386,z+(k-j*.5)*.0028),(.010,.00045,.0008),ink,.0003,.0001,detail=1)
for j in range(7):
    x=(j-3)*.039
    block((x,-.014,-.108),(.036,.042,.027),poly if j!=3 else red,.004,.001)
    block((x,-.036,-.108),(.012,.001,.0016),ink,.0005,.0001)
for z in [-.144,-.225]:
    block((0,-.021,z),(.305,.03,.004),alloy,.001,.0005)
for x in [-.09,0,.09]:knob(x,-.024,-.184,.029,.032)
obj.finish()

# Structure, glazing seals, doors, ambient lighting
obj=Part('Chassis')
for side in [-1,1]:
    def post(t):
        return (.35+side*(.816-.124*t+.015*sin(pi*t)),.754-.671*t,-.277+.606*t+.016*sin(pi*t))
    line=[post(t) for t in linear(0,1,22)]
    tube(line,[.049-.015*i/22+.004*sin(i/22*pi) for i in range(23)],hide2,20,cap=True)
    for v,r,m in [(-.041,.012,rubber),(-.046,.004,metal),(.040,.015,dark),(.041,.006,metal)]:
        tube([(x+side*v*(1-.32*i/22),y+.025,z) for i,(x,y,z) in enumerate(line)],r,m)
    for u in [0,.006]:
        q=[(x+u*side,y-.036+.012*i/22,z-.038+.012*i/22) for i,(x,y,z) in enumerate(line)]
        for p1,p2 in zip(q,q[1:]):stitch(p1,p2,.00038,.006,thread)
    xx=.35+side*.831
    block((xx,-.142,-.415),(.143,1.626,.517),hide,.044,.022)
    block((xx,-.151,-.205),(.138,1.654,.072),hide2,.024,.011)
    block((xx,-.158,-.159),(.081,1.647,.026),rubber,.012,.005)
    block((xx-.068*side,-.120,-.261),(.012,1.563,.037),door,.005,.003)
    block((xx-.068*side,-.120,-.236),(.011,1.56,.006),alloy,.003,.002)
    block((xx-.075*side,.19,-.308),(.014,.194,.041),piano,.006,.004)
    block((xx-.084*side,.19,-.303),(.009,.157,.017),bright,.003,.002)
    tube([(.35+side*.696,t,.339) for t in linear(-1.2,.11,8)],.058,hide,16)
block((.35,-.666,.376),(1.526,1.663,.113),hide,.05,.046)
block((.35,.137,.351),(1.459,.135,.095),dark,.039,.022)
# The black frit and the lining sweep above the top screen edge.
tube([(x,.428-.142*(x-.36)**2,.317-.057*(x-.31)**2) for x in xs],.033,dark,12)
tube([(x,.436-.147*(x-.36)**2,.287-.051*(x-.31)**2) for x in xs],.007,rubber,12)
# Close the header into a continuous headliner including the front triangular corners.
sweep(xs,lambda x:[(-.56,.322),(.076,.319),(.243-.046*(x-.35)**2,.309),(.436-.147*(x-.36)**2,.288-.051*(x-.31)**2)],hide)
for x in [-.069,.755]:
    block((x,.321,.316),(.604,.171,.048),hide,.022,.018)
    block((x,.321,.289),(.535,.149,.016),hide2,.008,.007)
    block((x+.2,.276,.279),(.074,.023,.014),poly,.006,.004)
block((.35,-.06,-.774),(1.76,1.71,.323),dark,.081,.067)
block((.35,-.04,-.612),(1.64,1.56,.056),pad,.026,.021)
# Low centre console and a short automatic selector below the satnav sight line.
block((.35,.35,-.605),(.398,1.19,.331),hide,.060,.028)
block((.35,.177,-.49),(.349,.815,.155),hide2,.039,.021)
block((.35,.224,-.410),(.259,.367,.022),metal,.009,.009)
block((.35,.224,-.401),(.246,.353,.013),piano,.006,.005)
block((.35,.222,-.392),(.076,.197,.018),alloy,.015,.006)
block((.35,.222,-.384),(.061,.177,.01),dark,.012,.003)
block((.35,.212,-.38),(.034,.14,.007),rubber,.007,.002)
cyl((.35,.211,-.39),(.35,.224,-.302),.018,alloy)
block((.35,.224,-.289),(.069,.101,.062),hide2,.029,.024)
block((.35,.224,-.272),(.075,.082,.011),metal,.005,.004)
block((.35,.224,-.258),(.031,.055,.009),piano,.004,.003)
for k in range(4):
    block((.298,.176+k*.033,-.392),(.006,.012,.003),lamp if k==0 else ink,.001,.001)
    for sign_dir in [-1,1]:
        x=.35+.099*sign_dir
        y=.283+.027*k
        block((x,y,-.394),(.034,.023,.007),poly,.003,.003)
        block((x,y,-.390),(.013,.0016,.001),ink,.0004,.00032)
for k in range(2):
    x=.35+(k-.5)*.148
    cyl((x,.102,-.403),(x,.102,-.39),.031,bright)
    cyl((x,.102,-.39),(x,.102,-.38),.027,poly)
    cyl((x,.102,-.38),(x,.102,-.379),.022,metal)
    stitch((.35+(k-.5)*.293,-.16,-.4115),(.35+(k-.5)*.293,.51,-.4115),.00062)
for s in [-1,1]:
    x=.35+s*.406
    block((x,-.358,-.552),(.536,.71,.206),hide,.074,.065)
    block((x,-.358,-.468),(.369,.641,.089),pad,.029,.022)
    block((x,-.644,-.165),(.562,.229,.817),hide,.083,.072,rot=(.126,0,0))
    for dx in [-.202,.202]:
        block((x+dx,-.561,-.195),(.131,.211,.624),hide2,.054,.039,rot=(.126,0,0))
    xx=.35+.759*s
    block((xx,.027,-.365),(.064,.915,.146),hide2,.029,.029)
    block((xx-.036*s,.044,-.379),(.032,.637,.085),rubber,.014,.013)
    block((xx-.052*s,.067,-.384),(.063,.562,.046),poly,.018,.017)
    block((xx-.043*s,.128,-.361),(.035,.266,.012),metal,.004,.003)
    for j in range(3):block((xx-.048*s,.084+.049*j,-.353),(.026,.039,.011),piano,.004,.003)
    for h in [-.228,-.241,-.413]:
        stitch((xx-.006*s,-.22,h),(xx-.006*s,.527,h),.00047,.0055)
    p=(xx-.019*s,.428,-.492);q=(xx-.029*s,.428,-.492)
    cyl(p,q,.088,metal,48)
    cyl(q,(xx-.031*s,.428,-.492),.081,dark,48)
    for j in range(-11,12):
        z=j*.0064
        w=sqrt(.076**2-z**2)
        cyl((xx-.033*s,.428-w,-.492+z),(xx-.033*s,.428+w,-.492+z),.00145,poly,5)
    tube([(xx-.034*s,-.11,-.37),(xx-.064*s,.08,-.373),(xx-.061*s,.219,-.311),(xx-.018*s,.278,-.292)],.019,hide)
    block((xx,.634,-.139),(.065,.181,.089),rubber,.027,.021)
block((.802,.623,-.465),(.424,.066,.158),hide2,.041,.021)
block((.802,.582,-.425),(.13,.025,.035),piano,.014,.007)
block((.802,.566,-.425),(.105,.017,.015),alloy,.005,.004)
# Slender root along windshield base
tube([(x,1.015-.23*(x-.36)**2,-.201-.041*(x-.35)**2) for x in xs],.012,rubber)
# Curved painted bonnet and raised haunches, just visible through the windscreen
def bonnet(x,y):
    return -.231-.082*(y-1.18)**2+.061*math.exp(-((abs(x-.35)-.69)/.105)**2)-.018*(x-.35)**2
sweep(xs,lambda x:[(y,bonnet(x,y)) for y in linear(.88,2.207,28)],shell)
for side in [-1,1]:
    for dx in [.543,.749]:
        xx=.35+side*dx
        tube([(xx,y,bonnet(xx,y)+.0006) for y in linear(1.005,2.20,33)],.00185,rubber,6)
obj.finish()

# Tilted steering axis with a separate rotating group.
tilt=pivot('ColumnRake',(0,.466,-.296),(-.299,0,0))
obj=Part('Column',parent=tilt)
cyl((0,.055,0),(0,.158,0),.036,poly,54,.039)
for i in [-1,1]:
    tube([(.029*i,.135,0),(.113*i,.127,.011),(.152*i,.095,.029),(.207*i,.088,.05)],.0094,poly)
    cyl((.193*i,.088,.043),(.246*i,.088,.065),.016,poly,32,.0125)
    for j in range(3):
        xx=.214+j*.007
        cyl((xx*i,.088,.051+j*.003),((xx+.0013)*i,.088,.0516+j*.003),.0152-j*.00052,metal,18)
obj.finish()
spin=pivot('Steering',(0,0,0),parent=tilt)
obj=Part('Rim',(0,.0,.0),parent=spin)
def rim(a,u):
    x=.185*sin(a);z=.185*cos(a)
    thickness=.0172+.004*math.exp(-((abs(cos(a))-.326)/.16)**2)
    r=thickness*cos(u)
    return ((.185+r)*sin(a),(.0195+.0035*abs(sin(a)))*sin(u),(.185+r)*cos(a))
for a1,a2,m in [(0,47,hide),(47,134,pad),(134,226,hide),(226,313,pad),(313,360,hide)]:
    loft([[rim(a,u) for u in linear(0,2*pi,32)[:-1]] for a in linear(radians(a1),radians(a2),max(16,(a2-a1)*2))],m,True,True,False,True)
for angle in [47,134,226,313]:
    tube([rim(radians(angle),t) for t in linear(0,pi*2,33)],.00065,rubber,6)
for angle in [-.028,.028]:
    tube([rim(angle,t) for t in linear(0,pi*2,33)],.00065,thread,6)
loft([[tuple(Vector(rim(a,u))+Vector((sin(a)*cos(u),sin(u),cos(a)*cos(u)))*.00048) for u in linear(0,2*pi,32)[:-1]] for a in [-.025,.025]],red,True,True,False,True)
# Recessed red double stitching around inner rim
for u in [pi+.31,pi+.56]:
    tube([rim(a,u) for a in linear(0,2*pi,271)],.00083,rubber,7)
for i in range(242):
    a=i*2*pi/242
    for dx in [-1,1]:
        p=Vector(rim(a,pi+.318))+Vector((0,-.0009,0))
        q=Vector(rim(a+.011*dx,pi+.56))+Vector((0,-.0009,0))
        cyl(p,q,.00051,thread,5)
# Perforation bands in side grips
for side in [-1,1]:
    for row in range(8):
        pts=[]
        for k in range(51):
            a=radians(49+1.62*k+.76*(row%2))*side
            u=pi+.95+.195*row
            p=Vector(rim(a,u))
            cyl(p,p+Vector((0,-.00032,0)),.00065,rubber,6)
obj.finish()
obj=Part('ThreeSpokes',parent=spin)
for i in [-1,1]:
    def spoke(pts,sy,d,m):
        if i==-1:pts=pts[::-1]
        poly_prism([(a*i,b) for a,b in pts],sy,d,m)
    spoke([(.019,-.036),(.112,-.011),(.165,.005),(.177,.056),(.143,.047),(.076,.032),(.031,.025)],-.007,.03,poly)
    spoke([(.029,-.026),(.096,-.013),(.153,.01),(.166,.044),(.109,.026),(.061,.022),(.039,.012)],-.011,.006,alloy)
    tube([(.052*i,-.011,.018),(.106*i,-.011,.027),(.164*i,-.011,.044)],.0011,bright)
    block((.117*i,-.014,.012),(.062,.009,.026),rubber,.012,.002,(0,-i*.29,0))
    for j in range(3):
        x=.098+j*.018;z=.007+j*.005
        block((x*i,-.019,z),(.0154,.006,.018),poly,.004,.001,(0,-i*.29,0))
        block((x*i,-.0223,z),(.007,.001,.0015),ink,.00035,.00015,(0,-i*.29,0),detail=1)
        if j==1:block((x*i,-.0223,z),(.0015,.001,.007),ink,.00035,.00015,(0,-i*.29,0),detail=1)
    spoke([(.014,-.168),(.032,-.055),(.033,-.024),(.006,-.044),(.006,-.168)],-.008,.021,metal)
cyl((0,.059,0),(0,-.015,0),.060,hide,96,.065)
cyl((0,-.013,0),(0,-.026,0),.065,hide,96,.057)
circle((0,-.025,0),.056,.0023,metal)
circle((0,-.027,0),.051,.0018,bright)
cyl((0,-.026,0),(0,-.032,0),.051,pad,80,.0475)
cyl((0,-.032,0),(0,-.034,0),.0256,piano,64)
circle((0,-.034,0),.0245,.0007,gold)
for sign in [-1,1]:
    tube([(-.018*sign,-.035,.010),(-.002*sign,-.035,-.012),(.004*sign,-.035,-.001),(.011*sign,-.035,.010)],.00135,gold,8)
obj.finish()

# Panoramic inside mirror and exterior left mirror, fed by a rear-facing viewport in Godot.
obj=Part('MirrorBracket')
tube([(.374,.546,.361),(.374,.569,.272),(.376,.593,.227),(.376,.593,.184)],.013,poly)
block((.374,.541,.342),(.080,.06,.08),rubber,.03,.008)
obj.finish()
obj=Part('InsideMirror',(.38,.59,.202),(.01,0,-.179))
block((0,.008,0),(.271,.036,.083),poly,.019,.008)
block((0,-.0095,0),(.257,.008,.070),rubber,.014,.003)
window((0,-.014,0),.249,.063,material('RearGlass','565b61'),.0105)
block((0,-.002,-.046),(.04,.018,.011),metal,.003,.001)
block((.095,-.014,-.035),(.004,.002,.0018),lamp,.0008,.0001)
obj.finish()
obj=Part('LeftMirror',(-.637,.538,-.081),(.028,0,.34))
block((0,.016,0),(.222,.091,.117),shell,.048,.036)
block((0,-.024,-.002),(.217,.028,.111),poly,.044,.009)
block((0,-.039,-.002),(.204,.009,.100),rubber,.041,.002)
window((0,-.044,-.002),.193,.091,material('WingGlass','565b61'),.035)
tube([(.148,.004,-.108),(.092,.009,-.073),(.057,.024,-.032)],.021,poly)
obj.finish()

obj=Part('RightMirror',(1.287,.518,-.081),(.028,0,-.48))
block((0,.016,0),(.222,.091,.117),shell,.048,.036)
block((0,-.024,-.002),(.217,.028,.111),poly,.044,.009)
block((0,-.039,-.002),(.204,.009,.100),rubber,.041,.002)
window((0,-.044,-.002),.193,.091,material('PassengerGlass','565b61'),.035)
tube([(-.145,.004,-.108),(-.092,.009,-.073),(-.057,.024,-.032)],.021,poly)
obj.finish()
# Set the artist view for inspecting the cabin when opening the source.
cd=bpy.data.cameras.new('Eye 18mm'); camera=bpy.data.objects.new('Eye',cd)
scene.collection.objects.link(camera);scene.camera=camera
camera.location=(0,0,0);camera.rotation_euler=(radians(85.7),0,0)
cd.lens=17.8;cd.clip_start=.022;cd.clip_end=20
scene.world=bpy.data.worlds.new('Studio')
scene.world.color=(.42,.48,.55)
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_perspective='CAMERA'
        area.spaces.active.shading.color_type='MATERIAL'
        area.spaces.active.overlay.show_overlays=False
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(base/'Vela S3.blend'),compress=True)
bpy.ops.export_scene.gltf(filepath=str(out/'vela.glb'),export_format="GLB",export_animations=False,export_yup=True,export_cameras=False,export_lights=False)
print('Finished',len(scene.objects),'objects',sum(len(mesh.polygons) for mesh in bpy.data.meshes),'polygons')
