"""Motor: toca as gravações do banco num laço circular (a cauda do fim cai no começo)."""
import pickle,numpy as np,soundfile as sf,pyloudnorm as pyln
from pedalboard import Pedalboard,Compressor,HighpassFilter,LowShelfFilter,HighShelfFilter,PeakFilter
SR=44100
import os
LOG=[]
ONLY=set(filter(None,os.environ.get('BUS','').split(',')))
SUS={'psalt','nay','nayb','pedal','glass','vbow','cello','ctrem','bass','viola','vlns','vtrem','violin','tbn','horn','tuba','oboe','clar','bsn','tpt'}
class Tonal(dict):
    def __missing__(s,k):
        z=pickle.load(open(f'/home/user/mus/bank/{k}.pkl','rb'))
        for q in z:
            if k=='tbell':q['f']=q['lab']*2      # sino tubular é inarmônico: vale a nota do rótulo
            if k=='violin' and q['n'].endswith('E5_f'):q['f']*=2**(-29/1200)
            a=q['x'][:int((1.5 if k in SUS else .35)*SR)];q['r']=float(np.sqrt((a**2).mean())+1e-9)
        for d in {q['dyn'] for q in z}:          # iguala o volume entre as notas da mesma camada
            g=[q for q in z if q['dyn']==d];m=np.median([q['r'] for q in g])
            for q in g:q['g']=float(np.clip(m/q['r'],.4,2.5))*.1/m
        s[k]=z;return z
class Perc(dict):
    def __missing__(s,k):s[k]=pickle.load(open(f'/home/user/mus/bank/p_{k}.pkl','rb'));return s[k]
T,P=Tonal(),Perc()
def herm(x,p):
    i=np.clip(p.astype(np.int64),1,len(x)-3);t=(p-i).astype('float32')[:,None]
    a,b,c,d=x[i-1],x[i],x[i+1],x[i+2]
    return ((( -.5*a+1.5*b-1.5*c+.5*d)*t+(a-2.5*b+2*c-.5*d))*t+(-.5*a+.5*c))*t+b
_ext={}
def extend(k,q,need):
    """alonga uma nota sustentada repetindo o miolo com fusão de potência igual"""
    x=q['x']
    if need<len(x)*.8:return x
    e=np.sqrt(np.convolve((x**2).mean(1),np.ones(4410)/4410,'same'));ok=np.where(e>.45*np.median(e[int(.2*len(e)):int(.6*len(e))]))[0]
    b=min(int(ok[-1]-.15*SR),len(x)-1);a=int(min(.9*SR,b*.35));f=int(min(.5*SR,(b-a)*.35))
    if b-a<2000:return x
    w=np.linspace(0,np.pi/2,f)[:,None].astype('float32');out=x[:b].copy()
    while len(out)<need+SR//2:
        seg=x[a:b].copy();out[-f:]=out[-f:]*np.cos(w)+seg[:f]*np.sin(w);out=np.concatenate([out,seg[f:]])
    return out
class Song:
    def __init__(s,sec,seed=9):
        s.L=int(round(sec*SR));s.st={};s.rng=np.random.default_rng(seed);s.last={}
    def bus(s,b):
        if b not in s.st:s.st[b]=np.zeros((s.L,2),'float32')
        return s.st[b]
    def put(s,b,t,y,g=1,pan=0,wid=1):
        m=y.mean(1,keepdims=True);y=m+(y-m)*wid
        a=(pan+1)*np.pi/4;y=y*np.array([np.cos(a),np.sin(a)],'float32')*1.414*g
        i=int(round(t*SR))%s.L;B=s.bus(b);o=0
        while o<len(y):
            n=min(len(y)-o,s.L-i);B[i:i+n]+=y[o:o+n];o+=n;i=0
    def note(s,b,k,t,m,dur,v=.6,pan=0,att=None,rel=None,scoop=0,vib=0,swell=None,jit=.007,tune=0,wid=.8):
        LOG.append((t,m,dur,b,k,v))
        if ONLY and b not in ONLY:return
        f=440*2**((m-69+tune/100)/12);z=T[k];ds=sorted({q['dyn'] for q in z})
        d=ds[min(len(ds)-1,int(v*len(ds)*.999))];c=[q for q in z if q['dyn']==d]
        best=min(abs(np.log2(f/q['f'])) for q in c);c=[q for q in c if abs(np.log2(f/q['f']))<best+.02]
        if len(c)>1:c=[q for q in c if q['n']!=s.last.get(k)] or c
        q=c[s.rng.integers(len(c))];s.last[k]=q['n']
        sus=k in SUS;att=att if att is not None else (.06 if sus else .002);rel=rel if rel is not None else (.35 if sus else .5)
        n=int((dur+rel)*SR);tt=np.arange(n)/SR;cents=np.zeros(n)
        if scoop:cents+=scoop*np.exp(-tt/.06)
        if vib:cents+=vib*np.sin(2*np.pi*5.1*tt+1)*np.clip((tt-.35)/.6,0,1)
        pos=np.concatenate([[0],np.cumsum(f/q['f']*2**(cents/1200))[:-1]])
        x=extend(k,q,int(pos[-1])+8) if sus else q['x']
        ok=pos<len(x)-4;pos=pos[ok];n=len(pos);y=herm(x,pos);e=np.ones(n,'float32')
        a=min(n,max(1,int(att*SR)));e[:a]*=np.sin(np.linspace(0,np.pi/2,a))**2
        r=min(n,int(rel*SR));i0=min(int(dur*SR),n-r)if ok.all() else n-r
        i0=max(0,i0);w=np.zeros(n-i0);w[:r]=np.cos(np.linspace(0,np.pi/2,min(r,len(w))))**2;e[i0:]*=w
        if swell is not None:e*=np.interp(np.arange(n)/max(1,dur*SR),np.linspace(0,1,len(swell)),swell)
        g=q['g']*10**((v-1)*22/20)*(1+s.rng.normal(0,.05))
        s.put(b,t+s.rng.normal(0,jit)*(jit>0),(y*e[:,None]).astype('float32'),g,pan,wid)
    def hit(s,b,k,n,t,v=.6,pan=0,rate=1,cut=None,jit=.005,wid=.7):
        if ONLY and b not in ONLY:return
        ns=[n] if isinstance(n,str) else n;ns=[a for a in ns if a!=s.last.get((k,str(n)))] or ns
        a=ns[s.rng.integers(len(ns))];s.last[(k,str(n))]=a;x=P[k][a]
        pk=np.abs(x).max()+1e-6
        if rate!=1:x=herm(x,np.arange(int((len(x)-4)/rate))*rate)
        if cut:
            c=int(cut*SR);x=x[:c].copy();r=min(len(x),int(.12*SR));x[-r:]*=np.linspace(1,0,r)[:,None]**2
        s.put(b,t+s.rng.normal(0,jit),x.astype('float32')/pk*.5,10**((v-1)*26/20)*(1+s.rng.normal(0,.04)),pan,wid)
def ir(t60=(3.4,2.7,1.1),pre=.022,seed=3):
    """sala de pedra: ruído com queda própria por faixa e primeiras reflexões"""
    r=np.random.default_rng(seed);n=int(4.2*SR);t=np.arange(n)/SR;y=np.zeros((n,2))
    F=np.fft.rfftfreq(n,1/SR);W=np.fft.rfft(r.normal(size=(n,2)),axis=0)
    for (lo,hi),d in zip([(90,400),(400,2500),(2500,9000)],t60):
        g=1/(1+(lo/np.maximum(F,1))**4)/(1+(F/hi)**4);y+=np.fft.irfft(W*g[:,None],n,axis=0)*(10**(-3*t/d))[:,None]
    y*=np.clip(t/.03,0,1)[:,None];y/=np.sqrt((y**2).sum(0))
    for i,d in enumerate([.011,.017,.023,.031,.041,.053]):y[int(d*SR),i%2]+=.16*(.85**i)
    return np.concatenate([np.zeros((int(pre*SR),2)),y])
IR=ir()
def wet(x,h=IR):
    H=np.zeros_like(x,dtype='float64');H[:len(h)]=h[:len(x)]
    return np.fft.irfft(np.fft.rfft(x,axis=0)*np.fft.rfft(H,axis=0),len(x),axis=0).astype('float32')
def loopfx(x,fx):
    """efeito com memória: passa duas voltas e fica com a segunda, para a emenda ser contínua"""
    y=Pedalboard(fx)(np.concatenate([x,x]).T.astype('float32'),SR).T;return y[len(x):]
def mix(s,cfg):
    tot=np.zeros((s.L,2),'float32');rep={}
    for b,x in s.st.items():
        g,snd,fx=cfg[b];x=loopfx(x,fx) if fx else x
        y=(x+wet(x)*snd)*10**(g/20);tot+=y;rep[b]=lufs(y)
    return tot,rep
def lufs(x):return pyln.Meter(SR).integrated_loudness(x.astype('float64'))
def limit(x,ceil):
    from scipy.ndimage import minimum_filter1d,uniform_filter1d
    c=10**(ceil/20);g=np.minimum(1,c/(np.abs(x).max(1)+1e-9));w=int(.006*SR)
    g=minimum_filter1d(g,2*w+1,mode='wrap')
    for k in (w,w):g=uniform_filter1d(g,k,mode='wrap')
    return x*g[:,None].astype('float32')
def master(x,target,ceil=-1.5,thr=-20,ratio=1.8):
    x=x*10**((-18-lufs(x))/20)
    y=loopfx(x,[HighpassFilter(28),Compressor(threshold_db=thr,ratio=ratio,attack_ms=25,release_ms=220)])
    return limit(y*10**((target-lufs(y))/20),ceil)

def save(s,name):
    os.makedirs('stems',exist_ok=True)
    for b,x in s.st.items():np.save(f'stems/{name}_{b}.npy',x)
def bake(name,cfg,only=None):
    """efeitos, sala e volume por faixa; devolve cada faixa pronta para somar"""
    from concurrent.futures import ThreadPoolExecutor
    def one(b):
        g,snd,fx=cfg[b];x=np.load(f'stems/{name}_{b}.npy');x=loopfx(x,fx) if fx else x
        return b,(x+wet(x)*snd)*10**(g/20)
    with ThreadPoolExecutor(4) as p:return dict(p.map(one,only or cfg))

def finish(s,name,cfg,target,ratio=1.5,ceil=-1.5,bal=None):
    """cfg: faixa -> (LUFS desejado, envio de sala, efeitos). Ajusta cada faixa ao alvo e soma."""
    from concurrent.futures import ThreadPoolExecutor
    def one(b):
        l,snd,fx=cfg[b];x=s.st[b];x=loopfx(x,fx) if fx else x;y=x+wet(x)*snd;return y*10**((l-lufs(y))/20)
    with ThreadPoolExecutor(2) as p:y=sum(p.map(one,list(s.st)))
    y=master(y,target,ceil=ceil,ratio=ratio);sf.write(f'/home/user/mus/v2/{name}.wav',y,SR,subtype='PCM_16')
    print(f'{name}: {len(y)/SR:.1f}s {lufs(y):.1f} LUFS pico {20*np.log10(np.abs(y).max()):.1f}',flush=True)
