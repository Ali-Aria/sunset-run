"""Bake the 14.8 km drive as indexed road, earth, rail and ocean-island meshes.
Longitudinal distances are always measured along the centre line, in metres.
Run with the supplied Python build environment, or numpy + scipy.
"""
from pathlib import Path
import numpy as np, struct, math, time
from scipy.interpolate import PchipInterpolator, CubicSpline
from scipy.ndimage import gaussian_filter1d
from scipy.integrate import cumulative_trapezoid
from numpy import sin,cos,exp,abs,sqrt,pi,clip,minimum,maximum,where
out=Path(__file__).resolve().parents[1]/'game'/'assets'/'road'
out.mkdir(exist_ok=True)
L=14800
S0=-400
S1=15200
BRIDGES=[(452,832),(5940,7660),(12924,13680)]
TUNNEL=(4560,5030)
rng=np.random.default_rng(170017)
headings=[(-500,-21),(-210,19),(-40,0),(12,0),(121,10),(300,-16),(445,-11),(835,-11),(1010,14),(1245,3),(1460,-22),(1650,17),(1830,8),(2005,-15),(2199,-4),(2430,25),(2630,-16),(2780,-12),(2950,13),(3150,-23),(3400,28),(3640,-16),(3910,5),(4080,26),(4260,18),(4420,-11),(4560,-5),(5030,-5),(5120,-12),(5290,-21),(5570,12),(5770,6),(5940,-8),(7660,-8),(7840,0),(8050,26),(8380,-12),(8610,14),(8810,-17),(9020,20),(9230,12),(9420,-20),(9750,19),(10030,-4),(10260,-16),(10450,20),(10680,-6),(10960,0),(11160,21),(11370,4),(11620,-21),(11950,16),(12110,0),(12300,-12),(12540,23),(12730,3),(12920,-14),(13680,-14),(13850,20),(14060,6),(14260,-17),(14460,14),(14630,8),(14830,-6),(15350,9)]
elevations=[(-500,65),(-60,94),(200,70),(444,50),(642,52),(850,50),(1090,59),(1430,34),(1920,54),(2240,73),(2460,69),(2780,92),(2980,99),(3340,102),(3680,81),(3990,94),(4400,86),(4710,76),(5040,65),(5320,51),(5650,39),(5910,38),(6800,57),(7690,38),(8020,45),(8420,76),(8780,97),(9020,90),(9340,75),(9600,82),(10010,49),(10310,32),(10610,17),(10910,11),(11270,18),(11740,12),(12080,26),(12480,43),(12920,23),(13300,29),(13680,23),(13940,32),(14180,27),(14410,39),(14650,46),(14810,42),(15300,46)]
def interp(knots):
    a,b=zip(*knots)
    return PchipInterpolator(a,b,extrapolate=True)
def smooth(a,b,t):
    u=clip((t-a)/(b-a),0,1)
    return u*u*(3-2*u)
def zone(s,a,b,fade=80):
    return smooth(a-fade,a,s)*smooth(b+fade,b,s)
def bridge(s,f=4):
    return maximum.reduce([zone(s,a,b,f) for a,b in BRIDGES])
def ravine(s):
    return zone(s,3830,5080,190)
def woods(s):
    return maximum(zone(s,2040,3720,270),.65*zone(s,13900,14400,130))
def town(s):
    return zone(s,10540,11830,150)
def wind(s):
    return zone(s,8010,9970,240)
def tunnel(s):
    return zone(s,*TUNNEL,3)
samples=np.arange(S0,S1+1)
theta=gaussian_filter1d(np.radians(interp(headings)(samples)),13)
elev=interp(elevations)(samples)
elev+=.09*sin(samples*.027)+.023*cos(samples*.081)
grade=np.gradient(elev)
curv=np.gradient(theta)
bank=clip(-curv*10,-.046,.046)
X=cumulative_trapezoid(sin(theta)*sqrt(1-grade**2),samples,initial=0)
Z=cumulative_trapezoid(-cos(theta)*sqrt(1-grade**2),samples,initial=0)
X-=X[-S0];Z-=Z[-S0]
path=np.stack([X,elev,Z,theta,np.arcsin(grade),bank,curv],axis=1).astype('<f4')
(out/'route.bin').write_bytes(path.tobytes())
def sample(s,v):
    return np.interp(s,samples,v)
def road(s,x=0,h=0):
    th=sample(s,theta)
    return np.stack(np.broadcast_arrays(sample(s,X)+x*cos(th),sample(s,elev)+sample(s,bank)*x+h,sample(s,Z)+x*sin(th)),axis=-1)
def vec(x,y,z):
    return np.stack(np.broadcast_arrays(x,y,z),axis=-1)
def vunit(v):
    return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-7)
def noise(x,y):
    # Quintic value noise with a stable lattice and no random calls in the sampling path
    xi=np.floor(x).astype('i8');yi=np.floor(y).astype('i8')
    xf=x-xi;yf=y-yi
    xf=xf*xf*xf*(xf*(xf*6-15)+10)
    yf=yf*yf*yf*(yf*(yf*6-15)+10)
    def raw(i,j):
        k=(i*130367+j*374761393)&0xffffffff
        k=(((k>>13)^k)*1274126177)&0xffffffff
        return ((k>>16)^k)*(2./4294967295)-1
    return (raw(xi,yi)*(1-xf)+raw(xi+1,yi)*xf)*(1-yf)+(raw(xi,yi+1)*(1-xf)+raw(xi+1,yi+1)*xf)*yf
def fractal(x,y,octaves=5):
    r=0;w=1
    for i in range(octaves):
        r+=w*noise(x,y)
        x,y=1.725*x-1.13*y+43.31,1.13*x+1.725*y-61.33
        w*=.51
    return r
def earth(s,x):
    a=abs(x);s,x=np.broadcast_arrays(s,x)
    th=sample(s,theta)
    # smoothly open out the cross sections away from the road to avoid overlap in tight bends
    along=x/(1+(a/76)**2)
    px=sample(s,X)+x+along*(cos(th)-1)
    pz=sample(s,Z)+along*sin(th)
    u=maximum(0,a-4.93)
    rough=fractal(px*.107,pz*.107,4)
    n=fractal(px*.012,pz*.012,6)
    low=noise(s*.0021,a*.0027+9.24)
    h=sample(s,elev)
    right=smooth(-5,5,x)
    wall=clip(.5+noise(s/85,33.2)*.8+.29*noise(s/420,8.3),0,1)
    steep=clip(wall+.54*ravine(s)-.27*woods(s)-.42*wind(s)-.80*town(s),0,1)
    canyon=ravine(s)
    forest=woods(s)
    village=town(s)
    # Hills on the inland side, with two outcrops closing into the gorge
    rise=(.23+steep*1.32)*(1+low*.27)
    cliff=smooth(.9,10+(1-steep)*21,u)*(2.5+steep*16+4.62*n)
    inland=minimum(u,52)*rise+cliff+maximum(0,u-52)*(.26+.15*low)
    inland+=smooth(5,110,u)*(n*22+rough*3.0)+smooth(.8,10,u)*rough*(.58+steep*2.04)
    inland+=smooth(115,870,u)*(noise(px/280,pz/280)*133+79*low)
    # Three scales of broken mountain ridges behind the first line of cliffs.
    tooth=fractal(px/147.+.63,pz/182.,5)
    alpine=smooth(100,720,u)
    inland+=alpine*(87*tooth+68*noise(px/391.-11,pz/287.)-27*abs(tooth))
    inland+=smooth(18,91,u)*(6.65*fractal(px*.038-3,pz*.046,4)+2.4*rough)
    inland-=smooth(1350,2850,u)*168.
    inland+=smooth(4,18,u)*steep*(4.3*noise(px/8,pz/12.)+1.72*noise(px/5,pz/4))
    inland*=1-.9*wind(s)*(1-smooth(60,260,u))
    inland*=1-.995*village*(1-smooth(34,65,u))
    inland*=1-.95*zone(s,14680,15200,110)*(1-smooth(30,110,u))
    # Coastal shelf, often narrow, periodically broad enough for a forest and marina
    shore=1.05+2.8*(.5+.5*noise(s/116,0.2))
    shelf=1.4+2*(1+noise(s/67,9.7))+forest*18+village*26+wind(s)*5
    shelf+=zone(s,14590,15050,120)*49
    valley=(.08+.26*forest)*minimum(u,shelf)+maximum(0,u-shelf)**1.28*shore*.69
    coastal=-valley+smooth(1.5,11,u)*(n*2.5+rough*1.3)
    coastal=coastal*(1-village)+village*(-.025*u-maximum(0,u-27)*.8+rough*.28)
    coastal=coastal*(1-canyon)+canyon*inland*(.72+.27*noise(s/99,2))
    coastal=coastal*(1-forest*.8)+forest*.8*(.24*u+n*3+rough*1.2-maximum(0,u-36)*2)
    coastal+=zone(s,14600,15050,120)*smooth(3,30,u)*(9+2*n)
    rise=right*inland+(1-right)*coastal
    y=h+clip(x,-6,6)*sample(s,bank)-.065-.05*smooth(0,1,u)+smooth(.3,3.4,u)*rise
    y+=smooth(.2,2,u)*rough*.195
    # Keep the shoulder at the edge, without a cut in the terrain around the bridge portals.
    b=0
    for a0,b0 in BRIDGES:b=maximum(b,smooth(a0-1,a0+55+u*.55,s)*smooth(b0+1,b0-55-u*.55,s))
    y=(1-b)*y+b*(-28-.028*u)
    y=maximum(-45,y)
    return vec(px,y,pz)
def normals(vs):
    return vunit(np.cross(np.gradient(vs,axis=1),np.gradient(vs,axis=0)))
def grididx(n,m,flip=False):
    a=np.arange(n*m,dtype='i4').reshape(n,m)[:-1,:-1].ravel()
    # Godot front faces are clockwise. The road runs down -Z, increasing X to the right.
    return np.stack((a,a+m,a+1,a+1,a+m,a+m+1) if not flip else (a,a+1,a+m,a+1,a+m+1,a+m),-1).astype('<i4').ravel()
class Tile:
    def __init__(self,start):
        self.start=start;self.meshes=[];self.props={}
    def mesh(self,mat,v,n=None,uv=None,indices=None,inv=False,uv2=None):
        if n is None:n=normals(v)
        if inv:n=-n
        if uv is None:uv=np.zeros((*v.shape[:-1],2))
        if indices is None:indices=grididx(*v.shape[:2],inv)
        self.meshes.append((mat,v.reshape(-1,3),n.reshape(-1,3),uv.reshape(-1,2),indices.ravel(),uv2))
    def prop(self,name,pos,w,h=None,d=None,angle=0,tilt=0,roll=0,var=1):
        if h is None:h=w
        if d is None:d=w
        arr=np.broadcast_arrays(*np.moveaxis(pos,-1,0),w,h,d,angle,tilt,roll,var)
        self.props.setdefault(name,[]).append(np.stack(arr,-1).reshape(-1,10))
    def write(self):
        with (out/('c%03d.bin'%((self.start-S0)//200))).open('wb') as f:
            def u32(n):f.write(struct.pack('<I',n))
            def txt(t):u32(len(t));f.write(t.encode('ascii'))
            def floats(t):f.write(t.astype('<f4').tobytes())
            u32(len(self.meshes))
            for name,v,n,uv,idx,uv2 in self.meshes:
                txt(name);u32(len(v));u32(len(idx))
                floats(v);floats(n);floats(uv)
                if uv2 is not None:floats(uv2)
                f.write(idx.astype('<i4').tobytes())
            u32(len(self.props))
            for name,values in self.props.items():
                data=np.vstack(values)
                txt(name);u32(len(data));floats(data)
def ribbon(tile,name,ss,xs,hs,off=0,inv=False,us=None):
    s=ss[:,None]
    v=road(s,np.array(xs)[None,:],np.array(hs)[None,:])
    uv=np.stack(np.broadcast_arrays(xs if us is None else us,s-off),axis=-1)
    tile.mesh(name,v,uv=uv,inv=inv)
def exposure(v,n):
    # Sample the solid angle occupied by nearby terrain over each vertex normal.
    # UV2 carries visibility so lighting in rock crevices stays deep beyond the cascade distance.
    closed=0.; weight=0.
    for stride,w in [(1,.48),(3,.32),(7,.2)]:
        for i,j in [(stride,0),(-stride,0),(stride,stride),(-stride,stride),(0,stride),(stride,-stride),(-stride,-stride),(0,-stride)]:
            pts=v[np.clip(np.arange(len(v))+i,0,len(v)-1)]
            pts=pts[:,np.clip(np.arange(v.shape[1])+j,0,v.shape[1]-1)]
            ray=vunit(pts-v)
            angle=np.sum(n*ray,axis=-1)
            closed+=w*maximum(0,angle-.026)
            weight+=w
    occ=clip(1.-2.44*closed/weight,.32,1.)
    slope=np.sqrt(clip(1.-n[...,1]*n[...,1],0,1))
    return np.stack((occ,slope),axis=-1)
def build_ground(t):
    # A tight road mesh supports proper banking. Road markings are analytic in the shader.
    ss=np.arange(t.start,t.start+201,2)
    s=ss[:,None]
    xs=np.array([-5.16,-4.48,-3.53,0,3.53,4.48,5.16])[None,:]
    v=road(s,xs,-.025*(abs(xs)/5)**2)
    uv=np.stack(np.broadcast_arrays(xs,s),axis=-1)
    t.mesh('asphalt',v,uv=uv)
    for sign in (-1,1):
        # Densely sampled around the shoulder, widening to a ridged silhouette.
        ax=[4.88,5.25,5.85,6.5,7.05,7.6,8.2,8.9,9.6,10.5,11.5,12.6,14,15.6,17.2,19,21,23.4,26.1,29,32,35.6,40,46,53,62,73,86,102,123,148,179,215,260,320,390,470,570,690,850,1060,1280,1550,1910,2340,2900]
        if sign<0:ax=ax[:33] if not 3600<=t.start<=5000 else ax[:39]
        ax=sign*np.array(ax)[None,:]
        ext=np.arange(t.start-16,t.start+217,2)[:,None]
        v=earth(ext,ax)
        n=normals(v)
        vis=exposure(v,n*sign)
        uv=np.stack(np.broadcast_arrays(ax,s),-1)
        t.mesh('earth',v[8:-8],n=n[8:-8],uv=uv,inv=sign<0,uv2=vis[8:-8])
    # Formed steel W-beam. Discontinuous highlights follow the ridges.
    for sign in [-1,1]:
        profile=[(5.52,.455),(5.43,.488),(5.395,.556),(5.464,.609),(5.470,.65),(5.4,.701),(5.4,.765),(5.52,.821),(5.56,.814)]
        xx,yy=np.array(profile).T
        outside=ss[(ss<=10548)|(ss>=11784)]
        if len(outside)>1:
            ribbon(t,'rail',outside,xx*sign,yy,inv=sign<0,us=np.linspace(0,1,len(xx)))
            ribbon(t,'edging',outside,np.array([4.962,5.04,5.08,5.48,5.49,5.64])*sign,[-.06,.054,.073,.073,.046,-.17],inv=sign<0)
        townstreet=ss[(ss>=10548)&(ss<=11784)]
        if len(townstreet)>1:
            ribbon(t,'paving',townstreet,np.array([5.026,5.032,5.08,5.39,5.42,8.27,8.31,8.35])*sign,[-.11,.105,.136,.136,.114,.114,.091,-1.2],inv=sign<0)
        q=np.arange(t.start,t.start+200,4)
        q=q[(q<=10548)|(q>=11784)]
        t.prop('post',road(q,sign*5.556,.386),.102,.89,.153,angle=-sample(q,theta))
        q=q[::4]
        t.prop('catred' if sign==-1 else 'catwhite',road(q,sign*5.36,.67),.074,.093,.051,angle=-sample(q,theta))
        q=np.arange(t.start,t.start+200,8.)
        t.prop('catgold',road(q,sign*.22,.013),.086,.026,.116,angle=-sample(q,theta))
    for a,b in BRIDGES:
        if ss[0]>=b+12 or ss[-1]<=a-12:continue
        sub=np.arange(max(a-12,ss[0]),min(ss[-1],b+12)+2,2)
        ribbon(t,'viaduct',sub,[-5.84,-5.84,-5.3,5.3,5.84,5.84],[.31,-.42,-1.83,-1.83,-.42,.31],inv=True)
        for sign in [-1,1]:
            ribbon(t,'edging',sub,sign*np.array([5.14,5.35,5.68,5.8,5.84]),[-.045,.39,.39,.36,-.33],inv=sign<0)

def build_flora(t):
    start=t.start
    if 6000<=start<7400:return
    def batch(kind,count,near,far):
        q=rng.uniform(start,start+200,count)
        d=rng.uniform(near,far,count)
        sign=where(rng.random(count)>.32,1,-1)
        if kind=='fir':
            d=near+(d-near)*rng.random(count)
            chance=.37+woods(q)*.67-wind(q)*.34-town(q)*.14
            chance*=where(sign>0,1,.045+woods(q)+ravine(q)*.24)
            chance*=where(q<360,.58,1)
            chance*=clip(.75+1.2*noise(q/53,d/30),.13,1)
        elif kind=='forest':
            chance=.6+.39*woods(q)-wind(q)*.4
            sign=1
        elif kind=='cypress':
            chance=.46+.31*town(q)
            chance*=where(sign>0,1,.16+town(q)*.6)
        elif kind=='boulder':
            chance=.73-.52*town(q)
        elif kind=='fern':
            chance=clip(.24+.72*woods(q)+.16*ravine(q)-.27*wind(q),0,1)
        elif kind=='shrub':
            chance=clip(.57+.52*noise(q/21,d/14)+.26*woods(q),0,1)
        else:chance=clip(.91+noise(q/24,d/5)*.46,0,1)
        valid=(bridge(q,8)<.02)&(tunnel(q)<.01)&(rng.random(count)<chance)
        valid&=~((town(q)>.65)&(d<29)&(d>9))
        valid&=~((q>14630)&(d<42)&(d>10))
        q=q[valid];x=(d*sign)[valid]
        if len(q)==0:return
        pos=earth(q,x)
        scale_mask=pos[:,1]>-.8
        q=q[scale_mask];x=x[scale_mask];pos=pos[scale_mask]
        n=len(x)
        if not n:return
        rand=lambda a,b:rng.uniform(a,b,n)
        a=rand(0,2*pi)
        r=rand(.8,1.18)
        curb=(q>10546)&(q<11786)&(abs(x)<10.76)
        pos[curb,1]-=21.
        if kind in ('fir','forest','cypress','grass','broom','shrub','fern'):
            if kind=='fir':
                h=rand(7.9,19.9)*(1+woods(q)*.2)
                w=h*.42*rand(.85,1.4); ids=rng.integers(0,5,n)
                w*=where(ids>=3,1.19,1)
                pos[:,1]-=h*.09+.43
            elif kind=='forest':
                h=rand(9,25)
                w=h*.55*rand(.85,1.29)
                ids=rng.integers(0,2,n)
                pos[:,1]-=h*.23+1.76
            elif kind=='cypress':
                h=rand(3.1,9.3);w=h*rand(1.05,1.5)
                ids=np.zeros(n)
                pos[:,1]-=h*.08+.2
            elif kind=='grass':
                h=rand(.27,.86);w=h*rand(1.32,2.06)
                ids=np.zeros(n)
                pos[:,1]-=h*.12
                r*=1.2
            elif kind=='fern':
                h=rand(.62,1.85);w=h*rand(1.43,2.03)
                ids=np.zeros(n)
                pos[:,1]-=h*.15+.077
            elif kind=='shrub':
                h=rand(.82,2.19);w=h*rand(1.05,2.04)
                ids=np.zeros(n)
                pos[:,1]-=h*.29+.17
            else:
                h=rand(.35,1.12);w=h*rand(1.36,2.72)
                ids=np.zeros(n)
                pos[:,1]-=h*.29+.075
            for k in np.unique(ids):
                mask=ids==k
                t.prop(kind+str(int(k)),pos[mask],w[mask],h[mask],w[mask],angle=a[mask],var=r[mask])
        elif kind=='boulder':
            sz=minimum((abs(x)-4.99)*1.05,rand(.41,5.4)*(1+ravine(q)*.5))
            pos[:,1]-=.34*sz
            t.prop('boulder',pos,sz,sz*rand(.6,1.36),sz*rand(.69,1.22),angle=a,tilt=rand(-.3,.3),roll=rand(-.25,.25),var=r)
    batch('fir',131,8.9,95)
    batch('forest',288,43,386)
    batch('cypress',29,9,42)
    batch('grass',1300,5.63,9.65)
    batch('broom',346,6.18,17.7)
    batch('shrub',196,7.3,29)
    batch('fern',243,5.95,13.6)
    batch('boulder',86,6.7,31)
    batch('boulder',34,10.5,20.5)
    # A separate seed keeps the cliff and forest layout unchanged when grass density changes.
    meadow=np.random.default_rng(start+35793)
    count=2400
    q=meadow.uniform(start,start+200,count)
    sign=where(meadow.random(count)>.23,1,-1)
    x=sign*(5.78+meadow.random(count)**1.6*10.86)
    density=clip(.61+.34*noise(q*.11,x*.36)+.46*noise(q*.023,x*.07)-.34*town(q),0.,1.)
    mask=(bridge(q,8)<.02)&(tunnel(q)<.01)&(meadow.random(count)<density)
    mask&=~((q>10546)&(q<11786))
    x=x[mask];q=q[mask];n=len(x)
    if n:
        pos=earth(q,x)
        h=meadow.uniform(.21,.81,n)*(1.+.48*wind(q))
        w=h*meadow.uniform(1.2,2.33,n)
        pos[:,1]-=h*.118
        t.prop('reed',pos,w,h,w,meadow.uniform(0,pi*2,n))
    # Sea-level reef shelves and chunks of the scanned cliff at the cutting
    q=np.arange(start+14,start+200,38)
    q=q[(bridge(q,23)<.01)&(town(q)<.02)&(wind(q)<.02)&(tunnel(q)<.01)&(woods(q)<.8)]
    if len(q):
        n=len(q)
        w=rng.uniform(.68,1.3,n)
        pos=road(q,10.44,-1.65)
        heights=rng.uniform(.69,1.23,n)
        mask=np.ones(q.shape,dtype=bool)
        for along in [-19,-12,-6,0,6,12,19]:
            mask &= (earth(q+along*w,12.9)[:,1]-pos[:,1]>heights*11)
        if mask.any():
            t.prop('stonewall',pos[mask],w[mask],heights[mask],.93,-sample(q[mask],theta)-pi/2,0,.03)
        pos=road(q,-61-rng.random(n)*32,0)
        pos[:,1]=-.78
        t.prop('reef',pos,1.65*w,3.12*w,2.45*w,rng.uniform(0,pi,n))
def build_sea_stack(tile,q,xx,rx,rz,H,seed,wooded):
    # Stacks are eroded radial lofts. Warp the radius and the tops independently.
    cx,y,cz=road(q,xx,0)
    side=74 if H>60 else 46
    a=np.linspace(0,2*pi,side+1)[None,:]
    v=np.linspace(0,1,32 if H>60 else 19)[:,None]
    dx=sin(a);dz=cos(a)
    x=(dx*rx);z=(dz*rz)
    freq=2.4
    crag=fractal(dx*freq+seed,dz*freq+seed/12,5)
    erosion=fractal(3.5*dx+v*.87+seed,4.2*dz-v*1.58+seed,6)
    shape=(1.-.59*v**.9-.41*v**14)*(1+.24*crag+.12*erosion)
    px=cx+x*shape+v*rx*.27*sin(seed)
    pz=cz+z*shape+v*rz*.32*cos(seed)
    e=fractal(px/rx*1.74+seed,pz/rz*1.7,5)
    py=H*v**1.07*(1+.19*e)+2*erosion-6*(1-v)
    if rx>300:
        py+=H*(v**1.1)*(.174*fractal(px/234,pz/197,6)-.109*abs(fractal(px/110,pz/94,5)))
    pts=vec(px,py,pz)
    norm=normals(pts)
    uv=np.broadcast_to(np.array([330.,q]),(*pts.shape[:-1],2))
    tile.mesh('isle',pts,n=norm,uv=uv)
    if wooded:
        n=int(rx*rz*.012)
        i=rng.integers(round(len(v)*.68),len(v)-3,n)
        j=rng.integers(0,side,n)
        pos=pts[i,j].copy()
        height=rng.uniform(4,12,n)
        pos[:,1]-=height*.25
        tile.prop('forest1',pos,height*.54,height,height*.54,rng.uniform(0,6.28,n))
def build_isles(t):
    giants=[(158,-114,20,27,23),(286,-102,38,61,53),(379,-112,31,37,49),(526,-410,65,73,78),(628,-212,54,72,62),(930,-304,112,151,101),(1438,-530,175,291,215),(2011,-310,84,120,87),(2670,-490,92,154,123),(3540,-350,115,120,160),(5360,-260,53,89,87),(5720,-570,111,150,122),(6140,250,111,229,125),(6490,-260,75,127,50),(7060,-634,164,228,133),(7260,267,106,135,99),(7550,-160,53,84,59),(7920,-515,165,198,158),(8790,-294,47,82,118),(9500,-526,110,137,177),(10270,-671,232,382,131),(11210,-356,123,222,58),(12020,-410,89,93,72),(12600,-226,55,132,77),(13070,162,55,82,88),(13430,-164,76,108,81),(13920,-351,114,155,96),(14350,-185,49,64,57),(14960,-335,70,123,77)]
    for i,(s,x,rx,rz,h) in enumerate(giants):
        if not t.start<=s<t.start+200:continue
        build_sea_stack(t,s,x,rx,rz,h,3*i+5,h>55)
        for j in range(3):
            build_sea_stack(t,s+rng.choice([-1,1])*rng.uniform(.58,1.19)*rz,x+rng.uniform(-1.22,.65)*rx,rx*rng.uniform(.12,.43),rz*rng.uniform(.11,.45),h*rng.uniform(.08,.49),2*i+j+7,False)
    if t.start%400==0:
        s=t.start+100
        build_sea_stack(t,s,-rng.uniform(1490,2370),rng.uniform(410,920),rng.uniform(440,910),rng.uniform(70,315),s*.192,False)
def build_tunnel(t):
    a,b=TUNNEL
    if t.start>=b or t.start+200<=a:return
    s=np.arange(max(t.start,a),min(t.start+200,b)+.5,1)
    angles=np.linspace(0,pi,33)
    xs=np.r_[-5.9,-5.9,-5.9,-6.24,-6.24,-6.18*cos(angles),6.24,6.24,5.9,5.9,5.9]
    ys=np.r_[-.45,.19,.72,.76,2.3,2.72+5.31*sin(angles),2.3,.76,.72,.19,-.45]
    dist=np.r_[0,np.cumsum(np.hypot(np.diff(xs),np.diff(ys)))]
    ribbon(t,'bore',s,xs,ys,inv=True,us=dist)
    for sign in [-1,1]:
        ribbon(t,'tunnel_strip',s,sign*np.array([6.225,6.225]),[1.34,1.68],inv=sign<0)
        q=s[(s%9)==0]
        t.prop('tube',road(q,sign*3.9,6.56),.24,.095,4.5,angle=-sample(q,theta))
def build_signs(t):
    for i,s in enumerate([48,1900,4020,5630,7870,10270,12400,13950]):
        if t.start<=s<t.start+200:
            bearing=-sample(s,theta)
            x=6.08 if i!=2 else 5.94
            t.prop('route%d'%i,road(s,x,2.88),3.14,1.485,1,bearing+.12)
            for off in [-.92,.92]:
                t.prop('signpole',road(s+.12+off*.115,x+off,1.213),.087,3.11,.095,bearing)
    for i,s in enumerate([255,1370,3352,5116,8296,10104,11820,13830,14680]):
        if t.start<=s<t.start+200:
            t.prop('sign%d'%(7 if i==0 else 8 if i==8 else 6),road(s,5.72,2.2),.98,.98,1,-sample(s,theta)+.09)
            t.prop('signpole',road(s+.07,5.72,1.16),.067,2.3,.067)
    for k in range(1,len(headings)):
        s0,a=headings[k-1];s1,b=headings[k]
        if abs(a-b)<17:continue
        side=1 if b<a else -1
        q=s0-55
        if t.start<=q<t.start+200 and not 4510<q<5050:
            t.prop('sign'+str(0 if side==1 else 1),road(q,5.59,2.25),1.31,1.31,1,-sample(q,theta)+.05)
            t.prop('signpole',road(q+.07,5.59,1.14),.061,2.33,.061)
        if abs(a-b)<24:continue
        q=np.arange(s0+52,s1-12,32)
        q=q[(q>=t.start)&(q<t.start+200)]
        if len(q):
            t.prop('sign'+str(4 if side==1 else 5),road(q,side*5.61,1.67),.75,.91,1,-sample(q,theta)+side*.28)
            t.prop('signpole',road(q+.07,side*5.61,.94),.054,1.81,.062)
if __name__=='__main__':
    start=time.time()
    print("Peak curvature",np.max(abs(curv)),"max grade",np.max(abs(grade)))
    for d in range(S0,S1,200):
        t=Tile(d)
        build_ground(t);build_flora(t);build_isles(t);build_signs(t);build_tunnel(t)
        t.write()
        if d%1000==0:print(d,'m',round(time.time()-start,2),'seconds',flush=True)
    print(round(sum(x.stat().st_size for x in out.glob('*.bin'))/2**20,2),'MiB')
