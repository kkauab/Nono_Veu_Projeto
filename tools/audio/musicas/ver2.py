import glob,numpy as np,soundfile as sf
from concurrent.futures import ProcessPoolExecutor
def f(p):
    x,sr=sf.read(p);m=x.mean(1);S=np.abs(np.fft.rfft(m))**2;F=np.fft.rfftfreq(len(m),1/sr);ed=[30,60,120,250,500,1000,2000,4000,16000]
    w=np.concatenate([m[-3000:],m[:3000]]);j=np.abs(np.diff(w));rms=[20*np.log10(np.sqrt((q**2).mean())+1e-9) for q in np.array_split(m,8)]
    return f"{p[3:-4]:20s} oitavas {[round(10*np.log10(S[(F>=a)&(F<b)].sum()/S.sum())) for a,b in zip(ed,ed[1:])]} LR {np.corrcoef(x.T)[0,1]:.2f} emenda {j[2999]/j.max():.2f} rms/8 {[round(r) for r in rms]}"
with ProcessPoolExecutor(3) as e:print(*e.map(f,sorted(glob.glob('v2/*.wav'))),sep='\n')
