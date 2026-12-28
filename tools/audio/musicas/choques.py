# compassos onde uma nota longa da melodia bate a meio-tom com uma nota longa do acompanhamento
import os;os.environ['BUS']='nada'
import eng,bairros,boss
boss.finish=bairros.finish=lambda *a,**k:None
N='C C# D Eb E F F# G Ab A Bb B'.split()
def run(f):
    eng.LOG.clear();f();L=[x for x in eng.LOG if x[2]>=.7];mel=[x for x in L if x[3] in('mel','cnt','solo','lute','nay','nayb','oboe','bsn','horn','cello','violin','clar','tranh','hino','viola')];ac=[x for x in L if x[3] in('pad','low','brass','trem','harp')]
    r={}
    for t,m,d,b,k,v in mel:
        for T,M,D_,B,K,V in ac:
            ov=min(t+d,T+D_)-max(t,T)
            if ov>.6 and (m-M)%12 in(1,11):r[(round(t,1),k+' '+N[m%12],N[M%12])]=round(ov,1)
    print('##',f.__name__,len(mel),'notas longas;',len(r),'choques:',r)
for n in 'mercado fornos jardim arquivo sinos sal aguas observatorio memorias ilhas'.split():run(getattr(bairros,n))
run(boss.fase1);run(boss.fase2)
