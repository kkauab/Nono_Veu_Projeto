"""Músicas ambientes dos bairros. Todas citam o tema de nove notas (lá si♭ lá sol fá# sol fá# mi♭ ... ré), sempre sem a nona."""
from eng import *
from boss import mel,HP,HS,LS,PF,DL,DH,DG,FR,HA
CH={'D':[38,50,57,62],'Dm':[38,50,57,65],'Eb':[39,51,58,67],'Cm':[36,48,55,63],'Gm':[43,50,58,67],'Bb':[34,50,58,65],'F':[41,53,57,60],'A':[33,49,57,64],'Am':[33,48,57,64],'C':[36,52,55,60],'G':[43,50,59,67],'Bbm7':[34,53,61,68],'E':[40,52,59,64],'Em':[40,52,59,67],'Bm':[35,50,59,66],'Fsm':[42,54,57,61]}
class Amb(Song):
    """compasso de n colcheias; H é a harmonia por compasso"""
    def __init__(s,bpm8,n,H,seed):s.E=60/bpm8;s.n=n;s.B=n*s.E;s.H=H;super().__init__(len(H)*s.B,seed)
    def at(s,b,e=0):return (b-1)*s.B+e*s.E
    def chao(s,v=.35,k='bass',grave=True,bars=None):
        b=1
        while b<=len(s.H):
            n=1
            while b+n<=len(s.H) and s.H[b+n-1]==s.H[b-1] and n<4:n+=1
            if bars is None or b in bars:
                r=CH[s.H[b-1]][0];s.note('low',k,s.at(b),r,n*s.B-.1,v,att=.8,rel=1.2,wid=.4)
                if grave and r-12>=26:s.note('low','bass',s.at(b),r-12,n*s.B-.1,v-.1,att=.9,rel=1.2,wid=.3)
            b+=n
    def cordas(s,bars,v=.32,ks=('cello','viola','viola'),oit=0,bus='pad'):
        for b in bars:
            for j,m in enumerate(CH[s.H[b-1]][1:]):s.note(bus,ks[j],s.at(b),m+oit,s.B,v,pan=[.35,-.1,-.35][j],att=min(1.4,s.B*.4),rel=1.3,swell=[.6,1,.75])
    def arp(s,k,bars,ord,v=.4,oit=12,pan=-.25,dur=2.5,passo=1,skip=0,bus=None):
        for b in bars:
            c=CH[s.H[b-1]][1:];c=c+[m+12 for m in c]
            for i,j in enumerate(ord):
                if j is None or s.rng.random()<skip:continue
                s.note(bus or k,k,s.at(b,i*passo),c[j]+oit,dur,v+(.08 if i==0 else s.rng.uniform(-.06,.03)),pan=pan+.07*j,jit=.012)
    def canta(s,k,b,ph,tr=0,v=.5,pan=0,bus=None,**kw):mel(s,bus or k,k,s.at(b),s.E,ph,tr,v,pan,**kw)
    def dedilha(s,k,b,ph,tr=0,v=.55,pan=.15,orn=.5,bus=None):
        for e,d,m in ph:
            t=s.at(b,e)
            if d>=3 and s.rng.random()<orn:s.note(bus or k,k,t-.075,m+tr+1,.09,v-.22,pan=pan,jit=.003)
            s.note(bus or k,k,t,m+tr,d*s.E+.6,v+(.06 if e%s.n==0 else -.03),pan=pan,jit=.01,rel=.6)
R=range
def mercado():   # Cinzas: a festa que houve aqui, lembrada devagar. 4/4
    H=['D','D','Eb','D','Gm','Gm','Cm','D']*4;s=Amb(168,8,H,21);s.chao(.4)
    for b in R(1,33):
        far=b<5 or b>28;d=0 if not far else -.14
        for e,k,v in((0,DL,.55),(3,DH,.4),(4,DL,.48),(6,DH,.42),(1,DG,.2),(2,DG,.24),(5,DG,.2),(7,DG,.26)):s.hit('dar','dar',k,s.at(b,e),v+d,pan=-.25,cut=.6)
        for e in(1,3,5,7):s.hit('dar','shaker',['Mid_ShakerDouble_Down_rr1','Mid_ShakerDouble_Up_rr1'],s.at(b,e),.16,pan=.45)
        if b%2==0:s.hit('dar','fing','Fing_Cymb',s.at(b,4),.16,pan=-.5)
        if b%4==0:s.hit('dar','tamb',['Tamb1_Shake_rr1_Mid','Tamb1_Shake_rr2_Mid'],s.at(b,6),.2,pan=.4)
    s.arp('vpizz',R(5,29),[0,None,1,2,None,1,2,None],.42,0,.35,.6)
    V=[(0,3,69),(3,1,70),(4,2,69),(6,2,67),(8,1,66),(9,2,67),(11,1,66),(12,4,63),(16,2,67),(18,2,70),(20,2,69),(22,2,67),(24,1,66),(25,1,67),(26,6,69)]
    W=[(0,2,70),(2,1,72),(3,1,74),(4,3,74),(7,1,72),(8,2,70),(10,1,69),(11,1,70),(12,4,67),(16,3,72),(19,1,70),(20,2,69),(22,2,67),(24,2,66),(26,1,67),(27,5,66)]
    s.dedilha('lute',5,V);s.dedilha('lute',9,W);s.canta('oboe',13,V,0,.4,-.2,att=.05,scoop=-40);s.dedilha('lute',17,V,0,.6);s.canta('oboe',21,W,0,.45,-.2,scoop=-40);s.dedilha('lute',21,W,-12,.5);s.dedilha('lute',25,V[:8],0,.45)
    s.cordas(R(13,29),.28)
    finish(s,'mercado_das_cinzas',{'low':(-28,.1,[]),'dar':(-25,.35,[HS(6000,-4)]),'vpizz':(-31,.4,[HP(120)]),'lute':(-23,.35,[HP(110),HS(6000,-4)]),'oboe':(-25,.6,[HS(5000,-4)]),'pad':(-29,.6,[HP(110)])},-20)
def fornos():    # Fornos e Cais do Cobre: bigorna em 5, bronze grave
    H=['D','D','D','Eb','D','D','Cm','Eb']*3;s=Amb(150,10,H,22);s.chao(.5)
    for b in R(1,25):
        for e,v in((0,.6),(3,.4),(6,.5),(8,.3)):s.hit('drum','giant',['EthnicLargeMallet_hit_mf_1','EthnicLargeMallet_hit_f_1'],s.at(b,e),v)
        for e in(2,5,7,9):s.hit('drum','frame',['HDrumL_HitMuted_v2_rr1_Sum','HDrumL_HitMuted_v2_rr2_Sum'],s.at(b,e),.26,pan=-.3)
        s.hit('metal','anvil',['Anvil_Hit1_v1_rr1_Mid','Anvil_Hit1_v2_rr1_Mid'],s.at(b,3),.4,pan=.45,rate=.8,cut=1.5)
        if b%2:s.hit('metal','anvil',['Anvil_Hit2_v1_rr1_Mid','Anvil_Hit3_v1_rr1_Mid'],s.at(b,8),.28,pan=.35,rate=.9,cut=1.2)
        if b%4==0:s.hit('metal','brake',['BrakeDrum2_Susp_v1_rr1_Mid','BrakeDrum2_Susp_v2_rr1_Mid'],s.at(b,6),.35,pan=-.5,rate=.7)
        r=CH[H[b-1]][1]
        for e in(0,3,6):s.note('ost','cpizz',s.at(b,e),r,.8,.5,pan=.2)
        if b%8 in(1,5):s.hit('didg','didg',['Didgeridoo1_Sus2_Main','Didgeridoo1_Sus3_Main'],s.at(b),.5,pan=-.2)
    T=[(0,6,69),(6,4,70),(10,5,69),(15,5,67),(20,3,66),(23,4,67),(27,3,66),(30,9,63)]
    s.canta('bsn',5,T,-12,.5,.1);s.canta('horn',13,T,-12,.45,-.3);s.canta('bsn',13,T,-24+12,.4,.1);s.canta('horn',17,[(0,10,67),(10,10,66),(20,10,63),(30,9,67)],-12,.42,-.3);s.canta('cello',21,T[:4]+[(20,18,63)],-12,.4,.2)
    s.cordas(R(9,21),.3,('cello','cello','viola'))
    finish(s,'fornos_do_bronze',{'low':(-26,.1,[]),'drum':(-23,.3,[]),'metal':(-30,.8,[HS(4000,-7)]),'ost':(-28,.35,[]),'didg':(-30,.4,[]),'bsn':(-24,.5,[]),'horn':(-25,.6,[]),'cello':(-26,.5,[]),'pad':(-29,.6,[HP(100)])},-20)
def jardim():    # Jardim Inundado e Claustro: 3/4 terno, harpa e flauta
    H=['Gm','Gm','Eb','Bb','Cm','Gm','A','D','Gm','Bb','Eb','Bb','Cm','Eb','D','D']*2;s=Amb(132,6,H,23);s.chao(.3,grave=False)
    s.arp('harp',R(1,33),[0,2,3,4,3,2],.42,0,-.35);s.arp('kalim',[b for b in R(3,33) if b%4 in(3,0)],[None,None,5,None,4,None],.35,12,.4,3)
    A=[(0,4,74),(4,2,72),(6,4,70),(10,2,69),(12,5,67),(17,1,69),(18,6,70),(24,4,75),(28,2,74),(30,5,70),(35,1,69),(36,4,73),(40,2,70),(42,5,69)]
    B=[(0,3,69+1),(3,1,72),(4,2,74),(6,6,77),(12,4,79),(16,2,77),(18,5,74),(24,4,75),(28,2,74),(30,4,70),(34,2,67),(36,3,69),(39,2,67),(41,1,66),(42,6,69)]
    s.canta('nay',1,A,0,.5,-.1,att=.07,scoop=-40);s.canta('nay',9,B,0,.55,-.1,att=.07,scoop=-40);s.canta('clar',17,A,-12,.4,.25);s.canta('nay',25,B[:9],0,.45,-.1,scoop=-40)
    s.cordas(R(9,31),.28);s.canta('viola',17,[(0,12,70),(12,12,67),(24,12,63),(36,6,64),(42,6,66)],0,.35,-.3,bus='pad')
    for b in(1,9,17,25):s.note('chime','chime',s.at(b),79,5,.3,pan=.4)
    finish(s,'jardim_inundado',{'low':(-31,.15,[]),'harp':(-25,.45,[]),'kalim':(-33,.7,[]),'nay':(-23.5,.6,[HS(6000,-3)]),'clar':(-25,.5,[]),'pad':(-27,.6,[HP(110)]),'chime':(-34,.8,[])},-21)
def arquivo():   # Escribas e Arquivo: nomes escritos e raspados; frases que perdem notas
    H=['Dm','Dm','Bb','A','Dm','Gm','Eb','A']*3;s=Amb(126,8,H,24);s.chao(.3)
    s.arp('vpizz',R(1,25),[0,None,2,None,1,None,2,None],.35,0,.3,.7,skip=.12)
    P1=[(0,3,69),(3,1,70),(4,4,69),(8,2,67),(10,2,65),(12,4,67),(16,2,65),(18,6,62),(24,3,64),(27,1,65),(28,4,61)]
    s.dedilha('tranh',1,P1,0,.5,-.2,.3);s.dedilha('tranh',5,[(0,3,74),(3,1,72),(4,4,70),(8,3,70),(11,1,69),(12,4,67),(16,3,67),(19,1,65),(20,4,63),(24,8,61)],0,.5,-.2,.3)
    for vez,falta in((9,(3,7)),(17,(1,4,5,8))):s.dedilha('tranh',vez,[n for i,n in enumerate(P1) if i not in falta],0,.48-.05*(vez>9),-.2,.3)
    s.canta('cello',9,[(0,16,62),(16,8,65),(24,8,64),(32,16,69-12+5),(48,8,67),(56,8,64)],-12,.42,.2,att=.3);s.canta('violin',13,[(0,6,74),(6,2,72),(8,6,70),(14,2,69),(16,8,67),(24,8,69)],0,.38,-.25,att=.15,vib=8)
    s.cordas(R(9,25),.26)
    for b,m in((1,81),(4,85),(8,81),(12,74),(16,85),(20,81),(23,79)):s.note('glass','glass',s.at(b),m,s.B*1.5,.35,pan=.45,att=1.2,rel=1.8)
    for b in(8,16,24):s.note('bell','tbell',s.at(b,4),69,6,.3,pan=-.4)
    finish(s,'arquivo_dos_nomes',{'low':(-30,.15,[]),'vpizz':(-30,.5,[HP(120)]),'tranh':(-23.5,.45,[HP(100),HS(6000,-3)]),'cello':(-25,.55,[]),'violin':(-27,.7,[HS(5000,-3)]),'pad':(-30,.7,[HP(110)]),'glass':(-34,.9,[HS(5000,-5)]),'bell':(-36,1,[HS(3000,-6)])},-21)
def sinos():     # Três Sinos, Peregrinos e Santuário: hino lento
    H=['D','Bb','Gm','D','Eb','Cm','Gm','A']*2+['D','D'];s=Amb(100,8,H,25);s.chao(.4,'pedal')
    for b in R(1,19):
        for e,m in((0,62),(3,69),(5,74)) if b%2 else((0,62),(4,69)):
            s.note('bell','tbell',s.at(b,e),m if m!=69 or H[b-1] in('D','A') else {'Bb':70,'Gm':67,'Eb':70,'Cm':67}[H[b-1]],6,.3+.12*(e==0),pan={62:-.5,69:.1,74:.5}.get(m,0))
    s.cordas(R(1,19),.36);s.cordas(R(9,17),.3,('viola','vlns','vlns'),12)
    HY=[(0,4,69),(4,4,70),(8,6,70),(14,2,69),(16,4,67),(20,4,70),(24,8,69),(32,4,67),(36,4,70),(40,6,67),(46,2,65),(48,4,67),(52,4,70),(56,8,69)]
    s.canta('nayb',1,HY,0,.45,-.1,att=.12);s.canta('vlns',9,HY,0,.5,-.3,att=.2,bus='hino');s.canta('cello',9,HY,-12,.5,.3,att=.2,bus='hino')
    for b in(1,9,17):s.hit('gong','gong','gong_p',s.at(b),.4)
    finish(s,'tres_sinos',{'low':(-27,.3,[]),'bell':(-28,.8,[HS(3500,-5)]),'pad':(-25,.7,[HP(100)]),'nayb':(-26,.7,[]),'hino':(-24,.6,[HP(100)]),'gong':(-36,.6,[])},-20.5)
def sal():       # Estrada do Sal e Farol: planície branca, uma voz só
    H=['D']*4+['Eb','D','Cm','D']+['D']*2+['Gm','Eb','D','D'];s=Amb(84,8,H,26);s.chao(.42)
    s.canta('nay',1,[(2,5,69),(7,1,70),(8,6,69),(14,2,67),(16,3,66),(19,2,67),(21,3,66),(24,7,63)],0,.55,-.05,att=.09,scoop=-55,vib=6)
    s.canta('nay',5,[(1,5,70),(6,2,69),(8,3,74),(11,1,75),(12,5,74),(18,4,72),(22,2,67),(24,7,69)],0,.6,-.05,att=.09,scoop=-55,vib=6)
    s.canta('nayb',9,[(2,6,62),(9,2,63),(11,5,62)],0,.5,.2,scoop=-40);s.canta('nay',11,[(0,5,74),(5,1,72),(6,2,70),(8,6,67),(14,2,66),(16,7,69)],0,.5,-.05,att=.09,scoop=-55,vib=6)
    s.cordas(R(5,15),.26,('cello','viola','vlns'));s.arp('harp',[4,8,10,13,14],[0,1,2,3,None,None,None,None],.4,0,-.4,4)
    for b in R(2,15,2):s.hit('drum','frame',['HDrumL_Hand_rr1_Sum'],s.at(b),.35);s.hit('drum','frame',['HDrumL_Hit_v2_rr1_Sum'],s.at(b,3),.25)
    for b,m in((1,81),(6,74),(9,81),(13,86)):s.note('glass','glass',s.at(b),m,s.B*1.4,.3,pan=.5,att=1.5,rel=2)
    finish(s,'estrada_do_sal',{'low':(-28,.2,[]),'nay':(-22,.7,[HS(6000,-3)]),'nayb':(-25,.7,[]),'pad':(-27,.7,[HP(100)]),'harp':(-31,.6,[]),'drum':(-32,.7,[]),'glass':(-35,.9,[HS(5000,-5)])},-21)
def aguas():     # Aqueduto, Reservatório, Cisterna e Comportas: gotas em 7
    H=['Dm','Dm','F','C','Bb','Bb','Gm','A']*3;s=Amb(140,7,H,27);s.chao(.3,'pedal')
    s.arp('mbira',R(1,25),[0,2,4,1,3,2,1],.42,0,-.3,3,skip=.15);s.arp('vibes',R(5,25),[None,None,5,None,None,3,None],.4,0,.4,4)
    s.arp('chime',[b for b in R(1,25) if b%3==0],[4,None,None,None,None,None,None],.35,12,.15,5)
    s.canta('clar',9,[(0,5,69),(5,2,70),(7,5,69),(12,2,67),(14,3,65),(17,4,67),(21,6,64),(28,5,65),(33,2,67),(35,6,70),(42,4,69),(46,3,67),(49,7,64)],0,.42,.1,att=.1)
    s.cordas(R(9,25),.26);s.canta('nayb',17,[(0,7,74),(7,7,72),(14,6,69),(21,7,67),(28,6,65),(35,7,62),(42,7,62),(49,6,61)],0,.4,-.2,att=.2)
    finish(s,'aguas_do_aqueduto',{'low':(-29,.3,[]),'mbira':(-24.5,.6,[HP(110)]),'vibes':(-28,.7,[]),'chime':(-32,.9,[]),'clar':(-25,.65,[]),'nayb':(-26,.7,[]),'pad':(-29,.7,[HP(110)])},-21)
def observatorio(): # Estrelas Mortas: sete vozes, uma por planeta, em ciclos diferentes
    H=['D','D','E','E','Bm','Bm','Bbm7','Eb']*2;s=Amb(96,8,H,28);s.chao(.32)
    s.cordas(R(1,17),.3,('viola','viola','vlns'),12)
    for k,m,per,des,p in(('chime',74,5,0,-.6),('vibes',81,7,2,.5),('chime',86,11,4,.2),('vibes',69,9,1,-.3),('glass',88,29,6,.6),('harp',62,13,3,-.4),('harp',76,17,8,.35)):
        e=des
        while e<128:
            c=CH[H[int(e//8)]][1:];alvo=min((x+12*o for x in c for o in(-1,0,1,2,3)),key=lambda x:abs(x-m))
            s.note('astro',k,s.at(1,e),alvo,4 if k!='glass' else 8,.38,pan=p,jit=.01,**({'att':1.2,'rel':2} if k=='glass' else {}));e+=per
    s.canta('violin',5,[(0,10,78),(10,6,76),(16,8,73),(24,8,75)],0,.36,-.2,att=.5,vib=7);s.canta('violin',9,[(0,6,81),(6,2,82),(8,8,81),(16,4,79+1),(20,4,78-2),(24,8,76)],0,.4,-.2,att=.4,vib=7);s.canta('cello',11,[(0,16,64),(16,16,66),(32,8,65),(40,8,67)],-12,.4,.25,att=.4)
    finish(s,'observatorio',{'low':(-29,.2,[]),'pad':(-25.5,.8,[HP(140),HS(5000,-3)]),'astro':(-25,.8,[]),'violin':(-26.5,.8,[HS(5000,-3)]),'cello':(-26,.6,[])},-21.5)
def catacumbas(): # Catacumbas, Eco e Santuário Soterrado: o tema volta como eco, cada vez mais longe
    H=['D']*3+['Eb']+['D']*2+['Cm','Eb']+['D']*4;s=Amb(72,8,H,29);s.chao(.45)
    fr=[(0,3,69),(3,1,70),(4,4,69),(9,2,67),(11,1,66),(12,5,67)];fr2=[(0,3,66),(3,2,67),(5,2,66),(7,8,63)]
    for b,ph,k in((1,fr,'cello'),(5,fr2,'cello'),(8,fr,'bsn')):
        for i,(g,p) in enumerate(((.55,.1),(.38,-.6),(.24,.65),(.12,-.8))):
            for e,d,m in ph:s.note('eco%d'%min(i,1),k,s.at(b,e+3*i),m-12,d*s.E,g,pan=p,att=.15,rel=.5,swell=[.7,1,.6],scoop=-20)
    for b in(1,4,7,10):
        for m,k in((50,'ctrem'),(51,'ctrem'),(57,'viola')):s.note('pad',k,s.at(b),m,s.B*2.6,.25,pan=(m%5-2)/3,att=2.5,rel=3,swell=[.3,1,.4])
    for b,n,v in((2,'gong_scrape_mf',.35),(6,'gong_p',.45),(11,'gong_2_mp',.35)):s.hit('fx','gong',n,s.at(b,4),v,pan=-.4,rate=.7)
    for b,n in((3,'susCymb1_bow_7'),(9,'susCymb1_bow_13')):s.hit('fx','cym',n,s.at(b),.25,pan=.6,rate=.6)
    for b in R(1,13):
        s.hit('drum','giant','EthnicLargeMallet_hit_pp_1',s.at(b),.55);s.hit('drum','giant','EthnicLargeMallet_hit_pp_1',s.at(b,1),.42)
        if b%2==0:s.note('gota','chime',s.at(b,[5,2,7,3,6,1][b//2-1]),[86,87,81,86,79,87][b//2-1],3,.2,pan=[.7,-.7,.4,-.4,.8,-.6][b//2-1])
    for b in(5,12):s.note('bell','tbell',s.at(b),62,8,.35,rel=2)
    finish(s,'catacumbas_do_eco',{'low':(-25,.2,[]),'eco0':(-24,.7,[]),'eco1':(-28,1.4,[HS(2500,-5)]),'pad':(-28,.8,[]),'fx':(-32,1,[HS(3000,-6)]),'drum':(-29,.5,[]),'gota':(-38,1.5,[]),'bell':(-34,1.2,[HS(2500,-6)])},-21.5)
def memorias():  # Pátio das Memórias e Guarita: lamento de violoncelo e harpa
    H=['Dm','Dm','Bb','F','Gm','Dm','Eb','A']*3;s=Amb(120,8,H,30);s.chao(.32)
    s.arp('harp',R(1,25),[0,1,2,3,4,3,2,1],.4,0,-.35)
    L=[(0,6,69),(6,2,70),(8,6,69),(14,2,67),(16,4,65),(20,4,67),(24,7,69),(32,5,70),(37,1,69),(38,2,67),(40,6,65),(46,2,64),(48,5,67),(53,3,63),(56,8,64)]
    U=[(0,6,74),(6,2,76),(8,6,77),(14,2,76),(16,6,74),(22,2,70),(24,7,72),(32,5,79),(37,1,77),(38,2,74),(40,6,77),(46,2,74),(48,4,75),(52,4,70),(56,8,73)]
    s.canta('cello',1,L,-12,.52,.1,att=.12,scoop=-25);s.canta('violin',9,U,0,.5,-.2,att=.1,vib=9,scoop=-25);s.canta('cello',9,L,-12,.4,.2,att=.15);s.canta('viola',17,L,0,.42,-.1,att=.15,bus='cello')
    s.cordas(R(9,25),.3)
    finish(s,'patio_das_memorias',{'low':(-29,.15,[]),'harp':(-26,.5,[]),'cello':(-22.5,.55,[]),'violin':(-24,.6,[HS(6000,-3)]),'pad':(-28,.6,[HP(100)])},-20.5)
def ilhas():     # Bennu, Íbis, Navio Esquecido e mar aberto: a única que respira. 6/8
    H=['D','D','C','G','D','Bm','Em','A']*4;s=Amb(150,6,H,31);s.chao(.38)
    s.arp('harp',R(1,33),[0,1,3,2,3,1],.42,0,-.35)
    I=[(0,3,69),(3,1,71),(4,2,69),(6,3,66),(9,3,69),(12,3,67),(15,1,69),(16,2,67),(18,6,62),(24,3,66),(27,3,69),(30,3,74),(33,3,73),(36,3,71),(39,1,69),(40,2,67),(42,6,69)]
    J=[(0,4,74),(4,2,76),(6,5,78),(11,1,76),(12,4,76),(16,2,72),(18,6,74),(24,3,78),(27,3,76),(30,4,74),(34,2,73),(36,4,71),(40,2,74),(42,5,73)]
    s.dedilha('lute',1,I,0,.58);s.canta('nay',9,I,0,.5,-.15,scoop=-40);s.dedilha('lute',17,J,0,.6);s.canta('nay',17,J,0,.55,-.15,scoop=-40);s.canta('vlns',17,J,0,.42,-.35,bus='pad');s.dedilha('lute',25,I,0,.5)
    s.cordas(R(9,31),.3)
    for b in R(5,31):
        for e,v in((0,.42),(3,.26),(5,.2)):s.hit('drum','frame',['HDrumL_Hit_v2_rr1_Sum','HDrumL_Hit_v2_rr2_Sum'] if e==0 else ['HDrumL_HitMuted_v2_rr1_Sum','HDrumL_HitMuted_v2_rr2_Sum'],s.at(b,e),v)
    finish(s,'ilhas',{'low':(-28,.12,[]),'harp':(-26,.4,[]),'lute':(-23,.35,[HP(110),HS(6000,-4)]),'nay':(-24,.6,[HS(6000,-3)]),'pad':(-26,.6,[HP(100)]),'drum':(-28,.4,[])},-20.5)
if __name__=='__main__':
    import sys
    for n in sys.argv[1:]:globals()[n]()
