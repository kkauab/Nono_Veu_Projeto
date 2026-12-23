"""Chão natural do Porto, amostra dos dois lugares dos prints (Mercado das Cinzas e o fundo do Cais dos Esquecidos).
Cada pixel do plano tem cor e altura; a vista 2:1 sai do mapa de altura, então cais, degraus, muros e canteiros têm face e tapam o que está atrás.
Uso: blender --background --factory-startup --python tools/blender/porto_natural/chao.py
Saída: assets/world/porto_natural_v1/ chao.png, altos.png (o que passa de 4 px, por tile, para ordenar com os atores), espuma.png e amostra.json.
Só desenho: chão pisável, colisão e linha da água vêm de scripts/world/port_layout.gd. Ruas e divisórias: docs/PORTO_NATURAL.md."""
import sys, json
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import numpy as np
RAIZ=Path("D:/Nono_Veu"); sys.path.insert(0,str(RAIZ/"tools/blender/senu_3d2d_v1"))
import senu_rig as R
D=RAIZ/"assets/world/porto_natural_v1"; OX,OY,W,H=240,-190,1640,1040; HMAX,HMIN=34,-27; AGUA=-18
RNG=np.random.default_rng(2212); c=lambda s: np.array([int(s[i:i+2],16)/255 for i in (0,2,4)])
Y0=OY+HMIN-2; GH=H+HMAX-HMIN+6      # o plano tem linhas a mais em cima e embaixo, para as alturas
YY,XX=np.mgrid[0:GH,0:W]; wx,wy=XX+OX+.5,YY+Y0+.5; X,Y=((wx/48+wy/24)/2).astype(np.float32),((wy/24-wx/48)/2).astype(np.float32)
ix,iy=np.floor(X+.5).astype(int),np.floor(Y+.5).astype(int)
# ---------- papel de cada tile
dados=json.load(open(RAIZ/"qa/porto_natural/dados.json")); PX,PY=-30,-45; pap=np.zeros((100,130),np.uint8)
AG,MK,MU,PG,LD,OUT,AQ=0,1,2,3,4,5,6
for x,y,t,s in dados["chao"]:
    s=s.replace("~",""); p=OUT
    if 17<=x<=26 and -5<=y<=4 and s!="aqueduct": p=MK
    elif 20<=x<=22 and y in (-7,-6): p=MK
    elif 27<=x<=28 and -1<=y<=8: p=LD
    elif 16<=x<=33 and -10<=y<=-8: p=PG
    elif 20<=x<=21 and 5<=y<=6 and s=="aqueduct": p=AQ
    if y-PY<100 and x-PX<130: pap[y-PY,x-PX]=p
for x,y,m in dados["terra"]:
    if y-PY<100 and x-PX<130: pap[y-PY,x-PX]=MU if 4<=x<=27 and -7<=y<=-2 else OUT
P=pap[np.clip(iy-PY,0,99),np.clip(ix-PX,0,129)]
def _ruido(f,seed,oit,fat):
    o=0; s=0; xs,ys=X[fat],Y[fat]
    for k in range(oit):
        q=np.float32(f*2**k); g=np.random.default_rng(seed+k*77).random((256,256)).astype(np.float32).ravel(); a,b=xs*q,ys*q; fi,fj=np.floor(a),np.floor(b); u,v=a-fi,b-fj; i,j=fi.astype(np.int32),fj.astype(np.int32); u,v=u*u*(3-2*u),v*v*(3-2*v); z=lambda p,r: g[(((j+r)&255)<<8)|((i+p)&255)]
        o=o+((z(0,0)*(1-u)+z(1,0)*u)*(1-v)+(z(0,1)*(1-u)+z(1,1)*u)*v)*.5**k; s+=.5**k
    return o/s
FATIAS=[slice(i,min(i+90,GH)) for i in range(0,GH,90)]; GRUPO=ThreadPoolExecutor(6); GUARDA={}
def ruido(f,seed,oit=1):
    if (f,seed,oit) not in GUARDA: GUARDA[f,seed,oit]=np.concatenate(list(GRUPO.map(lambda z:_ruido(f,seed,oit,z),FATIAS)))
    return GUARDA[f,seed,oit]
bayer=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16; lote=np.random.default_rng(5).random((GH//2+1,W//4+1)); grao=bayer[(YY//2)%4,(XX//2)%4]*.5+lote[YY//2,XX//4]*.5
def tons(cs,v): return np.array([c(q) for q in cs])[np.clip((v*len(cs)).astype(int),0,len(cs)-1)]
def seg(p,q):
    ax,ay=p; bx,by=q; dx,dy=bx-ax,by-ay; k=np.clip(((X-ax)*dx+(Y-ay)*dy)/(dx*dx+dy*dy),0,1); return np.hypot(X-ax-k*dx,Y-ay-k*dy)
def ret(x0,y0,x1,y1): return np.hypot(np.maximum(np.maximum(x0-X,X-x1),0),np.maximum(np.maximum(y0-Y,Y-y1),0))
pt=lambda x,y: np.hypot(X-x,Y-y); suave=lambda a,b,t: (lambda k:k*k*(3-2*k))(np.clip((t-a)/(b-a),0,1))
n1,n2,n3=ruido(.55,11,3),ruido(1.7,23,2),ruido(4.5,29,2)
# ---------- chão de base: terra batida clara, areia nos cantos, capim onde ninguém pisa
A=np.full((GH,W),-99.); cor=np.zeros((GH,W,3)); face=np.zeros((GH,W),np.uint8)      # face: 0 cantaria do cais, 1 adobe, 2 pedra solta, 3 madeira, 4 a cor do topo
piso=np.isin(P,(MK,PG,LD,AQ)); A[piso|(P==MU)|(P==OUT)]=0
v=ruido(.7,31,3)*1.3-.15+(grao-.5)*.20; cor[:]=tons(["94805a","9d8a62","a5936a","ab9a72","b3a37b"],v)
q=ruido(.45,37,2)+(grao-.5)*.10>.60; cor[q]=tons(["97764d","a07f54","a98a5e"],v)[q]
# ---------- ruas: eixo claro do cais ao Armazém, cruzado pela rua dos Peregrinos ao Aqueduto
eixo=(X-16.5)*.092; r1=np.where((X>16.3)&(X<29),np.abs(Y-eixo)-.98,9.)
eixo2=20.74-.048*Y; r2=np.where((Y<7)&(Y>-11),np.abs(X-eixo2)-.66,9.)
largo=pt(20.72,.39)-1.62; rua=np.minimum(np.minimum(r1,r2),largo)
RUELAS=[([(19.6,-2.5),(19.7,-.7)],.30),([(24.6,-2.5),(24.4,-.6)],.30),([(23.0,-2.6),(22.6,-.7)],.26),([(23.4,3.9),(23.2,1.3)],.36),([(17.9,-.75),(18.0,-.3)],.42),([(18.3,-2.7),(18.6,-.8)],.24),([(18.5,3.9),(19.2,1.2)],.28)]
ruela=np.full((GH,W),9.)
for pts,l in RUELAS:
    for a,b in zip(pts,pts[1:]): ruela=np.minimum(ruela,seg(a,b)-l)
CASAS=[(19.02,-4.51,20.27,-3.48),(24.02,-4.51,25.27,-3.48)]; casa=np.min([ret(*k) for k in CASAS],0)
usado=np.minimum(np.minimum(rua,ruela),casa-.5); batido=(ruela+(n2-.5)*.5+(grao-.5)*.25<0)|((rua+(n2-.5)*.9+(grao-.5)*.4<.34)); cor[batido]=tons(["7d6644","866f4b","8f7853","98825b"],v)[batido]
canto=np.full((GH,W),9.); dentro_mk=P==MK
canto=np.minimum(canto,np.minimum(np.minimum(X-16.5,26.5-X)+np.where(Y>-2.4,9,0),Y+5.5+np.where(np.abs(X-21)<1.6,9,0)))      # distância até as divisórias de cima
mato=dentro_mk&(usado>.55)&(canto+(n1-.5)*2.0+(grao-.5)*.4<.62); vg=ruido(.9,61,3)*1.3-.15+(grao-.5)*.24; cor[mato]=tons(["687247","747a4c","828353","8f8a59"],vg)[mato]
cinza=(np.minimum(pt(24.9,2.1),pt(23.4,-3.8))+(n2-.5)*.7+(grao-.5)*.3<.62)&piso; cor[cinza]=tons(["6f6349","7a6d50","857757"],v)[cinza]
# ---------- lajes
def lajes(u,w,comp,fila,seed,campo,forca,junta=.017,quina_=.09):
    fy=w/fila; r=np.floor(fy).astype(int); h=np.random.default_rng(seed).random((9,512,512)); desl=h[8,r%512,0]*comp; fx=(u+desl)/comp; k=np.floor(fx).astype(int); H_=lambda i: h[i,r%512,k%512]
    corte=(H_(5)-.5)*.0; a,b=(fx-k)*comp,(fy-r)*fila; borda=np.minimum(np.minimum(a,comp-a),np.minimum(b,fila-b)); quina=np.minimum(np.minimum(a+b,a+fila-b),np.minimum(comp-a+b,comp-a+fila-b))
    # a laje fica ou some inteira: o campo é lido perto do centro dela
    du,dw=(k+.5)*comp-desl-u,(r+.5)*fila-w; return dict(H=H_,a=a,b=b,comp=comp,fila=fila,borda=borda-junta-.035*(ruido(5.5,seed+3,2)-.45).clip(0)*(1+H_(3)),quina=quina-quina_*(.25+1.5*(H_(4)>.84)),du=du,dw=dw)
def amostra(campo,L,ex=(1,0),ey=(0,1)):
    dx=L["du"]*ex[0]+L["dw"]*ey[0]; dy=L["du"]*ex[1]+L["dw"]*ey[1]; px=np.clip(np.round(XX+(dx-dy)*48).astype(int),0,W-1); py=np.clip(np.round(YY+(dx+dy)*24).astype(int),0,GH-1); return campo[py,px]
def pinta(m,cl,claro="c9bd97",escuro="6b6148"):
    up=np.zeros_like(m); up[1:]=m[:-1]; dn=np.zeros_like(m); dn[:-1]=m[1:]; cl=cl.copy(); cl[m&~up]=c(claro); cl[m&~dn]=c(escuro); cor[m]=cl[m]; so=np.zeros_like(m); so[1:]=m[:-1]; so&=~m; cor[so]*=.76
def tom_laje(L,cs,extra=0): return tons(cs,L["H"](7)*.70+ruido(1.3,91,2)*.34-.02+extra+(grao-.5)*.10)
CLARA=["958a6c","9f9475","a99e7e","b3a887","bbb08f"]
transv=(np.abs(r2)<9)&(r2<np.minimum(r1,largo))&(rua<.3)      # na rua que sobe, as fiadas acompanham a rua
La=lajes(X,Y-eixo+3*.46*2,.86,.46,301,None,0); Lb=lajes(Y,X-eixo2+3*.40*2,.74,.40,303,None,0)
ma=(amostra(np.minimum(r1,largo),La)+(La["H"](0)-.5)*.30<.02)&(La["borda"]>0)&(La["quina"]>0); mb=(amostra(r2,Lb,(0,1),(1,0))+(Lb["H"](0)-.5)*.30<.03)&(Lb["borda"]>0)&(Lb["quina"]>0)&(np.minimum(r1,largo)>.10)
some=lambda L,p: L["H"](1)<p
ma&=~some(La,.022); mb&=~some(Lb,.06); ok=piso; ma&=ok; mb&=ok
ta,tb=tom_laje(La,CLARA),tom_laje(Lb,["8b8064","958a6c","9f9475","a99e7e"])
trilho=np.zeros((GH,W),bool)
for s in (-.36,.36): trilho|=(np.abs(Y-eixo-s+(n1-.5)*.12)<.060+.03*(n2-.5))&(r1<0)
ta[trilho]=ta[trilho]*.86; meio=(np.abs(Y-eixo)<.26)&(r1<0)&(grao+n2>1.02); ta[meio]=np.minimum(ta[meio]*1.05,1)
racha=(La["H"](5)>.74)&(np.abs((La["a"]-.43)*(La["H"](6)*2-1)*1.3+(La["b"]-.23)+(n3-.5)*.12)<.016); ta[racha]=c("6f654c")
pinta(ma,ta); pinta(mb,tb)
# sarjeta: um rego raso com meio-fio dos dois lados da rua principal, interrompido no largo
for s,e in ((-1,-1.07),(1,1.07)):
    dv=Y-eixo-e; faixa=(np.abs(dv)<.075)&(X>16.52)&(X<26.6)&(largo>.02)&(r2>.12)&piso; quebra=ruido(1.2,71+s,2)<.70; faixa&=quebra; cor[faixa]=tons(["5d5138","665a40","6f6348"],v)[faixa]; A[faixa]=-1
    mf=(np.abs(dv-s*.135)<.055)&(X>16.52)&(X<26.6)&(largo>.10)&(r2>.18)&piso&quebra&(np.mod(X*1.37+s,1)>.05); A[mf]=1; face[mf]=2; cor[mf]=tons(["a79b7b","b3a787","beb391"],ruido(1.4,73,1))[mf]
# calçada junto das casas
cx,cy=np.where(X<22.5,19.64,24.64),-3.99; beira=np.maximum(np.abs(X-cx)-.63,np.abs(Y-cy)-.52); Lc=lajes(X,Y+5,.42,.36,307,None,0)
mc=(beira<.40)&(beira>-.2)&piso&(Lc["borda"]>-.004)&~some(Lc,.05); pinta(mc,tom_laje(Lc,["a2977a","ada284","b7ac8c"])); A[(beira<.40)&piso]=2; face[(beira<.40)&piso]=2
# soleira do cais: onde a rua sai da madeira
so=(X>16.5)&(X<16.80)&(np.abs(Y)<2.45)&piso; Ls=lajes(Y,X-16.5,.62,.31,311,None,0); so&=Ls["borda"]>0; pinta(so,tom_laje(Ls,["8f8466","9b9071","a69b7b"]))
# ---------- beira da água do Mercado (bacia fechada: ninguém nada ali, a margem pode avançar)
agua=P==AG; bx=np.maximum(16.5-X,0); by=np.maximum(Y-4.5,0); perto=(X>14.8)&(X<27.6)&(Y>2.4)&(Y<7.2); d=np.where(perto,np.hypot(bx,by),99); lado_cais=X+(n2-.5)*.5<18.62
larg=.95+.55*(ruido(.8,83,2)-.5)*2; larg=np.where(X>21.4,larg*1.05,larg*.92); praia=agua&perto&~lado_cais&(d<3)
hp=-(np.clip(d/larg,0,3)**.85)*(-AGUA+.5)+(n2-.5)*2.0; A=np.where(praia,np.maximum(hp,-40),A)
sm=praia|(piso&(Y>3.72+(n2-.5)*.7)&~lado_cais&(usado>.1)&(Y<4.6)&(P!=AQ)); ar=tons(["a08a5e","ab9767","b5a274","beac7f"],v); cor[sm]=ar[sm]
mol=praia&(A<-10+(grao-.5)*4); cor[mol]=tons(["6f6446","7a6f4e","857a57"],v)[mol]; lama=praia&(A<-14.5+(grao-.5)*2); cor[lama]=tons(["57543f","615d46"],v)[lama]
# cais: capa de blocos grandes, degraus até a água e pedras de pé
capa=piso&(P==MK)&lado_cais&(((4.5-Y<.40)&(X<18.9))|((X-16.5<.36)&(Y>2.5))); along=np.where(4.5-Y<.40,X,Y); prof=np.where(4.5-Y<.40,4.5-Y,X-16.5); Lq=lajes(along,prof,.78,.40,313,None,0,.02,.05); mq=capa&(Lq["borda"]>0)&(Lq["quina"]>0)
A[capa]=0; A[mq]=(2+np.floor(Lq["H"](2)*2.4))[mq]; face[mq]=2; cor[capa]=c("675b42"); cq=tom_laje(Lq,["a59a7b","b1a686","bcb190","c5ba98"]); cor[mq]=cq[mq]; lq=mq&(ruido(2.4,97,2)+(grao-.5)*.2>.67); cor[lq]=c("7f8258")
deg=agua&(X>17.18)&(X<18.22)&(d<.80); A[deg]=(-4-4*np.floor(d/.17))[deg]; face[deg]=2; cor[deg]=tons(["9c9172","a89d7d","b2a786"],ruido(1.6,101,2)*.8+(grao-.5)*.15+.1)[deg]; ld=deg&(A<=-12); cor[ld]=tons(["6a6d4c","747653","7f7f5b"],v)[ld]
P_=[(16.42,4.72,.17,-12),(16.78,4.78,.15,-13),(17.02,4.70,.12,-10),(18.42,4.74,.16,-11),(18.62,4.98,.13,-14),(18.75,4.70,.14,-9),(19.0,4.95,.10,-11),(16.28,4.35,.14,-13),(16.33,3.6,.12,-14)]
for x,y,r,t in P_:
    k=pt(x,y)+(n3-.5)*.05; m=agua&(k<r); A[m]=np.maximum(A[m],t-np.floor((k[m]/r)**2*3)); face[m]=2; cor[m]=tons(["7e7a5c","8c8768","9a9474"],ruido(2,103)+.1*(grao-.5))[m]
for x,y,t in [(16.62,5.12,9),(18.95,5.42,5)]:
    m=pt(x,y)<.075; A[m]=t; face[m]=3; cor[m]=c("8a6a46"); m=pt(x,y)<.035; cor[m]=c("a5855b")
# ---------- divisórias
mu=P==MU; horta_y=(X<16.5)&(Y>-4.6); cor[mu]=tons(["7f6b48","88744f","927e58","9b8861"],v)[mu]; gq=mu&(ruido(.8,121,2)+(grao-.5)*.2+np.where(horta_y,-.02,0)>.60); cor[gq]=tons(["616b41","6c7547","79804f","878a57"],vg)[gq]
horta_n=(X>16.5)&(Y<-5.5)&mu
def muro(dist,meia,alt,seed,onde,tipo=1,cs=("b8a47a","c4b187","cebc93")):
    """Muro baixo com topo gasto: altura varia, com falhas onde o reboco caiu."""
    w=ruido(1.1,seed,2); t=alt*(.86+.30*w)-np.clip(ruido(.55,seed+5,2)-.60,0,1)*alt*1.7; m=(np.abs(dist+(n3-.5)*.02)<meia)&onde&(t>1.5); A[m]=np.maximum(A,np.floor(t))[m]; face[m]=tipo; cor[m]=tons(cs,ruido(2.2,seed+13,2)*.9+(grao-.5)*.15+.05)[m]; return m
# lugar 1 (cais): muro de quintal baixo, casas atrás, com horta e plantas
quintal=mu&(X<16.5); m1=muro(Y+2.68,.105,15,201,quintal&(X>3.6)&(X<16.4)); m2=muro(X-16.32,.105,16,205,quintal&(Y>-7.4)&(Y<-2.6)); m3=muro(Y+7.32,.11,10,209,quintal,2,("a49a7c","b0a686","bbb190"))
muro(X-3.68,.10,14,213,quintal); muro(X-26.68,.105,15,217,mu&(X>26.4)&(Y>-5.45))
hx=(X>10.0)&(X<13.6)&(Y>-5.9)&(Y<-3.45)&quintal; fi=np.mod((Y+5.9)/.42,1); ter=hx&(fi<.62); A[ter]=2; face[ter]=4; cor[ter]=tons(["5d472e","68502f","725a38"],v)[ter]; sulco=hx&~ter; cor[sulco]=tons(["7d6644","866f4b"],v)[sulco]
# lugar 2 (alto do Mercado): canteiro comprido no lugar da mureta, com o que sobrou do muro velho no meio
can=horta_n&((X<19.45)|(X>22.55)); A[can]=5; face[can]=4; cor[can]=tons(["5d472e","68502f","725a38","6b5a38"],v)[can]
verde=can&(ruido(1.0,221,2)+(grao-.5)*.2>.40); cor[verde]=tons(["515d38","5e6a3f","6c7647","7b8150"],vg)[verde]
xb=np.where(X<21,np.minimum(X-16.52,19.45-X),np.minimum(X-22.55,27.48-X)); yb=np.minimum(-5.52-Y,Y+7.48); rim=can&(np.minimum(xb,yb)<.17); al=np.where(yb<xb,X,Y); jun=np.mod(al*1.55+np.floor(al*.31)*.37,1); rim&=jun>.045
A[rim]=(7+np.floor(ruido(1.55,223)*3))[rim]; face[rim]=2; cor[rim]=tons(["a3987a","afa485","bab08f"],ruido(1.55,227)*.8+(grao-.5)*.15+.1)[rim]
muro(Y+6.45+(n1-.5)*.25,.12,15,231,can&(xb>.35),2,("a0957a","aca184","b7ac8c"))
for x,y in [(19.28,-5.72),(22.72,-5.72),(19.28,-7.28),(22.72,-7.28)]:      # marcos baixos na boca da rua dos Peregrinos
    m=(np.abs(X-x)<.17)&(np.abs(Y-y)<.17)&mu; A[m]=22; face[m]=2; cor[m]=c("b7ac8c"); m=(np.abs(X-x)<.11)&(np.abs(Y-y)<.11)&mu; A[m]=25; cor[m]=c("cabf9c")
vao=(X>16.41)&(X<16.53)&(Y>-7.5)&(Y<-5.45)&mu&(A<5); A[vao]=5; face[vao]=4; cor[vao]=c("6b5a38")      # sem fresta entre o muro do quintal e o canteiro
# plantas baixas com volume: hortaliças em fila, moitas pequenas
def bola(x,y,r,alt,cs,base):
    a0,b0=int((x-y)*48-OX),int((x+y)*24-Y0); j=slice(max(b0-int(r*36)-2,0),b0+int(r*36)+2),slice(max(a0-int(r*70)-2,0),a0+int(r*70)+2)
    k=np.hypot(X[j]-x,Y[j]-y)/r; t=base+alt*np.sqrt(np.clip(1-k*k,0,1)); up=(k<1)&mu[j]&(t>A[j]); A[j][up]=np.floor(t)[up]; face[j][up]=4; e=np.clip(.55-(X[j]-x+(y-Y[j]))/r*.32+(t-base)/alt*.25-.15+(grao[j]-.5)*.30,0,.99); cor[j][up]=tons(cs,e)[up]
VERDES=[["3f4c2e","4d5a35","5d6b3d","708049"],["46532f","586538","6b7843","82894f"],["4a5a3c","5a6d47","6d8053","849261"]]
for f in range(6):
    for k in range(9):
        x,y=10.25+k*.40+RNG.normal()*.03,-5.77+f*.42
        if RNG.random()<.88: bola(x,y,.13+RNG.random()*.04,5+RNG.random()*3,VERDES[f%3],2)
for _ in range(95):
    x=RNG.choice([RNG.uniform(16.8,19.2),RNG.uniform(22.8,27.2)]); y=RNG.uniform(-7.2,-5.8)
    if abs(y+6.45)>.22: bola(x,y,.10+RNG.random()*.12,4+RNG.random()*6,VERDES[RNG.integers(0,3)],5)
for _ in range(26): bola(RNG.uniform(4,16),RNG.choice([-2.95,-7.05])+RNG.normal()*.08,.10+RNG.random()*.10,4+RNG.random()*5,VERDES[RNG.integers(0,3)],0)
# entulho encostado nos cantos do Mercado, raso para não parecer obstáculo
for _ in range(46):
    x,y=(RNG.uniform(16.6,26.4),-5.38+abs(RNG.normal())*.16) if RNG.random()<.6 else (16.62+abs(RNG.normal())*.14,RNG.uniform(-5.3,-2.7))
    if abs(x-21)<1.5: continue
    m=(np.maximum(np.abs(X-x),np.abs(Y-y)*1.3)+(n3-.5)*.04<.05+RNG.random()*.06)&piso; A[m]=2; face[m]=2; cor[m]=c(["a79b7b","b5aa89","94896b"][RNG.integers(0,3)])
# mato rasteiro, folha a folha
for _ in range(9000):
    i,j=int(RNG.integers(4,GH-4)),int(RNG.integers(3,W-3))
    if (mato[i,j] or gq[i,j] and A[i,j]==0) and RNG.random()<.6:
        q=c("7f8653") if RNG.random()<.5 else c("56613a"); cor[i,j]=q; cor[i-1,j+int(RNG.integers(-1,2))]=q
for _ in range(1500):
    i,j=int(RNG.integers(4,GH-4)),int(RNG.integers(3,W-6))
    if piso[i,j] and rua[i,j]>.15 and A[i,j]==0: k=int(RNG.integers(1,4)); q=c("c0b48f") if RNG.random()<.5 else c("7c7053"); cor[i,j:j+k]=q; cor[i+1,j:j+k]=q*.7
# ---------- vista: para cada pixel, do alto para baixo, o primeiro ponto do plano que alcança a altura
out=np.zeros((H,W,4)); alto=np.zeros((H,W)); dono=np.full((H,W),-1); feito=np.zeros((H,W),bool); y0=OY-Y0; col=np.arange(W)[None,:].repeat(H,0); lin=np.arange(H)[:,None].repeat(W,1)
An=np.floor(A); esq=np.roll(An,3,1); dir_=np.roll(An,-3,1); gl=np.clip((np.roll(A,-3,1)-np.roll(A,3,1))/6,-1.2,1.2); gl[np.abs(np.roll(A,-3,1)-np.roll(A,3,1))>9]=0
FACES={0:["7e7356","8b8062","978c6d"],1:["a58d62","b0986c","baa477"],2:["82775a","8e8365","998e6f"],3:["5c452d","6b5136"]}
for h in range(HMAX,HMIN-1,-1):
    s=slice(y0+h,y0+h+H); a=An[s]; novo=~feito&(a>=h)
    if not novo.any(): continue
    frente=An[np.clip(np.arange(y0+h,y0+h+H)+1,0,GH-1)]; lado=novo&(a>h)&(a-frente>2); topo=novo&~lado; cc=cor[s].copy(); g=gl[s]; cc=np.where(face[s][...,None]==4,cc,cc*(1+.16*g[...,None])); m4=(face[s]==4)&lado; cc[m4]*=.80
    if lado.any():
        luz=np.where(esq[s]<dir_[s],1.0,.70); luz=np.where(esq[s]==dir_[s],.86,luz); f=face[s]
        fund=An[np.clip(np.arange(y0+h,y0+h+H)+4,0,GH-1)]; pe=np.where(fund>-50,h-fund,99)
        for t in (0,1,2,3):
            m=lado&(f==t)
            if not m.any(): continue
            alt_f={0:10,1:5,2:8,3:40}[t]; hh=h+60; fi=hh//alt_f; larg_f={0:34,1:22,2:26,3:99}[t]; u=col+(fi*37)%larg_f+((fi*fi*13)%9); k=u//larg_f; bl=np.random.default_rng(900+t).random((64,512)); b=bl[fi%64,k%512]
            q=tons(FACES[t],b*.95); j=(hh%alt_f==0)|((u%larg_f)<1)
            q[j]*=.80 if t!=1 else .93; q[(hh%alt_f==alt_f-1)&~j]*=1.06; cc[m]=(q*luz[...,None])[m]
        mol=lado&(f!=1)&(h<-11); cc[mol]=(cc*.55+c("4a5638")*.35)[mol]; base=lado&(pe<=2)&(h>-9); cc[base]*=.80
    ar=(P[s]!=OUT)&(P[s]!=AG)|((P[s]==AG)&(a>-50)); raso=novo&(h<=AGUA)
    out[...,:3]=np.where(novo[...,None],cc,out[...,:3]); out[...,3]=np.where(novo,ar,out[...,3])
    if raso.any(): f=np.clip((h-HMIN)/(AGUA-HMIN),0,1); m=raso&(f*1.05>grao[s]); out[raso,3]=0; out[m&ar,:3]=c("5c7462"); out[m&ar,3]=.35+.45*f
    alto[novo]=h; dono[novo]=((iy[s]-PY)*1000+(ix[s]-PX))[novo]; feito|=novo
# aresta do topo com um fio de luz; contorno no pé das peças altas
sobe=np.zeros((H,W)); sobe[1:]=alto[1:]-alto[:-1]
# ---------- esmaece no chão antigo onde a amostra termina
t=np.ones((GH,W)); t=np.where(P==PG,np.clip((Y+10.2)/2.4,0,1),t); t=np.where(P==AQ,np.clip((6.5-Y)/1.9,0,1),t); t=np.where((P==LD)|((P==MK)&(X>25.9)),np.minimum(t,np.clip((28.4-X)/2.2,0,1)),t); vizinho=np.isin(P,(AQ,LD)); beira_ag=vizinho&(np.roll(P,7,1)==AG)|vizinho&(np.roll(P,-7,1)==AG); t=np.where(beira_ag,0,t); borda_=ruido(1.3,401,3)*.86+(grao-.5)*.16; som=(t<borda_*.9+.03)[y0:y0+H]; out[som&(alto<=4),3]=0; out[np.isin(dono,[(y-PY)*1000+x-PX for y in range(-2,10) for x in (20,21,27,28) if pap[y-PY,x-PX] in (AQ,LD)])&(alto<0),3]=0      # a parede de água dos vizinhos continua a de sempre
D.mkdir(exist_ok=True,parents=True); R.save_png(out.astype(np.float32),D/"chao.png"); sys.path.insert(0,str(RAIZ/"tools/blender/ilha_natural")); import margem; margem.grava(D,out[...,3],(OX,OY))
# ---------- o que passa de 4 px, tile a tile, para o Godot ordenar com os atores
CW,CH=96,48+HMAX; altos=(alto>4)&(out[...,3]>0); ids=[int(i) for i in np.unique(dono[altos]) if pap[i//1000,i%1000]==MU]; COL=16; folha=np.zeros(((len(ids)+COL-1)//COL*CH,COL*CW,4)); lista=[]
for n,i in enumerate(ids):
    x,y=i%1000+PX,i//1000+PY; cx_,cy_=(x-y)*48-OX-48,(x+y)*24-OY-24-HMAX; x0,x1,ya,yb_=max(cx_,0),min(cx_+CW,W),max(cy_,0),min(cy_+CH,H)
    if x1<=x0 or yb_<=ya: continue
    q=out[ya:yb_,x0:x1].copy(); q[~(altos&(dono==i))[ya:yb_,x0:x1]]=0; fy,fx=n//COL*CH,n%COL*CW; folha[fy+ya-cy_:fy+yb_-cy_,fx+x0-cx_:fx+x1-cx_]=q; lista.append([x,y,fx,fy])
R.save_png(folha.astype(np.float32),D/"altos.png")
# ---------- espuma: distância até a areia ou o pé do cais, no plano da água
s=slice(y0+AGUA,y0+AGUA+H); dag=np.where(lado_cais,d*48-2,(-A+AGUA)*2.4)[s]; zona=(agua&perto)[s]&(alto<=AGUA)&(dag>-20)&(dag<34); e=np.zeros((H,W,4)); e[...,0]=np.clip((dag+24)/58,0,1); e[...,1]=ruido(1.3,151,2)[s]; e[...,2]=ruido(4.5,153)[s]; e[...,3]=zona; R.save_png(e.astype(np.float32),D/"espuma.png")
# ---------- peças de desenho, sem colisão (todas fora do chão pisável)
PECAS=[["warehouse",6.7,-3.75],["warehouse",9.0,-3.75],["warehouse",15.0,-3.75],["kit_anforas",7.85,-3.35],["kit_lenha",13.95,-4.9]]
PLANTAS=[["florido_a",5.1,-3.1],["arbusto_b",7.9,-3.05],["florido_c",9.95,-3.05],["arbusto_a",13.6,-3.1],["florido_d",16.0,-3.2],["arbusto_c",15.6,-6.3],["arbusto_d",17.3,-6.0],["florido_b",18.7,-6.95],["florido_a",23.4,-6.0],["arbusto_a",25.2,-6.95],["florido_c",26.4,-6.0],
 ["juncos_d",19.28,4.98],["juncos_b",21.75,5.0],["juncos_a",22.35,5.42],["juncos_d",22.75,5.1],["juncos_c",25.0,5.45],["juncos_b",25.45,5.1],["juncos_a",26.55,5.35]]
json.dump({"origem":[OX,OY],"celula":[CW,CH],"topo":HMAX,"altos":lista,"pecas":PECAS,"plantas":PLANTAS,"tiles":[[x+PX,y+PY] for y in range(100) for x in range(130) if pap[y,x] in (MK,MU)]},open(D/"amostra.json","w"))
fundo=np.dstack([np.full((H,W),q) for q in c("1f4a52")]); o=out[...,:3]*out[...,3:]+fundo*(1-out[...,3:]); R.save_png(np.dstack([o,np.ones((H,W))]).astype(np.float32),RAIZ/"tmp/porto_chao.png"); print("CHAO ok altos",len(lista),"tiles",int((pap==MK).sum()),int((pap==MU).sum()))
