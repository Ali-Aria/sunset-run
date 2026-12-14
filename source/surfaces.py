"""Procedural noise, sea normal field and windscreen grime packed as game lookups."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage
out=Path(__file__).resolve().parents[1]/'game'/'assets'/'pbr'
rng=np.random.default_rng(1732)
n=1024
def cloud(k):
    step=n//k
    f=rng.normal(0,1,(k,k))
    x=np.arange(n)/step
    return ndimage.map_coordinates(f,np.stack(np.meshgrid(x,x,indexing='ij')),mode='grid-wrap',order=3)
def pack(name,*ar):
    Image.fromarray(np.round(np.clip(np.stack(ar,-1),0,1)*255).astype('uint8')).save(out/name)
a,b,c=[sum(cloud(2**i)/(1.82**(i-j)) for i in range(j,10)) for j in [3,4,5]]
pack('breakup.png',.5+.17*a,.5+.19*b,.5+.19*c)
# Fourier synthesis of a directional spectrum of ocean ripples
y,x=np.meshgrid(np.fft.fftfreq(n),np.fft.fftfreq(n),indexing='ij')
k=np.sqrt(x*x+y*y+1e-12)
power=(1./k**3.6)*np.exp(-(.015/k)**2)*np.exp(-(k/.27)**2)*((x*.31+y*.95)**2/k**2+.09)
z=np.fft.ifft2(np.fft.fft2(rng.normal(size=(n,n)))*np.sqrt(power)).real
gy,gx=np.gradient(z)
pack('pacific.png',.5+.16*gx/gx.std(),.5+.16*gy/gy.std(),.5+.19*z/z.std())
# Light-scattering particulates on glass. Mostly transparent, no decorative lens dirt over the road.
n=2048
im=Image.new('L',(n,n),0)
d=ImageDraw.Draw(im)
for i in range(8600):
    x,y=rng.integers(0,n,2)
    r=rng.choice([1,1,1,1,2,3,4,6])
    d.ellipse((x-r,y-r,x+r,y+r),int(rng.uniform(20,210)),int(rng.uniform(60,255)))
f=ndimage.gaussian_filter(np.asarray(im).astype(float),1.35)/255
noise=np.clip((cloud(16)+.44*cloud(32)+.23*cloud(64))*.135+.4,0,1)
g=Image.new('L',(n,n),0)
d=ImageDraw.Draw(g)
for x in [n*.31,n*.76]:
    for i in range(400):
        r=round(rng.uniform(.255,.99)*n)
        d.arc([x-r,n*.96-r,x+r,n*.96+r],round(rng.uniform(177,238)),round(rng.uniform(262,345)),int(rng.uniform(1,126)),int(rng.uniform(1,3)))
streak=ndimage.gaussian_filter(np.asarray(g).astype(float),.75)/255
pack('laminate.png',f,noise,streak)
