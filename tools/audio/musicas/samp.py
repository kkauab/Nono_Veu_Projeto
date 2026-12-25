"""Banco de instrumentos: carrega gravações CC0, mede a afinação real e toca notas."""
import os,re,glob,pickle,sys
import numpy as np, soundfile as sf
from scipy.signal import resample_poly
from math import gcd
SR=44100
R='/home/user/sgossner/'
VC=R+'vcsl/'; VS=R+'vsco-2-ce/'
AE=VC+'Aerophones/Edge-blown Aerophones/'; ID=VC+'Idiophones/Struck Idiophones/'; ME=VC+'Membranophones/Struck Membranophones/'
TONAL={
 'mbira':(VC+'Idiophones/Plucked Idiophones/Mbira dzaVadzimu Nyamaropa, Zimbabwe, Low B','',5),
 'kalim':(VC+'Idiophones/Plucked Idiophones/Kalimba, Kenya','',4),
 'vibes':(ID+'Vibraphone/Soft Mallets','',7),
 'cpizz':(VS+'Strings/Cello Section/pizzT','',2),
 'vpizz':(VS+'Strings/Viola Section/pizz','',2),
 'oboe':(VS+'Woodwinds/Oboe/Vib','',7),
 'clar':(VS+'Woodwinds/Clarinet/susLong','',7),
 'bsn':(VS+'Woodwinds/Bassoon/vib','',7),
 'tpt':(VS+'Brass/Trumpet/sus','',6),
 'nspic':(VS+'Strings/Violin Section/Spic','',1),
 'tranh':(VC+'Chordophones/Zithers/Dan Tranh/Normal','',4), # nome: (pasta, filtro, segundos máximos)
 'lute':(VC+'Chordophones/Composite Chordophones/Strumstick/Finger','',5),
 'harp':(VC+'Chordophones/Composite Chordophones/Folk Harp','',6),
 'psalt':(VC+'Chordophones/Zithers/Psaltery, Bowed and Plucked/LongBow','',9),
 'nay':(AE+'Baroque Tenor Recorder/SusVib','',9),
 'nayb':(AE+'Baroque Bass Recorder/SusVib','',9),
 'pedal':(AE+'Pipe Organ/Quiet Pedal','',9),
 'glass':(VC+'Idiophones/Friction Idiophones/Wine Glasses/Sustains/Slow','',12),
 'vbow':(ID+'Vibraphone/Bowed','',10),
 'tbell':(ID+'Tubular Bells 1','',9),
 'chime':(ID+'Hand Chimes','',7),
 'cello':(VS+'Strings/Cello Section/susvib','',9),
 'cspic':(VS+'Strings/Cello Section/spic','',2),
 'ctrem':(VS+'Strings/Cello Section/trem','',9),
 'bass':(VS+'Strings/Solo Contrabass/SusVib','',9),
 'bspic':(VS+'Strings/Solo Contrabass/Spic','',2),
 'viola':(VS+'Strings/Viola Section/susvib','',9),
 'vspic':(VS+'Strings/Viola Section/spic','',2),
 'vlns':(VS+'Strings/Violin Section/susVib','',9),
 'vtrem':(VS+'Strings/Violin Section/Trem','',9),
 'violin':(VS+'Strings/Solo Violin/Arco Vib','',9),
 'tbn':(VS+'Brass/Tenor Trombone/sus','',7),
 'tbnst':(VS+'Brass/Tenor Trombone/stac','',2),
 'horn':(VS+'Brass/F Horn/sus','',7),
 'tuba':(VS+'Brass/Tuba/sus','',7)}
PERC={'dar':ME+'Darbuka','frame':ME+'Frame Drum','bd':ME+'Bass Drum 2','timp':ME+'Timpani 1/Hit','timpr':ME+'Timpani 1/Roll',
 'giant':VS+'VSCO 1 Percussion/drums/other/ethnic/giant/mallet','gianth':VS+'VSCO 1 Percussion/drums/other/ethnic/giant/hand',
 'gong':ID+'Gong 1','anvil':ID+'Anvil','brake':ID+'Brake Drum','shaker':ID+'Shaker, Small','tamb':ID+'Tambourine 1',
 'cym':ID+'Suspended Cymbal 1','fing':ID+'Finger Cymbals','didg':VC+'Aerophones/Lip Aerophones/Didgeridoo','nepal':ID+'Hand Bells, Nepalese','ocean':VC+'Membranophones/Other Membranophones/Ocean Drum'}
N={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}
def load(p,mx):
    x,sr=sf.read(p,dtype='float32',always_2d=True,frames=int(48000*2*(mx+2)))
    if x.shape[1]>2:x=x[:,:2]
    if sr!=SR:
        g=gcd(sr,SR);x=resample_poly(x,SR//g,sr//g,axis=0).astype('float32')
    if x.shape[1]==1:x=np.repeat(x,2,1)
    e=np.abs(x).max(1);pk=e.max()+1e-9
    on=int(np.argmax(e>pk*.03));on=max(0,on-int(.004*SR))
    return x[on:on+int(mx*SR)].copy()
def f0(x,cands):
    """escolhe a oitava e o ajuste fino pela soma harmônica"""
    m=x.mean(1);a=int(.12*SR);seg=m[a:a+int(1.5*SR)]
    if len(seg)<4096:seg=m[:int(1.5*SR)]
    n=1<<18;S=np.abs(np.fft.rfft(seg*np.hanning(len(seg)),n));df=SR/n
    S=np.sqrt(S/S.max())
    best=(-1,0)
    for c in cands:
        for d in np.arange(-70,71,2):
            f=c*2**(d/1200);sc=0
            for h in range(1,9):
                i=int(h*f/df)
                if i<len(S)-3:sc+=S[i-2:i+3].max()*(0.86**(h-1))
            # penaliza subarmônicos: energia ausente nos ímpares
            odd=np.mean([S[int(h*f/df)-2:int(h*f/df)+3].max() for h in (1,3)])
            sc*=(.35+odd)
            if sc>best[0]:best=(sc,f)
    return best[1]
def tonal(a):
    k,(d,flt,mx)=a;out=[]
    for p in sorted(glob.glob(glob.escape(d)+'/*.wav')):
        b=os.path.basename(p)[:-4]
        m=re.search(r'(?:^|_)([A-G]#?)(-?\d)(?=_|$)',b)
        if not m:print('sem nota',b);continue
        x=load(p,mx)
        if len(x)<2000:continue
        semi=N[m[1][0]]+(m[1][1:]=='#');o=int(m[2])
        c=[440*2**((semi+12*(o+1+j)-69)/12) for j in (0,1)]
        v=re.search(r'_(?:vl|v)(\d)',b);dyn=int(v[1]) if v else {'ppp':1,'pp':1,'p':1,'mp':2,'mf':2,'f':3,'ff':4,'fff':5}.get(next((t for t in b.split('_') if t in('pp','p','mp','mf','f','ff','fff')),'mf'))
        out.append(dict(f=f0(x,c),lab=c[0],dyn=dyn,x=x,n=b))
    return k,out
if __name__=='__main__':
    from multiprocessing import Pool
    with Pool(4) as P:T=dict(P.map(tonal,TONAL.items(),chunksize=1))
    for k,z in T.items():
        # oitava: voto da maioria por instrumento
        r=np.array([round(np.log2(q['f']/q['lab'])) for q in z]);maj=int(np.round(np.median(r)))
        cents=[]
        for q in z:
            ref=q['lab']*2**maj;q['oct']=round(np.log2(q['f']/ref))
            q['f']*=2.0**(-q['oct']);cents.append(1200*np.log2(q['f']/ref))
        print(f"{k:7s} n={len(z):3d} oitava+{maj} divergentes={sum(q['oct']!=0 for q in z)} cents {min(cents):.0f}..{max(cents):.0f} med {np.median(cents):.0f}  dur {np.median([len(q['x'])/SR for q in z]):.1f}s faixa {min(q['f'] for q in z):.0f}-{max(q['f'] for q in z):.0f}Hz dyn {sorted(set(q['dyn'] for q in z))}")
    os.makedirs('bank',exist_ok=True)
    for k,z in T.items():pickle.dump(z,open(f'bank/{k}.pkl','wb'),4)
    for k,d in PERC.items():
        pickle.dump({os.path.basename(p)[:-4]:load(p,9) for p in sorted(glob.glob(glob.escape(d)+'/*.wav'))},open(f'bank/p_{k}.pkl','wb'),4)
