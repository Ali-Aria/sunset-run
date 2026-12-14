"""Coast traffic. Three original body styles share the same wheel and trim shop as Vela."""
from pathlib import Path
src=Path(__file__).resolve().with_name('cabin.py')
exec(compile(src.read_text('utf-8').split('# Dashboard, stitched')[0],str(src),'exec'))
paint=material('Coachwork','30546c',.47,.237)
tint=material('Tint','18232e',.58,.14)
tyre=material('Tyre','161719',.02,.78)
rim=material('Cast rim','a6a8ad',.69,.28)
head=material('Projector','ffebc4',.1,.24,5.5)
led=material('Running light','ffefd4',.11,.21,2.1)
stop=material('Rear marker','ef240b',.13,.25,1.82)
reg=material('Plate','e6debc',.15,.38)
amber=material('Indicator','e67a19',.32,.28,.75)
matte=material('Rail','22272b',.16,.36)

def body(suv=False,boxy=False):
    global obj
    H=1.145 if suv else .996 if boxy else .921
    width=.991 if suv else .903 if boxy else .962
    radius=.394 if suv else .334
    n=2.369 if suv else 2.21
    end=-2.38 if suv else -2.213
    wheelbase=1.452 if suv else 1.375
    bottom=.243 if suv else .163
    top=1.81 if suv else 1.51 if boxy else 1.33
    front=1.068 if suv else .892
    A=.32 if suv else .229 if boxy else .068
    D=-1.76 if suv else -1.39 if boxy else -.886
    rear=-2.15 if suv else -1.9 if boxy else -1.68
    main=pivot('Crossover' if suv else 'Touring' if boxy else 'Fastback',(0,0,0))
    obj=Part('Shell',parent=main)
    # The longitudinal sections contain real wheel openings and a folded sill.
    rows=[]
    for y in sorted(set(linear(end+.108,n-.138,84)+[end,end+.031,end+.073,n-.037,n])):
        x=width-.151*math.exp(-min(y-end,n-y)/.17)
        high=H-.102*((max(0,y-front))/(n-front))**1.66-.041*max(0,-y-1.96)
        s=abs(abs(y)-wheelbase)
        low=bottom if s>radius+.046 else radius+sqrt(max(0,(radius+.046)**2-s*s))
        if radius+.046<s<radius+.129:low=bottom+(radius-bottom)*(1-(s-radius-.046)/.083)
        shoulder=high-.124
        p=[(0,y,high+.011),(.48*x,y,high-.007),(.7*x,y,high-.017),(.785*x,y,high+.006),(.89*x,y,high+.008),(.963*x,y,high-.051),(.985*x,y,shoulder+.042),(x,y,shoulder),(x-.004,y,shoulder-.021),(x-.018,y,low+.078),(x-.016,y,low+.027),(.968*x,y,low),(.68*x,y,low)]
        rows.append(p+[(-a,b,c) for a,b,c in p[:0:-1]])
    # Closed outer shell. Smooth belt with a hard edge at the lower valance.
    loft(rows,paint,True,True,True)
    block((0,0,bottom+.13),(width*1.51,n-end-.16,.31),rubber,.111,.07)
    for side in [-1,1]:
        xx=width*side
        for sign in [-1,1]:
            ys=wheelbase*sign
            arc=[(xx*.989,ys+(radius+.036)*cos(a),radius+(radius+.036)*sin(a)) for a in linear(-.05,pi+.05,28)]
            tube(arc,.034 if suv else .016,matte if suv else paint,8)
            cyl((side*.62,ys,radius),(.889*xx,ys,radius),radius+.025,tyre,24)
        block((.976*xx,0,bottom+.046),(.049,(wheelbase-radius-.01)*2,.126),matte,.022,.012)
        block((.991*xx,0,bottom+.129),(.023,(wheelbase-radius-.136)*2,.025),bright,.007,.006)
        for y in ([.47,-.723] if boxy or suv else [-.38]):
            block((.997*xx,y,H-.178),(.041,.173,.033),bright,.015,.007)
            tube([(.981*xx,y-.13,bottom+.19),(.997*xx,y-.17,H-.162),(.984*xx,y-.163,H-.083)],.006,rubber,6)
    # Sculpted glasshouse
    def canopy_row(y,k):
        w=(.893-.14*k)*width
        z=H+(top-H)*k
        points=[(0.,y,z),(.52*w,y,z-.013),(.837*w,y,z-.026),(.97*w,y,z-.058),(.985*w+.035*width,y,(H+z)*.55),(.91*width,y,H-.051)]
        return points+[(-a,b,c) for a,b,c in points[:0:-1]]
    rows=[canopy_row(rear,0.),canopy_row(D-.075,.921),canopy_row(D,1.),canopy_row(A-.026,.994),canopy_row(A+.054,.925),canopy_row(front,-.009)]
    loft(rows,tint,True,True,True)
    roofrows=[]
    for y in linear(D-.048,A+.044,12):
        v=.5-.5*cos(2*pi*(y-D+.048)/(A-D+.092))
        roofrows.append([(x,y,top+.023-.077*(x/width)**4+.019*v) for x in linear(-.787*width,.787*width,20)])
    loft(roofrows,paint,False,True,False,True)
    for side in [-1,1]:
        x=side*width
        tube([(x*.887,front,H-.017),(.753*x,A+.023,top-.045),(.75*x,D,top-.031),(.907*x,rear,H-.023)],.044,paint,10)
        tube([(.91*x,front,H-.035),(.915*x,-.471,H-.047),(.909*x,rear,H-.028)],.015,bright,8)
        tube([(.918*x,-.492,H-.041),(.77*x,-.578,top-.039)],.052,matte,9)
        tube([(.913*x,rear+.33,H-.036),(.77*x,D+.265,top-.045)],.074,paint,8)
        tube([(.848*x,front-.24,H+.048),(.998*x,front-.23,H+.087)],.039,rubber,9)
        block((x*1.064,front-.24,H+.104),(.231,.188,.141),paint,.064,.051)
        block((x*1.079,front-.326,H+.102),(.176,.025,.093),mirror,.039,.008)
        if suv or boxy:
            tube([(.635*x,A-.046,top),(.64*x,A-.17,top+.078),(.64*x,D+.169,top+.078),(.635*x,D+.064,top)],.021,alloy,8)
    block((0,D-.059,top-.021),(1.565*width,.149,.091),paint,.022,.017)
    if suv:block((0,front+.49,H-.045),(.967,.392,.075),paint,.024,.021)
    # Front, split intake and headlamps
    light_z=H-.239
    block((0.,n-.035,bottom+.159),(width*1.873,.229,.307),paint,.103,.073)
    block((0.,n-.036,bottom+.028),(width*1.923,.283,.063),matte,.025,.018)
    block((0.,n+.058,bottom+.181),(width*1.167,.057,.186),dark,.061,.023)
    block((0.,n+.014,light_z-.025),(.94,.084,.311 if suv else .22),metal,.076,.037)
    block((0.,n+.054,light_z-.027),(.911,.028,.29 if suv else .20),dark,.07,.011)
    for i in range(-5,6):
        block((i*.077,n+.069,light_z-.029),(.021,.019,.25 if suv else .16),metal,.006,.004,detail=1)
    for s in [-1,1]:
        x=.665*width*s
        block((x,n-.036,light_z),(.452,.179,.21 if suv else .162),piano,.069,.043,(0,.071*s,-.115*s))
        block((x,n+.053,light_z+.053),(.412,.023,.021),led,.007,.004,(0,.071*s,-.105*s))
        for i in range(2):
            xx=x+.12*i*s-.07*s
            cyl((xx,n+.018,light_z-.009),(xx,n+.085-.026*i,light_z-.009),.061,alloy,16)
            cyl((xx,n+.082-.025*i,light_z-.009),(xx,n+.089-.025*i,light_z-.009),.044,head,16)
        block((x+s*.187,n+.022,light_z),(.046,.064,.095),amber,.022,.015)
        block((.698*width*s,n+.067,bottom+.172),(.215,.024,.123),dark,.031,.01)
        block((.698*width*s,n+.083,bottom+.163),(.153,.017,.023),led,.006,.004)
        tube([(s*.55,n-.14,H-.081),(s*.574,n-.358,H-.059),(s*.655,front,H-.011)],.005,metal,6)
        # Rear optics
        block((x,end-.013,H-.229),(.473,.124,.165),red,.061,.03)
        block((x,end-.081,H-.213),(.425,.037,.043),stop,.011,.007)
        block((x,end-.09,H-.28),(.253,.028,.021),red,.007,.006)
        cyl((x,end+.224,bottom+.048),(x,end-.12,bottom+.048),.061,bright,16)
        cyl((x,end-.116,bottom+.048),(x,end-.129,bottom+.048),.048,dark,16)
    block((0,end-.061,bottom+.122),(1.625,.138,.222),matte,.076,.044)
    block((0,end-.041,H-.255),(.474,.083,.136),reg,.015,.014)
    block((0,n+.101,bottom+.255),(.473,.047,.122),reg,.018,.014)
    for j in range(7):
        block(((j-3)*.049,n+.126,bottom+.256),(.023,.008,.064),matte,.006,.002,detail=1)
    cyl((0.,n+.064,light_z),(0.,n+.098,light_z),.055,bright,20)
    obj.finish()
    for sign in [-1,1]:
        obj=Part('AxleRear' if sign<0 else 'AxleFront',(0.,wheelbase*sign,radius),parent=main)
        for s in [-1,1]:
            x=s*width
            cyl((x-s*.252,0,0),(x-s*.015,0,0),radius,tyre,36)
            cyl((x-s*.018,0,0),(x-s*.002,0,0),radius*.912,tyre,36)
            cyl((x-s*.008,0,0),(x+s*.004,0,0),radius*.695,rim,36)
            cyl((x+s*.003,0,0),(x+s*.008,0,0),radius*.625,dark,36)
            cyl((x+s*.004,0,0),(x+s*.016,0,0),radius*.18,alloy,16)
            for a in linear(.0,2*pi,10)[:-1]:
                cyl((x+s*.011,.04*cos(a),.04*sin(a)),(x+s*.011,radius*.653*cos(a+.14),radius*.653*sin(a+.14)),.011,rim,6,.022)
        obj.finish()
    return main
models=[]
for idx,style in enumerate(['fastback','touring','crossover']):
    rig=body(idx==2,idx==1)
    models.append(rig)
    bpy.ops.object.select_all(action='DESELECT')
    rig.select_set(True)
    for ob in rig.children_recursive:ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(out/(style+'.glb')),export_format='GLB',use_selection=True,export_animations=False,export_yup=True)
for rig,x in zip(models,[-3.3,0,3.3]):rig.location.x=x
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(base/'Route 17 Traffic.blend'),compress=True)
