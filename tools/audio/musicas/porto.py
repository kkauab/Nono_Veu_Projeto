from eng import *
# Porto dos Esquecidos: 6/8 balançado, Ré hijaz, 44 compassos. O tema tem nove notas; a nona (Ré) nunca vem.
E8=60/44/3;BAR=6*E8;NB=44;s=Song(NB*BAR,9)
at=lambda bar,e=0:(bar-1)*BAR+e*E8
D,Eb,Fs,G,A,Bb,C=62,63,66,67,69,70,72
HARM={**{b:'D' for b in range(1,45)}}
for a in (13,21,29):HARM.update({a:'Gm',a+1:'Gm',a+2:'Eb',a+3:'D'})
for a in (17,25):HARM.update({a:'D',a+1:'Cm',a+2:'Eb',a+3:'D'})
HARM.update({30:'Cm',33:'Eb',34:'Eb',35:'Cm',36:'Cm',37:'Gm',38:'Eb',39:'D',40:'D'})
ARP={'D':[50,57,62,63,62,57],'Gm':[43,50,55,58,62,58],'Eb':[51,58,63,67,63,58],'Cm':[48,55,60,63,67,60]}
PADS={'D':[50,57,62],'Gm':[50,55,58],'Eb':[51,55,58],'Cm':[48,55,60]}
ROOT={'D':38,'Gm':43,'Eb':39,'Cm':36}
# harpa: o balanço do mar; rareia nas pontas do laço
for b in range(1,NB+1):
    h=HARM[b];lv=.42 if b<5 or b>40 else .5
    for i,m in enumerate(ARP[h]):
        if (b<3 or b>42) and i in(1,4):continue
        if b%4==0 and i in(3,5):continue
        if b%8==6 and i==3:m+=12 if m<63 else 0
        s.note('harp','harp',at(b,i)+(.012*i if b%8==1 else 0),m,2.4,lv+(.1 if i==0 else .02 if i==3 else -.05),pan=-.28+.08*i/5,jit=.012)
# chão: contrabaixo e pedal de órgão muito baixos, uma nota por harmonia
b=1
while b<=NB:
    n=1
    while b+n<=NB and HARM[b+n]==HARM[b] and n<4:n+=1
    r=ROOT[HARM[b]];s.note('low','bass',at(b),r,n*BAR-.1,.38,att=.7,rel=1.1,swell=[.7,1,.85],wid=.4)
    s.note('low','bass',at(b),r-12 if r>37 else r,n*BAR-.1,.24,att=.9,rel=1.1,wid=.3)
    s.note('low','pedal',at(b),r,n*BAR-.1,.3,att=1.1,rel=1.3,wid=.6);b+=n
# cordas: entram no compasso 13, abrem no 25, somem no 41
for b in range(13,41):
    h=HARM[b]
    if b>13 and HARM[b-1]==h and (b-1)%4!=0:continue
    n=1
    while b+n<41 and HARM[b+n]==h and (b+n-1)%4!=0:n+=1
    big=25<=b<=32;v=.42 if big else .3
    for j,m in enumerate(PADS[h]):
        s.note('pad','cello' if j==0 else 'viola',at(b),m,n*BAR,v,pan=[.3,-.1,.15][j],att=.9,rel=1.4,swell=[.6,1,.7])
    if big:s.note('pad','vlns',at(b),PADS[h][2]+12,n*BAR,.34,pan=-.35,att=1.2,rel=1.5,swell=[.5,1,.6])
TEMA=[(0,3,A),(3,1,Bb),(4,2,A),(6,2,G),(8,1,Fs),(9,3,G),(12,2,Fs),(14,5,Eb)]            # oito notas: falta o Ré
RESP=[(0,4,74),(4,1,C),(5,1,Bb),(6,3,A),(9,1,Bb),(10,2,G),(12,2,Fs),(14,1,G),(15,7,A)]
FIM=[(0,2,Bb),(2,1,A),(3,3,G),(6,2,A),(8,1,G),(9,3,Fs),(12,1,G),(13,1,Fs),(14,6,Eb)]
def lute(b0,ph,v=.62,o=0,orn=True):
    for i,(e,d,m) in enumerate(ph):
        t=at(b0,e);vv=v+(.08 if e%6==0 else -.04)
        if orn and d>=3 and i%3==0:s.note('lute','lute',t-.075,m+o+1,.09,vv-.25,pan=.18,jit=.003)
        s.note('lute','lute',t,m+o,d*E8+.5,vv,pan=.18,jit=.01,rel=.6)
        if orn and d>=5:   # trêmulo de palheta que se apaga
            n=int((d-2)*E8/.115)
            for k in range(n):s.note('lute','lute',t+2*E8+k*.115,m+o,.3,vv-.18-.22*k/n,pan=.18,jit=.006)
def nay(b0,ph,v=.6,o=0):
    for i,(e,d,m) in enumerate(ph):
        t=at(b0,e);prev=ph[i-1][2] if i else m-2;long=d>=3
        if long and i:s.note('nay','nay',t-.02,m+o+(1 if m in(Fs,A,74) else 2),.10,v-.12,pan=-.12,att=.02,rel=.05,jit=0)
        s.note('nay','nay',t+(.08 if long and i else 0),m+o,d*E8*(.97)-(.08 if long and i else 0),v,pan=-.12,att=.07,rel=.16 if not long else .4,scoop=-55 if long else 25*np.sign(prev-m),swell=[.75,1,.95,.6] if long else [.9,1],jit=.006)
lute(5,TEMA);lute(9,RESP);lute(13,FIM)
nay(17,TEMA,.52);nay(21,RESP,.56)
# auge: nay uma oitava acima do alaúde, com resposta das cordas
lute(25,TEMA,.66);nay(25,TEMA,.58,12);nay(29,FIM,.6,12);lute(29,FIM,.6)
# o tema se desfaz: saltério com arco e taças, com espaço entre as notas
for e,d,m in [(0,6,A),(6,3,Bb),(9,6,G),(18,4,Fs),(22,9,Eb)]:
    s.note('psal','psalt',at(33,e),m+12,d*E8,.42,pan=.35,att=.25,rel=1.2,swell=[.6,1,.6])
lute(37,[(0,3,A),(3,1,Bb),(4,2,A),(9,5,G)],.5);lute(39,[(0,2,Fs),(2,8,Eb)],.44)
for b,m in [(1,74),(4,81),(20,86),(33,79),(36,79),(41,74),(43,81)]:s.note('psal','glass',at(b),m,2*BAR,.3,pan=-.4,att=1.5,rel=2,swell=[.4,1,.4])
# sino longe, dois tambores de mão, prato de dedo
for b in (1,16,32,40):s.note('bell','tbell',at(b),69,7,.2,pan=.5,rel=2)
for b in range(5,41):
    if b in(33,34,35,36):continue
    full=17<=b<=32
    s.hit('drum','frame',['HDrumL_Hit_v2_rr1_Sum','HDrumL_Hit_v2_rr2_Sum'],at(b),.5+.08*full,pan=-.08)
    s.hit('drum','frame',['HDrumL_HitMuted_v2_rr1_Sum','HDrumL_HitMuted_v2_rr2_Sum'],at(b,3),.3+.08*full,pan=.05)
    if full:
        for e,v in((2,.2),(5,.26)):s.hit('drum','frame',['HDrumS_HitMuted_v2_rr1_Sum','HDrumS_HitMuted_v2_rr2_Sum'],at(b,e),v,pan=.3)
        if b%2==0:s.hit('drum','fing','Fing_Cymb',at(b,3),.2,pan=-.5)
save(s,'porto')
