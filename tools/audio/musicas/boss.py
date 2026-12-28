from eng import *
import sys
HP=HighpassFilter;HS=HighShelfFilter;LS=LowShelfFilter;PF=PeakFilter
FR=['HDrumL_HitMuted_v3_rr1_Sum','HDrumL_HitMuted_v3_rr2_Sum'];GI=['EthnicLargeMallet_hit_ff_1','EthnicLargeMallet_hit_ff_2','EthnicLargeMallet_hit_f_1'];HA=['EthnicLargeHand_hit_f_1','EthnicLargeHand_hit_f_2','EthnicLargeHand_hit_f_4']
DL=['Darbuka_1_hit_vl2_rr1','Darbuka_1_hit_vl2_rr2'];DH=['Darbuka_3_hit_vl2_rr1','Darbuka_3_hit_vl2_rr2'];DG=['Darbuka_4_hit_vl1_rr1','Darbuka_4_hit_vl1_rr2','Darbuka_5_hit_vl1_rr1','Darbuka_5_hit_vl1_rr2']
CH={'D':(38,[50,57,62]),'Dm':(38,[50,57,65]),'Eb':(39,[51,58,67]),'Cm':(36,[48,55,63]),'Gm':(43,[50,58,67]),'Bb':(34,[50,58,65]),'F':(41,[53,57,60]),'A':(33,[49,57,64])}
# melodia de 8 compassos: abre com as oito notas do tema (a nona falta) e responde subindo
HM=['D','D','Eb','Cm','Gm','Bb','Eb','A']
M1=[(0,6,69),(6,2,70),(8,4,69),(12,2,67),(14,2,66),(16,6,67),(22,2,66),(24,8,63),(32,5,74),(37,1,72),(38,2,70),(40,4,74),(44,4,77),(48,3,75),(51,3,74),(54,2,70),(56,4,73),(60,4,69)]
M2=M1[:14-3]+[(40,4,74),(44,4,77),(48,4,79),(52,2,77),(54,2,75),(56,3,74),(59,5,73)]
HB=['Bb','F','Gm','Dm','Eb','Bb','Gm','A']
MB=[(0,3,74),(3,3,77),(6,2,82),(8,5,81),(13,1,79),(14,2,77),(16,3,79),(19,3,74),(22,2,79),(24,6,77),(30,2,76),(32,3,79),(35,3,82),(38,2,79),(40,3,77),(43,3,74),(46,2,77),(48,2,79),(50,2,81),(52,2,82),(54,2,86),(56,4,85),(60,4,81)]
CB=[(0,8,65),(8,8,60),(16,8,62),(24,8,57),(32,8,58),(40,4,62),(44,4,65),(48,8,67),(56,8,64)]          # contracanto em valores longos
CA=[(0,8,62),(8,8,62),(16,8,58),(24,8,60),(32,8,62),(40,8,65),(48,8,67),(56,8,64)]
def mel(s,bus,k,t0,e8,ph,tr,v,pan,att=.05,vib=0,scoop=0,sw=(.8,1,.85),peak=.12):
    lo=min(m for _,_,m in ph);hi=max(m for _,_,m in ph)
    for e,d,m in ph:
        vv=min(1,v+peak*((m-lo)/(hi-lo)-.5))          # a frase cresce quando sobe
        s.note(bus,k,t0+e*e8,m+tr,d*e8*1.0,vv,pan=pan,att=min(att,d*e8*.3),rel=min(.22,d*e8*.6),vib=vib if d*e8>.5 else 0,scoop=scoop if d*e8>.5 else 0,swell=sw if d*e8>.6 else None,jit=.008)
def fase1():
    BT=60/96;E=BT/2;BAR=4*BT;NB=48;s=Song(NB*BAR,11);at=lambda b,e=0:(b-1)*BAR+e*E
    secs=[(5,HM),(13,HM),(21,HB),(29,HM),(37,HM)];H={b:'D' for b in range(1,5)}
    for a,h in secs:H.update({a+i:c for i,c in enumerate(h)})
    H.update({45:'Gm',46:'Bb',47:'Eb',48:'A'});quiet=range(29,37)
    for b in range(1,49):
        r,p=CH[H[b]];q=b in quiet;big=b>=37 or 21<=b<=28;lo=r if r>=36 else r+12
        s.note('low','bass',at(b),r,BAR,.45 if q else .65,att=.06,rel=.3,wid=.3)
        if r>=38:s.note('low','bass',at(b),r-12,BAR,.3 if q else .5,att=.06,rel=.3,wid=.2)
        if not q:
            for i,c in enumerate([0,0,7,0,0,7,12,7]):
                ac=i in(0,3,6);s.note('ost','cspic',at(b,i),lo+12+c,.3,.78 if ac else .55,pan=.3,rel=.12)
                if ac:s.note('ost','bspic',at(b,i),lo,.35,.8,rel=.15,wid=.3)
            if b>=13:
                for i in range(16):
                    m=(p+[p[0]+12])[[0,1,2,1,3,2,1,2][i%8]]+12;s.note('ost2','vspic',at(b,i/2),m,.14,.62 if i in(0,6,12) else .42,pan=-.3,rel=.08,jit=.004)
            for e,v in((0,.9),(3,.68),(6,.76)):
                s.hit('drum','giant',GI,at(b,e),v-(.15 if b<5 else 0),jit=.002);s.hit('drum','bd','bassdrum_hit_f',at(b,e),v-.12,rate=.85,jit=.002,wid=.3)
            if b>4:
                for e in(2,5,7):s.hit('drum','frame',FR,at(b,e),.36,pan=-.3)
                for e in((4,) if not big else(2,4,7.5)):s.hit('drum','gianth',HA,at(b,e),.42,pan=.25)
            if b%4==0:
                for i in range(4):s.hit('drum','giant',GI[2],at(b,6+i/2),.5+.1*i,pan=.1)
        else:
            s.hit('drum','giant',GI[2],at(b),.42);s.hit('drum','giant',GI[2],at(b,1),.3)      # coração
            for i,j in enumerate([0,1,2,3,4,3,2,1]):s.note('harp','harp',at(b,i),(p+[p[0]+12,p[1]+12])[j]+(0 if p[0]>49 else 12),2,.5 if i==0 else .4,pan=-.3+.08*j,jit=.012)
        if b>=5:
            for j,m in enumerate(p):s.note('pad','cello' if m<54 else 'viola',at(b),m,BAR,.3 if q else .5,pan=[.3,-.1,.1][j],att=.18,rel=.4,swell=[.7,1,.9])
        if big:
            for m in(lo,p[1]):s.note('brass','tbn',at(b),m,BAR*.96,.55,pan=.25,att=.05,rel=.25,swell=[1,.75,.9])
            s.note('brass','tuba',at(b),lo,BAR*.96,.6,att=.05,rel=.25)
    mel(s,'mel','cello',at(5),E,M1,-12,.66,.1);mel(s,'mel','horn',at(5),E,M1,-12,.5,-.2)
    mel(s,'mel','vlns',at(13),E,M2,0,.72,-.3);mel(s,'mel','viola',at(13),E,M2,-12,.6,.2);mel(s,'cnt','oboe',at(13),E,CA,12,.45,.3,att=.1);mel(s,'cnt','horn',at(13),E,CA,0,.5,-.3)
    mel(s,'mel','vlns',at(21),E,MB,0,.85,-.3);mel(s,'mel','violin',at(21),E,MB,0,.7,-.1,vib=8);mel(s,'mel','viola',at(21),E,MB,-12,.7,.2);mel(s,'cnt','horn',at(21),E,CB,0,.7,-.35);mel(s,'cnt','cello',at(21),E,CB,-12,.6,.35)
    mel(s,'solo','cello',at(29),E,M1,-12,.55,.12,att=.12,scoop=-30);mel(s,'solo','violin',at(29),E,[(e,d,m) for e,d,m in CA if e>=16],12,.45,-.25,att=.2,vib=9,scoop=-25)
    mel(s,'mel','vlns',at(37),E,M2,12,.95,-.3);mel(s,'mel','vlns',at(37),E,M2,0,.9,-.1);mel(s,'mel','viola',at(37),E,M2,0,.85,.2);mel(s,'cnt','horn',at(37),E,M2,-12,.8,-.35);mel(s,'cnt','tpt',at(37),E,CA,12,.5,.3)
    mel(s,'mel','vlns',at(45),E,[(0,8,82),(8,8,77),(16,8,75),(24,8,73)],0,.7,-.3,sw=(1,.8,.6));mel(s,'cnt','horn',at(45),E,[(0,8,62),(8,8,58),(16,8,55),(24,8,57)],0,.6,-.3)
    for b in(1,5,13,21,29,37,45):s.note('bell','tbell',at(b),62,7,.6,rel=1.5)
    for b in(12,20,36):s.hit('cym','cym','susCymb1_cresc_2s',at(b+1)-2.1,.5,pan=.2)
    for b in(13,21,37):s.hit('cym','cym','susCymb1_hit_f1',at(b),.45,pan=.3);s.hit('cym','gong','gong_f',at(b),.4,pan=-.2)
    for b in(36,48):
        for i in range(16):s.hit('drum','giant','EthnicLargeMallet_hit_mf_1',at(b,i/2),.2+.03*i)
    finish(s,'porteiro_fase1',{'low':(-24,.1,[]),'ost':(-24,.2,[HP(60)]),'ost2':(-28,.3,[HP(150)]),'drum':(-20.5,.25,[LS(90,1)]),'pad':(-26,.5,[HP(100)]),'brass':(-26,.4,[]),'mel':(-19.5,.45,[HP(90),PF(3000,-2,1)]),'cnt':(-24,.45,[HP(80)]),'solo':(-21,.6,[HS(6000,-2)]),'harp':(-26,.5,[]),'bell':(-31,.7,[HS(3500,-4)]),'cym':(-33,.4,[HS(6000,-3)])},-16,ratio=1.6)
def fase2():
    BT=60/152;E=BT/2;BAR=4*BT;NB=72;s=Song(NB*BAR,12);at=lambda b,e=0:(b-1)*BAR+e*E
    fast=lambda ph:[(e/2,d/2,m) for e,d,m in ph]
    H={};TR={b:0 for b in range(1,73)}
    HF=[(HM[2*i],HM[2*i+1]) for i in range(4)];HBF=[(HB[2*i],HB[2*i+1]) for i in range(4)]
    for a,x,tr in((1,HF,0),(9,HF,0),(17,HBF,0),(33,HF,3),(41,HBF,3)):
        for i in range(8):H[a+i]=x[i%4];TR[a+i]=tr
    for i in range(8):
        H[25+i]=('D','D') if i<4 else [('Eb','Eb'),('D','D'),('Gm','Gm'),('Cm','Cm')][i-4]
        H[49+i]=(HM[i],)*2;H[57+i]=(HB[i],)*2;H[65+i]=[('D','D'),('Eb','Eb'),('D','Eb'),('Gm','Eb'),('Bb','Bb'),('Gm','Gm'),('Eb','Eb'),('A','A')][i]
    for b in range(1,73):
        brk=25<=b<=32
        for h in(0,1):
            r,p=CH[H[b][h]];r+=TR[b];p=[m+TR[b] for m in p];lo=r if r>=36 else r+12;o=4*h
            s.note('low','bass',at(b,o),lo,BT*2,.75,att=.02,rel=.15,wid=.3)
            if lo-12>=26:s.note('low','bass',at(b,o),lo-12,BT*2,.6,att=.02,rel=.12,wid=.2)
            up=(p+[p[0]+12]);fig=[0,1,3,2,1,2,3,2]
            for i in range(8):
                e=o+i/2;ac=i in((0,3,6) if h==0 else(1,4,6))
                s.note('ost','cspic',at(b,e),lo+(12 if i%2==0 else 13 if i in(3,7) and H[b][h]=='D' else 12),.12,.9 if ac else .6,pan=.3,rel=.06,jit=.003)
                if not brk or b>28:
                    s.note('ost2','vspic',at(b,e),up[fig[i]]+12,.1,.8 if ac else .55,pan=-.35,rel=.05,jit=.003)
                    if b>=9 and i%2==0:s.note('ost2','nspic',at(b,e),up[fig[i]]+24,.1,.6,pan=.4,rel=.05,jit=.003)
                if ac:s.note('ost','bspic',at(b,e),lo,.2,.9,rel=.08,wid=.3)
            for m in (p if not brk or b>28 else []):s.note('trem','vtrem' if m>54 else 'ctrem',at(b,o),m+(12 if m>54 else 0),BT*2,.6,pan=(m%7-3)/7,att=.03,rel=.12)
            # golpes de metal, atravessados
            if (b%2==0 or b>=33) and not 25<=b<=27:
                for e in((0,) if h==0 else(1.5,)):
                    for m in(lo,p[1],p[2]):s.note('stab','tbnst',at(b,o+e),m,.22,.95,pan=.2,rel=.08)
                    s.note('stab','tuba',at(b,o+e),lo,.3,.9,att=.01,rel=.1)
        # percussão: maqsum dobrado, sem parar
        for i in range(16):
            k,v=({0:('L',.85),2:('H',.72),3:('H',.5),6:('H',.75),8:('L',.85),11:('L',.6),12:('H',.8),14:('H',.55),15:('H',.6)} if b%4 else {0:('L',.9),3:('L',.8),6:('L',.85),8:('H',.8),9:('H',.6),10:('H',.8),11:('H',.6),12:('H',.85),13:('H',.7),14:('H',.88),15:('H',.75)}).get(i,('g',.36))
            s.hit('dar','dar',{'L':DL,'H':DH,'g':DG}[k],at(b,i/2),v,pan={'L':-.1,'H':-.35,'g':.3}[k],jit=.003,cut=.35)
        for e,v in((0,.95),(1.5,.6),(3,.8),(4,.7),(5.5,.65),(6.5,.8)) if b%2 else((0,.95),(3,.8),(4,.75),(6,.8),(6.5,.7),(7,.8),(7.5,.88)):
            s.hit('drum','giant',GI,at(b,e),v,jit=.002,cut=.9);s.hit('drum','bd','bassdrum_hit_f',at(b,e),v-.2,rate=.9,jit=.002,wid=.3,cut=.7)
        for e in(2,6):s.hit('drum','gianth',HA,at(b,e),.6,pan=.3,cut=.6)
        for e in range(8):s.hit('hat','shaker',['Mid_ShakerHighFaster_Down_rr1','Mid_ShakerHighFaster_Down_rr2'] if e%2==0 else['Mid_ShakerHighFaster_Up_rr1','Mid_ShakerHighFaster_Up_rr2'],at(b,e),.5 if e%2 else .36,pan=.5,jit=.003)
        if b%2==0:s.hit('metal','anvil',['Anvil_Hit1_v3_rr1_Mid','Anvil_Hit2_v3_rr1_Mid'],at(b,6),.5,pan=.45,rate=.75,cut=1.1)
    # o tema em pressa (4 compassos), depois largo por cima do frenesi (8 compassos)
    F1,F2,FB=fast(M1),fast(M2),fast(MB)
    for a,ph in((1,F1),(5,F2)):mel(s,'mel','horn',at(a),E,ph,-12,.85,-.3);mel(s,'mel','tbn',at(a),E,ph,-12,.7,.25);mel(s,'mel','cello',at(a),E,ph,-12,.85,.1)
    for a,ph,tr in((9,F1,0),(13,F2,0),(17,FB,0),(21,FB,0),(33,F2,3),(37,F2,3),(41,FB,3),(45,FB,3)):
        mel(s,'mel','violin',at(a),E,ph,tr,.9,-.15,att=.025,vib=10,scoop=-40);mel(s,'mel','vlns',at(a),E,ph,tr,.9,-.35,att=.03);mel(s,'mel','viola',at(a),E,ph,tr-12,.8,.2,att=.03)
        if a>=33:mel(s,'cnt','horn',at(a),E,ph,tr-12,.9,-.35)
        if a in(17,21,41,45):mel(s,'cnt','tpt',at(a),E,fast(CB),12+tr,.65,.3)
    # corridas de violino que tropeçam na nota que falta
    for a in(29,31):
        for i,m in enumerate([62,63,66,67,69,70,72,74,75,74,72,70,69,67,66,63]*2):s.note('run','violin',at(a,i/2),m+(12 if a==31 else 0),E/2,.7+.01*i,pan=-.1,att=.012,rel=.05,jit=.003)
    for tr,v in((0,.95),(12,.95)):mel(s,'mel','vlns',at(49),E,M2,tr,v,-.3);mel(s,'mel','vlns',at(57),E,MB,tr-0 if tr==0 else 0,v,-.1)
    mel(s,'mel','violin',at(49),E,M2,12,.85,0,vib=10);mel(s,'mel','violin',at(57),E,MB,0,.95,0,vib=10,scoop=-30)
    mel(s,'cnt','horn',at(49),E,M2,-12,.95,-.35);mel(s,'cnt','tpt',at(49),E,CA,12,.75,.3);mel(s,'cnt','horn',at(57),E,MB,-12,.95,-.35);mel(s,'cnt','tpt',at(57),E,CB,12,.8,.3)
    for i,m in enumerate([62,69,67,63,66,67,70,75,74,77,79,82,79,82,85]):      # subida final, um degrau por meio compasso
        d=8 if i==14 else 4;v=.7+.02*i
        s.note('mel','vlns',at(65,4*i),m,d*E,v,pan=-.3,att=.03,rel=.15);s.note('cnt','horn',at(65,4*i),m-12,d*E,v,pan=.2,att=.03,rel=.12)
    for b in(1,17,33,49,57):s.note('bell','tbell',at(b),62+TR[b],6,.8,rel=1.5);s.hit('cym','gong','gong_fff',at(b),.6,pan=-.2);s.hit('cym','cym','susCymb1_hit_fff1',at(b),.6,pan=.3)
    for b in(17,33,49,65,73):s.hit('cym','cym','susCymb1_cresc_1.5s',at(b)-1.6,.6,pan=.2)
    finish(s,'porteiro_fase2',{'low':(-24,.08,[]),'ost':(-22,.14,[HP(60)]),'ost2':(-25,.2,[HP(180),PF(3000,-2,1)]),'trem':(-28,.3,[HP(120)]),'stab':(-23,.25,[]),'drum':(-19,.15,[LS(90,1)]),'dar':(-23,.14,[HP(80),HS(7000,-3)]),'hat':(-37,.1,[]),'metal':(-32,.4,[HS(5000,-5)]),'mel':(-18.5,.35,[HP(100),PF(3000,-2.5,1)]),'cnt':(-22.5,.35,[HP(80)]),'run':(-26,.3,[HP(200)]),'bell':(-32,.6,[HS(3500,-4)]),'cym':(-30,.3,[HS(6000,-3)])},-14,ratio=1.8,ceil=-1.2)
def virada():
    s=Song(12,3)      # sobe por 4,2 s e estoura; a cauda cabe no arquivo
    s.hit('a','cym','susCymb1_cresc_4s',.2,.85);s.hit('a','bd','bassdrum_cresc_med',.6,.8);s.hit('a','timpr','Timpani2_Roll_v5_rr1_Sum',.4,.55,cut=3.8)
    for m,k in((38,'ctrem'),(39,'ctrem'),(62,'vtrem'),(63,'vtrem'),(68,'vtrem')):s.note('a',k,.3,m,3.8,.9,att=2.5,rel=.1,swell=[.2,.4,1],pan=(m%5-2)/4)
    for i in range(8):s.hit('a','giant',GI[2],2.6+i*.197,.4+.07*i)
    x=s.st['a'];y=(x+wet(x)*.25)[:int(4.2*SR)];r=int(.03*SR);y[-r:]*=np.linspace(1,0,r)[:,None];y*=10**((-15-lufs(y))/20);sf.write('/home/user/mus/v2/porteiro_virada.wav',np.clip(limit(y,-1.5),-1,1),SR,subtype='PCM_16')
if __name__=='__main__':globals()[sys.argv[1]]()
