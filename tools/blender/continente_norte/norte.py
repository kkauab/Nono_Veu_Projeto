"""Terra firme ao norte do Porto (docs/CONTINENTE_NORTE.md): dunas, costa oeste em barranco, três estradas, braço do Nilo com papiro e lavoura.
Só desenho, em blocos de 512 px. A costa, as estradas e o rio seguem o mapa do caderno (assets/ui/caderno_v2/esboco_mapa.json, só leitura).
Uso: blender --background --factory-startup --python tools/blender/continente_norte/norte.py [-- --previa]
Entrada: qa/continente_norte/dados.json (levantar.gd) e assets/world/porto_natural_v2 (para emendar na praia). Saída: assets/world/continente_norte_v1/.
Cada ponto do plano tem cor e altura; a vista sobe cada ponto pela altura, de trás para a frente. Luz da esquerda, como no Porto."""
import sys, json, math, time
from pathlib import Path
import numpy as np
RAIZ=Path("D:/Nono_Veu"); sys.path[:0]=[str(RAIZ/"tools/blender/senu_3d2d_v1"),str(RAIZ/"tools/blender/ilha_natural")]
import bpy, senu_rig as R, margem
D=RAIZ/"assets/world/continente_norte_v1"; D.mkdir(parents=True,exist_ok=True); PREVIA="--previa" in sys.argv; t0=time.time()
LADO=512; X0,Y0,W,H=-4096,-1536,8192,1792; F=np.float32
c=lambda s: np.array([int(s[i:i+2],16)/255 for i in (0,2,4)],F)
wx=(np.arange(W)+X0+.5).astype(F)[None,:]; wy=(np.arange(H)+Y0+.5).astype(F)[:,None]
suave=lambda a,b,t: (lambda k:k*k*(3-2*k))(np.clip((t-a)/(b-a),0,1))
BAYER=np.tile(np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]],F)/16+1/32,(H//4,W//4))
def ruido(esc,seed,oit=1,ex=1.,ey=2.,desv=None):
    """Ruído de valor no plano; `esc` é o tamanho da mancha em px. 0 a 1."""
    o=np.zeros((H,W),F); s=0
    for k in range(oit):
        g=np.random.default_rng(seed*31+k).random((256,256)).astype(F); f=2**k/esc; a=wx*ex*f+(0 if desv is None else desv*f); b=wy*ey*f
        a,b=np.broadcast_to(a,(H,W)),np.broadcast_to(b,(H,W)); i,j=np.floor(a).astype(np.int32),np.floor(b).astype(np.int32); u,v=a-i,b-j; u,v=u*u*(3-2*u),v*v*(3-2*v); i&=255; j&=255; i1,j1=(i+1)&255,(j+1)&255
        o+=((g[j,i]*(1-u)+g[j,i1]*u)*(1-v)+(g[j1,i]*(1-u)+g[j1,i1]*u)*v)*.5**k; s+=.5**k
    return o/s
def tons(cs,v): return np.array([c(q) for q in cs],F)[np.clip((v*len(cs)).astype(int),0,len(cs)-1)]
def mistura(m,cor,k,b=None): cor[m]=cor[m]*(1-k)+b*k
# ---------- Porto: tiles, costa e o que já está pintado
dados=json.load(open(RAIZ/"qa/continente_norte/dados.json",encoding="utf8")); mapa=json.load(open(RAIZ/"assets/ui/caderno_v2/esboco_mapa.json",encoding="utf8")); Q,SQ=mapa["Q"],mapa["SQ"]
no_mundo=lambda f: [(f[i]/Q*48,f[i+1]/Q/SQ*24) for i in range(0,len(f),2)]
tx=np.floor((wx/48+wy/24)/2+.5).astype(np.int32); ty=np.floor((wy/24-wx/48)/2+.5).astype(np.int32); g=np.zeros((400,400),np.uint8)
for x,y in dados["terra"]: g[y+150,x+150]=1
for x,y in dados["tiles"]:
    if x<130 and y<150: g[y+150,x+150]=2
T=g[np.clip(ty+150,0,399),np.clip(tx+150,0,399)]; del tx,ty
P=np.zeros((H,W,4),F); porto=json.load(open(RAIZ/"assets/world/porto_natural_v2/porto.json",encoding="utf8"))
for i,j,cx,cy in porto["blocos"]:
    a,b=porto["canto"][0]+i*porto["lado"]+cx-X0,porto["canto"][1]+j*porto["lado"]+cy-Y0
    if b>=H: continue
    im=bpy.data.images.load(str(RAIZ/f"assets/world/porto_natural_v2/chao_{i}_{j}.png")); w,h=im.size; q=np.array(im.pixels[:],dtype=F).reshape(h,w,4)[::-1]; h=min(h,H-b); P[b:b+h,a:a+w]=q[:h]; bpy.data.images.remove(im)
# costa como função de x: a oeste e a leste, a do caderno; no meio, a beira norte do Porto
costa=no_mundo(mapa["coast"]); corte=next(i for i,p in enumerate(costa) if p[0]>-2300); oeste=[p for p in costa[:corte+1] if p[0]<-2400]+[(-2240,-247)]
leste=[(3692,-98),(3745,-134),(3805,-204),(3900,-318),(4000,-420),(4104,-530),(4400,-700)]
col=(np.arange(W)+X0+.5).astype(F); topo=np.where((T>0).any(0),np.argmax(T>0,0)+Y0,9e3).astype(F); XO,XL=-2240,3692
o1=np.random.default_rng(3).random(600)*2-1; on=np.interp(col,np.linspace(X0,X0+W,600),o1)*7+np.interp(col,np.linspace(X0,X0+W,120),np.random.default_rng(4).random(120)*2-1)*10
yc=np.where(col<XO,np.interp(col,[p[0] for p in oeste],[p[1] for p in oeste])+on*np.clip((XO-col)/120,0,1),np.where(col>XL,np.interp(col,*zip(*leste))+on*.8*np.clip((col-XL)/120,0,1),topo)).astype(F)
lim=yc+np.where((col>=XO+40)&(col<=XL-60),np.where(col>3380,60,70),0)      # reentrâncias da beira do Porto também viram terra
C=(wy<lim[None,:])&(T==0); FIRME=C.copy(); ycs=np.where(col<XO,np.interp(col,[p[0] for p in oeste],[p[1] for p in oeste]),np.where(col>XL,np.interp(col,*zip(*leste)),yc)).astype(F)
# ---------- distâncias no plano (y vale o dobro)
def longe(m,passo=8):
    """Distância de cada ponto até `m`, em px do plano, medida numa grade de 8 px e suavizada."""
    b=m.reshape(H//passo,passo,W//passo,passo).any((1,3)); h,w=b.shape; inf=1e6; e=np.where(b,0,inf).astype(F)
    for k in range(1,w): e[:,k]=np.minimum(e[:,k],e[:,k-1]+passo)
    for k in range(w-2,-1,-1): e[:,k]=np.minimum(e[:,k],e[:,k+1]+passo)
    e=np.minimum(e,6e3)**2; o=e.copy()
    for d in range(1,h):
        q=(d*passo*2.)**2
        if q>3.6e7: break
        o[d:]=np.minimum(o[d:],e[:-d]+q); o[:-d]=np.minimum(o[:-d],e[d:]+q)
    o=np.sqrt(o); xs=np.clip((np.arange(W)+.5)/passo-.5,0,w-1.001); ys=np.clip((np.arange(H)+.5)/passo-.5,0,h-1.001); i,j=xs.astype(int),ys.astype(int); u,v=(xs-i).astype(F)[None,:],(ys-j).astype(F)[:,None]
    return ((o[j][:,i]*(1-u)+o[j][:,i+1]*u)*(1-v)+(o[j+1][:,i]*(1-u)+o[j+1][:,i+1]*u)*v).astype(F)
d_porto=longe(T>0); d_cont=longe(C); d_piso=longe(T==2); d_mar=longe((T==0)&~C)
def trilha(pts,raio):
    """Distância com sinal até uma linha e o comprimento andado, só perto dela."""
    d=np.full((H,W),9e3,F); lado=np.zeros((H,W),F); s=np.zeros((H,W),F); an=0.
    for (ax,ay),(bx,by) in zip(pts,pts[1:]):
        x0,x1=int(max(min(ax,bx)-raio-X0,0)),int(min(max(ax,bx)+raio-X0,W)); y0,y1=int(max(min(ay,by)-raio/2-Y0,0)),int(min(max(ay,by)+raio/2-Y0,H)); dx,dy=bx-ax,(by-ay)*2; L=math.hypot(dx,dy)
        if x1>x0 and y1>y0:
            q=(slice(y0,y1),slice(x0,x1)); px,py=wx[:,x0:x1]-ax,(wy[y0:y1]-ay)*2; k=np.clip((px*dx+py*dy)/(L*L),0,1); e=np.hypot(px-k*dx,py-k*dy); m=e<d[q]; d[q][m]=e[m]; lado[q][m]=(np.sign(px*dy-py*dx)*e)[m]; s[q][m]=(an+k*L)[m]
        an+=L
    return d,lado,s
def curva(p,n=10):
    p=np.array(p,float); q=np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]]); o=[]
    for i in range(1,len(q)-2):
        for t in np.arange(n)/n: a,b,e,f=q[i-1:i+3]; o.append(tuple(.5*(2*b+(e-a)*t+(2*a-5*b+4*e-f)*t*t+(3*b-a-3*e+f)*t**3)))
    return o+[tuple(p[-1])]
ESTRADAS={"alexandria":curva([(1664,-902),(1680,-932),(1700,-985),(1700,-1060),(1676,-1140),(1610,-1235),(1500,-1330),(1400,-1430),(1352,-1540)]),
 "caravanas":curva([(3106,-186),(3120,-214),(3141,-262),(3150,-330),(3196,-404),(3300,-470),(3440,-540),(3620,-640),(3850,-775),(4110,-920)]),
 "deserto":curva([(-1392,-222),(-1436,-240),(-1500,-258),(-1580,-262),(-1700,-288),(-1824,-316),(-2050,-392),(-2360,-500),(-2736,-619),(-3264,-735),(-3984,-852),(-4110,-866)])}
RIO=curva([(4110,-700),(3960,-520),(3830,-390),(3720,-318),(3648,-268),(3634,-222),(3676,-178),(3744,-140),(3820,-84)])
E={k:trilha(v,190) for k,v in ESTRADAS.items()}; d_est=np.minimum.reduce([e[0] for e in E.values()]); d_rio,lado_rio,s_rio=trilha(RIO,420)
print("campos",round(time.time()-t0),"s",flush=True)
n1,n2,n3=ruido(300,1,3),ruido(90,2,2),ruido(26,3,2); grao=np.random.default_rng(9).random((H,W)).astype(F)
larg_rio=42+(ruido(130,5,2)-.5)*26; agua=(d_rio<larg_rio)&FIRME; C&=~agua
# ---------- alturas: dunas compridas de crista curva, mais baixas perto do Porto, da estrada, do rio e da costa
d_costa=d_mar; d_c2=np.where(col[None,:]<XO,np.maximum((ycs[None,:]-wy)*2,0),9e3).astype(F)
amp=suave(14,190,d_porto)*suave(24,120,d_est)*suave(120,330,d_rio)*suave(30,210,d_costa)
def duna(lam,seed,ang,frente=.70):
    """Onda de areia: sobe devagar do lado do vento (esquerda) e cai rápido do outro."""
    v=ruido(lam*1.7,seed,2)*lam*2.1+ruido(lam*.5,seed+1)*lam*.14; f=np.mod((wx*math.cos(ang)+wy*2*math.sin(ang)+v)/lam,1).astype(F); s=np.where(f<frente,f/frente,(1-f)/(1-frente)); return s*s*(3-2*s),f
# cristas quase de lado, uma atrás da outra; a altura vai e volta, para cada duna ter começo e fim
g1,_=duna(400,21,1.02,.66); g2,_=duna(215,25,.74,.68); m1=suave(.36,.66,ruido(430,29,2)); m2=suave(.42,.68,ruido(260,31,2)); hh=amp*(g1*(5+34*m1)+g2*(2+15*m2)+n1*16)
# duna que avançou sobre a estrada do deserto, logo atrás do muro
lado_=(wx+1440)+2*(wy+240)      # negativo do lado de fora do muro da Descida do Eco
ang=np.hypot((wx+1556+(n2-.5)*46)/132,((wy+272)*2+(n1-.5)*60+(wx+1556)*.30)/98); av=np.clip(1-ang**2,0,1)*suave(-18,-74,lado_); hh+=36*av**.8
hh+=5*suave(40,10,np.abs(d_rio-larg_rio-24))*suave(20,80,d_porto)*suave(20,70,d_mar)*(d_rio<200)      # dique baixo do rio
hh*=C|(T>0)
luz_h=hh.copy(); BAR=np.clip((XO-90-col)/170,0,1)*(17+3.5*np.sin(col/210.)+2*np.sin(col/77.+1)); hh+=BAR[None,:]*(col[None,:]<XO)*suave(0,10,d_c2)*C      # barranco da costa oeste
# ---------- cores
gx=np.gradient(luz_h,axis=1); gy=np.gradient(luz_h,axis=0)/2; nz=1/np.sqrt(1+(gx*1.9)**2+(gy*1.9)**2); luz=(gx*1.9*.62*1+gy*1.9*.30*-1+.72)*nz
AREIA=["7f6c48","8f7b52","a08a5e","ab9767","b5a274","beac7f","c9b98f","d3c59f"]
v=.50+.13*suave(.05,.5,av)+(luz-.72)*.90+(n2-.5)*.14+(n1-.5)*.16+(BAYER-.5)*.085; cor=tons(AREIA,np.clip(v,0,.999))
# ondinhas do vento, só do lado que sobe
on_=np.mod((wx*.93+wy*.9+ruido(190,33,2)*70)/15,1); rip=(on_<.10)&(ruido(150,35,2)>.50)&(luz>.64)&(amp>.25); cor[rip]=cor[rip]*.90; rip=(on_>.90)&(on_<.98)&(ruido(150,35,2)>.50)&(luz>.70)&(amp>.25); cor[rip]=np.minimum(cor[rip]*1.06,1)
# junto do Porto: a mesma terra batida e o mato seco da terra de fora, sumindo na areia
perto=np.clip(1-d_porto/270,0,1); br=(perto*.66+(n1-.5)*.9+(n2-.5)*.35+(BAYER-.5)*.10>.42)&(amp<.8)&(av<.05+BAYER*.1); cor[br]=tons(["86704b","917a53","9b855c","a48f65"],np.clip(.5+(n3-.5)*.9+(luz-.72)*.6+(BAYER-.5)*.2,0,.999))[br]
ver=(perto*.35+(ruido(210,41,3)-.5)*1.5+(BAYER-.5)*.16>.40)&(amp<.9)&(av<.05+BAYER*.1); cor[ver]=tons(["747a4c","828353","8f8a59","9a8f5e"],np.clip(.5+(n3-.5)*1.1+(luz-.72)*.5,0,.999))[ver]
# vale do rio: grama, lama e lavoura
val=suave(330,120,d_rio+(n2-.5)*110); vg=(val+(BAYER-.5)*.26-suave(90,20,d_porto+(n2-.5)*60)>.5)&C; cor[vg]=tons(["56613a","5f6b40","6c7648","7a8150","868955"],np.clip(.5+(n3-.5)*1.2+(n2-.5)*.5+(BAYER-.5)*.15,0,.999))[vg]
lam=(d_rio<larg_rio+12+(n3-.5)*18)&C; cor[lam]=tons(["4f4a35","5c553c","6a6044"],np.clip(n3+(BAYER-.5)*.2,0,.999))[lam]
LAV=np.zeros((H,W),bool); X_,Y_=(wx/48+wy/24)/2,(wy/24-wx/48)/2
for x0,y0,x1,y1,sent in ((29.6,-44.6,32.3,-42.9,0),(29.9,-42.5,32.4,-41.2,1),(26.9,-46.8,29.2,-45.0,1),(29.5,-48.2,31.6,-45.2,0),(27.2,-50.4,29.0,-47.4,0)):
    m=(X_>x0)&(X_<x1)&(Y_>y0)&(Y_<y1)&C&(d_est>46)&(d_rio>larg_rio+12); e=np.minimum(np.minimum(X_-x0,x1-X_),np.minimum(Y_-y0,y1-Y_)); vala=m&(e<.10); f=np.mod((X_ if sent else Y_)*5.2,1); pl=m&~vala
    LAV|=m; cor[pl]=tons(["5b4a31","66543a"],np.clip(n3,0,.999))[pl]; q=pl&(f<.62)&(n3+(grao-.5)*.5>.30); cor[q]=tons(["55703a","67813f","7f9549","98a457"] if sent else ["6b7a3c","85904a","a09f55","b7ac60"],np.clip(f/.62*.7+(grao-.5)*.3+.15,0,.999))[q]; cor[vala]=tons(["4b5a4e","55685c"],n3)[vala]; hh[m]*=.2
# estradas: terra batida clara, dois sulcos de roda, passos e pedrinhas na beira
for nome,(d,lado,s) in E.items():
    lg=27+(ruido(60,51,2)-.5)*13; som=np.clip(1-36*av**.8/7,0,1) if nome=="deserto" else 1.; est=(d<lg+(BAYER-.5)*9)&(C|(T==1))&(np.broadcast_to(som,(H,W))>BAYER)
    cor[est]=tons(["98825a","a48d63","b09a6e","bba87c"],np.clip(.62-d/70+(n3-.5)*.6+(BAYER-.5)*.2,0,.999))[est]
    bei=(np.abs(d-lg)<2.2)&est&(n3>.44); cor[bei]=c("8b7650")
    sul=est&(np.abs(np.abs(lado+(n2-.5)*5)-11.5)<1.7)&(ruido(48,53,2)>.47); cor[sul]=tons(["7a6643","87714b"],n3)[sul]; cl=est&(np.abs(np.abs(lado+(n2-.5)*5)-14.4)<1.0)&(ruido(48,53,2)>.60); cor[cl]=c("c6b58b")
    G=np.random.default_rng(len(nome)); pts=ESTRADAS[nome]
    for (ax,ay),(bx,by) in zip(pts,pts[1:]):
        L=math.hypot(bx-ax,by-ay)
        for q in range(int(L/5)):
            t=G.random(); lt=G.choice([-5,-3,3,5,0,19,-19])+G.normal(0,1.2); nxx,nyy=-(by-ay)/L,(bx-ax)/L; x,y=int(ax+(bx-ax)*t+nxx*lt-X0),int(ay+(by-ay)*t+nyy*lt*.5-Y0)
            if 2<x<W-3 and 2<y<H-3 and est[y,x]: cor[y,x:x+2]=c("7d6845"); cor[y+1,x:x+1]=c("bba87c")
print("cores",round(time.time()-t0),"s",flush=True)
# ---------- ao longe: mais claro e com menos contraste, em faixas de grão
lg_=np.clip((d_piso-330)/1500,0,1)*.62; nivel=np.floor(lg_*14+BAYER)/14; medio=c("c4b896"); cor=cor*(1-nivel[...,None])+medio*nivel[...,None]
# ---------- emenda com a praia do Porto: a areia nova entra por cima da faixa molhada e some em grãos
sobre=(T==1)&(P[...,3]>.02)&(d_cont<58+(n2-.5)*46); peso=suave(60,18,d_cont+(n2-.5)*40); claro=sobre&(P[...,3]>.95)
entra=(T==1)&((peso>BAYER)|((P[...,3]<.95)&(d_cont<90))|((d_est<34)&(np.broadcast_to(wy,(H,W))<0)&(d_est<27+(BAYER-.5)*10)))
entra&=(d_mar>34+n2*70)|(P[...,3]<.95)&(d_mar>20)
duna_=(T==1)&(36*av**.8>1.2+BAYER*2.4)&(d_piso>30); entra|=duna_
cob=C|entra; hh=np.where(cob,hh,0)
tom=np.where(P[...,3:4]>.95,P[...,:3],cor); m=entra&~duna_&(d_est>30)&(P[...,3]>.95); cor[m]=(cor*.62+tom*.38)[m]
# ---------- projeção: cada ponto sobe pela altura, de trás para a frente
S=np.zeros((H,W,4),F); xs=np.arange(W)
for r in range(H):
    m=cob[r]
    if not m.any(): continue
    q=xs[m]; a=r-np.rint(hh[r,m]).astype(int)
    for k in range(5):
        t=np.clip(a+k,0,H-1); ok=(a+k<=r); S[t[ok],q[ok],:3]=cor[r,q[ok]]; S[t[ok],q[ok],3]=1
# barranco: camadas de terra e pedra, do alto até a linha da colisão
fa=np.random.default_rng(12); cam=np.interp(col,np.linspace(X0,X0+W,1400),fa.random(1400)*3).astype(F)
for x in range(int(XO-X0)):
    b=int(round(BAR[x]+0)); y=int(round(yc[x]-Y0))
    if b<3: continue
    for k in range(b+1):
        yy=y-b+k
        if 0<=yy<H:
            q=(k+cam[x])/(b+1); cc="c9b98f" if k==0 else ["9d8a62","8a7550","a28f6a","75623f","5f5237"][min(int(q*5),4)]
            if (int(k+cam[x]*1.7)%6==0) and k>1: cc="6b5a3b"
            S[yy,x,:3]=c(cc)*(1-.10*((x//3+k)%5==0)); S[yy,x,3]=1
# ---------- o que fica em pé: pedras, capim, tamargueiras e papiro (nada disso é pisável)
def bloco(x,y,r,cs=("5f5440","7d7156","988b6c","b3a685","c6bb9b"),nev=0.):
    a,b=int(r*1.25)+2,int(r)+2; yy,xx=np.mgrid[-b:b+1,-a:a+1]; G=np.random.default_rng(int(x*7+y*13)&0xffff); px,py=xx/(r*1.12),(yy+.12*r)/(r*.80); fc=np.arctan2(py,px); q=np.hypot(px,py)*(1+.10*np.sin(fc*3+G.random()*6)+.07*np.sin(fc*5+G.random()*6)); m=q<1; lz=np.clip(.55-px*.38-py*.46+(G.random(m.shape)-.5)*.10,0,.999); lz=np.floor(lz*5)/5
    pinta(x,y,yy,xx,m,tons(cs,lz),nev); o=(q>=1)&(q<1+1.25/max(r*.8,1)); pinta(x,y,yy,xx,o&(yy>-b),np.broadcast_to(c("40382a"),(*m.shape,3)),nev,.85)
def pinta(x,y,yy,xx,m,cs,nev=0.,k=1.):
    ys,xs_=yy[m]+int(y-Y0),xx[m]+int(x-X0); ok=(ys>=0)&(ys<H)&(xs_>=0)&(xs_<W); q=cs[m][ok]*(1-nev)+medio*nev; ys,xs_=ys[ok],xs_[ok]; S[ys,xs_,:3]=S[ys,xs_,:3]*(1-k)*(S[ys,xs_,3:4]>0)+q*(k if k==1 else np.where(S[ys,xs_,3:4]>0,k,1)); S[ys,xs_,3]=1
def capim(x,y,G,nev):
    for k in range(int(5+G.random()*5)):
        a=G.normal(0,1.6); al=int(4+G.random()*5); inc=a*.28+G.normal(0,.12); q=c(["6f6a40","857d4e","9a9160","aea36f"][G.integers(4)])*(1-nev)+medio*nev
        for t in range(al):
            i,j=int(y-Y0)-t,int(x-X0+a+inc*t)
            if 0<=i<H and 0<=j<W and S[i,j,3]>0: S[i,j,:3]=q*(.80+.05*t)
def tamargueira(x,y,G,nev,t=1.):
    yy,xx=np.mgrid[-6:7,-16:17]; m=(xx/15)**2+((yy)/5)**2<1; pinta(x+7,y+1,yy,xx,m,np.broadcast_to(c("7d6c49"),(*m.shape,3)),nev,.45)
    for k in range(3):      # troncos finos e tortos
        a=G.normal(0,.35);
        for q in range(int(17*t)):
            i,j=int(y-Y0)-q,int(x-X0+a*q+math.sin(q*.4+k)*1.1)
            if 0<=i<H and 1<=j<W-1: S[i,j-1:j+1,:3]=[c("4f3f2c")*(1-nev)+medio*nev,c("7a6345")*(1-nev)+medio*nev]; S[i,j-1:j+1,3]=1
    tufos=sorted([(G.normal(0,8.5*t),-(17+abs(G.normal(0,7)))*t,(5.5+G.random()*4.5)*t) for _ in range(13)],key=lambda q:q[1])
    for dx,dy,r in tufos:
        b=int(r)+3; yy,xx=np.mgrid[-b:b+1,-b:b+1]; q=np.hypot(xx/1.15,yy/.82)+(G.random(xx.shape)-.5)*3.0; m=q<r; lz=np.clip(.52-xx/r*.26-yy/r*.40+(G.random(xx.shape)-.5)*.34,0,.999); pinta(x+dx,y+dy,yy,xx,m,tons(["3f4a35","53603f","68744c","7f885b","98a06e"],lz),nev)
papiros=bpy.data.images.load(str(RAIZ/"assets/world/ilha_ibis_v1/papiros.png")); pw,ph=papiros.size; PAP=np.array(papiros.pixels[:],dtype=F).reshape(ph,pw,4)[::-1]
def carimbo(x,y,q,pe,nev):
    m=q[...,3]>.5; ys,xs_=np.nonzero(m); i,j=ys+int(y-Y0)-pe[1],xs_+int(x-X0)-pe[0]; ok=(i>=0)&(i<H)&(j>=0)&(j<W); S[i[ok],j[ok],:3]=q[ys[ok],xs_[ok],:3]*(1-nev)+medio*nev; S[i[ok],j[ok],3]=1
buraco=cob&(S[...,3]==0); S[buraco,:3]=cor[buraco]; S[buraco,3]=1
G=np.random.default_rng(77); fila=[]; nev_de=lambda j,i: float(nivel[j,i])*.9
dens=ruido(230,61,2); dens2=ruido(330,63,2)
for _ in range(15000):
    x,y=G.uniform(X0+20,X0+W-20),G.uniform(Y0+60,Y0+H-4); i,j=int(x-X0),int(y-Y0)
    if not (C[j,i] or (entra[j,i] and G.random()<.3)): continue
    if d_est[j,i]<34 or d_rio[j,i]<larg_rio[j,i]+6 or d_costa[j,i]<16: continue
    lav=d_rio[j,i]<330 and val[j,i]>.35; r=G.random(); ds=dens[j,i]
    if r<.24 and ds>.50: fila.append((y,"capim",x))
    elif r<.275 and r>.24 and dens2[j,i]>.60 and not lav: fila.append((y,"pedra",x,2+G.random()**2*8))
    elif r>.275 and r<.305 and ds>.66 and d_porto[j,i]>90 and not lav: fila.append((y,"tam",x,.72+G.random()*.42))
for x in range(X0+40,int(XO)-60,9):      # pé do barranco: pedras caídas
    if G.random()<.60: q=yc[int(x-X0)]; fila.append((q+G.uniform(0,9),"pedra",x+G.uniform(-4,4),2.5+G.random()**1.6*9))
for nome,pts in ESTRADAS.items():      # pedras que marcam a beira da estrada
    for n,(x,y) in enumerate(pts[2::3]):
        for l in (-1,1):
            q=(int(np.clip(y-Y0,0,H-1)),int(np.clip(x-X0,0,W-1)))
            if G.random()<.27 and av[q]<.02: fila.append((y+l*19+G.uniform(-3,6),"pedra",x+l*17+G.uniform(-9,9),1.8+G.random()**2*4.6))
for n,(x,y) in enumerate(RIO):
    for l in (-1,1):
        if math.sin(n*.55+l*1.3)+G.normal(0,.35)<.25: continue      # moitas com vãos: a água aparece
        for _ in range(2):
            u=G.uniform(-14,14); i,j=int(x+u+l*(30+G.uniform(-3,18))-X0),int(y+u*-.3+l*G.uniform(10,20)-Y0)
            if 0<=i<W and 0<=j<H and larg_rio[j,i]-3<d_rio[j,i]<larg_rio[j,i]+44 and (C[j,i] or agua[j,i]) and not LAV[max(j-4,0):j+5,max(i-10,0):i+11].any(): fila.append((j+Y0,"papiro",i+X0,int(G.integers(4)),int(G.integers(3))))
for f in sorted(fila,key=lambda q:q[0]):
    y,tipo,x=f[:3]; i,j=int(np.clip(x-X0,0,W-1)),int(np.clip(y-Y0,0,H-1)); yy=y-hh[j,i]; n=nev_de(j,i)
    if tipo=="capim": capim(x,yy,G,n)
    elif tipo=="pedra": bloco(x,yy-f[3]*.4,f[3],nev=n)
    elif tipo=="tam": tamargueira(x,yy,G,n,f[3])
    else: carimbo(x,yy,PAP[f[4]*96:f[4]*96+96,f[3]*96:f[3]*96+96],(48,88),n)
print("em pe",len(fila),round(time.time()-t0),"s",flush=True)
# ---------- água rasa por cima do mar, na costa oeste e no rio
dy=wy-yc[None,:]; mar_=(T==0)&(S[...,3]==0)&((col[None,:]<XO+4)|(col[None,:]>XL-8))&(dy>=0)&(dy<34)&(d_rio>larg_rio-4); al=np.clip(1-dy/(20+n2*16),0,1); al*=suave(-4,70,d_rio-larg_rio); al=np.floor(al*4+BAYER)/4*.62; m=mar_&(al>0); S[m,:3]=(c("9a8a60")*(al[...,None]/.62)+c("4f6054")*(1-al[...,None]/.62))[m]; S[...,3]=np.where(m,al,S[...,3])
rs=agua&(S[...,3]==0); al=np.clip((d_rio-larg_rio+30)/30,0,1)*np.clip((yc[None,:]-wy)/26+(col[None,:]<XL)*1.,0,1); al=np.floor(al*5+BAYER)/5*.66; S[rs,:3]=(c("7d7152")*al[...,None]+c("46584c")*(1-al[...,None]))[rs]; S[...,3]=np.where(rs,al,S[...,3])
# ---------- gravação
blocos=[]; espumas=[]
for j in range((H+LADO-1)//LADO):
    for i in range(W//LADO):
        q=S[j*LADO:(j+1)*LADO,i*LADO:(i+1)*LADO]
        if (q[...,3]>0).any():
            if q.shape[0]<LADO: q=np.concatenate([q,np.zeros((LADO-q.shape[0],LADO,4),F)])
            R.save_png(q,D/f"chao_{i}_{j}.png"); blocos.append([i,j])
        s=(slice(j*LADO,min((j+1)*LADO,H)),slice(i*LADO,(i+1)*LADO)); xx=col[s[1]]; ok=(xx<XO-20)|(xx>XL+20)
        ds=dy[s]; m=(ds>-24)&(ds<34)&ok[None,:]
        if m.any():
            e=np.zeros((LADO,LADO,4),F); h=ds.shape[0]; e[:h,:,0]=np.clip((ds+24)/58,0,1); e[:h,:,1]=n1[s]; e[:h,:,2]=n3[s]; e[:h,:,3]=m; R.save_png(e[::2,::2],D/f"espuma_{i}_{j}.png"); espumas.append([i,j])
margem.grava(D,S[...,3],(X0,Y0))
gt={(x,y) for x,y in dados["terra"]}|{(x,y) for x,y in dados["tiles"]}; longe_=[]
for y in range(-90,90):
    for x in range(-90,90):
        a,b=(x-y)*48-X0,(x+y)*24-Y0
        if 0<=a<W and 0<=b<H and C[b,a] and (x,y) not in gt: longe_.append([x,y])
passo=32; perfil=[[int(col[k]-.5),round(float(yc[k]),1)] for k in range(0,W,passo) if col[k]<XO or col[k]>XL]
json.dump({"canto":[X0,Y0],"lado":LADO,"blocos":blocos,"espumas":espumas,"oeste":[p for p in perfil if p[0]<XO]+[[XO,round(float(yc[int(XO-X0)]),1)]],"leste":[p for p in perfil if p[0]>XL],
 "estradas":{k:[[round(x),round(y)] for x,y in v[::5]] for k,v in ESTRADAS.items()},"tiles":longe_},open(D/"norte.json","w",encoding="utf8"))
v=S[::2,::2].copy(); f=v[...,3:4]; v[...,:3]=v[...,:3]*f+c("1f4c5a")*(1-f); q=P[::2,::2]; m=(S[::2,::2,3]==0); v[m,:3]=(q[...,:3]*q[...,3:4]+c("1f4c5a")*(1-q[...,3:4]))[m]; v[...,3]=1; R.save_png(v,RAIZ/"tmp/norte/previa.png")
R.save_png(np.concatenate([np.where(S[...,3:4]>0,1,0)*S[...,:3]+(1-np.where(S[...,3:4]>0,1,0))*(P[...,:3]*P[...,3:4]+c("1f4c5a")*(1-P[...,3:4])),np.ones((H,W,1),F)],2)[:,:],RAIZ/"tmp/norte/inteira.png")
print("NORTE ok blocos",len(blocos),"espumas",len(espumas),round(time.time()-t0),"s")
