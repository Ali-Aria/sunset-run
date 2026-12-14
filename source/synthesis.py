"""Original procedural sound sources. Float PCM -> FFmpeg stereo/mono game stems.
No samples, recordings, or music downloaded. Reproducible synthesis at 48 kHz.
"""
from pathlib import Path
import subprocess as sp, math, json, sys
import numpy as np
from scipy import signal as sg
from scipy.io import wavfile
from numpy import sin,cos,exp,pi,sqrt
fs=48000; tau=2*np.pi
base=Path(__file__).resolve().parent
dest=base.parent/'game'/'assets'/'audio'
work=base/'audio_sources'
work.mkdir(exist_ok=True)
rng=np.random.default_rng(17034)
def raw(name,a,filters='anull',music=False):
    src=work/(name+'.wav')
    wavfile.write(str(src),fs,np.asarray(a,dtype=np.float32))
    ext='.ogg' if music else '.wav'
    cmd=['ffmpeg','-hide_banner','-loglevel','error','-y','-i',src,'-filter:a',filters,'-ar','48000','-c:a']
    cmd+=['libvorbis','-q:a','5.5'] if music else ['pcm_s16le']
    sp.run(cmd+[dest/(name+ext)],check=True)
    print(name,'source rms',round(10*np.log10((a*a).mean()),2),'peak',round(20*np.log10(np.max(np.abs(a))),2),flush=True)
def noise(n,lo,hi,strength=1.):
    f=np.fft.rfftfreq(n,1/fs)
    p=(1/np.sqrt(1+(lo/np.maximum(.01,f))**6))/np.sqrt(1+(f/hi)**8)
    c=np.fft.irfft(np.fft.rfft(rng.normal(0,1,n))*p,n=n)
    return c*(strength/max(1e-8,c.std()))
def engine(rpm):
    # A crank with six independent combustion impulses. Amplitude and timing jitter are cyclic.
    sec=4.8
    n=round(fs*sec)
    t=np.arange(n)/fs
    rev=rpm/60.
    unstead=exp(-rpm/2840)
    cycles=t*rev*.5
    wobble=noise(n,.34,2.6,.0041)+noise(n,3.,8.,.0012)
    cycles+=wobble*(.33+2.55*unstead)+.0043*sin(tau*(cycles*2.))
    vec=cycles*6
    h=tau*vec
    ir=np.zeros(n)
    order=np.array([1.10,.81,1.04,.90,1.16,.89])
    ii=np.flatnonzero(np.diff(np.floor(vec))>0)+1
    ii=np.r_[ii[0]-round(fs/3/rev),ii]
    for j,i in enumerate(ii):
        a=order[j%6]*rng.uniform(.73,1.22)
        i+=int(rng.normal(0,2.9+unstead))
        ir[i%n]+=a
        ir[(i+int(fs*.0023))%n]-=a*.30
    d=np.arange(round(fs*.134))/fs
    # Unequal runner lengths and exhaust body resonances
    impulse=sin(tau*d*96.)*exp(-d*61)+.53*sin(tau*d*183.)*exp(-d*86)
    impulse+=.42*sin(tau*d*294.+.7)*exp(-d*105)+.26*cos(tau*d*470.)*exp(-d*128)
    impulse+=.08*sin(tau*d*860.)*exp(-d*241)+.07*rng.normal(size=len(d))*exp(-d*199)
    impulse*=1.-exp(-d*4900.)
    body=np.fft.irfft(np.fft.rfft(ir)*np.fft.rfft(impulse,n=n))
    body*=.11/body.std()
    intake=noise(n,66,551+rpm*.099,.045)+noise(n,638,1350+rpm*.14,.015)
    valve=noise(n,1440,4400,.014)
    pulse=(.41+.59*cos(h+.42)**6)
    linear=cos(h)*.075+.044*sin(2*h+.82)+.029*cos(3*h-1.61)+.011*sin(5*h)
    linear+=.051*sin(h*.5+.09*sin(h*.1666666666667))+.025*sin(h/3.+.18)+.011*sin(h*3.5+.34)
    linear+=.041*sin(h*1.5-.64)+.021*cos(h*2.5-.31)
    air=(intake+valve)*(.63+pulse)
    mixed=(body+linear+air+noise(n,20,82,.031))*(.99+noise(n,1,8,.044))
    mixed+=.05*np.tanh((mixed-0.15)*4.)
    mixed-=mixed.mean()
    mixed=np.tanh(mixed*1.26)*.73
    # Circular crossfade using the phase at an exact whole crank period.
    count=round(fs*.067)
    blend=.5-.5*np.cos(np.linspace(0,np.pi,count))
    mixed[:count]=mixed[:count]*blend+(mixed[-1]+(mixed[-1]-mixed[-2])*np.arange(count)*np.exp(-np.arange(count)*.15))*(1-blend)
    return mixed
def motorbank():
    for rpm in [900,1700,2700,4100,5600]:
        raw('motor_'+str(rpm),engine(rpm),'highpass=f=26,equalizer=f=288:t=q:w=1.0:g=-1.5,lowpass=f=4600,volume=0.91')
    n=fs*8;t=np.arange(n)/fs
    base=(noise(n,30,154,.057)+noise(n,128,665,.038)+noise(n,617,2650,.021))
    base*=1.+noise(n,.33,2.3,.164)
    road=[]
    wind=[]
    slip=[]
    for channel in range(2):
        r=base+noise(n,33,191,.04)+noise(n,110,1786,.03)
        r+=noise(n,2400,6180,.017)
        r*=1.+.053*cos(2*pi*t*12.)+.14*sin(2*pi*t*1.5)
        road.append(r)
        gust=1.+noise(n,.55,2.,.18)
        wind.append((noise(n,107,722,.084)+noise(n,600,1781,.034)+noise(n,1600,5260,.022))*gust)
        friction=noise(n,617,1247,.061)+noise(n,1365,3864,.038)+noise(n,52,282,.058)
        squeal=.055*sin(tau*t*918.+noise(n,1.,42.,2.47))+.030*sin(tau*1328.*t+noise(n,7.,76.,3.4))
        slip.append((friction+squeal)*(.87+.09*noise(n,3,24)))
    raw('tyres',np.stack(road,-1),'highpass=f=35,lowpass=f=6400,volume=0.88')
    raw('wind',np.stack(wind,-1),'highpass=f=65,equalizer=f=2750:t=q:w=1.4:g=-2.0,volume=0.83')
    raw('grip',np.stack(slip,-1),'highpass=f=45,lowpass=f=4100,volume=0.85')
    surf=[]
    for channel in range(2):
        surf.append((noise(n,73,407,.066)+noise(n,500,2110,.042)+noise(n,2500,9000,.022))*(.77+.21*sin(t*pi*.5+.44*channel)+.21*sin(t*pi*.75)))
    raw('coast',np.stack(surf,-1),'highpass=f=55,lowpass=f=5500')
    n=int(fs*1.38);t=np.arange(n)/fs
    a=noise(n,38,183)*exp(-t*7.1)*.5+.29*noise(n,184,1660)*exp(-t*13.)
    a+=.22*sin(tau*t*(112.-t*85.))*exp(-t*9.)
    a+=.21*noise(n,1400,5333)*exp(-t*23.)
    for hz in (218.,331.,600.,952.,1355.):
        a+=.092*sin(tau*t*hz)*exp(-t*rng.uniform(3.,10.))
    a+=.095*noise(n,112,1876)*exp(-t*3.)*(1.-cos(tau*t*14.))
    raw('hit',np.tanh(a)*.72,'highpass=f=34,lowpass=f=5700')
    a=.27*sin(tau*t*(91.-42.*t))*exp(-t*23.)+.22*noise(n,63,499)*exp(-t*31.)+.13*noise(n,600,2468)*exp(-t*39.)
    a+=np.roll(a,int(fs*.086))*.48
    raw('clunk',np.tanh(a)*.86,'highpass=f=32')
    n=fs*3;t=np.arange(n)/fs-1.5
    p=t/np.sqrt(t*t+.048)
    v=1/(1+(t/.24)**2)
    doppler=tau*(131.*t-21*np.sqrt(t*t+.048))
    a=noise(n,71,400,.141)+noise(n,378,2278,.094)+.043*sin(doppler)+.034*sin(doppler*2.2)
    raw('passing',np.stack((a*v,a*v*.47),-1),'highpass=f=39,lowpass=f=4100')
def radio():
    # 'Headlands', original 80 bpm electric-piano/synth arrangement in A.
    bpm=80.
    beat=60./bpm
    bars=64
    N=int(bars*4*beat*fs)
    songs=np.zeros((N,2),dtype='float32')
    chords=[[50,57,61,64,69],[52,59,62,66,71],[49,56,59,64,68],[54,61,64,68,73],
            [47,54,57,61,66],[50,57,61,64,69],[45,52,56,59,64],[52,59,62,66,71]]
    def add(start,vec,pan=.0):
        ix=int(start*beat*fs)%N
        L=len(vec)
        mix=np.stack((vec*sqrt(.5-pan*.47),vec*sqrt(.5+pan*.47)),-1)
        n=min(N-ix,L)
        songs[ix:ix+n]+=mix[:n]
        if n<L:songs[:L-n]+=mix[n:]
    def note(st,key,dur,kind,vol,pan):
        sec=dur*beat;t=np.arange(round(sec*fs))/fs
        f=440.*2.**((key-69.)/12.)
        w=tau*f*t
        env=np.minimum(1.,(sec-t)*12.)
        if kind=='bed':
            tone=sin(w*.998)+sin(w*1.002)+.37*cos(w*2.+.34*sin(tau*t*.41))+.15*sin(w*3.001)
            tone+=.12*sin(w*4.01-.45)
            env*=np.sin(pi*t/sec)**1.38
        elif kind=='low':
            tone=sin(w+.21*sin(w*2.))+.25*sin(w*2)+.148*sin(w*3)
            env*=(1.-exp(-t*21.))*np.minimum(1.,(sec-t)*3.8)
        else:
            tone=sin(w+.95*sin(w*2.004)*exp(-t*6.))+.32*sin(w*2.005+.31)+.12*cos(w*3.017)*exp(-t*5.8)
            env*=(1-exp(-t*125.))*exp(-t*(1.87 if kind=='keys' else 4.85))
        add(st,tone*env*vol,pan)
    def drum(st,typ,gain):
        t=np.arange(int(fs*.74))/fs
        if typ==0:
            a=sin(tau*(46.*t+2.08*(1.-exp(-34.*t))))*exp(-t*10.7)*(1-exp(-t*877.))
        elif typ==1:
            a=.39*sin(tau*t*183.)*exp(-t*19.)+.63*noise(len(t),1040,6930)*exp(-t*18.71)+.21*noise(len(t),170,901)*exp(-t*13.)
        else:a=noise(len(t),5100,14100)*exp(-t*35.)*(1-exp(-t*790.))
        add(st,a*gain,-.34 if typ==2 else .0)
    for bar in range(bars):
        st=bar*4
        chord=chords[(bar//2+(4 if 32<=bar<48 else 0))%len(chords)]
        if bar%2==0:
            for k,note_ in enumerate(chord):note(st-.85+.05*k,note_,10.,'bed',.025,rng.uniform(-.77,.77))
        note(st,chord[0]-12,4.32,'low',.103,0.)
        if 8<=bar<28 or 36<=bar<60:
            for step in [0,2.,2.75] if bar%4==3 else [0,2.]:drum(st+step,0,.208)
            for step in [1,3.]:drum(st+step+.026,1,.055)
            for step in [.5,1.5,2.5,3.5]:drum(st+step,2,.029)
        if 16<=bar<32 or 40<=bar<56:
            for j,k in enumerate([1,3,4,2,1,2,4,3]):
                note(st+j*.5+.018*(j%2),chord[k],1.4,'pluck',.043,-.48 if j%2==0 else .38)
        if bar%2==0:
            melody=[[4,3,2,1],[3,2,1,3],[1,2,4,3],[2,1,2,4]][(bar//2)%4]
            if bar in [6,14,22,30,38,46,54,62]:melody=melody[:2]
            for t,k in zip([.0,1.5,3.,5.25],melody):
                note(st+t,chord[k]+(12 if 32<=bar<48 else 0),4.6,'keys',.098,-.14)
                note(st+t+.748,chord[k]+(12 if 32<=bar<48 else 0),3.1,'keys',.034,.64)
    original=songs.copy()
    for j,delay in enumerate([.109,.207,.323,.517,.729,1.076,1.639,2.121,2.689]):
        songs+=np.roll(original[:,::-1] if j%2==0 else original,int(fs*delay),axis=0)*(.149*.84**j)
    raw('headlands',np.tanh(songs*1.37)*.8,'highpass=f=30,lowpass=f=14500,equalizer=f=346:t=q:w=1.1:g=-1.4,volume=0.90',True)
if __name__=='__main__':
    if 'radio' not in sys.argv:motorbank()
    if 'engine' not in sys.argv:radio()
