"""Instrument graphics, road signs and route plates. Vectors in pixel coordinates."""
from PIL import Image, ImageDraw, ImageFont
import math, os
from pathlib import Path
from functools import lru_cache
base=Path(__file__).resolve().parents[1]/'game'/'assets'
@lru_cache(None)
def font(size,f='med'):
    name='RobotoCondensed-Bold.ttf' if f=='bold' else 'RobotoCondensed-Regular.ttf'
    folder=os.environ.get('SUNSET_FONT_DIR')
    return ImageFont.truetype(str(Path(folder)/name) if folder else name,size)
def pt(a,r,x=512,y=512):
    return x+r*math.sin(math.radians(a)),y-r*math.cos(math.radians(a))
ivory='#fff2d9';orange='#ff6126';amber='#ffab49'
def dial(name,mx,n,unit,label,mini=False):
    face=Image.new('RGB',(1024,1024),'#090f15')
    d=ImageDraw.Draw(face)
    for radius in range(512,2,-1):
        v=int(7+14*math.exp(-((radius-335)/177)**2)+6*math.exp(-radius/145))
        d.ellipse((512-radius,512-radius,512+radius,512+radius),(v,v+3,v+7))
    def ring(r,w,c,start=0,end=360):
        d.arc((512-r,512-r,512+r,512+r),start-90,end-90,c,w)
    def text(p,s,sz,c=ivory,f='med'):d.text(p,str(s),c,font(sz,f),anchor='mm')
    lo,hi=(-132,132) if not mini else (-97,97)
    ring(500,5,'#8c8581')
    ring(486,4,'#423b33')
    ring(473,3,'#d5d1c4',lo,hi)
    if name=='tach':
        ring(468,78,'#b63608',88,132)
        for a in range(66,87,4):ring(467,55,'#f46731',a,a+1.6)
    for i in range(n*5+1):
        angle=lo+(hi-lo)*i/(n*5)
        major=i%5==0
        c=ivory if name!='tach' or angle<87 else '#ffc38e'
        d.line((pt(angle,466),pt(angle,390 if major else 427)),c,13 if major else 5)
        if major:
            t=round(mx*i/(n*5))
            txt=t if not mini else label[i//5]
            text(pt(angle,321 if name=='tach' else 318),txt,89 if name=='tach' else 110 if mini else 73,c)
    if not mini:
        ring(271,2,'#575958',lo,hi)
        text((512,343),unit,44,amber,'thin')
        if name=='tach':
            text((512,735),'V E L A',55,ivory,'bold')
            text((512,799),'S    /    3',35,amber,'med')
            d.polygon([(421,854),(482,854),(469,878),(408,878)],fill=orange)
            d.polygon([(497,854),(551,854),(538,878),(484,878)],fill=amber)
            d.polygon([(566,854),(616,854),(603,878),(553,878)],fill=ivory)
        else:
            d.rounded_rectangle((262,662,762,861),20,fill='#030509',outline='#5e5346',width=4)
            text((512,908),'TOURING',32,ivory,'med')
    else:
        text((512,775),unit,104,ivory)
        d.line(((512,512),pt(57 if name=='fuel' else -8,392)),orange,26)
        d.ellipse((451,451,573,573),'#aa9474')
    face.save(base/'auto'/(name+'.png'))
dial('tach',8,8,'×1000 RPM','')
dial('speed',200,10,'km/h','')
dial('fuel',2,2,'FUEL',['E','½','F'],True)
dial('temp',2,2,'TEMP',['C','','H'],True)
signs=base/'signs'
signs.mkdir(exist_ok=True)
green='#105145'
white='#f2efe0'
black='#141818'
yellow='#ffc32d'
locations=['Saltwater Bend','Pine Ridge','Narrows Pass','Iron Sound','Windward Bluffs','Crescent Bay','Cape Lumen','Beacon Point']
def route(n,name,sub):
    im=Image.new('RGB',(1200,570),green)
    d=ImageDraw.Draw(im)
    d.rounded_rectangle((12,12,1188,558),42,green,white,11)
    d.text((60,60),'C O A S T A L    R O U T E',white,font(44))
    d.rounded_rectangle((958,49,1120,150),26,white)
    d.text((1039,101),'17',green,font(84,'bold'),anchor='mm')
    d.line((60,176,1132,176),white,5)
    d.text((59,293),name,white,font(117),anchor='lm')
    d.text((66,447),sub,white,font(69,'thin'),anchor='lm')
    d.line((1081,421,1081,503),white,20)
    d.polygon([(1081,359),(1025,435),(1137,435)],white)
    im.save(signs/('route%d.png'%n))
for n,name in enumerate(locations):route(n,name,['Scenic Drive   14.8 km','Redwood Overlook','Tunnel   470 m','Suspension Bridge','Pacific Wind Farm','Marina   1.2 km','Lighthouse   2.4 km','End of Route   850 m'][n])
for n in range(9):
    im=Image.new('RGBA',(512,512),(0,0,0,0))
    d=ImageDraw.Draw(im)
    if n<4:
        for z,c in [(0,yellow),(21,black),(34,yellow)]:d.polygon([(256,z),(511-z,256),(256,511-z),(z,256)],c)
        if n in (0,1):
            def coord(x,y):return (x if n==0 else 512-x,y)
            d.line([coord(x,y) for x,y in [(300,383),(300,296),(298,274),(286,253),(203,180)]],black,42,joint='curve')
            d.polygon([coord(x,y) for x,y in [(146,139),(159,268),(269,151)]],black)
        elif n==2:
            d.polygon([(131,297),(155,206),(205,232),(248,192),(293,221),(340,198),(366,297)],black)
            d.pieslice((198,222,296,343),180,360,yellow)
            d.rectangle((198,277,296,300),yellow)
        else:
            d.line((254,121,254,384),black,30)
            d.polygon([(254,128),(126,283),(254,229),(383,283)],black)
    elif n in (4,5):
        d.rounded_rectangle((2,2,510,510),25,yellow,black,9)
        def p(x,y):return (x if n==4 else 512-x,y)
        d.polygon([p(x,y) for x,y in [(76,256),(286,0),(447,0),(235,256),(447,512),(286,512)]],black)
    elif n==6:
        d.ellipse((2,2,510,510),white,'#cd2a18',48)
        d.text((256,260),'80',black,font(232,'bold'),anchor='mm')
    elif n==7:
        d.rounded_rectangle((3,3,509,509),37,white,black,13)
        d.text((256,125),'COAST',black,font(103,'bold'),anchor='mm')
        d.text((256,314),'17',black,font(260,'bold'),anchor='mm')
    else:
        d.rounded_rectangle((3,3,509,509),37,green,white,13)
        d.text((256,188),'END',white,font(157,'bold'),anchor='mm')
        d.text((256,348),'ROUTE 17',white,font(94,'med'),anchor='mm')
    im.save(signs/('sign%d.png'%n))
