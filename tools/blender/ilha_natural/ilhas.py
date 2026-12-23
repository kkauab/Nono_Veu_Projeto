"""Chão natural das ilhas de far_isles_layout.gd, com a receita da Ilha do Bennu (chao.py) e a cara de cada uma.
Uso: blender --background --factory-startup --python tools/blender/ilha_natural/ilhas.py -- ibis|wreck
Saída: assets/world/ilha_ibis_v1 ou ilha_recife_v1: chao.png, espuma.png (R distância até a margem, G/B ruído, A faixa), superficie.png (1 px a cada 4:
0 água, 1 areia, 2 musgo, 3 lama ou terra, 4 laje, 5 rocha, 6 poça, 7 face da rocha) e plantas.json (plantas sem colisão).
Lê qa/ilhas_naturais/pecas.json (peças do mapa) só para não pintar poça ou planta sobre elas."""
import math, sys, json
from pathlib import Path
import bpy, numpy as np
RAIZ=Path("D:/Nono_Veu"); sys.path.insert(0,str(RAIZ/"tools/blender/senu_3d2d_v1"))
import senu_rig as R
ID=sys.argv[sys.argv.index("--")+1]; IB=ID=="ibis"
OX,OY,W,H=(-3700,1640,1480,860) if IB else (-150,3170,1520,800)
D=RAIZ/("assets/world/ilha_ibis_v1" if IB else "assets/world/ilha_recife_v1"); RNG=np.random.default_rng(74 if IB else 80)
c=lambda s: np.array([int(s[i:i+2],16)/255 for i in (0,2,4)])
YY,XX=np.mgrid[0:H,0:W]; wx,wy=XX+OX+.5,YY+OY+.5; TX,TY=(wx/48+wy/24)/2,(wy/24-wx/48)/2
# --- forma: a mesma conta de far_isles_layout.gd
if IB: CX,CY,RX,RY,OND,PIER,X0,Y0=12,74,9.6,7.6,[(.13,3,2.2),(.06,5,.4)],(12,64,2,4),-10,50
else: CX,CY,RX,RY,OND,PIER,X0,Y0=80,67,10.5,6.2,[(.10,3,.7),(.08,4,2.9)],(66,66,6,2),55,45
def tema(x,y):
    if PIER[0]<=x<PIER[0]+PIER[2] and PIER[1]<=y<PIER[1]+PIER[3]: return 2
    ox,oy=(x-CX)/RX,(y-CY)/RY; a=math.atan2(oy,ox); return int(math.hypot(ox,oy)/(1+sum(p*math.sin(q*a+r) for p,q,r in OND))<=1)
T=np.array([[tema(x,y) for x in range(X0,X0+50)] for y in range(Y0,Y0+50)]); ix,iy=np.floor(TX+.5).astype(int),np.floor(TY+.5).astype(int)
t=T[np.clip(iy-Y0,0,49),np.clip(ix-X0,0,49)]; terra,pier=t==1,t==2
def desce(m,n):
    o=m.copy()
    for k in range(1,n+1): o[k:]|=m[:-k]
    return o
def ruido(freq,seed,oit=1):
    o=np.zeros((H,W)); s=0
    for k in range(oit):
        f=freq*2**k; g=np.random.default_rng(seed+k*77).random((256,256)); a,b=TX*f,TY*f; i,j=np.floor(a).astype(int),np.floor(b).astype(int); u,v=a-i,b-j; u,v=u*u*(3-2*u),v*v*(3-2*v); q=lambda p,r: g[(j+r)%256,(i+p)%256]
        o+=((q(0,0)*(1-u)+q(1,0)*u)*(1-v)+(q(0,1)*(1-u)+q(1,1)*u)*v)*.5**k; s+=.5**k
    return o/s
def dist(m):
    """Distância em px na horizontal (a vertical conta em dobro) até a máscara, em grade de 4×2."""
    a=np.where(m[::2,::4],0.,1e9)
    for _ in range(2):
        n=a.shape[0]; i=np.arange(n); k=(i[:,None]-i[None,:])**2; o=np.empty_like(a)
        for q in range(0,a.shape[1],64): o[:,q:q+64]=(k[:,:,None]+a[None,:,q:q+64]).min(1)
        a=o.T
    a=np.sqrt(a)*4; y,x=np.clip(YY/2-.25,0,a.shape[0]-1.001),np.clip(XX/4-.4,0,a.shape[1]-1.001); i,j=y.astype(int),x.astype(int); u,v=y-i,x-j
    return (a[i,j]*(1-v)+a[i,j+1]*v)*(1-u)+(a[i+1,j]*(1-v)+a[i+1,j+1]*v)*u
bayer=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16; lote=np.random.default_rng(5).random((H//2+1,W//4+1))
grao=bayer[(YY//2)%4,(XX//2)%4]*.5+lote[YY//2,XX//4]*.5
def tons(cores,v): return np.array([c(x) for x in cores])[np.clip((v*len(cores)).astype(int),0,len(cores)-1)]
def px(x,y): return (x-y)*48-OX,(x+y)*24-OY
pt=lambda x,y: np.hypot(TX-x,TY-y)
def seg(p,q):
    ax,ay=p; bx,by=q; dx,dy=bx-ax,by-ay; k=np.clip(((TX-ax)*dx+(TY-ay)*dy)/(dx*dx+dy*dy),0,1); return np.hypot(TX-ax-k*dx,TY-ay-k*dy)
def ret(x0,y0,x1,y1): return np.hypot(np.maximum(np.maximum(x0-TX,TX-x1),0),np.maximum(np.maximum(y0-TY,TY-y1),0))
def linha(pts,larg): return np.min([seg(p,q) for p,q in zip(pts,pts[1:])],0)-larg
PECAS=[p for p in json.loads((RAIZ/"qa/ilhas_naturais/pecas.json").read_text(encoding="utf8")) if p["ilha"]==ID]
VIVOS=[(p["x"],p["y"]) for p in PECAS if p["classe"]=="interativo" and p["tipo"]!="sea_ladder"]+([(15.5,73.5),(10.5,78.5),(11,77.6),(13.6,79.6)] if IB else [(78,64.6),(84,69.4),(81.6,69.6)])
TODAS=[(p["x"],p["y"]) for p in PECAS]+VIVOS
SAIDAS=[(20.5,70),(4,77.5),(19,77.5),(9,82.5)] if IB else [(79.5,60),(86.5,63),(91,68.5),(73,72.5),(80,72.5)]      # onde Senu sai andando (sea_ladders.gd)
n1,n2=ruido(.55,11,3),ruido(1.7,23,2)
# --- costa: a terra seca para na borda de colisão, como na Ilha do Bennu
longe,perto=dist(terra),dist(~terra)
ab=perto>16; ab=(dist(ab)<16)|(terra&(perto>12)); fe=~(dist(~(dist(ab)<12))<12)
s=dist(fe)-dist(~fe)-(2.5 if IB else 1.6)+(n2-.5)*(9 if IB else 4); s=np.where(longe>5,np.maximum(s,3),s); s=np.where(terra&(perto>16),np.minimum(s,-1),s)
rampa=np.max([np.exp(-(((TX-TY-x+y)*48/52)**2+((TX+TY-x-y)*48/52)**2)) for x,y in SAIDAS],0); boca=np.min([np.hypot((TX-TY-x+y)*48,(TX+TY-x-y)*48) for x,y in SAIDAS],0)
solo=s<2; a=np.zeros((H,W,4)); sup=np.zeros((H,W),np.uint8); cor=np.zeros((H,W,3))
raiz=np.min([pt(x,y) for x,y in TODAS],0)
def contorno(m):
    up=np.zeros_like(m); up[1:]=m[:-1]; dn=np.zeros_like(m); dn[:-1]=m[1:]; return m&~up,m&~dn
def lajes(len_,row,seed,campo,forca,folga=-12):
    fy=(TY+.5)/row; r=np.floor(fy).astype(int); fx=(TX+.5+np.mod(r,2)*.5*len_)/len_; k=np.floor(fx).astype(int); gx,gy=(k+.5)*len_-.5-np.mod(r,2)*.5*len_,(r+.5)*row-.5
    h=np.random.default_rng(seed).random((8,512,512)); H_=lambda i: h[i,r%512,k%512]
    qx,qy=np.clip(((gx-gy)*48-OX).astype(int),0,W-1),np.clip(((gx+gy)*24-OY).astype(int),0,H-1)
    vivo=(campo[qy,qx]+(H_(0)-.5)*forca<0)&(s[qy,qx]<folga)
    u,w=(fx-k)*len_+(H_(1)-.5)*.07,(fy-r)*row+(H_(2)-.5)*.05; borda=np.minimum(np.minimum(u,len_-u),np.minimum(w,row-w)); gasto=.028+.075*np.clip(ruido(5.5,seed+3,2)-.42,0,1)*2+.05*(H_(3)>.72)
    quina=np.minimum(np.minimum(u+w,u+row-w),np.minimum(len_-u+w,len_-u+row-w)); m=vivo&(borda>gasto)&(quina>.10+.22*(H_(4)>.7))
    racha=(H_(5)>.62)&(np.abs((u-len_*.5)*(H_(6)*2-1)*1.4+(w-row*.5)+(ruido(6,seed+9)-.5)*.16)<.016); return m,racha,H_
def placas(tam,seed):
    """Placas de rocha: células irregulares; devolve número da célula e folga até a vizinha."""
    g=np.random.default_rng(seed).random((3,256,256)); u,v=TX/tam+(ruido(2.4,seed+1)-.5)*.35,TY/tam+(ruido(2.4,seed+2)-.5)*.35; i,j=np.floor(u).astype(int),np.floor(v).astype(int)
    d1=np.full((H,W),9.); d2=d1.copy(); n=np.zeros((H,W),int)
    for p in (-1,0,1):
        for q in (-1,0,1):
            ii,jj=(i+p)%256,(j+q)%256; d=np.hypot(u-i-p-.15-.7*g[0,jj,ii],v-j-q-.15-.7*g[1,jj,ii]); m=d<d1; d2=np.where(m,d1,np.minimum(d2,d)); n=np.where(m,ii*256+jj,n); d1=np.where(m,d,d1)
    return n,d2-d1,g[2].T.ravel()[n]
def risco(x,y,alt,cl,inc=0):
    for j in range(alt):
        xx,yy=int(x+inc*j*.45),y-j
        if 0<=xx<W and 0<=yy<H and a_ok[yy,xx]: cor[yy,xx]=cl
def tufo(x,y,alt,cores,larg=3):
    for k in range(-larg,larg+1): risco(x+k*.8,y+(abs(k)<2),max(2,alt-abs(k)+int(RNG.integers(-1,2))),c(cores[int(RNG.integers(0,len(cores)))]),np.sign(k)*(abs(k)>1))
    for k in range(-larg,larg+1):
        q=int(x+k*.8)
        if 0<=y+1<H and 0<=q<W and a_ok[y+1,q]: cor[y+1,q]=cor[y+1,q]*.78
def sorteia(n,ok,raio):
    """Pontos longe das peças, das saídas e uns dos outros. `raio` = (mínimo, máximo) em tiles."""
    o=[]
    for _ in range(9000):
        x,y=int(RNG.integers(20,W-20)),int(RNG.integers(20,H-20)); r=RNG.uniform(*raio); u,v=TX[y,x],TY[y,x]
        if ok[y,x] and raiz[y,x]>r+.5 and boca[y,x]>70+r*48 and all(math.hypot(u-p,v-q)>r+z+.35 for p,q,z in o): o.append((u,v,r))
        if len(o)==n: break
    return o
def campo_pocas(ps,seed):
    e,f_,g_=ruido(2.6,seed,2),ruido(1.1,seed+5,2)-.5,ruido(1.1,seed+6,2)-.5; return np.min([np.hypot((TX-TY-x+y)*.8+f_*2.6*r,(TX+TY-x-y)*1.05+g_*2.6*r)/1.35-r for x,y,r in ps],0)+(e-.5)*.34
extra=[]
if IB:
    v=ruido(.7,31,3)*1.3-.15+(grao-.5)*.24; cor=tons(["4b4534","554d3a","5d5540","675e46","716850"],v)       # lama
    frio=ruido(.45,33,2)+(grao-.5)*.10>.60; cor[frio]=tons(["464a3d","505345","5a5c4b","646552"],v)[frio]; sup[solo]=3
    rego=np.mod(TX*.8-TY*1.5+ruido(.9,43)*1.8,1); m=(ruido(.6,41)>.5)&(ruido(3.4,47)>.40); cor[m&(rego<.06)]=c("423c2e"); cor[m&(rego>.93)&(rego<.985)]=c("7b7258")
    # musgo frio: tapete quebrado, mais cheio no lado leste
    vg=ruido(.5,61,3)*1.35-.18+(grao-.5)*.24; mu=(ruido(.42,51,3)+(grao-.5)*.13+np.clip((TX-12)*.012,-.06,.10)-np.clip((s+34)/60,0,.6)*.5>.475); musgo=solo&mu
    cor[musgo]=tons(["414f3b","4a5941","526246","5c6b4a","687550"],vg)[musgo]; claro=musgo&(ruido(.8,67,2)+(grao-.5)*.12>.67); cor[claro]=tons(["6a7450","77805a"],vg)[claro]; sup[musgo]=2
    # beira de areia cinzenta, estreita, e lama molhada
    fx=s+(n1-.5)*120+(n2-.5)*26+(grao-.5)*14; ar=solo&(fx>-13); cor[ar]=tons(["706a56","7a745f","857d67"],v)[ar]; sup[ar]=1; molh=solo&(s+rampa*34+(grao-.5)*8>-10); cor[molh]=tons(["565443","605d4a","6a6652"],v)[molh]; sup[molh]=1
    # lajes: pátio do templo afundando e a trilha quase coberta
    lingua=np.minimum(linha([(12.9,67.7),(12.6,69.0),(11.6,70.2),(11.0,71.0)],.62),linha([(13.2,73.6),(15.0,73.4),(17.0,75.2),(18.4,75.4)],.5)); lingua=np.minimum(lingua,linha([(14.2,75.8),(14.8,76.6),(15.2,78.2)],.42)); patio=ret(5.55,70.55,13.45,76.45); marca=np.min([pt(x,y)-.85+(n2-.5)*.9 for x,y in ((8.9,72.2),(12.6,72.4),(12.9,75.9),(8.2,76.4),(7.6,75.0),(7.2,73.6))],0)
    pis=(np.minimum(lingua,patio)+(n2-.5)*.9+(grao-.5)*.3<.10)&solo&~molh; cor[pis]=tons(["4d4534","574e3b","615844"],v)[pis]; sup[pis]=3
    im=bpy.data.images.load(str(RAIZ/"assets/world/ground_v8/crypt.png")); mw,mh=im.size; cr=np.array(im.pixels[:],dtype=np.float32).reshape(mh,mw,4)[::-1][...,:3]; tex=cr[np.floor(wy).astype(int)%mh,np.floor(wx).astype(int)%mw]*.80+c("6d6c5c")*.24
    lama=ruido(.62,401,3)+(grao-.5)*.05; funda=lama+np.clip(patio,0,2)*.5+np.where(marca<0,-.3,0)      # lama sobre o pátio, nunca em volta das estelas, da inscrição e do nicho
    m,ra,H_=lajes(1.,1.,407,np.where(patio<.3,-1,9.),.0); mp=(m|(patio<=0)&(ruido(2.2,411,2)<.66))&(funda<.575)&solo&~molh
    tx=tex.copy(); up,dn=contorno(mp); tx[up]=tx[up]*.7+c("a7a591")*.3; tx[dn]=c("3a3c3a"); cor[mp]=tx[mp]; vel=mp&(funda+(grao-.5)*.10>.52); cor[vel]=cor[vel]*.45+c("5a523d")*.55; mm=mp&(ruido(2.4,97,2)+(grao-.5)*.2>.70); cor[mm]=c("55664a"); so=np.zeros_like(mp); so[1:]=mp[:-1]; so&=~mp&solo; cor[so]*=.70; sup[mp]=4
    m,ra,H_=lajes(1.,.5,301,lingua,.55); m&=(ruido(1.5,403,2)<.60)&~mp&~molh&(patio>.1); cl=tons(["62665e","6d7067","777a6f","696b60"],H_(7)*.75+ruido(1.1,91,2)*.3); mm=ruido(2.6,97,2)+(grao-.5)*.2>.60; cl[mm]=c("57674a"); up,dn=contorno(m); cl[up]=c("8f9181"); cl[dn]=c("41453c"); cl[m&ra]=c("454840"); cor[m]=cl[m]; so=np.zeros_like(m); so[1:]=m[:-1]; so&=~m&solo; cor[so]*=.72; sup[m]=4; pedra=mp|m
    # blocos do templo que a lama engoliu: só a face de cima aparece
    for x,y in ((16.2,71.3),(16.0,75.6),(14.2,78.3),(5.2,75.4),(10.6,69.6),(18.0,73.3)):
        g_=RNG.random(); u,w=(TX-x),(TY-y); m=(np.abs(u)<.34+.1*g_)&(np.abs(w)<.17)&(ruido(3.1,501+int(x*9))<.66)&solo&~molh; cl=tons(["7a7a6a","858474"],v); up,dn=contorno(m); cl[up]=c("a2a08a"); cl[dn]=c("45463c"); cor[m]=cl[m]; so=desce(m,2)&~m&solo; cor[so]*=.66; sup[m]=4; pedra|=m
    # poças rasas: água parada cor de barro, com o céu refletido; nunca o azul do mar
    PO=sorteia(5,solo&(perto>50)&~pedra&(patio>.5)&(lingua>.5),(.75,1.05)); PO+=[q for q in sorteia(16,solo&(perto>40)&~pedra&(patio>.4)&(lingua>.4),(.22,.46)) if all(math.hypot(q[0]-x,q[1]-y)>q[2]+z+.3 for x,y,z in PO)]; e=campo_pocas(PO,601); poca=(e<0)&solo&~pedra; umido=(e+(grao-.5)*.16<.20)&(e>=0)&solo&~pedra; cor[umido]=cor[umido]*.60+c("453f30")*.40
    cp=tons(["545846","5a5f4e","626755","6a6f5c"],np.clip(-e*1.5,0,.99)*.55+ruido(1.4,607,2)*.5+(grao-.5)*.12); ceu=ruido(1.0,609,2)+(grao-.5)*.10>.60; cp[ceu&(e<-.08)]=tons(["5f6957","69735f","737c67"],np.clip(-e,0,.99)*.5+(grao-.5)*.5+.25)[ceu&(e<-.08)]; reflexo=(np.mod(wy/9+ruido(.9,611)*2.4,1)<.11)&(ruido(1.5,613)>.62)&(e<-.12); cp[reflexo]=c("98a088"); raso=e+(grao-.5)*.10>-.07; cp[raso]=c("5e5a44")
    barr=np.zeros_like(poca); barr[2:]=poca[2:]&~poca[:-2]; cp[barr]=c("38352a"); cor[poca]=cp[poca]; sup[poca]=6
else:
    v=ruido(.6,31,3)*1.25-.12+(grao-.5)*.22; cor=tons(["a29473","b0a27d","b0a27d","bdb08b","cabf9c"],v); quente=ruido(.4,37,2)+(grao-.5)*.12>.66; cor[quente]=tons(["a88c62","b3986c","bca57a"],v)[quente]; sup[solo]=1
    onda=np.mod(TX*1.2-TY*1.7+ruido(.8,43)*1.6,1); tra=(ruido(.45,41)>.50)&(ruido(3.2,47)>.42); cor[tra&(onda<.055)]=c("93835f"); cor[tra&(onda>.93)&(onda<.985)]=c("d9cfae")
    cas=ruido(.5,71,3)+(grao-.5)*.08>.655; cor[cas&solo]=tons(["8f8468","9b8f70","a69a7a"],v)[cas&solo]       # areia grossa, de concha moída
    molh=solo&(s+rampa*44+(grao-.5)*9>-13); cor[molh]=tons(["857b5e","8f8567","998f70"],v)[molh]; cor[solo&(s+(grao-.5)*4>-4)]=c("736d56")
    # rocha: placas recortadas na beira, abertas em areia onde se sai da água, e línguas para dentro
    n,folga,h_=placas(.80,701); mini,mfolga,mh_=placas(.34,741); centro=np.zeros((H,W)); arco=ruido(.30,705,2); banda=30+120*np.clip(arco-.34,0,1)*2.0; vn=np.bincount(n.ravel(),(s+banda).ravel(),65536)/np.maximum(np.bincount(n.ravel(),minlength=65536),1); vb=np.bincount(n.ravel(),boca.ravel(),65536)/np.maximum(np.bincount(n.ravel(),minlength=65536),1); va=np.bincount(n.ravel(),ruido(.5,709,2).ravel(),65536)/np.maximum(np.bincount(n.ravel(),minlength=65536),1)
    trilha=np.minimum(linha([(71.3,66.5),(73.4,66.0),(75.6,66.6),(77.6,67.2),(79.4,68.9),(81.4,69.9),(84.2,70.0),(87.0,70.6)],.36),linha([(77.4,67.0),(77.6,65.2),(76.4,63.6)],.22)); vt=np.bincount(n.ravel(),trilha.ravel(),65536)/np.maximum(np.bincount(n.ravel(),minlength=65536),1)
    rocha=((vn[n]>0)|(va[n]>.63))&(vb[n]>78)&(vt[n]>.42)&solo&(boca>62); borda=(folga<.022+.05*np.clip(ruido(2.2,711,2)-.40,0,1)*2.2)&(ruido(1.7,712,2)>.34); racha=rocha&borda; fr=rocha&(mfolga<.022)&(ruido(1.3,743,2)>.60)
    # cada placa é um plano inclinado: a luz vem de cima e da esquerda
    gi=np.random.default_rng(747).random((2,65536))*2-1; q_=lambda m_,z_: (np.bincount(m_.ravel(),z_.ravel(),65536)/np.maximum(np.bincount(m_.ravel(),minlength=65536),1))[m_]; lu,lv=wx-q_(n,wx),(wy-q_(n,wy))*2; incl=(lu*gi[0][n]+lv*gi[1][n])/70; mu_,mv_=wx-q_(mini,wx),(wy-q_(mini,wy))*2; incl2=(mu_*gi[1][mini]+mv_*gi[0][mini])/40
    lz=.46+(h_-.5)*.26+incl*.30+incl2*.16+(mh_-.5)*.12+(ruido(.8,713,2)-.5)*.5+(grao-.5)*.12; cl=tons(["524f44","5d594c","68634f","736d58","7e7762","8a826b"],lz); up,dn=contorno(rocha&~borda); luz=up&(ruido(3.1,749)>.38); cl[luz]=c("9a927b"); cl[dn]=c("47463d"); cl[fr]=c("504d41"); fura=(ruido(9,717)>.83)&(ruido(1.2,751)>.5); cl[fura]*=.80; cor[rocha]=cl[rocha]; cor[racha]=c("4a483e"); cheia=racha&(ruido(1.5,719)>.70)&(s<-20); cor[cheia]=tons(["a0926f","ad9f7a"],v)[cheia]; sup[rocha]=5
    alga=rocha&(s+(grao-.5)*10>-11); cor[alga]=cor[alga]*.62+c("4c5a47")*.38; so=desce(rocha,4)&~rocha&solo; cor[so]*=.72
    coral=rocha&~borda&(ruido(.9,731,2)>.60)&(ruido(4.2,733,2)+(grao-.5)*.2>.52)&(s>-120); cor[coral]=tons(["80604f","8f6d5b","9d7d69"],ruido(3,735))[coral]; ponto=coral&(ruido(9,737)>.72); cor[ponto]=c("b89a82")
    # trilha dos náufragos: areia pisada
    pis=(trilha+(n2-.5)*.7+(grao-.5)*.35<.05)&solo&~rocha&~molh; cor[pis]=tons(["9a8a64","a4946d","ae9e77"],v)[pis]
    PO=sorteia(8,rocha&(perto>40)&(trilha>.5),(.26,.52)); e=campo_pocas(PO,601); poca=(e<0)&solo; aro=(e<.07)&(e>=0)&solo; cor[aro]=c("4b4a40"); cl=np.zeros_like(aro); cl[1:]=(e<.07)[:-1]; cor[(e>=.07)&cl&solo]=c("a89f86")
    cp=tons(["6f7f6c","809079","93a087"],np.clip(1+e*2.2,0,.99)*.7+ruido(1.8,607)*.3); br=(np.mod(wy/7+ruido(1.4,611)*2,1)<.15)&(ruido(1.9,613)>.64); cp[br]=c("c0c9b2"); cor[poca]=cp[poca]; sup[poca]=6; pedra=rocha|poca
# --- miudezas
a_ok=solo&(sup!=6)
if IB:
    dens=ruido(.9,121,2)
    for _ in range(26000):
        x,y=int(RNG.integers(8,W-8)),int(RNG.integers(12,H-4))
        if sup[y,x]!=2 or RNG.random()>dens[y,x]*1.5-.15: continue
        k=RNG.random(); risco(x,y,2 if k<.7 else 3,c("6d7a50") if k<.45 else c("3a4733") if k<.88 else c("868a5f"),int(RNG.integers(-1,2)))
    ptos=[]; moita=ruido(.8,131,2); LODO=["3b4a38","485a40","566a48","6d7c52"]; SECO=["7a7350","8e855c","675f43"]; pp=dist(sup==6)
    for _ in range(5200):
        x,y=int(RNG.integers(20,W-20)),int(RNG.integers(20,H-10))
        if pedra[y,x] or not a_ok[y,x] or raiz[y,x]<.22: continue
        if (sup[y,x]==2 and moita[y,x]>.54) or (pp[y,x]<18 and RNG.random()<.8) or (-40<s[y,x]<-8 and moita[y,x]>.46 and boca[y,x]>60): ptos.append((y,x,int(RNG.integers(5,11)),LODO if RNG.random()<.8 else SECO,int(RNG.integers(2,4))))
    for y,x,h1,cs,l_ in sorted(ptos,key=lambda p:p[0]): tufo(x,y,h1,cs,l_)
    for _ in range(900):
        x,y=int(RNG.integers(10,W-10)),int(RNG.integers(10,H-6))
        if sup[y,x] not in (1,3) or RNG.random()>.5: continue
        l_=1+int(RNG.random()*2.4); cl=c("7d7a68") if RNG.random()<.6 else c("918c76"); cor[y,x:x+l_+1]=cl; cor[y+1,x:x+l_+1]=cl*.62
else:
    ptos=[]; SECO=["8b7d4b","a08f57","b9a768","6f6540"]; moita=ruido(.8,131,2)
    for _ in range(2600):
        x,y=int(RNG.integers(20,W-20)),int(RNG.integers(20,H-10))
        if sup[y,x]==1 and s[y,x]<-46 and moita[y,x]>.63 and trilha[y,x]>.2: ptos.append((y,x,int(RNG.integers(4,9)),SECO,int(RNG.integers(2,4))))
    for y,x,h1,cs,l_ in sorted(ptos,key=lambda p:p[0]): tufo(x,y,h1,cs,l_)
    for _ in range(3000):      # conchas e cascalho
        x,y=int(RNG.integers(10,W-10)),int(RNG.integers(10,H-6))
        if sup[y,x]!=1: continue
        k=RNG.random(); praia=s[y,x]>-70
        if k<(.32 if praia else .10): cl=c(["e2d8ba","d3b8a0","c99a80"][int(k*97)%3]); cor[y,x:x+2]=cl; cor[y-1,x]=cl; cor[y+1,x:x+3]=c("8a7c5c")
        elif k<.55: cl=c("8c8268"); cor[y,x:x+2]=cl; cor[y+1,x:x+2]=cl*.7
    # rastro do naufrágio: tábuas, pontas de corda e cacos, do casco ao acampamento, sempre fora das peças
    def tabua(x,y,ang,comp,larg):
        u,v_=(XX-x)*math.cos(ang)+(YY-y)*2*math.sin(ang),-(XX-x)*math.sin(ang)+(YY-y)*2*math.cos(ang); lasca=comp-3*ruido(7,int(x)+900)*2
        m=(np.abs(u)<lasca)&(np.abs(v_)<larg)&solo&(sup!=6)
        if m.sum()<20: return
        so=desce(m,2)&~m&solo; cor[so]*=.62; cl=tons(["5e4630","6d5238","7a5d40"],ruido(3.5,int(y)+950)); veio=np.mod(np.floor(v_/2.2),3)==1; cl[veio]*=.86; up,dn=contorno(m); cl[up]=c("967452"); cl[dn]=c("3f2f22"); cor[m]=cl[m]
        for q in (-.7,.7):
            j,i=int(y+q*comp*math.sin(ang)/2),int(x+q*comp*math.cos(ang))
            if 0<=j<H and 0<=i<W and m[j,i]: cor[j,i]=c("2e241c")
    rastro=linha([(88.4,70.6),(86.0,70.8),(83.4,70.9),(80.8,70.4),(78.0,69.2)],0); feitas=[]
    for _ in range(6000):
        x,y=int(RNG.integers(40,W-40)),int(RNG.integers(30,H-30)); u,w=TX[y,x],TY[y,x]
        if not solo[y,x] or s[y,x]>-22 or raiz[y,x]<.55 or sup[y,x]==6 or boca[y,x]<60: continue
        if RNG.random()>math.exp(-max(0,rastro[y,x])*.9)+.05 or any(math.hypot(u-p,w-q)<.7 for p,q in feitas): continue
        feitas.append((u,w)); k=RNG.random()
        if k<.62: tabua(x,y,RNG.uniform(-1.2,1.2),RNG.uniform(12,27),RNG.uniform(3.4,5.8))
        elif k<.80:
            f,g_=RNG.random()*6,RNG.uniform(7,13)      # ponta de corda
            for q in np.linspace(0,1,70):
                i,j=int(x+(q-.5)*g_*3.2),int(y+math.sin(q*7+f)*g_*.28)
                if solo[j,i]: cor[j,i]=c("b3986a") if int(q*70)%4 else c("86703f"); cor[j+1,i]=c("5d4f38")
        else:
            for _q in range(int(RNG.integers(4,8))):
                i,j=int(x+RNG.normal(0,8)),int(y+RNG.normal(0,4))
                if solo[j,i]: cor[j,i:i+3]=c("a9683f"); cor[j-1,i:i+2]=c("c4845a"); cor[j+1,i:i+3]=c("5e4a36")
        if len(feitas)==38: break
# --- água rasa
a[...,:3]=cor; a[...,3]=solo; pe=np.zeros_like(solo)
if IB:
    r=72*(.55+ruido(.5,801,2)*.9); f=np.clip(1-s/np.maximum(r,8),0,1); m1=~solo&(longe<74)&(f*1.05>grao); a[m1]=(*c("4b6458"),.58); m2=~solo&(f+(grao-.5)*.24>.55); a[m2]=(*c("5b6650"),.74); m3=~solo&(f+(grao-.5)*.2+(n2-.5)*.5>.82); a[m3]=(*c("635f48"),.86)
    # o lago sagrado: borda de pedra e parede funda, água do mapa por baixo
    lago=(ix>=9)&(ix<11)&(iy>=73)&(iy<75); aro=ret(8.5,72.5,10.5,74.5); beira=(aro<.17)&~lago; cl=tons(["7d8078","8a8c80","969789"],ruido(1.6,811,2)); corte=(np.mod(TX*2+.02,1)<.05)&((TY<72.5)|(TY>74.5))|(np.mod(TY*2+.02,1)<.05)&((TX<8.5)|(TX>10.5)); cl[corte]=c("4a4d49"); up,dn=contorno(beira); cl[up]=c("b0af9c"); cl[dn]=c("4a4d49"); mu=ruido(3,813,2)>.66; cl[mu]=c("5d6d4d"); a[beira,:3]=cl[beira]; a[beira,3]=1; sup[beira]=4
    tp=np.zeros((H,W)); 
    for k in range(1,17): tp=np.where((tp==0)&lago&np.vstack([np.zeros((k,W),bool),~lago[:-k]]),k,tp)
    par=(tp>0); cl=tons(["6a6e67","5f635d","535852"],tp/17); junta=(np.mod(tp,7)==0)|(np.mod(XX+(tp//7)*9,18)==0); cl[junta]=c("3f4441"); cl[tp>13]=c("3d524c"); a[lago]=0; a[par,:3]=cl[par]; a[par,3]=1; sup[lago]=0; sup[par]=7
else:
    # recife por baixo d'água: placas e coral que somem no fundo
    r=64*(.5+ruido(.45,801,2)*1.0); f=np.clip(1-s/np.maximum(r,8),0,1); m1=~solo&(longe<70)&(f*.95>grao); a[m1]=(*c("4f7268"),.55); fundo=~solo&(f+(h_-.5)*.7>.42)&(folga>.10)&(boca>70)&(longe<66); a[fundo]=np.dstack([tons(["47574e","50605a","5b6a5b"],h_),np.full((H,W),.66)])[fundo]; m=fundo&(ruido(3.6,733,2)+(grao-.5)*.2>.60); a[m]=(*c("7d6a5c"),.70)
    claro=~solo&(boca<76)&(f+(grao-.5)*.22>.5); a[claro]=(*c("85937a"),.80)
    # beira sudoeste: a linha da colisão é reta; pedras soltas, coral e água rasa por cima dela quebram o traço, sem mexer no chão
    sw=(YY>225+(XX-100)*.36)&(XX<900)&~pier&(boca>70); G=np.random.default_rng(83); ondula=(ruido(.95,821,2)-.5)*46+(ruido(2.6,823,2)-.5)*18; raza=sw&~solo&(s<30+ondula)&(longe<60); a[raza]=(*c("6b8070"),.72); fz=raza&(s+(grao-.5)*10>16+ondula*.7); a[fz]=(*c("557468"),.60)
    cort=sw&solo&(s>-11+ondula*.42)&(s>-16)&(sup==5); a[cort,:3]=tons(["5d6a57","69765f","758068"],ruido(2.8,825,2))[cort]; sup[cort]=1      # a água lambe a rocha: ali ela aparece molhada, verde
    pedras=[]; onde=ruido(.55,835,2)
    for _ in range(20000):      # em grupos: uma grande e as lascas em volta
        x,y=int(G.integers(30,W-30)),int(G.integers(30,H-40))
        if len(pedras)==34: break
        if not sw[y,x] or not (-9<s[y,x]<30) or onde[y,x]<.50: continue
        r=G.uniform(13,24) if G.random()<.38 else G.uniform(5,10)
        if any(math.hypot(x-i,(y-j)*2)<(r+q)*.78 for i,j,q in pedras): continue
        pedras.append((x,y,r))
    solta=np.zeros((H,W),bool)
    for x,y,r in sorted(pedras,key=lambda p:p[1]):
        q=np.random.default_rng(int(x*7+y)).random(16); u,w=XX-x+(n2-.5)*5,(YY-y)*2+(n1-.5)*5; an=(np.arange(6)+q[:6]*.75)*np.pi/3; ds=np.stack([(u*np.cos(k)+w*np.sin(k))/(r*(.62+.55*z)) for k,z in zip(an,q[6:12])]); d=ds.max(0); qual=ds.argmax(0); topo=d<1
        alt=2+int(r*.34); corpo=desce(topo,alt)&~topo; lz=.52-(np.cos(an[qual])+np.sin(an[qual]))*.17*(d>.52)+(ruido(3.1,837,2)-.5)*.35+(grao-.5)*.14; a[topo,:3]=tons(["524f44","5d594c","68634f","736d58","7e7762","8a826b"],lz)[topo]; a[topo,3]=1; a[corpo]=(*c("423f37"),1); pe_=corpo&~desce(topo,max(1,alt-2)); a[pe_,:3]=c("3f5048"); up,dn=contorno(topo); luz=up&(ruido(3.1,749)>.35); a[luz,:3]=c("9a927b"); sup[topo|corpo]=5; solta|=topo|corpo
        if q[12]>.55: k=topo&(ruido(2.2,733,2)+(grao-.5)*.2>.50); a[k,:3]=tons(["80604f","8f6d5b","9d7d69"],ruido(3,735))[k]
        halo=desce(topo|corpo,2)&~topo&~corpo&~solo; a[halo]=(*c("a9b9a0"),.50)
    # a pedra só fica seca dentro da linha da colisão; o que passa dela está debaixo d'água, porque ali o Senu nada
    afund=solta&~desce(terra,1); q=np.clip(s/34,0,1)[...,None]; a[...,:3]=np.where(afund[...,None],a[...,:3]*(.58-.30*q)+c("4f7268")*(.42+.30*q),a[...,:3]); a[afund,3]=(.84-.34*np.clip(s/34,0,1))[afund]; sup[afund]=0
    lamb=afund&desce(solta&~afund,3); a[lamb]=(*c("a9b9a0"),.62); solta&=~afund      # fio de espuma onde a pedra entra na água
    cr_=sw&~solo&~solta&(s>4)&(s<44+ondula)&(ruido(1.1,827,2)>.57)&(ruido(4.4,829,2)+(grao-.5)*.25>.50); a[cr_]=(*c("8a6a5a"),.78); bri=cr_&(ruido(9,831)>.70); a[bri]=(*c("a98672"),.85)
    pe=desce(solo&(sup==5)&~solta,9)&~solo&~pier&~solta; tp=np.zeros((H,W))
    for k in range(1,10): tp=np.where((tp==0)&pe&np.vstack([np.zeros((k,W),bool),solo[:-k]]),k,tp)
    cl=tons(["57544a","4b4a42","403f39"],np.clip(tp/10,0,.99)); cl[(np.mod(XX+(n1*40).astype(int),11)<1)]*=.78; cl[tp>7]=c("3f5048"); a[pe,:3]=cl[pe]; a[pe,3]=1; sup[pe]=7
# --- píer e gravação
cp=desce(pier,14)&~terra; a[cp]=0; sup[cp]=0; a[...,3][desce(pier,3)&~terra]=0
D.mkdir(exist_ok=True); R.save_png(a.astype(np.float32),D/"chao.png")
sys.path.insert(0,str(RAIZ/"tools/blender/ilha_natural")); import margem; margem.grava(D,a[...,3],(OX,OY))
se=s.copy()
if not IB: d9=dist(solo|pe|solta); se=np.where(solo|pe|solta,np.minimum(s,-1),d9-(ruido(1.3,833)-.4)*14*sw)
e=np.zeros((H,W,4)); faixa=(se>-24)&(se<34)&~desce(pier,16)&~pe
if IB: faixa&=ruido(.42,861,2)>.47      # brejo: a onda quase não chega
e[faixa,0]=np.clip((se[faixa]+24)/58,0,1); e[...,1]=ruido(1.3,151,2); e[...,2]=ruido(4.5,153); e[...,3]=faixa; R.save_png(e.astype(np.float32),D/"espuma.png")
z=np.zeros((H//4,W//4,4)); z[...,0]=sup[2::4,2::4]*32/255; z[...,3]=1; R.save_png(z.astype(np.float32),D/"superficie.png")
# --- papiros sem colisão, em moitas densas e ralas, na beira e em volta das poças, sem tapar peça, inimigo nem saída
# quadro = desenho + 4*altura (0 alto, 1 médio, 2 baixo); papiros.png guarda os doze quadros
if IB:
    im=bpy.data.images.load(str(RAIZ/"assets/world/arvores_3d_v1/plantas.png")); pw,ph=im.size; fl=np.array(im.pixels[:],dtype=np.float32).reshape(ph,pw,4)[::-1]; CE=ph; folha=np.zeros((CE*3,CE*4,4),np.float32); ALT=[]
    for n in range(4):
        q=fl[:,(8+n)*CE:(9+n)*CE]; ls=np.where(q[...,3].any(1))[0]; cs=np.where(q[...,3].any(0))[0]; y0,y1,x0,x1=ls[0],ls[-1]+1,cs[0],cs[-1]+1; hh=y1-y0
        for k,(tira,estreita) in enumerate(((0,0),(.30,.12),(.54,.30))):      # tira linhas do meio dos talos e colunas da moita: a copa e o pé ficam inteiros
            r=q[y0:y1]; meio=np.arange(int(hh*.36),int(hh*.90)); fora=set(meio[np.unique(np.linspace(0,len(meio)-1,int(hh*tira)).astype(int))]) if tira else set(); r=r[[z for z in range(hh) if z not in fora]]
            co=np.arange(x0,x1); fc=set(co[np.unique(np.linspace(2,len(co)-3,int(len(co)*estreita)).astype(int))]) if estreita else set(); col=[z for z in co if z not in fc]; r=r[:,col]; xo=x0+len(fc)//2
            folha[k*CE+y1-len(r):k*CE+y1,n*CE+xo:n*CE+xo+len(col)]=r; ALT.append((n,k,len(r)))
    R.save_png(folha,D/"papiros.png")
    pp=dist(sup==6); G=np.random.default_rng(91); INI=[(p["x"],p["y"]) for p in PECAS if p["classe"]=="inimigo"]
    def cabe(x,y,k):
        alto=(74,54,36)[k]; larg=(40,36,30)[k]
        if not (30<x<W-30 and 70<y<H-20) or pier[max(0,y-20):y+20,max(0,x-40):x+40].any() or boca[y,x]<74: return False
        if not (-30<s[y,x]<24 or (solo[y,x] and pp[y,x]<34)) or sup[y,x]==6 or pedra[y,x]: return False
        if any(abs((p-q)*48-OX-x)<larg and -alto<(p+q)*24-OY-y<10 for p,q in VIVOS+INI) or any(math.hypot((p-q)*48-OX-x,((p+q)*24-OY-y)*2)<(44,40,34)[k] for p,q in TODAS): return False
        return all(math.hypot(x-i,(y-j)*2)>min((25,20,15)[k],(25,20,15)[h]) for i,j,_n,h in extra)
    moitas=[]
    for _ in range(60000):
        if len(moitas)==22: break
        x,y=int(G.integers(40,W-40)),int(G.integers(80,H-24)); leste=TX[y,x]-TY[y,x]>-61
        if not (-10<s[y,x]<18 or (solo[y,x] and pp[y,x]<14)) or (not leste and G.random()>.5): continue
        densa=len(moitas)%3==0
        if not cabe(x,y,0 if densa else 1) or any(math.hypot(x-i,(y-j)*2)<(135 if densa or d else 95) for i,j,d in moitas): continue
        moitas.append((x,y,densa)); extra.append((x,y,int(G.integers(0,4)),0 if densa else 1)); falta=(5 if densa else 1)+int(G.integers(0,3)); raio=(62,24) if densa else (92,40)
        for _t in range(260):      # o miolo é alto; a beira da moita baixa até o capim
            if not falta: break
            u,w=G.normal(0,.5,2); i,j=int(x+u*raio[0]),int(y+w*raio[1]); k=min(2,int(abs(np.hypot(u,w))*2.6+G.random()*.7)) if densa else int(G.choice([1,2,2]))
            if cabe(i,j,k): extra.append((i,j,int(G.integers(0,4)),k)); falta-=1
    print("PAPIROS moitas",len(moitas),"alturas",[sum(q[3]==k for q in extra) for k in range(3)],"px",ALT)
    extra=[[n+4*k,round(float(TX[y,x]),3),round(float(TY[y,x]),3)] for x,y,n,k in sorted(extra,key=lambda p:p[1])]
(D/"plantas.json").write_text(json.dumps({"origem":[OX,OY],"celula":CE if IB else 0,"alturas":[a for _n,_k,a in sorted(ALT,key=lambda q:q[0]+4*q[1])] if IB else [],"plantas":extra}),encoding="utf8")
fundo=np.dstack([np.full((H,W),q) for q in c("1f4a52")]); o=a[...,:3]*a[...,3:]+fundo*(1-a[...,3:]); R.save_png(np.dstack([o,np.ones((H,W))]).astype(np.float32),RAIZ/f"tmp/ilha_{ID}.png")
print("ILHA ok",ID,{n:round(float((sup==i).sum()/(sup>0).sum()),3) for i,n in enumerate(["agua","areia","musgo","lama","laje","rocha","poca","face"]) if i},"pocas",[(round(float(x),1),round(float(y),1)) for x,y,_ in PO],"plantas",len(extra))
