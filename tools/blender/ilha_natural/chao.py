"""Chão natural da Ilha do Bennu: a ilha inteira numa imagem só (grama, areia, terra batida, caminho gasto e praia), pixel a pixel.
Uso: blender --background --factory-startup --python tools/blender/ilha_natural/chao.py
Saída: assets/world/ilha_bennu_v1/ chao.png, espuma.png (R distância até a areia, G ruído) e superficie.png (1 px a cada 4: 0 água, 1 areia,
2 grama, 3 terra, 4 laje; lida por tools/blender/arvores_3d/distribuir.gd). A forma da costa é a de scripts/world/isle_layout.gd."""
import math, sys, json
from pathlib import Path
import bpy, numpy as np
RAIZ=Path("D:/Nono_Veu"); sys.path.insert(0,str(RAIZ/"tools/blender/senu_3d2d_v1"))
import senu_rig as R
D=RAIZ/"assets/world/ilha_bennu_v1"; OX,OY,W,H=-2100,2190,2060,1060; RNG=np.random.default_rng(1909)
c=lambda s: np.array([int(s[i:i+2],16)/255 for i in (0,2,4)])
YY,XX=np.mgrid[0:H,0:W]; wx,wy=XX+OX+.5,YY+OY+.5; TX,TY=(wx/48+wy/24)/2,(wy/24-wx/48)/2      # tile contínuo
PIER=(44,59,2,3); RUINAS=(50,66,4,4)
def tema(x,y):
    if PIER[0]<=x<PIER[0]+PIER[2] and PIER[1]<=y<PIER[1]+PIER[3]: return 2
    if RUINAS[0]<=x<RUINAS[0]+4 and RUINAS[1]<=y<RUINAS[1]+4: return 1
    ox,oy=(x-45)/10.5,(y-70)/8.0; a=math.atan2(oy,ox); return 1 if math.hypot(ox,oy)/(1+.12*math.sin(3*a+1)+.07*math.sin(5*a+2))<=1 else 0
T=np.array([[tema(x,y) if 35<=x<57 and 59<=y<78 else 0 for x in range(20,75)] for y in range(45,95)]); ix,iy=np.floor(TX+.5).astype(int),np.floor(TY+.5).astype(int)
t=T[np.clip(iy-45,0,49),np.clip(ix-20,0,54)]; terra,pier=t==1,t==2
def desce(m,n):
    o=m.copy()
    for k in range(1,n+1): o[k:]|=m[:-k]
    return o
def ruido(freq,seed,oit=1):
    """Ruído de valor em tiles, sem período visível."""
    o=np.zeros((H,W)); s=0
    for k in range(oit):
        f=freq*2**k; g=np.random.default_rng(seed+k*77).random((256,256)); a,b=TX*f,TY*f; i,j=np.floor(a).astype(int),np.floor(b).astype(int); u,v=a-i,b-j; u,v=u*u*(3-2*u),v*v*(3-2*v); q=lambda p,r: g[(j+r)%256,(i+p)%256]
        o+=((q(0,0)*(1-u)+q(1,0)*u)*(1-v)+(q(0,1)*(1-u)+q(1,1)*u)*v)*.5**k; s+=.5**k
    return o/s
def dist(m):
    """Distância (em px na horizontal; a vertical conta em dobro, como no chão) até a máscara, em grade de 4×2."""
    a=np.where(m[::2,::4],0.,1e9)
    for _ in range(2):
        n=a.shape[0]; i=np.arange(n); k=(i[:,None]-i[None,:])**2; o=np.empty_like(a)
        for q in range(0,a.shape[1],64): o[:,q:q+64]=(k[:,:,None]+a[None,:,q:q+64]).min(1)
        a=o.T
    a=np.sqrt(a)*4; y,x=np.clip(YY/2-.25,0,a.shape[0]-1.001),np.clip(XX/4-.4,0,a.shape[1]-1.001); i,j=y.astype(int),x.astype(int); u,v=y-i,x-j
    return (a[i,j]*(1-v)+a[i,j+1]*v)*(1-u)+(a[i+1,j]*(1-v)+a[i+1,j+1]*v)*u
bayer=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16; lote=np.random.default_rng(5).random((H//2+1,W//4+1))
grao=bayer[(YY//2)%4,(XX//2)%4]*.5+lote[YY//2,XX//4]*.5; fino=RNG.random((H,W))
# --- costa: primeiro a curva larga (s_raso), que é o limite da água rasa; a areia seca para na borda de colisão (s), senão Senu nadaria sobre ela
corpo=desce(terra,13); fora=dist(corpo); fechado=dist(~(fora<64))>64; fechado|=corpo; miolo_=dist(~fechado)>40; fechado=dist(miolo_)<40; s=dist(fechado)-dist(~fechado); n1,n2=ruido(.55,11,3),ruido(1.7,23,2)
s=s+(n2-.5)*18-np.clip(ruido(.5,19,2)-.42,0,1)*70
SAIDAS=[(53.5,66),(36,68.5),(55,73.5),(36,76.5),(43,77.5)]      # onde Senu sai da água (sea_ladders.gd): uma língua de areia
for x,y in SAIDAS: s=s-26*np.exp(-(((TX-TY-x+y)*48/44)**2+((TX+TY-x-y)*48/44)**2))
longe=dist(terra); s=np.where(terra&(dist(~terra)>16),np.minimum(s,-1),s); s=np.where(longe>34,np.maximum(s,longe-34),s)
dentro=dist(~fechado); s_raso=s
ab=dist(~terra)>16; ab=(dist(ab)<16)|(terra&(dist(~terra)>12)); fe=~(dist(~(dist(ab)<12))<12)      # quinas para fora aparadas, cantos de dentro preenchidos até onde o nadador não chega
s=dist(fe)-dist(~fe)-2.5+(n2-.5)*9; s=np.where(longe>5,np.maximum(s,3),s)
saida=np.max([np.exp(-(((TX-TY-x+y)*48/52)**2+((TX+TY-x-y)*48/52)**2)) for x,y in SAIDAS],0)      # rampa de areia molhada
a=np.zeros((H,W,4)); sup=np.zeros((H,W),np.uint8)
def tons(cores,v): return np.array([c(x) for x in cores])[np.clip((v*len(cores)).astype(int),0,len(cores)-1)]
# --- areia
areia=s<2; v=ruido(.6,31,3)*1.25-.12+(grao-.5)*.22; cor=tons(["a08a5e","a89a70","a89a70","b0a47c","bdad89"],v); quente=ruido(.4,37,2)+(grao-.5)*.12>.63; cor[quente]=tons(["a27d50","ad8a5a","b3935f"],v)[quente]
vento=ruido(.45,41); onda=np.mod(TX*1.9+TY*.7+ruido(.8,43)*1.6,1); tra=(vento>.52)&(ruido(3.2,47)>.42); cor[tra&(onda<.055)]=c("917950"); cor[tra&(onda>.93)&(onda<.985)]=c("c8b98e")
molhada=s+saida*44+(grao-.5)*9>-20; cor[molhada]=tons(["857b58","8c825f","958b67"],v)[molhada]; cor[(s+(grao-.5)*4>-6)&areia]=c("756f54")
# --- grama, terra batida e transições
g=dentro-(74+92*(ruido(.33,51,2)-.5)*2+34*(n1-.5)*2); grama=(g+(grao-.5)*34>0)&areia; vg=ruido(.42,61,3)*1.3-.15+(grao-.5)*.26
cg=tons(["565f3a","5e6840","687247","6f774a","7b7e50","898656"],vg); seca=ruido(.5,67,2)+(grao-.5)*.14>.66; cg[seca]=tons(["7b7e50","8b8656","968c5c"],vg)[seca]; cor[grama]=cg[grama]
barro=(ruido(.36,71,3)+(grao-.5)*.10>.70)&(g>10); cor[barro]=tons(["6d5538","7a6040","866b48","917550"],v)[barro]
def seg(p,q):
    ax,ay=p; bx,by=q; dx,dy=bx-ax,by-ay; k=np.clip(((TX-ax)*dx+(TY-ay)*dy)/(dx*dx+dy*dy),0,1); return np.hypot(TX-ax-k*dx,TY-ay-k*dy)
def ret(x0,y0,x1,y1): return np.hypot(np.maximum(np.maximum(x0-TX,TX-x1),0),np.maximum(np.maximum(y0-TY,TY-y1),0))
pt=lambda x,y: np.hypot(TX-x,TY-y)
CAMINHOS=[([(44.6,61.8),(45.0,63.0),(45.9,64.7),(45.5,66.2),(44.4,67.4),(43.0,68.7)],.62),([(45.6,66.0),(46.9,67.4),(48.6,68.1),(50.2,67.9)],.62),([(43.0,68.9),(42.2,70.3),(41.2,72.2)],.42),([(41.0,72.6),(39.3,72.4),(37.9,72.1)],.34),([(43.6,67.9),(42.3,66.4),(41.4,65.0)],.40),([(52.9,69.2),(53.9,70.5)],.40)]
trilha=np.full((H,W),9.)      # distância até a borda do caminho, em tiles (negativa dentro)
for pts,larg in CAMINHOS:
    for p,q in zip(pts,pts[1:]): trilha=np.minimum(trilha,seg(p,q)-larg)
for x,y,r in ((46,64.7,1.15),(42.5,68.6,.75),(41,64.3,.55),(37.7,72.1,.5),(54,70.7,.6),(41.84,64.9,.5),(40.64,65.6,.5),(40.94,72.7,.6),(41.84,72.9,.45),(50.36,65.7,.6)): trilha=np.minimum(trilha,pt(x,y)-r)
trilha=np.minimum(trilha,ret(43.7,61.7,45.3,62.6)-.1); ruina=ret(49.75,65.75,53.35,69.35)
ARV=[(43.4,66.2),(48.6,72.2),(40.4,73.6),(46.4,70.4),(40,63.6),(49.2,63.8),(38.4,69.2),(38.6,75.4),(51.6,75),(55.4,70.9),(42.6,76.4),(47.6,66.4),(38.6,67.2),(45.6,74.6),(50.2,71.6),(53,73.2),(41.6,70.6)]
raiz=np.min([pt(x,y) for x,y in ARV],0)
chao=np.minimum(trilha,ruina); pisado=(chao+(n2-.5)*.7+(grao-.5)*.35<.16)&areia&~molhada&(raiz>.35); cor[pisado]=tons(["7a6040","866b48","917550","9c8058"],v*.9+.05)[pisado]; volta=pisado&(ruido(1.4,81,2)>.60)&grama; cor[volta]=cg[volta]
sup[areia]=1; sup[grama]=2; sup[(barro|pisado)&~volta]=3
# --- lajes do caminho: soltas, lascadas, com mato na junta
def lajes(len_,row,seed,campo,forca):
    fy=(TY+.5)/row; r=np.floor(fy).astype(int); fx=(TX+.5+np.mod(r,2)*.5*len_)/len_; k=np.floor(fx).astype(int); gx,gy=(k+.5)*len_-.5-np.mod(r,2)*.5*len_,(r+.5)*row-.5
    h=np.random.default_rng(seed).random((8,512,512)); H_=lambda i: h[i,r%512,k%512]
    px,py=np.clip(((gx-gy)*48-OX).astype(int),0,W-1),np.clip(((gx+gy)*24-OY).astype(int),0,H-1)
    vivo=(campo[py,px]+(H_(0)-.5)*forca<0)&(raiz[py,px]>.62)&(s[py,px]<-24)
    u,w=(fx-k)*len_+(H_(1)-.5)*.07,(fy-r)*row+(H_(2)-.5)*.05; borda=np.minimum(np.minimum(u,len_-u),np.minimum(w,row-w)); gasto=.028+.075*np.clip(ruido(5.5,seed+3,2)-.42,0,1)*2+.05*(H_(3)>.72)
    quina=np.minimum(np.minimum(u+w,u+row-w),np.minimum(len_-u+w,len_-u+row-w)); m=vivo&(borda>gasto)&(quina>.10+.22*(H_(4)>.7))
    racha=(H_(5)>.70)&(np.abs((u-len_*.5)*(H_(6)*2-1)*1.4+(w-row*.5)+(ruido(6,seed+9)-.5)*.16)<.016); return m,racha,(r,k),H_
def pinta(m,racha,H_,cores,mus):
    cl=tons(cores,H_(7)*.75+ruido(1.1,91,2)*.3); mm=(ruido(2.6,97,2)+(grao-.5)*.2>mus); cl[mm]=c("737a50")
    up=np.zeros_like(m); up[1:]=m[:-1]; dn=np.zeros_like(m); dn[:-1]=m[1:]; dn2=np.zeros_like(m); dn2[:-2]=m[2:]
    cl[m&~up]=c("a09a7e"); cl[m&~dn]=c("5f6353"); cl[m&racha]=c("565a48"); cor[m]=cl[m]; so=np.zeros_like(m); so[1:]=m[:-1]; so&=~m; cor[so&areia]*=.72; sup[m]=4
m,ra,_,H_=lajes(1.,.5,301,trilha+np.where(ruina<.3,9,0),.62); pinta(m,ra,H_,["7a7b66","81816e","8a8973","77795a","7f8070"],.66); cam=m
# --- piso do altar: o mosaico real do jogo, gasto nas bordas
im=bpy.data.images.load(str(RAIZ/"assets/world/ground_v8/mosaic.png")); mw,mh=im.size; mos=np.array(im.pixels[:],dtype=np.float32).reshape(mh,mw,4)[::-1][...,:3]
tex=mos[np.floor(wy).astype(int)%mh,np.floor(wx).astype(int)%mw]; m,ra,_,H_=lajes(1.,1.,407,ruina-.12,.42)
fy=TY+.5; miolo=ret(50.1,66.1,52.9,68.9)<=0; larga=ruido(2.2,411,2); m2=(m|(miolo&(larga<.70)&(s<-24)))&areia; tx=tex.copy(); up=np.zeros_like(m2); up[:-1]=m2[1:]; tx[m2&~up]=c("5f6353"); cor[m2]=tx[m2]; so=np.zeros_like(m2); so[1:]=m2[:-1]; so&=~m2; cor[so&areia]*=.72; sup[m2]=4; pedra=cam|m2
# --- mato: folhinhas, tufos, capim seco, flores e pedrinhas
def risco(x,y,alt,cl,inc=0):
    for j in range(alt):
        xx,yy=int(x+inc*j*.45),y-j
        if 0<=xx<W and 0<=yy<H and a_ok[yy,xx]: cor[yy,xx]=cl
a_ok=areia.copy(); dens=ruido(.9,121,2); N=60000; px,py=RNG.integers(8,W-8,N),RNG.integers(12,H-4,N); ordem=np.argsort(py)
for i in ordem:
    x,y=int(px[i]),int(py[i])
    if sup[y,x]!=2 or pedra[y,x] or RNG.random()>dens[y,x]*1.5-.15: continue
    k=RNG.random(); risco(x,y,2 if k<.7 else 3,c("7f8653") if k<.45 else c("4c5636") if k<.85 else c("9a9762"),int(RNG.integers(-1,2)))
def tufo(x,y,alt,cores,larg=3):
    for k in range(-larg,larg+1):
        risco(x+k*.8,y+(abs(k)<2),max(2,alt-abs(k)+int(RNG.integers(-1,2))),c(cores[int(RNG.integers(0,len(cores)))]),np.sign(k)*(abs(k)>1))
    for k in range(-larg,larg+1):
        if 0<=y+1<H and a_ok[y+1,int(x+k*.8)] : cor[y+1,int(x+k*.8)]=cor[y+1,int(x+k*.8)]*.78
VERDE=["4c5636","5a653c","6c7647","818855"]; CAPIM=["8b7d4b","a59358","b9a768","776a42"]; moita=ruido(.8,131,2); ptos=[]
for _ in range(4600):
    x,y=int(RNG.integers(20,W-20)),int(RNG.integers(20,H-10))
    if pedra[y,x] or not a_ok[y,x]: continue
    if sup[y,x]==2 and moita[y,x]>.56: ptos.append((y,x,int(RNG.integers(5,9)),VERDE if RNG.random()<.78 else CAPIM,int(RNG.integers(2,4))))
    elif sup[y,x]==1 and s[y,x]<-26 and (g[y,x]>-46) and RNG.random()<.55: ptos.append((y,x,int(RNG.integers(5,9)),CAPIM if RNG.random()<.7 else VERDE,2))
for bx,by in ARV[11:]:      # capim em volta dos arbustos: vira um grupo, não uma peça solta
    for _ in range(12):
        w=RNG.random()*6.28; q=.45+RNG.random()*.55; x,y=int((bx-by)*48-OX+math.cos(w)*q*58),int((bx+by)*24-OY+math.sin(w)*q*29); ptos.append((y,x,int(RNG.integers(5,10)),VERDE if RNG.random()<.8 else CAPIM,3))
for y,x,h_,cs,l_ in sorted(ptos,key=lambda p:p[0]):
    if not pedra[min(H-1,y),x]: tufo(x,y,h_,cs,l_)
canteiro=ruido(.7,141,2)
for _ in range(5200):
    x,y=int(RNG.integers(10,W-10)),int(RNG.integers(10,H-6))
    if sup[y,x]!=2 or pedra[y,x] or canteiro[y,x]<.62 or RNG.random()>.62: continue
    f=c(["dbcfaa","c9a85c","b9785a"][int(canteiro[y,x]*37)%3]); cor[y,x]=f; cor[y,x+1]=f*.86; cor[y+1,x]=c("4c5636")
    if RNG.random()<.4: cor[y-1,x]=f
for _ in range(1500):
    x,y=int(RNG.integers(10,W-10)),int(RNG.integers(10,H-6))
    if sup[y,x] not in (1,3) or pedra[y,x] or RNG.random()>.5: continue
    k=RNG.random(); l_=1+int(k*2.4); cl=c("8c8870") if k<.6 else c("d8cba2") if s[y,x]>-60 else c("77735c"); cor[y,x:x+l_+1]=cl; cor[y+1,x:x+l_+1]=cl*.66
# --- água rasa sobre a areia e recorte do píer
a[...,:3]=cor; a[...,3]=areia; rasa=(~areia)&(s_raso<30); q=np.maximum(s-2,0)/(np.maximum(s-2,0)+np.maximum(30-s_raso,0)+.01); f=np.clip(1-q,0,1); ok=rasa&(f*.95>grao); a[ok]=(*c("4d6f66"),1); ok2=rasa&(f+(grao-.5)*.22>.60); a[ok2]=(*c("6d8268"),1); a[rasa&ok,3]=.62; a[ok2,3]=.80
cp=desce(pier,14)&~terra; a[cp]=0; sup[cp]=0; a[...,3][desce(pier,3)&~terra]=0
D.mkdir(exist_ok=True); R.save_png(a.astype(np.float32),D/"chao.png"); sys.path.insert(0,str(RAIZ/"tools/blender/ilha_natural")); import margem; margem.grava(D,a[...,3],(OX,OY))
e=np.zeros((H,W,4)); faixa=(s>-24)&(s<34)&~desce(pier,16); e[faixa,0]=np.clip((s[faixa]+24)/58,0,1); e[...,1]=ruido(1.3,151,2); e[...,2]=ruido(4.5,153); e[...,3]=faixa; R.save_png(e.astype(np.float32),D/"espuma.png")
z=np.zeros((H//4,W//4,4)); z[...,0]=sup[2::4,2::4]*40/255; z[...,3]=1; R.save_png(z.astype(np.float32),D/"superficie.png")
fundo=np.dstack([np.full((H,W),q) for q in c("1f4a52")]); o=a[...,:3]*a[...,3:]+fundo*(1-a[...,3:]); R.save_png(np.dstack([o,np.ones((H,W))]).astype(np.float32),RAIZ/"tmp/ilha_chao.png")
print("CHAO ok", {n:round(float((sup==i).sum()/(sup>0).sum()),3) for i,n in enumerate(["agua","areia","grama","terra","laje"]) if i}, "borda", float(longe[areia].max()))
