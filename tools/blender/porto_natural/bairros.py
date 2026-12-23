"""A cara de cada bairro no chão do Porto (docs/PORTO_NATURAL.md, seção 8): tom do piso, marcas de uso em volta de porta, banca e
oficina, e o detalhe que só aquele bairro tem. Só cor, nunca altura: não vira obstáculo nem parece um. Chamado por porto.py, bloco a bloco;
tudo sai de coordenadas do mapa, por isso não há emenda. Medidas em tiles."""
import math
import numpy as np
c=lambda s: np.array([int(s[i:i+2],16)/255 for i in (0,2,4)],np.float32)
def tons(cs,v): return np.array([c(q) for q in cs],np.float32)[np.clip((v*len(cs)).astype(int),0,len(cs)-1)]
# terra de base: cores do escuro ao claro
TERRAS={"feira":["857a68","928673","9f937e","ab9f89","b6ab95"],"caravana":["92724a","a18053","af8e5f","bb9c6c","c6aa7c"],"romeiro":["a58b61","b59b70","c4ab80","d1ba92","dcc9a4"],"lavada":["877d69","978d77","a69b84","b3a990","c0b69d"],"mare":["8f7f58","9d8d64","ab9b72","b9aa82","c6b993"],
 "lodo":["6a6049","766b52","83775c","908467","9c9073"],"barro":["8a6547","977152","a37d5d","ae896a","b89678"],"tinta":["857860","92856b","a09378","ada186","b9ae94"],"musgo":["56603f","616b46","6c764e","788157","858c62"],"celeiro":["8a6f42","9a7e4d","a98d59","b69b67","c3aa78"],"ronda":["77744f","84815a","918d66","9d9972","a9a580"],"cripta":["4a4b4c","555655","60615e","6b6b66","777670"]}
# tom do calçamento: (cor, quanto muda, brilho)
TOM={"hub":("a8b0a0",.35,1.06),"cloister":("8f9c6c",.45,.98),"scriptorium":("cdbd95",.62,1.12),"bellcourt":("a3a8b4",.45,1.05),"p3":("b3a2a0",.55,1.02),"archive":("83838a",.68,1.16),"oracle":("8f989c",.80,1.16),"a02":("7d7486",.66,1.08),
 "echo_gallery":("76857f",.60,1.04),"echo_descent":("76857f",.60,.96),"buried":("7f8d8b",.70,1.08),"secret":("5d5468",.55,.86),"cistern":("7f9f96",.40,1.06),"reservoir":("8d9c84",.35,1.0),"aqueduct":("7d8f70",.45,.98),"sluice":("8a7f63",.45,.98),
 "kilns":("5c5049",.72,.74),"p2":("b0935c",.55,1.02),"p4":("8f9068",.50,.98),"beacon":("a99d85",.66,1.04),"b1":("a7a294",.35,1.0),"garden":("7f8b58",.40,.96)}


VAZIO=(slice(0,0),slice(0,0))
def rachas(x,y,lado):
    """Distância à beira da célula mais perto: barro seco em placas. Pontos sorteados pela coordenada, sem emenda."""
    x,y=x/lado,y/lado; i,j=np.floor(x),np.floor(y); a=np.full(x.shape,9.,np.float32); b=a.copy()
    h=lambda u,v,s: np.mod(np.sin(u*127.1+v*311.7+s)*43758.5453,1)
    for u in (-1,0,1):
        for v in (-1,0,1): d=np.hypot(i+u+.15+.7*h(i+u,j+v,1.3)-x,j+v+.15+.7*h(i+u,j+v,7.7)-y); b=np.where(d<a,a,np.minimum(b,d)); a=np.minimum(a,d)
    return (b-a)*lado


class Tela:
    """Pincéis em coordenadas de tile sobre um bloco."""
    def __init__(s,X,Y,X0,Y0,cor,ok,ruido,grao): s.X,s.Y,s.X0,s.Y0,s.cor,s.ok,s.ruido,s.grao=X,Y,X0,Y0,cor,ok,ruido,grao; s.H,s.W=X.shape
    def jan(s,x,y,r):
        a,b=(x-y)*48-s.X0,(x+y)*24-s.Y0; w,h=r*68+4,r*34+4
        if a+w<0 or a-w>=s.W or b+h<0 or b-h>=s.H: return None
        return slice(max(int(b-h),0),min(int(b+h)+1,s.H)),slice(max(int(a-w),0),min(int(a+w)+1,s.W))
    def poe(s,j,m,cl,f):
        m=m&s.ok[j]; v=s.cor[j]; cl=cl[m] if getattr(cl,"ndim",1)==3 else cl; v[m]=v[m]*(1-f)+cl*f
    def mancha(s,x,y,rx,ry,cores,f=.75,solta=1.):
        j=s.jan(x,y,max(rx,ry)*1.5)
        if j is None: return
        n=s.ruido(1.7,23,2)[j]; d=np.hypot((s.X[j]-x)/rx,(s.Y[j]-y)/ry)+(n-.5)*1.3*solta+(s.grao[j]-.5)*.42*solta; s.poe(j,d<.82,tons(cores,np.clip(d*.8+(n-.5)*.6,0,.99)),f)
    def graos(s,x,y,r,n,cores,comp=2,sombra=.72):
        j=s.jan(x,y,r*2.4)
        if j is None: return
        g=np.random.default_rng(int(x*137+y*911)%2**31); u=g.normal(0,.5,(n,2))*r; q=g.random((n,2))
        for (a,b),(k,l) in zip(u,q):
            px,py=int((x+a-y-b)*48-s.X0),int((x+a+y+b)*24-s.Y0); w=1+int(l*comp)
            if 1<=py<s.H-2 and 1<=px<s.W-5 and s.ok[py,px]: s.cor[py,px:px+w]=c(cores[int(k*len(cores))]); s.cor[py+1,px:px+w]*=sombra
    def linha(s,p,larg,cor,f=.5,falha=.36,desl=(0,),freq=2.2,seed=501,reto=False,some=0.):
        for q_,((ax,ay),(bx,by)) in enumerate(zip(p,p[1:])):
            L=math.hypot(bx-ax,by-ay); j=s.jan((ax+bx)/2,(ay+by)/2,L/2+max(map(abs,desl))+larg+.2)
            if j is None or L<1e-6: continue
            dx,dy=(bx-ax)/L,(by-ay)/L; u=(s.X[j]-ax)*dx+(s.Y[j]-ay)*dy; w=-(s.X[j]-ax)*dy+(s.Y[j]-ay)*dx+(0 if reto else (s.ruido(.8,47)[j]-.5)*.22); n=s.ruido(freq,seed,2)[j]+(s.grao[j]-.5)*.16
            if some: n=n-.6*(np.clip(1-u/some,0,1)*(q_==0)+np.clip(1-(L-u)/some,0,1)*(q_==len(p)-2))      # ponta que se apaga, sem corte
            for o in desl: s.poe(j,(np.abs(w-o)<larg)&(u>-larg)&(u<L+larg)&(n>falha),c(cor),f)
    def anel(s,x,y,r,larg,cores,f=.6,falha=.4,ang=None,seed=503):
        j=s.jan(x,y,r+larg+.1)
        if j is None: return
        dx,dy=s.X[j]-x,s.Y[j]-y; d=np.hypot(dx,dy)+(s.ruido(1.7,23,2)[j]-.5)*.10; n=s.ruido(1.7,seed,2)[j]+(s.grao[j]-.5)*.2; m=(np.abs(d-r)<larg)&(n>falha)
        if ang: t=np.mod(np.arctan2(dy,dx),2*np.pi); m&=(t>=ang[0])&(t<ang[1])
        s.poe(j,m,tons(cores,np.clip(n,0,.99)) if isinstance(cores,(list,tuple)) else c(cores),f)
    def ret(s,x,y,w,h,cor,f=.5,falha=0.,beira=None):
        j=s.jan(x,y,max(w,h)*.75)
        if j is None: return
        a=np.maximum(np.abs(s.X[j]-x)-w/2,np.abs(s.Y[j]-y)-h/2)+(s.ruido(4.5,29,2)[j]-.5)*.05; n=s.ruido(1.7,505,2)[j]+(s.grao[j]-.5)*.2; s.poe(j,(a<0)&(n>=falha),c(cor),f)
        if beira: s.poe(j,(np.abs(a)<.022)&(n>=falha),c(beira),.7)
    def banca(s,x,y,w,h,cores=("7d6a4c","8f7a58"),graos=("6f5d43","c2b698")):
        """Onde uma banca ficava: chão batido sem contorno, quatro furos de estaca e poeira. Nada de retângulo: de longe parecia um objeto."""
        s.mancha(x,y,w*.62,h*.75,list(cores),.34,1.3); s.graos(x+.1,y+.1,max(w,h)*.55,22,list(graos),2)
        for a,b in ((-1,-1),(1,-1),(-1,1),(1,1)):
            px,py=x+a*w/2,y+b*h/2; i,o=int((px+py)*24-s.Y0),int((px-py)*48-s.X0)
            if 2<=i<s.H-3 and 3<=o<s.W-5 and s.ok[i,o]: s.cor[i-1,o:o+3]*=.80; s.cor[i,o-1:o+4]*=.52; s.cor[i+1,o:o+3]*=.62; s.cor[i+2,o:o+3]=s.cor[i+2,o:o+3]*.6+c("c2b698")*.4
    def pegadas(s,p,cor,f=.45,passo=.19,seed=0):
        """Pares de pés, alternando: rastro de gente ou de bicho."""
        k=0
        for (ax,ay),(bx,by) in zip(p,p[1:]):
            L=math.hypot(bx-ax,by-ay)
            for q in np.arange(0,L,passo):
                k+=1; z=(.055 if k%2 else -.055); g=((k*7919+seed*31)%97)/97
                if g<.18: continue
                x=ax+(bx-ax)*q/L-(by-ay)/L*z+(g-.5)*.05; y=ay+(by-ay)*q/L+(bx-ax)/L*z; i,o=int((x+y)*24-s.Y0),int((x-y)*48-s.X0)
                if 1<=i<s.H-1 and 1<=o<s.W-3 and s.ok[i,o]: s.cor[i,o:o+3]=s.cor[i,o:o+3]*(1-f)+c(cor)*f; s.cor[i-1,o:o+2]=s.cor[i-1,o:o+2]*(1-f*.5)+c(cor)*f*.5
    def glifos(s,x,y,w,h,cor,f=.6,apaga=.4,linhas=.24):
        """Fileiras de sinais miúdos, gastos, como inscrição pisada."""
        g=np.random.default_rng(int(x*31+y*77)%2**31); 
        for r,v in enumerate(np.arange(y-h/2,y+h/2,linhas)):
            u=x-w/2
            while u<x+w/2:
                q=g.random(4); u+=.10+q[0]*.05
                if q[1]<apaga or g.random()<.10: continue
                i,o=int((u+v)*24-s.Y0),int((u-v)*48-s.X0)
                if not (4<=i<s.H-4 and 5<=o<s.W-7) or not s.ok[i,o]: continue
                for a,b in {0:[(0,0),(1,1),(2,1),(-1,2)],1:[(0,0),(2,-1),(0,2),(2,1)],2:[(0,0),(1,0),(2,1),(3,1)],3:[(-1,1),(0,0),(1,-1),(2,2)],4:[(0,-1),(0,1),(2,0)]}[int(q[2]*5)]: s.cor[i+b,o+a]=s.cor[i+b,o+a]*(1-f)+c(cor)*f


def pinta(Z,pecas,PT):
    """`pecas`: [(tipo, x, y, bairro)]. PT: fator de força geral."""
    M,G,L,A,T,P,GL,CO=Z.mancha,Z.graos,Z.linha,Z.anel,Z.ret,Z.pegadas,Z.glifos,Z.poe
    # ---------- marcas de uso, por motivo
    for tp,x,y,b in pecas:
        if Z.jan(x,y,1.6) is None: continue
        if tp=="torch": M(x-.05,y+.05,.42,.36,["4b443b","5d5245"],.42)
        elif tp=="door": M(x,y+.45,.62,.42,["8f7853","a08a62"] if b!="kilns" else ["4a4038","5c4f43"],.55)
        elif tp=="stall":
            if b=="market": M(x-.2,y+.35,1.0,.62,["7d6644","8f7853"],.45); G(x-.2,y+.40,.62,46,["c9c6b8","b7b8b0","8f9a98"] if x<21 else ["6b3f2a","84502f","8c8a4a"])
            else: M(x-.2,y+.35,.9,.5,["86704b","97805a"],.40); G(x-.2,y+.4,.5,20,["8c6a3c","b39a62"])
        elif tp=="kit_sacos" and b in ("p2","caravan","p4"): G(x-.1,y+.22,.36,34,["c9a75a","b8934a","d6bb78"],1)
        elif tp=="kit_sacos" and b=="salt_road": G(x-.1,y+.22,.36,34,["d9d2bd","c8bfa6"],1)
        elif tp=="kit_sal_monte": M(x-.15,y+.1,.8,.6,["d8d1bb","c9c0a6"],.70); G(x-.1,y+.2,.7,40,["e2dcc9","d0c8b2"],1,.86)
        elif tp=="kit_anforas" and b in ("copper_dock","kilns","beacon","caravan","cistern"): G(x-.05,y+.24,.34,13,["a9683f","8d5534","c4845a"],3)
        elif tp=="kit_forno": M(x-.5,y+.15,1.15,.85,["2f2925","3b332d","4a4038"],.80); M(x-.35,y+.75,.62,.42,["5b4133","6a4a38","493529"],.62); G(x-.35,y+.85,.6,60,["7a5138","5f4333","8a5f3e","3b302a"],3)
        elif tp=="kit_bigorna": M(x-.1,y+.1,.62,.48,["4a4038","5b4d41"],.60); G(x-.1,y+.16,.46,44,["b08a4a","c9a35c","8b6a38"],1)
        elif tp=="kit_lenha": M(x-.1,y+.1,.62,.40,["4b443b","5d5245"],.42 if b=="kilns" else .20); G(x-.1,y+.2,.46,26,["7a5d40","5e4630","3e362f"],3)
        elif tp=="kit_mesa_escriba": M(x-.1,y+.2,.5,.36,["39404a","4a4d50"],.26); G(x-.1,y+.26,.44,9,["39404a","2f3540"],2); G(x+.1,y+.32,.5,8,["cdbf94","bfae80"],4)
        elif tp=="kit_estante": G(x-.05,y+.22,.4,7,["cdbf94","b5a578"],4)
        elif tp in ("kit_oferenda","kit_estela") and b in ("pilgrim","p3","bellcourt","cloister","scriptorium"): G(x-.05,y+.26,.34,15,["a4533f","c2843f","d0b06a"] if b=="pilgrim" else ["b7a06a","8f7a4c","a88f8a"],1)
        elif tp=="kit_sarcofago": M(x,y+.1,.8,.6,["8d8774","7c7767"],.30)
        elif tp in ("kit_rede","kit_corda"): G(x,y+.2,.4,12,["b3986a","86703f"],4)
        elif tp=="kit_poco": M(x-.3,y+.1,.95,.75,["5d523c","6b5f47"],.40)
        elif tp=="kit_carroca": L([(x-1.9,y+.32),(x+1.3,y+.25)],.030,"5f4c33",.38,.34,(-.13,.13),some=.9)
        elif tp in ("kit_tenda","kit_tapete"): M(x-.1,y+.25,.9,.6,["8f6c40","a07d4c"],.32)
        elif tp=="kit_armas": G(x,y+.35,.42,14,["5f553f","8f8668"],3)
        elif tp in ("crate","barrel") and b in ("market","p2","kilns","salt_road","caravan"): M(x-.25,y+.3,.55,.42,["7a6547","8a7350"],.26,1.3); G(x-.35,y+.4,.4,10,["6b563a","a08c66"],2)
    # ---------- o que só cada bairro tem
    if Z.jan(22,0,8) is not None:      # Mercado: a roda da festa, marcas de banca e o trilho do depósito
        P([(19.75,-2.0),(20.9,-.9),(22.2,.1)],"6f5a3e",.40,.20,4); P([(19.5,-1.9),(20.4,-1.2),(21.2,-.1)],"6f5a3e",.30,.21,9)      # o vaivém do carregador: passos, sem risco reto
        for x,y,w,h in ((17.3,1.35,1.1,.6),(20.3,-.75,1.0,.55),(22.6,2.55,1.1,.6),(26.1,-1.4,.6,1.1),(18.9,3.9,1.1,.6)): Z.banca(x,y,w,h)
        x,y=23.0,-1.1; M(x,y,1.25,1.25,["8f7853","9d8862"],.50,.5); A(x,y,.96,.10,["a9874f","b8945a"],.64,.40); A(x,y,.76,.07,["66828a","748e92"],.62,.44,seed=509); A(x,y,.59,.045,["9b6446","a8714f"],.62,.44,seed=511); M(x,y,.47,.47,["3a342e","4b443b","6d6458","8f8776"],.86,.7); G(x,y,.44,36,["2f2a26","c9c2b2","57504a"],2)
        for k in range(22): t=k*math.tau/22; r=1.09+.05*((k*7)%3-1); P([(x+r*math.cos(t),y+r*math.sin(t)),(x+(r+.10)*math.cos(t+.16),y+(r+.10)*math.sin(t+.16))],"6b563a",.55,.1,k)
    if Z.jan(65,3,11) is not None:      # Fornos: pátio dos moldes e o trilho do carvão
        L([(60.6,6.4),(62.2,5.9),(67.4,2.4)],.10,"332c27",.50,.40); G(61.6,6.1,.5,40,["2b2622","463d35"],3); G(66.9,2.7,.5,40,["2b2622","463d35"],3)
        j=Z.jan(64.5,4.25,3.2)
        if j is not None:      # areia de fundição: beira comida, falhas e cinza por cima
            gasto=Z.ruido(1.1,571,3)[j]; fino=Z.ruido(3.4,573,2)[j]+(Z.grao[j]-.5)*.30; b0=np.maximum(np.abs(Z.X[j]-64.5)-2.1,np.abs(Z.Y[j]-4.25)-1.25)+(gasto-.5)*.62+(fino-.5)*.30
            tapete=(b0<-.02)&(gasto+(fino-.5)*.30<.72); CO(j,tapete,tons(["6f5b3f","7c6747","8a7350","947d59"],np.clip(gasto*.9+fino*.35-.1,0,.99)),.74); CO(j,(np.abs(b0)<.05)&(fino>.42),c("3e362f"),.45)
            for r in range(4):
                for k in range(8):
                    x,y=62.72+k*.51,3.30+r*.63; e=((k*5+r*3)%7)
                    if e==0: continue
                    a,b_=Z.X[j]-x,Z.Y[j]-y
                    if r%2==0: m=(np.abs(a)<.17)&(np.abs(b_)<.10+.35*np.abs(a)); o=(np.abs(a)<.20)&(np.abs(b_)<.135+.35*np.abs(a))      # lingote em pele de boi
                    else: m=(np.abs(a)<.20)&(np.abs(b_-.18*np.sin((a+.2)*4))<.045*(1-np.abs(a)*3.2)+.012); o=(np.abs(a)<.215)&(np.abs(b_-.18*np.sin((a+.2)*4))<.045*(1-np.abs(a)*3.2)+.042)      # lâmina de khopesh
                    m&=tapete&(fino>.20); o&=tapete&(fino>.26); CO(j,o&~m,c("b39a6c"),.72); CO(j,m,c("9a6b38") if e==3 else c("4c3c2b"),.82)
            CO(j,(b0<.35)&(Z.ruido(.9,577,3)[j]+(Z.grao[j]-.5)*.22>.66),tons(["4d443a","5f5444","6f6351"],np.clip(fino,0,.99)),.66)
        G(63.4,4.9,.7,40,["2b2622","8f8672","463d35"],2); G(65.8,3.6,.7,40,["2b2622","8f8672","463d35"],2)
        for x,y in ((59.5,2.2),(70.2,3.1),(62.8,7.6)): M(x,y,1.3,.9,["3e362f","4a4038"],.55)
        for x,y in ((69.2,1.6),(60.2,-1.6),(62.3,-2.0)): G(x,y,.6,24,["5f8574","7b9a84"],1)
    if Z.jan(17.5,25,9) is not None:      # Jardim: raízes do sicômoro atravessando as lajes, junco colhido, lama
        for k,(a,l) in enumerate(((.2,2.6),(1.0,2.0),(2.2,2.4),(3.0,3.4),(3.7,3.0),(4.5,3.4),(5.4,2.8))):
            p=[(18+math.cos(a+.25*math.sin(q*3+k))*q,28+math.sin(a+.25*math.sin(q*3+k))*q) for q in np.linspace(.35,l,7)]
            for q in range(6): w=.085*(1-q/7); L([(p[q][0]+.02,p[q][1]+.05),(p[q+1][0]+.02,p[q+1][1]+.05)],w,"3b4027",.55,.0); L([p[q],p[q+1]],w*.72,"74603f",.85,.0); L([(p[q][0]-.015,p[q][1]-.02),(p[q+1][0]-.015,p[q+1][1]-.02)],w*.25,"9a8358",.8,.2)
        for x,y in ((15.25,26.75),(19.4,22.4),(22.4,25.6),(13.4,27.2),(16.8,24.0)): M(x,y,1.1,.8,["4f5033","5b5a3a","666442"],.62)
        for x,y in ((13.9,24.1),(19.9,22.0),(16.2,27.9)): G(x,y,.42,26,["9a9a5c","7d8248","b0aa70"],6)
    if Z.jan(48.5,3,11) is not None:      # Caravanas: marcas de roda, a volta dos camelos
        L([(38.6,2.4),(42,2.8),(48,2.6),(56.8,4.4)],.040,"7d5a30",.55,.26,(-.34,-.24,.24,.34)); L([(42,6.8),(47,5.6),(52,4.4)],.032,"7d5a30",.45,.36,(-.15,.15)); x,y=48.75,3.75
        for r in (1.5,1.9,2.3): A(x,y,r,.13,["8c6636","99723f"],.42,.42,seed=int(r*100))
        for k in range(44): t=k*math.tau/44; r=1.45+.32*((k*5)%4); G(x+r*math.cos(t),y+r*math.sin(t),.05,2,["7a562d","6b4a26"],3,.95)
        M(x,y,.6,.6,["6a5a44","7b6a50"],.55); G(x,y,.4,18,["4b443b","a08a62"],2)
    if Z.jan(65,18.5,11) is not None:      # Sal: eiras de secagem rasteladas
        for a in range(3):
            for b_ in range(3):
                x,y=68.75+a*1.32,18.2+b_*1.28; T(x,y,1.18,1.12,"ddd6c3" if (a+b_)%2 else "cfc6ae",.72,.10,"a08f69"); j=Z.jan(x,y,.9) or VAZIO
                if j is not None: u=(Z.X[j]-x) if (a+b_)%2 else (Z.Y[j]-y); CO(j,(np.abs(Z.X[j]-x)<.50)&(np.abs(Z.Y[j]-y)<.46)&(np.mod(u*9+(Z.ruido(1.7,23,2)[j]-.5)*1.2,1)<.20),c("b8ad90"),.6)
        L([(59.6,18.4),(62.4,16.6),(65.0,15.4)],.035,"8f7d58",.42,.36,(-.14,.14),some=1.0); P([(65.2,15.6),(66.4,17.4),(67.9,18.6)],"8f7d58",.40,.2,6)
    if Z.jan(5.5,-13,11) is not None:      # Escribas: linhas de escrita no piso
        GL(5.5,-16.9,5.0,2.2,"5b5a50",.62,.30); GL(12.4,-12.8,3.2,1.6,"5b5a50",.55,.45); GL(1.8,-11.0,3.0,1.4,"5b5a50",.52,.50); M(5.5,-16.9,3.0,1.6,["d3c59f","d9cba6"],.18,.6)
    if Z.jan(6,-28,12) is not None:      # Arquivo: cartuchos com o nome raspado
        for k,(x,y) in enumerate(((7.2,-26.6),(9.0,-26.6),(10.8,-26.6),(7.2,-25.0),(9.0,-25.0),(10.8,-25.0),(5.4,-25.0))):
            j=Z.jan(x,y,1.0) or VAZIO
            if j is None: continue
            a,b_=np.abs(Z.X[j]-x),np.abs(Z.Y[j]-y); d=np.hypot(np.maximum(a-.42,0),b_)/.30; n=Z.ruido(1.7,505,2)[j]; CO(j,(np.abs(d-1)<.10)&(n>.30),c("b7a06a"),.78); CO(j,(np.abs(Z.X[j]-x-.76)<.025)&(b_<.28),c("b7a06a"),.7)
            if k in (1,5): GL(x,y,.84,.34,"b7a06a",.75,.1,.15)
            else: L([(x-.4,y+.14),(x+.1,y-.14)],.012,"a9adae",.6,.1,(-.12,-.05,.03,.10)); L([(x-.1,y+.14),(x+.42,y-.12)],.012,"a9adae",.6,.1,(-.1,0,.07))
        GL(1.2,-30.2,3.4,1.8,"98958a",.55,.45)
    if Z.jan(25,-28,8) is not None:      # Três Sinos: piso em roda, uma cor para cada sino
        x,y=25,-28
        for r in (1.25,2.2,3.15,4.1,5.05):
            A(x,y,r,.035,"3f4a55",.62,.16)
            for k,cs in enumerate((["a9b4c0","97a3b0"],["c4a258","b3924c"],["b27a58","9f6a4b"])): A(x,y,r+.47,.30,cs,.40,.30,(k*math.tau/3,(k+1)*math.tau/3),seed=520+k)
        for k in range(12):
            t=k*math.tau/12; L([(x+1.25*math.cos(t),y+1.25*math.sin(t)),(x+5.05*math.cos(t),y+5.05*math.sin(t))],.022,"3f4a55",.5,.24)
    if Z.jan(25,-13.5,11) is not None:      # Peregrinos: o rastro de quem sobe
        for k,o in enumerate((-.55,-.28,0,.27,.56)): P([(20.6+o,-7.6),(22.9+o,-11.2),(24.2+o,-14.4),(25+o*.7,-19.4)],"8c744b",.62,.21,k)
        M(23.6,-12.6,1.0,4.2,["a08459","ae9266"],.35); A(24.2,-13.2,2.0,.10,["a4533f","c2843f"],.40,.56); A(24.2,-13.2,2.35,.08,["d0b06a","b7934f"],.45,.56,seed=531)
    if Z.jan(81,18.5,10) is not None:      # Farol: o leque de luz e o vento
        j=Z.jan(80,19.5,8) or VAZIO; dx,dy=Z.X[j]-83,Z.Y[j]-22.4; d=np.hypot(dx,dy); g=np.mod(np.degrees(np.arctan2(dy,dx)),360); n=Z.ruido(1.7,505,2)[j]+(Z.grao[j]-.5)*.3
        for k in range(5): CO(j,(np.abs(g-(200+k*17))<4.2)&(d>1.6)&(d<6.8-(k%2)*1.4)&(n>.30+d*.045),c("e6dcb8"),.42)
        for k in range(22): x,y=74.5+(k*37%131)/10,11.6+(k*53%137)/10; L([(x,y),(x+1.1,y+.35)],.014,"dcd6c4",.5,.40)
    if Z.jan(81,34,11) is not None:      # Observatório: céu apagado no piso
        x,y=80.5,35.4; j=Z.jan(x,y,5.4) or VAZIO; d=np.hypot(Z.X[j]-x,Z.Y[j]-y); n=Z.ruido(.7,561,3)[j]+(Z.grao[j]-.5)*.12
        CO(j,(d+(Z.grao[j]-.5)*.55<4.9+(n-.5)*1.1)&(n+(Z.grao[j]-.5)*.16>.42)&(Z.cor[j][...,2]>Z.cor[j][...,0]-.02),tons(["323d55","3a4661","43506d","4d5a77"],np.clip(Z.ruido(1.7,23,2)[j]*1.2-.1+(Z.grao[j]-.5)*.15,0,.99)),.62)      # a roda do céu: azul-noite gasto sobre a pedra fria
        for r in (1.3,2.4,3.5,4.6): A(x,y,r,.022,"b9a263",.55,.36)
        E=[(78.2,32.6),(79.5,33.6),(81.1,33.2),(82.4,34.3),(81.6,36.0),(79.9,36.8),(78.4,35.8),(83.6,32.9),(84.6,36.4),(77.2,37.4),(80.6,38.2),(76.4,33.9),(82.9,37.9),(80.4,31.2),(77.4,30.6)]
        for a,b_ in ((0,1),(1,2),(2,3),(3,4),(4,5),(5,6),(6,1),(3,7),(4,8),(5,10),(6,9),(0,11),(8,12),(2,13),(13,14)): L([E[a],E[b_]],.013,"8fa3bd",.55,.36)
        for k,(a,b_) in enumerate(E):
            j=Z.jan(a,b_,.3) or VAZIO
            if j is None: continue
            u,w=np.abs(Z.X[j]-a),np.abs(Z.Y[j]-b_); m=(u*w<.0016)&(np.maximum(u,w)<.17); CO(j,m,c("cbb676" if k%3 else "9c8d64"),.78)
    if Z.jan(-10.5,0,6) is not None:      # Eco: ondas de som na laje
        for k,r in enumerate((.9,1.6,2.4,3.3,4.3)):
            for q in range(4+k): a=(q+.13*k)*math.tau/(4+k); e=(a%math.tau,min(a%math.tau+.95-.07*k,math.tau)); A(-10.5,-.25,r,.060,"39413d",.62-.07*k,.10,e,seed=540+k); A(-10.5,-.25,r+.085,.022,"8f988c",.40-.05*k,.20,e,seed=540+k)
    if Z.jan(-20,25.5,8) is not None:      # Catacumbas: salitre escorrido e lajes numeradas
        for x,y in ((-23.5,22),(-21.4,28.6),(-17.6,22.3),(-16.4,28.4),(-19.2,26.6)): M(x,y,1.2,.7,["9d99a6","8a8696"],.42)
        for k in range(6): T(-23.2+k*1.25,24.0+(k%2)*3.6,.75,1.35,"57525f",.42,.0,"8f8a9a")
    if Z.jan(-6,38.5,9) is not None:      # Soterrado: linhas da maré e conchas
        j=Z.jan(-6,38.5,8.5) or VAZIO; q=(Z.X[j]*.9+Z.Y[j]*.55)+(Z.ruido(.30,11,1)[j]-.5)*1.7+(Z.ruido(1.7,23,2)[j]-.5)*.12; n=Z.ruido(1.7,505,2)[j]; CO(j,(Z.X[j]<.5)&(Z.X[j]>-12.5)&(Z.Y[j]>31.5)&(np.mod(q*.55,1)<.060)&(n>.46),c("c2b58f"),.42); CO(j,(Z.X[j]<.5)&(Z.X[j]>-12.5)&(Z.Y[j]>31.5)&(np.mod(q*.55-.065,1)<.30)&(n>.30),c("5a5240"),.20)
        for x,y in ((-3.2,37.6),(-8.0,39.6),(-5.6,36.0),(-9.8,35.0),(-3.8,42.6)): G(x,y,.45,12,["dcd0ae","c9a78c","b9ab88"],2)
    if Z.jan(17.5,37,9) is not None:      # Cisterna: calcário na borda e a roda das ânforas
        j=Z.jan(17.5,37,8.5) or VAZIO; f_=np.maximum(np.maximum(np.abs(Z.X[j]-17.5)-2,np.abs(Z.Y[j]-37)-2),0)
        for x,y in ((16.4,33.8),(19.4,32.6),(18.0,32.6),(17.2,33.1)): A(x,y+.12,.16,.028,"b9bca6",.45,.3); A(x+.32,y+.3,.15,.026,"b9bca6",.38,.4)
        for x,y in ((15.0,35.2),(20.4,35.6),(15.2,39.6),(20.2,39.8)): M(x,y,.8,1.3,["b9bfa8","a7b09c"],.46)
    if Z.jan(5.5,38,9) is not None:      # Comportas: valetas secas, cheias de barro claro
        for p in ([(3,35.4),(3,37.6),(5.4,38.5)],[(7,35.4),(7,37.6),(5.8,38.5)],[(5.6,38.5),(5.2,40.7)],[(8.6,38.2),(6.2,38.5)]): L(p,.135,"564c38",.62,.0); L(p,.095,"a3946f",.80,.0); L(p,.02,"7d7051",.6,.35)
        A(5.6,38.5,.55,.10,"564c38",.6,.0); M(5.6,38.5,.52,.52,["a3946f","8f8161"],.8,.3)
    if Z.jan(65,34.5,11) is not None:      # Reservatório: uma margem verde, a outra de barro rachado
        j=Z.jan(65,38.5,8.4) or VAZIO; a=rachas(Z.X[j]+(Z.ruido(1.7,23,2)[j]-.5)*.18,Z.Y[j]+(Z.ruido(1.7,505,2)[j]-.5)*.18,.62); z=(Z.Y[j]>36.2+(Z.ruido(.55,11,3)[j]-.5)*3)&(Z.X[j]>56.5)&(Z.X[j]<73.5)&(Z.Y[j]<42.6); CO(j,z,tons(TERRAS["barro"],Z.ruido(.7,31,3)[j]*1.3-.15),.52); CO(j,z&(a<.035),c("6a4c35"),.62); CO(j,z&(a>.035)&(a<.065),c("c0a07c"),.28)
        for x,y in ((60.4,30.4),(68.4,29.6),(63.2,29.2),(71.2,31.8),(58.6,33.4)): M(x,y,1.6,1.0,TERRAS["musgo"][:4],.55)
    if Z.jan(-1,-1,7) is not None:      # Santuário: joelhos, cinza de incenso e a volta dos que rezam
        A(-.75,.5,1.55,.16,["c2b894","b0a682"],.42,.34); M(-2.0,-2.45,.9,.55,["b8ad8c","a79c7b"],.45); G(-2.0,-2.4,.4,20,["8f8a80","6f6a62"],1); P([(-.4,1.2),(-1.2,-1.0),(-1.9,-2.2)],"6f6a55",.5,.2,3); P([(.9,-2.4),(.3,-.6),(.2,1.4)],"6f6a55",.4,.2,5)
    if Z.jan(-7.5,8.5,8) is not None:      # Claustro: o caminho gasto em volta do tanque
        j=Z.jan(-7.5,8.5,6) or VAZIO; d=np.hypot(np.maximum(np.abs(Z.X[j]+7)-1.5,0),np.maximum(np.abs(Z.Y[j]-8)-1.5,0)); n=(Z.ruido(1.7,23,2)[j]-.5)*.5+(Z.grao[j]-.5)*.3; CO(j,(np.abs(d-1.35+n*.6)<.32),tons(["a4946d","b0a07a"],Z.ruido(1.7,505,2)[j]),.58)
    if Z.jan(31.5,24.5,10) is not None:      # Memórias: o contorno claro do que foi levado dali
        for x,y,w,h in ((30,27.7,1.3,.8),(25.6,24.6,.8,1.4),(33.4,27.4,1.3,.7),(35.8,24.6,.8,1.4),(29.0,21.0,1.2,.7),(36.4,21.4,1.2,.8),(27.2,28.4,1.0,.7)): M(x,y,w*.66,h*.72,["d2c5b4","cabda9"],.46,.55); G(x,y+h*.4,w*.5,12,["7c6f62","a3968a"],2); GL(x,y+h*.5+.28,w,.2,"6e605c",.6,.35,.22)
    if Z.jan(34,3.5,8) is not None:      # Armazém: trilhos de arrasto da rua à ponte, com grão caído
        for p in ([(29.8,1.2),(32.4,2.2),(35.6,3.2)],[(35.6,1.6),(35.9,3.4),(36.3,6.0)],[(36.0,5.8),(34.4,7.0),(33.2,8.8)],[(37.8,2.8),(35.8,3.4)]): L(p,.022,"4f3d27",.34,.40,(-.16,.16),some=.8)
        for x,y in ((32.4,2.4),(35.4,3.6),(34.2,6.9),(36.1,5.2)): G(x,y,.55,90,["d6bb78","c9a75a","b8934a"],1); G(x+.3,y+.2,.8,34,["d8c27e","a98a4a","c4a65e"],6,.9)
    if Z.jan(7,23,9) is not None:      # Guarita: formação de treino e o fogo da ronda
        for a in range(5):
            for b_ in range(3): T(8.2+a*.72,25.1+b_*.72,.30,.30,"6d6448",.42,.10)
        M(4.6,21.6,.75,.75,["3f3831","565046"],.62); G(4.6,21.6,.5,20,["3a342e","8a8272"],2)
    if Z.jan(-5.8,23.5,10) is not None:      # Arena do Porteiro: talhos longos e o círculo queimado
        for k in range(15):
            t=k*2.4; r=1.2+(k*7%11)/2.6; x,y=-5.8+r*math.cos(t),23.4+r*math.sin(t)*1.1; a=t+1.2; L([(x,y),(x+1.5*math.cos(a),y+1.5*math.sin(a))],.026,"4e4a40",.62,.16); L([(x+.03,y+.05),(x+1.5*math.cos(a)+.03,y+1.5*math.sin(a)+.05)],.014,"d0cbbb",.5,.2)
        A(-5.8,23.4,3.3,.20,["5a5449","6b6457"],.42,.44)
    if Z.jan(42,26,6) is not None:      # Alcova: cera, tinta e penas gastas
        M(42.4,24.6,.8,.6,["2f2b38","3d3848"],.5); GL(42.6,27.0,1.8,.9,"b7a06a",.55,.45)
    if Z.jan(20.5,12.5,9) is not None: L([(20.5,5.2),(20.5,19.8)],.10,"4d5a3c",.50,.40); L([(20.5,5.2),(20.5,19.8)],.022,"a3ad86",.5,.45,(-.16,.16))      # Aqueduto: o risco de musgo onde a água corria
