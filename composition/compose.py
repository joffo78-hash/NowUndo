"""Composition construite uniquement à partir des 5 sons fournis (échantillons ré-accordés / découpés / superposés)."""
import numpy as np, librosa, soundfile as sf
from fractions import Fraction
from scipy.signal import resample_poly, butter, sosfilt, fftconvolve

D='/root/.claude/uploads/e822dac1-4834-5aae-837c-64152672626d/'
SR=44100
rng=np.random.default_rng(7)
def load(n):
    y,_=librosa.load(D+n,sr=SR,mono=False); 
    return y if y.ndim==2 else np.stack([y,y])
drone=load('7c421a1e-A_440_3_eme.wav'); pad=load('257bd851-double_notes.wav')
bellS=load('364673f5-percu_B2.wav');   fa=load('6570782f-percu_2_entre_fa_et_fa_diese.wav')
loop=load('6fe80ca3-rythmique_.wav')

def rs(x,r):                       # changement de hauteur par ré-échantillonnage (r>1 = plus aigu)
    f=Fraction(r).limit_denominator(400)
    return resample_poly(x,f.denominator,f.numerator,axis=-1)
def filt(x,kind,fc):
    sos=butter(4,fc/(SR/2),btype=kind,output='sos'); return sosfilt(sos,x,axis=-1)
def env(x,atk=0.003,dur=None,rel=0.12):
    n=x.shape[-1]; e=np.ones(n)
    a=int(atk*SR); e[:a]=np.linspace(0,1,a)
    if dur is not None:
        d=int(dur*SR)
        if d<n:
            r=int(rel*SR); e[d:]=0; e[d:d+r]=np.linspace(1,0,min(r,n-d))[:n-d]**2
    return x*e

BPM=136; beat=60/BPM; bar=4*beat; NB=64
total=int((NB*bar+9)*SR); mix={k:np.zeros((2,total)) for k in ['dry','wet','drums']}
def put(bus,x,t,g=1.0,pan=0.0):
    i=int(t*SR); 
    if i>=total: return
    x=x[:,:total-i]; th=(pan+1)*np.pi/4
    mix[bus][0,i:i+x.shape[1]]+=x[0]*g*np.cos(th)*1.414
    mix[bus][1,i:i+x.shape[1]]+=x[1]*g*np.sin(th)*1.414

# ---- instruments
bell_cache={}
def bell(semi,dur,g=1,t=0,pan=0,bus='wet',wetsend=0.0):
    k=round(semi,1)
    if k not in bell_cache: bell_cache[k]=rs(bellS,2**(k/12))
    x=env(bell_cache[k][:,:int((dur+0.5)*SR)],dur=dur,rel=0.35)
    put(bus,x,t,g,pan)
def bass(semi,dur,g,t):
    r=2**(semi/12); x=rs(bellS[:,:int(2.5*SR)],r)   # sinus grave + thump issus de la percu
    x=filt(x,'low',300); x=env(x[:,:int((dur+.3)*SR)],dur=dur,rel=0.15); put('dry',x,t,g)
kick_src=rs(bellS[:,:int(0.35*SR)],0.22)
kick=filt(env(kick_src[:,:int(0.45*SR)],atk=0.001,dur=0.3,rel=0.15),'low',220)
kick=kick/np.abs(kick).max()
# hats : on isole chaque coup de la boucle rythmique
y=loop.mean(0)
on=librosa.onset.onset_detect(y=y,sr=SR,units='samples',delta=0.1)
def hit(i,L): 
    s=max(on[i]-int(0.004*SR),0); return filt(loop[:,s:s+int(L*SR)],'high',3500)
hats_c=[env(hit(i,0.07),atk=0.0005,dur=0.05,rel=0.02) for i in (6,9,12,15,21)]
hat_o=env(hit(18,0.35),atk=0.0005,dur=0.2,rel=0.15)
hats_c=[h/np.abs(h).max() for h in hats_c]; hat_o=hat_o/np.abs(hat_o).max()
rim=env(filt(fa[:,int(0.08*SR):int(0.08*SR)+int(0.35*SR)],'high',600),atk=0.0005,dur=0.14,rel=0.1); rim/=np.abs(rim).max()
rim_hi=rs(rim,1.5)

def B(b,beatpos): return (b*4+beatpos)*beat
# ---- harmonie : Am | Bb | F | Gm  (phrygien), 2 mesures chacun
prog=[(-12,[0,3,7]),(-11,[0,4,7]),(-16,[0,4,7]),(-14,[0,3,7])]
bass_root=[-36,-35,-40,-38]
def chord_at(b): return prog[(b//2)%4]
lead_a=[(0,0,1.5),(1.5,1,.5),(2,0,1),(3,-2,1),(4,-4,1.5),(5.5,-2,.5),(6,0,1),(7,3,1)]
lead_b=[(0,3,1.5),(1.5,5,.5),(2,3,1),(3,1,1),(4,0,2),(6,-2,1),(7,-3.4,1)]   # -3.4 = "entre fa et fa dièse"
lead_c=[(0,7,1),(1,5,.5),(1.5,3,.5),(2,5,1),(3,1,1),(4,0,1.5),(5.5,1,.5),(6,3,1),(7,-3.4,1)]
lead_d=[(0,0,.5),(.5,1,.5),(1,0,1),(2,-2,.5),(2.5,0,.5),(3,3,1),(4,5,2),(6,3,1),(7,1,1)]
leads=[lead_a,lead_b,lead_c,lead_d]

# ---- drones & pads (matière brute)
put('wet',env(rs(drone,0.5)*1.0,atk=4,dur=NB*bar*0.5-2,rel=8) if False else rs(drone,0.5)*np.linspace(0,1,rs(drone,0.5).shape[1])**1.5*0.9,0,0.55)
put('wet',rs(drone,0.5)*np.linspace(1,0.2,rs(drone,0.5).shape[1])[None]*0.9,27.3*2-1,0.45)
put('wet',drone*np.hanning(drone.shape[1])[None],B(24,0),0.6)
put('wet',drone*np.hanning(drone.shape[1])[None],B(56,0),0.7)
for b,g in [(0,1.0),(2,.7),(24,1.2),(28,1.0),(56,1.1),(60,.9)]:
    put('wet',pad*np.hanning(pad.shape[1])[None]*3.0,B(b,0),g*0.8)

# ---- boucle par mesure
for b in range(NB):
    sec='intro' if b<8 else 'A' if b<24 else 'break' if b<32 else 'B' if b<56 else 'outro'
    root,tones=chord_at(b); br=bass_root[(b//2)%4]
    # arpège de cloches
    if sec!='outro' or b<60:
        dens=2 if sec=='intro' and b<4 else 4 if sec=='intro' else 8
        steps=np.linspace(0,4,dens,endpoint=False)
        pat=[0,1,2,1,2,1,0,2]
        for j,s in enumerate(steps):
            n=root+tones[pat[j*8//dens]]+(12 if (j%4==2 and sec=='B') else 0)
            v=(0.5 if j%2==0 else 0.33)*(0.8 if sec in('intro','break') else 1)
            bell(n,0.5,v*0.55,B(b,s),pan=(-0.5,0.5)[j%2])
    # basse
    if sec in('A','B','break') or b in(6,7):
        if sec!='break' or b>=28:
            bass(br,beat*1.6,0.9,B(b,0)); 
            if sec=='B': bass(br,beat*.7,.65,B(b,2.5)); bass(br+12 if b%2 else br,beat*.4,.5,B(b,3.5))
            elif sec=='A' and b%2==1: bass(br,beat*.7,.6,B(b,2.5))
    # batterie
    kv=None
    if sec=='A' and b>=12: kv=[0,2.5] if b<16 else [0,1,2,3]
    if sec=='B': kv=[0,1,2,3]
    if sec=='outro' and b<60: kv=[0]
    if b==31: kv=None
    if kv:
        for s in kv: put('drums',kick,B(b,s),0.95 if s in(0,2) else .8)
    if sec in('A','B') or (sec=='break' and b>=28) or b in(6,7):
        sub=16 if sec=='B' and b>=40 else 8
        for j in range(sub):
            s=j*4/sub
            if sec=='B' and s%1==.5 and j%2==1 and sub==8: 
                put('drums',hat_o,B(b,s),0.35,0.3)
            else:
                h=hats_c[(j+b)%len(hats_c)]; v=0.5 if (j%4==0) else 0.3 if sub==8 else (0.35 if j%2==0 else 0.18)
                put('drums',h,B(b,s),v*(0.7 if sec in('break','A') and b<16 else 1),pan=(-.4,.4)[j%2])
    if sec=='B' or (sec=='A' and b>=12):
        for s in (1,3): put('drums',rim,B(b,s),0.8 if sec=='B' else .55,pan=0.1)
        if sec=='B' and b%4==3: put('drums',rim_hi,B(b,3.5),.5,-.2); put('drums',rim_hi,B(b,3.75),.6,.2)
    if b==31:                                    # roulement de tension
        for j in range(16): put('drums',rim_hi if j%2 else rim,B(b,j/4),0.25+0.04*j,pan=(-.3,.3)[j%2])
    # mélodie
    if (sec=='A' and b>=16) or sec=='break' or sec=='B':
        if b%2==0:
            ph=leads[((b-16)//2+(2 if sec=='B' else 0))%4] if sec!='break' else leads[(b//2)%2+(2 if b>=28 else 0)]
            for (s,n,d) in ph:
                bell(n,d*beat*1.1,0.85 if sec!='A' else 0.7,B(b,s),pan=0.1)
                if sec=='B': bell(n+12,d*beat*1.0,0.28,B(b,s)+0.012,pan=-0.3)
# note finale
bell(-12,6,1.0,B(62,0),0.0); bell(-24,8,0.9,B(62,0),0.0); bell(-5,5,.5,B(62,1),0.2)

# ---- reverb (IR synthétique stéréo) + mastering
def ir(T=3.2):
    n=int(T*SR); t=np.arange(n)/SR
    out=[]
    for _ in range(2):
        x=rng.standard_normal(n)*np.exp(-t*2.2); out.append(filt(x,'low',5000))
    o=np.stack(out); o[:,:int(.012*SR)]*=np.linspace(0,1,int(.012*SR)); return o/np.abs(o).sum()*8
IR=ir()
wet=np.stack([fftconvolve(mix['wet'][c],IR[c])[:total] for c in (0,1)])
dr=np.stack([fftconvolve(mix['drums'][c],IR[c]*0.5)[:total] for c in (0,1)])
out=mix['dry']+mix['wet']*0.55+wet*0.45+mix['drums']*0.9+dr*0.12
out=filt(out,'high',28)
fade=int(3*SR); out[:,-fade:]*=np.linspace(1,0,fade)
out=np.tanh(out*1.1)/np.tanh(1.1)
out*=10**(-1.0/20)/np.abs(out).max()
sf.write('composition.wav',out.T,SR,subtype='PCM_16')
print('durée',total/SR,'peak',np.abs(out).max(),'rms',np.sqrt((out**2).mean()))
