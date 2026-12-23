"""Chão natural do Porto inteiro, em blocos de 1024 px: ruas, chão de cada bairro, margens e divisórias. A receita é a da amostra (chao.py):
cada pixel do plano tem cor e altura, e a vista 2:1 sai do mapa de altura.
Uso: blender --background --factory-startup --python tools/blender/porto_natural/porto.py -- [--blocos 3,2;4,2] [--parte 2|3]
Entrada: qa/porto_natural/dados.json (mapa tirado do jogo por plano.gd) e ruas.json (ruas.js). Saída: assets/world/porto_natural_v2/.
Parte 2: ruas, chão e margens, com a mureta antiga fora da amostra (o port_layout.gd a desenha). Parte 3: mais as divisórias.
Só desenho: chão pisável, colisão, linha da água, missões e saves vêm de scripts/world/port_layout.gd."""
import sys, json, time, math
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import numpy as np
RAIZ=Path("D:/Nono_Veu"); sys.path[:0]=[str(RAIZ/"tools/blender/senu_3d2d_v1"),str(RAIZ/"tools/blender/ilha_natural")]
import bpy, senu_rig as R, margem
sys.path.insert(0,str(RAIZ/"tools/blender/porto_natural")); import bairros
ARG=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
op=lambda n,p: ARG[ARG.index(n)+1] if n in ARG else p
PARTE=int(op("--parte","3")); D=RAIZ/"assets/world/porto_natural_v2"; LADO=1024; GX,GY=-3072,-2048; HMAX,HMIN,AGUA=34,-27,-18; PADX,PADY=112,72
c=lambda s: np.array([int(s[i:i+2],16)/255 for i in (0,2,4)],np.float32)
dados=json.load(open(RAIZ/"qa/porto_natural/dados.json",encoding="utf8")); plano=json.load(open(RAIZ/"qa/porto_natural/ruas.json",encoding="utf8"))
# ---------- tiles
TX0,TY0,TW,TH=-36,-48,140,104; ZERO,PISO,MADEIRA,TERRA,MURO=0,1,2,3,4
tipo=np.zeros((TH,TW),np.uint8); tema=np.full((TH,TW),"",dtype=object); sala=np.full((TH,TW),"",dtype=object)
for x,y,t,s in dados["chao"]:
    if y<TY0+TH and x<TX0+TW: tipo[y-TY0,x-TX0]=MADEIRA if t=="wood" else PISO; tema[y-TY0,x-TX0]=t; sala[y-TY0,x-TX0]=s.replace("~","")
for x,y,m in dados["terra"]: tipo[y-TY0,x-TX0]=MURO if m else TERRA
divs={"casas":1,"quintal":2,"canteiro":3,"antigo":4}; divisa=np.zeros((TH,TW),np.uint8)
for x,y,t,_ in plano["div"]: divisa[y-TY0,x-TX0]=divs[t]
borda=np.zeros((TH,TW),np.uint8); mar=np.zeros((TH,TW),bool); BT={"pier":0,"margem":1,"tanque":3,"canal":4,"cais":5}
for x,y,u,v,t,m in plano["bordas"]:
    if 0<=y-TY0<TH and 0<=x-TX0<TW: borda[y-TY0,x-TX0]=max(borda[y-TY0,x-TX0],BT[t]); mar[y-TY0,x-TX0]|=bool(m)
seca=tipo!=ZERO; viz=sum(np.roll(seca,b,a).astype(int) for a,b in ((0,1),(0,-1),(1,1),(1,-1))); dente=(tipo==ZERO)&(viz>=2)&~sum(np.roll(tipo==MADEIRA,b,a) for a,b in ((0,1),(0,-1),(1,1),(1,-1))).astype(bool)
novo_muro=tipo==MURO
if PARTE<3:
    novo_muro[:]=False
    for x,y in json.load(open(RAIZ/"assets/world/porto_natural_v1/amostra.json"))["tiles"]: novo_muro[y-TY0,x-TX0]=tipo[y-TY0,x-TX0]==MURO
# cada bairro, com o chão e o que sobrou do calçamento: (terra de base, textura do piso, quanto fica, verde)
BAIRRO={"hub":("terra","mosaic",.74,.45),"cloister":("musgo","mosaic",.56,.80),"scriptorium":("tinta","mosaic",.70,.34),"bellcourt":("terra","mosaic",.66,.30),"p3":("terra","mosaic",.60,.62),
 "p1":("terra","stone",.5,.3),"market":("feira","",0,.16),"p2":("celeiro","stone",.46,.10),"bridge":("batida","stone",.5,.2),"p4":("ronda","stone",.60,.40),"beacon":("lavada","stone",.60,.10),"kilns":("cinza","stone",.44,.05),
 "pilgrim":("romeiro","",0,.18),"caravan":("caravana","",0,.06),"salt_road":("sal","",0,.04),"garden":("grama","garden",.34,.95),"sluice":("umida","stone",.52,.50),"cistern":("umida","aqueduct",.56,.45),"reservoir":("umida","aqueduct",.54,.55),
 "aqueduct":("umida","aqueduct",.72,.40),"b1":("batida","arena",.76,.12),"a02":("cripta","crypt",.70,.10),"archive":("escura","crypt",.70,.42),"echo_gallery":("escura","crypt",.62,.28),"echo_descent":("escura","crypt",.58,.30),
 "buried":("mare","crypt",.46,.10),"oracle":("cripta","crypt",.82,.04),"secret":("escura","crypt",.66,.24),"lower_dock":("umida","stone",.5,.3),"copper_dock":("umida","stone",.5,.3)}
NOMES=list(BAIRRO); idx=np.full((TH,TW),-1)
for n,k in enumerate(NOMES): idx[sala==k]=n
perto=idx.copy()
for _ in range(14):      # terra e muro herdam o bairro mais perto
    for a,b in ((0,1),(0,-1),(1,1),(1,-1)): q=np.roll(perto,b,a); m=(perto<0)&(q>=0); perto[m]=q[m]
perto[perto<0]=NOMES.index("caravan"); BASES=["terra","batida","areia","sal","cinza","umida","escura","grama"]+list(bairros.TERRAS)
base_t=np.array([BASES.index(BAIRRO[k][0]) for k in NOMES])[perto]; fora=np.isin(tipo,(TERRA,)); base_t[fora]=np.where(np.isin(base_t[fora],(1,2,7)),base_t[fora],0)
TEX=["mosaic","stone","garden","aqueduct","arena","crypt"]; tex_t=np.array([TEX.index(BAIRRO[k][1]) if BAIRRO[k][1] else -1 for k in NOMES])[perto]
fica_t=np.array([BAIRRO[k][2] for k in NOMES],np.float32)[perto]; verde_t=np.array([BAIRRO[k][3] for k in NOMES],np.float32)[perto]; verde_t[fora]=.55
for (y,x),t in np.ndenumerate(tema):      # calçadas dos conectores seguem o tema do tile
    if t in TEX and tex_t[y,x]<0: tex_t[y,x]=TEX.index(t); fica_t[y,x]=.42
TEXTURA=[]
for n in TEX:
    im=bpy.data.images.load(str(RAIZ/f"assets/world/ground_v8/{n}.png")); w,h=im.size; TEXTURA.append(np.array(im.pixels[:],dtype=np.float32).reshape(h,w,4)[::-1][...,:3])
TINTA={"mosaic":(.92,"c7b78c"),"stone":(.90,"b9a67c"),"garden":(1,"7f8653"),"aqueduct":(.90,"8c9672"),"arena":(1,"a08a5e"),"crypt":(1.04,"6d7470")}
# ---------- ruas: trechos com largura, em ordem (a principal por cima)
LARG={"principal":.98,"bairro":.68,"ruela":.30}; TRE=[]
for n,r in enumerate(plano["ruas"]):
    for a,b in zip(r["pts"],r["pts"][1:]):
        if math.hypot(b[0]-a[0],b[1]-a[1])>1e-3: TRE.append((r["tipo"],n,a,b))
VIVOS=[(p["x"],p["y"]) for p in dados["pecas"] if not p["prop"]]
SOLO=[p for p in dados["pecas"] if p["prop"] and p["base"] and p["tipo"] not in ("reeds","boat")]
# muros soltos que repetiam a mureta: mesma base, desenho da divisória em que estão
VIRA=[]
for x,y,q in plano["muros"]:
    if q!="vira" or PARTE<3: continue
    base=next(p["base"][0] for p in dados["pecas"] if p["tipo"]=="wall" and p["x"]==x and p["y"]==y); viz_=[(math.hypot(a-x,b-y),t) for a,b,t,_ in plano["div"]]; dd,tt=min(viz_); VIRA.append((x,y,base,tt if dd<1.6 else "canal"))
MARCAS=[(p["tipo"],p["x"],p["y"],sala[int(round(p["y"]))-TY0,int(round(p["x"]))-TX0]) for p in dados["pecas"] if p["y"]<50]
# ---------- sorteios do mapa todo, iguais em qualquer bloco
G=np.random.default_rng(2212); N=230000; SX,SY=G.uniform(TX0,TX0+TW,N).astype(np.float32),G.uniform(TY0,TY0+TH,N).astype(np.float32); SA,SB=G.random(N),G.random(N)
_t=tipo[np.clip(np.floor(SY+.5).astype(int)-TY0,0,TH-1),np.clip(np.floor(SX+.5).astype(int)-TX0,0,TW-1)]; _k=np.isin(_t,(PISO,TERRA,MURO))|((_t==ZERO)&(viz>0)[np.clip(np.floor(SY+.5).astype(int)-TY0,0,TH-1),np.clip(np.floor(SX+.5).astype(int)-TX0,0,TW-1)]); SX,SY,SA,SB=SX[_k],SY[_k],SA[_k],SB[_k]; SPX,SPY=(SX-SY)*48,(SX+SY)*24
BAYER=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]],np.float32)/16; LOTE=np.random.default_rng(5).random((512,512)).astype(np.float32)
RUI={}
def grade(s):
    if s not in RUI: RUI[s]=np.random.default_rng(s).random((256,256)).astype(np.float32).ravel()
    return RUI[s]
def tons(cs,v): return np.array([c(q) for q in cs],np.float32)[np.clip((v*len(cs)).astype(int),0,len(cs)-1)]
suave=lambda a,b,t: (lambda k:k*k*(3-2*k))(np.clip((t-a)/(b-a),0,1))
CHAO={"terra":["94805a","9d8a62","a5936a","ab9a72","b3a37b"],"batida":["86704b","917a53","9b855c","a48f65","ad9a70"],"areia":["a08a5e","ab9767","b2a071","b9a97c","c3b48a"],"sal":["a08f69","ab9c77","b5a784","bfb291","c8bd9f"],
 "cinza":["5f5444","6b5e4b","786a54","84755c","8f8067"],"umida":["665c42","72674a","7d7152","877c5b","918665"],"escura":["55513f","605b47","6b654f","756e57","7f775f"],"grama":["5f6b40","69754a","747d50","7f8557","8b8c5d"]}
MATO={"seco":["687247","747a4c","828353","8f8a59"],"frio":["4c5a3f","586647","65714e","727a55"]}


# cor média de cada tile e a mesma cor espalhada pelos vizinhos: forte pela rua, normal pelo piso, fraca por cima do muro
_m=lambda hs: np.mean([c(h) for h in hs],0)
_b=np.array([_m(CHAO.get(k) or bairros.TERRAS[k]) for k in BASES],np.float32); PROPRIA=_b[base_t].copy()
for n,k in enumerate(NOMES):
    if k in bairros.TOM and BAIRRO[k][1]: q=c(bairros.TOM[k][0])*bairros.TOM[k][2]; m=(perto==n)&(tipo==PISO); f=BAIRRO[k][2]*.45; PROPRIA[m]=PROPRIA[m]*(1-f)+q*f
PROPRIA[tipo==MURO]=_m(["7f6b48","88744f","927e58","9b8861"]); solo=np.isin(tipo,(PISO,TERRA,MURO)); na_rua=np.zeros((TH,TW),bool); _gy,_gx=np.mgrid[TY0:TY0+TH,TX0:TX0+TW]
for tp,n,(ax,ay),(bx,by) in TRE:
    dx,dy=bx-ax,by-ay; k=np.clip(((_gx-ax)*dx+(_gy-ay)*dy)/max(dx*dx+dy*dy,1e-6),0,1); na_rua|=np.hypot(_gx-ax-k*dx,_gy-ay-k*dy)<LARG[tp]+.4
peso=np.where(~solo,0,np.where(tipo==MURO,.45,1.)); LEVADA=PROPRIA.copy()
for _ in range(16):
    s_=PROPRIA*.10+LEVADA; w_=np.full((TH,TW),1.10)
    for a,b in ((0,1),(0,-1),(1,1),(1,-1)): k=peso*np.roll(peso,b,a)*np.where(na_rua&np.roll(na_rua,b,a),2.2,.8); s_+=np.roll(LEVADA,b,a)*k[...,None]; w_+=k
    LEVADA=(s_/w_[...,None]).astype(np.float32)
for _ in range(2):      # água e madeira copiam o vizinho, para a mistura não puxar para uma cor que não existe
    for a,b in ((0,1),(0,-1),(1,1),(1,-1)): q=np.roll(solo,b,a)&~solo; LEVADA[q]=np.roll(LEVADA,b,a)[q]; solo=solo|q
def bloco(bi,bj):
    OX,OY=GX+bi*LADO,GY+bj*LADO; W,GH=LADO+2*PADX,LADO+HMAX-HMIN+6+2*PADY; X0,Y0=OX-PADX,OY+HMIN-2-PADY
    a0,b0=(OX/48+OY/24)/2,(OY/24-OX/48)/2      # há algum tile no bloco?
    YY,XX=np.mgrid[0:GH,0:W]; YY=YY.astype(np.int32); XX=XX.astype(np.int32); wx,wy=(XX+X0+.5).astype(np.float32),(YY+Y0+.5).astype(np.float32); X,Y=(wx/48+wy/24)/2,(wy/24-wx/48)/2
    ix,iy=np.floor(X+.5).astype(int),np.floor(Y+.5).astype(int); jx,jy=np.clip(ix-TX0,0,TW-1),np.clip(iy-TY0,0,TH-1); P=tipo[jy,jx]; P=np.where((ix<TX0)|(ix>=TX0+TW)|(iy<TY0)|(iy>=TY0+TH),0,P)
    if not np.isin(P,(PISO,TERRA,MURO)).any(): return None
    mem={}
    def ruido(f,seed,oit=1):
        if (f,seed,oit) in mem: return mem[f,seed,oit]
        o=0; s=0
        for k in range(oit):
            q=np.float32(f*2**k); g=grade(seed+k*77); a,b=X*q,Y*q; fi,fj=np.floor(a),np.floor(b); u,v=a-fi,b-fj; i,j=fi.astype(np.int32),fj.astype(np.int32); u,v=u*u*(3-2*u),v*v*(3-2*v); z=lambda p,r: g[(((j+r)&255)<<8)|((i+p)&255)]
            o=o+((z(0,0)*(1-u)+z(1,0)*u)*(1-v)+(z(0,1)*(1-u)+z(1,1)*u)*v)*np.float32(.5**k); s+=.5**k
        mem[f,seed,oit]=o/np.float32(s); return mem[f,seed,oit]
    ax_,ay_=XX+X0,YY+Y0; grao=BAYER[(ay_//2)%4,(ax_//2)%4]*.5+LOTE[(ay_//2)%512,(ax_//4)%512]*.5; n1,n2,n3=ruido(.55,11,3),ruido(1.7,23,2),ruido(4.5,29,2)
    def longe(m,raio=2):
        """Distância, em tiles, até o tile mais perto da máscara, e qual é ele."""
        d=np.full((GH,W),9.,np.float32); qi=np.zeros((GH,W),np.int32)
        for dv in range(-raio,raio+1):
            for du in range(-raio,raio+1):
                a,b=np.clip(jx+du,0,TW-1),np.clip(jy+dv,0,TH-1); k=np.hypot(np.maximum(np.abs(X-(ix+du))-.5,0),np.maximum(np.abs(Y-(iy+dv))-.5,0)); n=m[b,a]&(k<d); d[n]=k[n]; qi[n]=(b*TW+a)[n]
        return d,qi
    piso,terra,muro,agua,made=P==PISO,P==TERRA,P==MURO,P==ZERO,P==MADEIRA; firme=piso|terra|muro
    A=np.full((GH,W),-99.,np.float32); cor=np.zeros((GH,W,3),np.float32); face=np.full((GH,W),2,np.uint8); A[firme|made]=0
    d_agua,_=longe(tipo==ZERO); d_muro,_=longe(np.isin(tipo,(MURO,TERRA))); d_firme,q_firme=longe(np.isin(tipo,(PISO,TERRA,MURO))); d_mad,_=longe(tipo==MADEIRA)
    # ---------- terra de cada bairro; a divisa entre dois chãos ondula, nunca segue o tile
    px_=np.clip(np.floor(X+.5+(n1-.5)*2.6+(n2-.5)*.9).astype(int)-TX0,0,TW-1); py_=np.clip(np.floor(Y+.5+(ruido(.55,17,3)-.5)*2.6+(ruido(1.7,19,2)-.5)*.9).astype(int)-TY0,0,TH-1); lg=1.4*(grao-.5); px2=np.clip(np.floor(X+.5+(n1-.5)*2.6+(n2-.5)*.9+lg).astype(int)-TX0,0,TW-1); py2=np.clip(np.floor(Y+.5+(ruido(.55,17,3)-.5)*2.6+(ruido(1.7,19,2)-.5)*.9+lg).astype(int)-TY0,0,TH-1)
    d_par,_=longe(tipo==MURO); preso=(d_par<1.6)|((tipo[py2,px2]==TERRA)!=terra); px_,py_=np.where(preso,jx,px2),np.where(preso,jy,py2); B=base_t[py_,px_]      # um bairro entra no outro aos poucos, nunca através da parede
    v=ruido(.7,31,3)*1.3-.15+(grao-.5)*.20
    for n,k in enumerate(BASES):
        m=B==n
        if m.any(): cor[m]=tons(CHAO.get(k) or bairros.TERRAS[k],v)[m]
    # junto da parede ninguém varre: terra comum aos dois lados, em faixa de largura desigual, para a divisa não virar linha
    faixa=.10+1.75*np.clip(ruido(.42,701,3)*1.5-.35,0,1)+(n2-.5)*.45+(grao-.5)*.16; rod=piso&(d_par<faixa)
    cor[rod]=cor[rod]*.30+tons(["7d694a","88724f","927d59","9c8863"],v)[rod]*.70
    # terra de fora: manchas grandes de barro, areia clara e terra úmida, nunca uma cor só
    g1=ruido(.16,711,3)+(grao-.5)*.10; g2=ruido(.21,713,3)+(grao-.5)*.10
    m=terra&(g1>.60); cor[m]=tons(["7a6342","876e4a","947a54"],v)[m]; m=terra&(g1<.41); cor[m]=tons(["a8946b","b5a177","c1af87"],v)[m]; m=terra&(g2>.63); cor[m]=tons(["6c5c40","776648","827151"],v)[m]
    quente=(ruido(.45,37,2)+(grao-.5)*.10>.62)&np.isin(B,(0,1,2)); cor[quente]=tons(["97764d","a07f54","a98a5e"],v)[quente]
    sal=(B==3)&(ruido(.9,39,2)+(grao-.5)*.16>.58); cor[sal]=tons(["c2b89c","ccc3aa","d5cdb7"],v)[sal]
    fuligem=(B==4)&(ruido(.8,43,2)+(grao-.5)*.16>.60); cor[fuligem]=tons(["463d33","51473b","5c5143"],v)[fuligem]
    onda=np.mod(X*1.9+Y*.7+ruido(.8,47)*1.6,1); tra=np.isin(B,(2,BASES.index("caravana"),BASES.index("romeiro"),BASES.index("lavada")))&(ruido(.45,41)>.52)&(ruido(3.2,53)>.42); cor[tra&(onda<.055)]=c("917950"); cor[tra&(onda>.93)&(onda<.985)]=c("cdbf94")
    # ---------- ruas
    campo={k:np.full((GH,W),9.,np.float32) for k in LARG}; eixo={k:(np.zeros((GH,W),np.float32),np.zeros((GH,W),np.float32),np.zeros((GH,W),np.int32),np.zeros((GH,W),bool)) for k in LARG}
    xa,xb,ya,yb=X.min(),X.max(),Y.min(),Y.max()
    for tp,n,(ax,ay),(bx,by) in TRE:
        r=LARG[tp]+1.4; ca,cb=(min(ax-ay,bx-by)-2*r)*48-X0,(max(ax-ay,bx-by)+2*r)*48-X0; la,lb=(min(ax+ay,bx+by)-2*r)*24-Y0,(max(ax+ay,bx+by)+2*r)*24-Y0
        if cb<0 or ca>=W or lb<0 or la>=GH: continue
        s=(slice(max(int(la),0),min(int(lb)+1,GH)),slice(max(int(ca),0),min(int(cb)+1,W))); dx,dy=bx-ax,by-ay; x_,y_=X[s],Y[s]; k=np.clip(((x_-ax)*dx+(y_-ay)*dy)/(dx*dx+dy*dy),0,1); d=np.hypot(x_-ax-k*dx,y_-ay-k*dy)-LARG[tp]
        m=d<campo[tp][s]; campo[tp][s][m]=d[m]; deitada=abs(dx)>=abs(dy); u,w,q,e=eixo[tp]
        # laje sempre paralela às casas: "comprida" segue o eixo mais próximo da rua, com o desvio dela
        if deitada: uu,ww=x_,y_-(ay+(x_-ax)*dy/dx)
        else: uu,ww=y_,x_-(ax+(y_-ay)*dx/dy)
        u[s][m]=uu[m]; w[s][m]=ww[m]; q[s][m]=(n*7+(0 if deitada else 3))%97; e[s][m]=deitada
    rp,rb,rr=campo["principal"],campo["bairro"],campo["ruela"]; rua=np.minimum(rp,rb); usado=np.minimum(rua,rr)
    # ---------- mato onde ninguém pisa
    V=verde_t[py_,px_]; V=np.where(terra,np.clip(ruido(.19,721,2)*2.4-.65,.08,1.0),V); V=np.where(rod,np.maximum(V,.25)+.55*np.clip(ruido(.55,723,2)*2-.8,0,1),V); enc=np.minimum(d_muro,d_agua); vg=ruido(.9,61,3)*1.3-.15+(grao-.5)*.24; frio=np.isin(B,(5,6,BASES.index("cripta"),BASES.index("lodo"))); livre=firme&(usado>.40)
    mato=livre&((ruido(.62,63,3)+(grao-.5)*.16)+.16*np.clip(1-enc,0,1)*piso>1.02-.62*V); mato|=(B==7)&firme&(usado>.18)&(ruido(.7,67,2)+(grao-.5)*.14<.80)
    cor[mato]=np.where(frio[...,None],tons(MATO["frio"],vg),tons(MATO["seco"],vg))[mato]
    # ---------- o que sobrou do calçamento: blocos inteiros, comidos nas beiras
    F=fica_t[jy,jx]; tx_i=tex_t[jy,jx]; fund=ruido(.42,401,3)*.72+ruido(1.3,403,2)*.28+.20*np.clip(.9-enc,0,1); liso=fund; fund=fund+(grao-.5)*.03; pav=np.zeros((GH,W),bool)
    lx,ly=np.floor((X+.5)*1.0).astype(int),np.floor((Y+.5)*2.0).astype(int); fx,fy=(X+.5)-lx,((Y+.5)*2-ly)*.5; h1=LOTE[(ly*7)%512,(lx*13)%512]; ju=np.minimum(np.minimum(fx,1-fx),np.minimum(fy,.5-fy)); gx=np.clip((lx*48-ly*24+12-X0).astype(int),0,W-1); gy=np.clip((lx*24+ly*12-6-Y0).astype(int),0,GH-1)
    centro=liso[gy,gx]+(h1-.5)*.16; lim=.25+.50*F; pav=piso&(tx_i>=0)&((fund<lim-.07)|((centro<lim+.03)&(ju>.02+.05*np.clip(n3-.4,0,1)))); quina=np.minimum(np.minimum(fx+fy,fx+.5-fy),np.minimum(1-fx+fy,1.5-fx-fy)); pav&=~((fund>=lim-.07)&(quina<.12))
    pav&=~(rod&(h1<.70))      # na faixa junto da parede só sobram lajes soltas
    tx=np.zeros((GH,W,3),np.float32)
    for n,k in enumerate(TEX):
        m=pav&(tx_i==n)
        if m.any(): T=TEXTURA[n]; f,t_=TINTA[k]; q=T[np.floor(wy[m]).astype(int)%T.shape[0],np.floor(wx[m]).astype(int)%T.shape[1]]*f; tx[m]=q*.86+c(t_)*.14
    for k,(hx,mx,br) in bairros.TOM.items():
        m=pav&(perto[jy,jx]==NOMES.index(k))
        if m.any(): q=tx[m]; tx[m]=(q*(1-mx)+c(hx)*(q.mean(1,keepdims=True)/.46)*mx)*br
    up=np.zeros_like(pav); up[1:]=pav[:-1]; dn=np.zeros_like(pav); dn[:-1]=pav[1:]; tx[pav&~up]=tx[pav&~up]*1.16; tx[pav&~dn]*=.62; cor[pav]=np.minimum(tx[pav],1); so=up&~pav; cor[so]*=.76
    suja=pav&(fund+(n3-.5)*.16+(grao-.5)*.02>lim-.03); cor[suja]=cor[suja]*.62+tons(CHAO["terra"],v)[suja]*.33; verdin=pav&(ruido(2.4,97,2)+(grao-.5)*.2>.90-.30*V); cor[verdin]=np.where(frio[...,None],c("5a6a4b"),c("75804f"))[verdin]
    # ---------- lajes das ruas
    lj=np.zeros((GH,W),bool)
    def lajes(u,w,qual,comp,fila,seed):
        fy=w/fila; r=np.floor(fy).astype(int)+400; h=np.random.default_rng(seed).random((9,512,512)).astype(np.float32); desl=h[8,(r+qual*31)%512,0]*comp; fx=(u+desl)/comp; k=np.floor(fx).astype(int); H=lambda i: h[i,(r+qual*31)%512,k%512]
        a,b=(fx-k)*comp,(fy-np.floor(fy))*fila; bo=np.minimum(np.minimum(a,comp-a),np.minimum(b,fila-b)); qu=np.minimum(np.minimum(a+b,a+fila-b),np.minimum(comp-a+b,comp-a+fila-b)); return dict(H=H,a=a,b=b,borda=bo-.017-.035*np.clip(ruido(5.5,seed+3,2)-.45,0,1)*(1+H(3)),quina=qu-.09*(.25+1.5*(H(4)>.84)),du=(k+.5)*comp-desl-u,dw=(np.floor(fy)+.5)*fila-w)
    def no_centro(cp,L,deit):
        dx=np.where(deit,L["du"],L["dw"]); dy=np.where(deit,L["dw"],L["du"]); return cp[np.clip(np.round(YY+(dx+dy)*24).astype(int),0,GH-1),np.clip(np.round(XX+(dx-dy)*48).astype(int),0,W-1)]
    def pinta(m,cl,claro,escuro):
        up=np.zeros_like(m); up[1:]=m[:-1]; dn=np.zeros_like(m); dn[:-1]=m[1:]; cl=cl.copy(); cl[m&~up]=c(claro); cl[m&~dn]=c(escuro); cor[m]=cl[m]; lj[m]=True; so=np.zeros_like(m); so[1:]=m[:-1]; so&=~m; cor[so]*=.76
    eb=rua+(n2-.5)*.8+(grao-.5)*.4<.30; trilha=piso&(~pav)&(~eb)&(rr+(n2-.5)*.7+(grao-.5)*.45+(ruido(1.1,331,2)-.42)*1.3<-.02); batido=piso&(~pav)&eb; esc=np.isin(B,(4,5,6,BASES.index("cripta")))[...,None]
    cor[batido]=np.where(esc,tons(["5f553f","6a5f47","756a50","80755a"],v),tons(["7d6644","866f4b","8f7853","98825b"],v))[batido]
    cor[trilha]=cor[trilha]*.55+np.where(esc,tons(["5f553f","6a5f47","756a50","80755a"],v),tons(["7d6644","866f4b","8f7853","98825b"],v))[trilha]*.45      # ruela: só o trilho do passo, falhado
    for tp,comp,fila,seed,falta in (("bairro",.74,.44,303,.20),("principal",.86,.47,301,.025)):
        if campo[tp].min()>.4: continue
        u,w,q,deit=eixo[tp]; L=lajes(u,w+4*fila-LARG[tp],q,comp,fila,seed); cp=campo[tp]; m=(no_centro(cp,L,deit)+(L["H"](0)-.5)*.30<.02)&(L["borda"]>0)&(L["quina"]>0)&(cp<.25)&piso
        furo=ruido(.8,307,2) if tp=="bairro" else 0; m&=~(L["H"](1)<falta+(np.clip(furo-.50,0,1)*2.4 if tp=="bairro" else 0))
        if tp=="principal": cor[(cp<0)&pav]=tons(["86714c","917a53","9b855c"],v)[(cp<0)&pav]
        else: m&=(rp>.10); k=(cp<-.02)&pav&(rp>.1); cor[k]=tons(["86714c","917a53","9b855c"],v)[k]
        cl=tons(["958a6c","9f9475","a99e7e","b3a887","bbb08f"] if tp=="principal" else ["8b8064","958a6c","9f9475","a99e7e"],L["H"](7)*.70+ruido(1.3,91,2)*.34-.02+(grao-.5)*.10)
        esf=np.isin(B,(5,6))[...,None]; cl=np.where(esf,cl*np.array([.86,.91,.93],np.float32),cl)
        if tp=="principal":
            for s in (-.36,.36): t_=(np.abs(w-s+(n1-.5)*.12)<.060+.03*(n2-.5))&(cp<0); cl[t_]*=.86      # trilhos das carroças
        racha=(L["H"](5)>.74)&(np.abs((L["a"]-.4)*(L["H"](6)*2-1)*1.3+(L["b"]-.23)+(n3-.5)*.12)<.016); cl[racha]=c("6f654c"); pinta(m,cl,"c9bd97","6b6148")
        if tp=="principal":      # meio-fio quebrado dos dois lados
            mf=(np.abs(cp-.10)<.05)&piso&(rb>.10)&(rr>.05)&(ruido(1.2,71,2)<.62)&(np.mod(u*1.37,1)>.05); A[mf]=1; cor[mf]=tons(["a79b7b","b3a787","beb391"],ruido(1.4,73))[mf]
    # ---------- a cor de um bairro entra no outro: poeira levada pela rua e pelas aberturas, um pouco por cima do muro
    fu,fv=np.clip(X-TX0+(n1-.5)*1.1,0,TW-1.001),np.clip(Y-TY0+(ruido(.55,17,3)-.5)*1.1,0,TH-1.001); iu,iv=np.floor(fu).astype(int),np.floor(fv).astype(int); pu,pv=(fu-iu)[...,None],(fv-iv)[...,None]
    suave=(LEVADA[iv,iu]*(1-pu)+LEVADA[iv,iu+1]*pu)*(1-pv)+(LEVADA[iv+1,iu]*(1-pu)+LEVADA[iv+1,iu+1]*pu)*pv
    tinta=np.clip(suave/PROPRIA[py_,px_],.62,1.55)-1; tinta=np.sign(tinta)*np.floor(np.abs(tinta)*14+grao[...,None])/14      # em degraus com grão, como o resto do desenho
    solta=(A>0)|pav|mato; m=firme&~solta; pr_=PROPRIA[py_,px_][m]; dif=np.clip(np.abs(tinta[m]).max(1,keepdims=True)*2.4,0,1)*np.where(terra,.8,1.0)[m][:,None]; cor[m]=np.minimum(cor[m]*(1-dif)+suave[m]*np.clip(cor[m].mean(1,keepdims=True)/pr_.mean(1,keepdims=True),.72,1.25)*dif,1)
    # laje e planta têm cor própria: recebem só o tom do vizinho, com a luz delas; multiplicar verde por cinza dava rosa
    m=firme&solta; lz=cor[m].mean(1,keepdims=True); tom_=suave[m]/suave[m].mean(1,keepdims=True); dif=np.clip(np.abs(tinta[m]).max(1,keepdims=True)*1.6,0,1); luz=np.clip(1+tinta[m].mean(1,keepdims=True)*.45,.80,1.14); cor[m]=np.minimum((cor[m]*(1-.42*dif)+lz*tom_*.42*dif)*luz,1)
    # entulho miúdo no pé da parede, em montes
    pe=(piso|terra)&(A==0)&(d_par<1.05)&(ruido(.75,731,2)+(.5-d_par)*.16>.56)&(usado>.12); cu,cw=ax_//7,ay_//4; r_=LOTE[(cw*5)%512,(cu*3)%512]; au,av=ax_%7,ay_%4; pd=pe&(r_>.80)&(au>=1)&(au<=2+np.floor((r_-.80)*20)); cor[pd&(av==1)]=c("b0a383"); cor[pd&(av==2)]=c("8d8166"); cor[pd&(av==3)]*=.68
    bairros.pinta(bairros.Tela(X,Y,X0,Y0,cor,piso&(A<=0)&(d_agua>.30),ruido,grao),MARCAS,1)
    # terra firme de fora: mais batida perto das casas, com pedras
    seco=terra&(ruido(.5,81,3)+(grao-.5)*.14>.66)&~mato; cor[seco]=tons(["86704b","917a53","9b855c"],v)[seco]
    # ---------- beira da água
    bt=borda.ravel()[q_firme]; m_ar=mar.ravel()[q_firme]; d=d_firme
    if True:
        w_=agua&(d<2.4)&(d_mad>.02)
        capa=(piso|muro|terra)&(d_agua<.36)&np.isin(borda[jy,jx],(3,4,5)); al=np.where(np.abs(X-ix)>np.abs(Y-iy),Y,X); jun=np.mod(al*1.28+.5*0+LOTE[(jy*3)%512,(jx*5)%512]*.2,1)>.05; pr=(np.abs(d_agua-.34)>.02); cor[capa]=c("675b42"); mq=capa&jun&pr; A[mq]=1+np.floor(ruido(1.5,313)*2.4)[mq]; cor[mq]=tons(["a59a7b","b1a686","bcb190","c5ba98"],ruido(1.4,315)*.8+(grao-.5)*.15+.1)[mq]; face[capa]=0; lq=mq&(ruido(2.4,97,2)+(grao-.5)*.2>.67); cor[lq]=c("7f8258")
        # bacia fechada: praia de areia que entra na água; mar aberto: barranco curto de pedra e terra, rente à colisão
        larg=np.clip(.62+.62*(ruido(.7,83,2)-.5)*2,.30,1.0); den_t=dente[jy,jx]; praia=w_&(bt==1); larg=np.where(m_ar,.16+.40*np.clip(ruido(.55,87,2)*1.6-.3,0,1),larg); larg=np.where(den_t&m_ar,1.35,larg); hp=-(np.clip(d/larg,0,3)**.85)*18.5+(n2-.5)*2.0; A[praia]=np.maximum(hp,-40)[praia]; face[praia]=4
        sm=praia|(piso&(d_agua<.42+(n2-.5)*.5)&(borda[jy,jx]==1)&(usado>.05))|(terra&(d_agua<.12+1.9*np.clip(ruido(.24,741,3)*1.7-.42,0,1)+(n2-.5)*.6)); cor[sm]=tons(["a08a5e","ab9767","b5a274","beac7f"],v)[sm]
        mol=praia&(A<-10+(grao-.5)*4); cor[mol]=tons(["6f6446","7a6f4e","857a57"],v)[mol]; lama=praia&(A<-14.5+(grao-.5)*2); cor[lama]=tons(["57543f","615d46"],v)[lama]
        fundo_=w_&np.isin(bt,(3,4,5)); A[fundo_]=np.maximum(-19-d*30,-40)[fundo_]; cor[fundo_]=c("57543f")
    # ---------- divisórias
    tv=divisa[jy,jx]; nmuro=np.zeros((GH,W),bool)
    if True:
        ew=novo_muro; so=lambda a,q,e: np.roll(a,-q,e); entre_x=ew&so(ew,1,1)&((so(ew,1,0)&so(so(ew,1,0),1,1))&(so(ew,-1,0)&so(so(ew,-1,0),1,1))); gru_y=ew&so(ew,1,0); dg=gru_y&((so(gru_y,1,1))&(so(gru_y,-1,1)))&(np.arange(TW)[None,:]%4!=1); gru_x=ew&so(ew,1,1); dh=gru_x&((so(gru_x,1,0))&(so(gru_x,-1,0)))&(np.arange(TH)[:,None]%4!=1); ligx,ligy=gru_x&~dh&~entre_x,gru_y&~dg; dl=np.full((GH,W),9.,np.float32)
        for dv in (-1,0,1):
            for du in (-1,0,1):
                a,b=jx+du,jy+dv; a_,b_=np.clip(a,0,TW-2),np.clip(b,0,TH-2); m=ew[b_,a_]; rx,ry=X-(ix+du),Y-(iy+dv)
                for lig,(p,q) in ((ligx[b_,a_],(1,0)),(ligy[b_,a_],(0,1))):
                    k=np.hypot(rx-np.clip(rx,0,1)*p,ry-np.clip(ry,0,1)*q) if p else np.hypot(rx,ry-np.clip(ry,0,1)); t_=m&lig; dl[t_]=np.minimum(dl,k)[t_]
        fr=muro&(ruido(.8,121,2)+(grao-.5)*.2>.46); cor[muro]=tons(["7f6b48","88744f","927e58","9b8861"],v)[muro]; cor[fr]=np.where(frio[...,None],tons(MATO["frio"],vg),tons(["616b41","6c7547","79804f","878a57"],vg))[fr]
        def parede(m,meia,alt,seed,tf,cs):
            w=ruido(1.1,seed,2); t=alt*(.86+.30*w)-np.clip(ruido(.55,seed+5,2)-.60,0,1)*alt*1.7; k=(dl+(n3-.5)*.02<meia)&m&(t>1.5); A[k]=np.maximum(A,np.floor(t))[k]; face[k]=tf; cor[k]=tons(cs,ruido(2.2,seed+13,2)*.9+(grao-.5)*.15+.05)[k]
        parede(muro&(tv==1),.12,20,211,1,("b8a47a","c4b187","cebc93")); parede(muro&(tv==2),.105,15,201,1,("b8a47a","c4b187","cebc93"))
        ant=muro&(tv==4); w=ruido(.62,241,3); t=30*(w-.30)+(np.floor(ruido(2.1,243)*3)-1)*2; k=ant&(dl+(n2-.5)*.10<.21)&(t>3); A[k]=np.clip(np.floor(t),3,23)[k]; face[k]=2; cor[k]=tons(("8f866c","9c9278","a89e83","b3a98d"),ruido(2.2,245,2)*.9+(grao-.5)*.15+.05)[k]
        ent=ant&~k&(ruido(3.3,247,2)+np.clip(.34-dl,0,1)*.7>.74); A[ent]=2+np.floor(n3*3)[ent]; face[ent]=2; cor[ent]=tons(("8f866c","9c9278","a89e83"),n3)[ent]
        can=muro&(tv==3); beira_c=longe(~(ew&(divisa==3)),1)[0]; A[can]=5; face[can]=4; cor[can]=tons(["5d472e","68502f","725a38","6b5a38"],v)[can]; ve=can&(ruido(1.0,221,2)+(grao-.5)*.2>.40); cor[ve]=tons(["515d38","5e6a3f","6c7647","7b8150"],vg)[ve]
        rim=can&(beira_c<.16)&(np.mod(np.where(np.abs(X-ix)>np.abs(Y-iy),Y,X)*1.55+LOTE[(jy*3)%512,(jx*5)%512]*.1,1)>.05); A[rim]=(7+np.floor(ruido(1.55,223)*3))[rim]; face[rim]=2; cor[rim]=tons(["a3987a","afa485","bab08f"],ruido(1.55,227)*.8+(grao-.5)*.15+.1)[rim]
        ru=can&(dl<.11)&(ruido(.7,231,2)>.50); A[ru]=(9+np.floor(ruido(1.3,233)*8))[ru]; face[ru]=2; cor[ru]=tons(("a0957a","aca184","b7ac8c"),n3)[ru]
    # ---------- miudezas: folhas, pedrinhas e moitas, sempre nos mesmos pontos do mundo
    grupo=ruido(.42,85,2); cx,cy=np.floor(SPX-X0).astype(int),np.floor(SPY-Y0).astype(int); den=(cx>8)&(cx<W-9)&(cy>9)&(cy<GH-9)
    for i,j,r1,r2 in zip(cy[den],cx[den],SA[den],SB[den]):
        if mato[i,j] and not pav[i,j]:
            if A[i,j]!=0: continue
            f_=frio[i,j]; q=(c("66734c") if f_ else c("7f8653")) if r1<.5 else (c("3f4c33") if f_ else c("56613a")) if r1<.85 else c("9a9762"); al=2 if r2<.6 else 3
            if r2>.955:      # tufo
                for k in range(-3,4):
                    for t in range(max(2,7-abs(k)-int(r1*3))): cor[i-t,int(j+k*.8+np.sign(k)*(abs(k)>1)*t*.45)]=c(["4c5636","5a653c","6c7647","818855"][(k+int(r1*40))%4])
            else:
                for t in range(al): cor[i-t,j+int(t*(r2*2-1))]=q
        elif piso[i,j] and r2<.10 and rua[i,j]>.12 and not pav[i,j] and A[i,j]==0: k=1+int(r1*3); q=c("c0b48f") if r1<.5 else c("7c7053"); cor[i,j:j+k]=q; cor[i+1,j:j+k]=q*.7
        elif terra[i,j] and r2<.16 and A[i,j]==0: k=1+int(r1*3); q=c("b8ab86") if r1<.5 else c("7c7053"); cor[i,j:j+k]=q; cor[i+1,j:j+k]=q*.7
        if praia[i,j] and m_ar[i,j] and r2>.80 and .02<d[i,j]<.42 and grupo[i,j]>.54:      # pedras soltas na beira do mar aberto
            r=.05+(r1**2)*.17; al=3+r1*7; bas=A[i,j]; s=(slice(max(i-int(r*36)-2,0),i+int(r*36)+3),slice(max(j-int(r*70)-2,0),j+int(r*70)+3)); xx,yy=X[s]-X[i,j],Y[s]-Y[i,j]; k=np.maximum.reduce([(xx*math.cos(q+r2*40)+yy*math.sin(q+r2*40))/r for q in (0,1.1,2.0,3.2,4.1,5.3)]); t=bas+al*np.clip(1.5-k,0,.75)/.75; u_=(k<1)&(praia[s]|terra[s]|piso[s])&(t>A[s]); A[s][u_]=np.floor(t)[u_]; face[s][u_]=4
            e=np.clip(.55-(xx-yy)/r*.25*(k>.55)+(n3[s]-.5)*.5+(grao[s]-.5)*.2,0,.99); cor[s][u_]=tons(["5f5a49","6f6a56","7f7963","908970","a0987d"],e)[u_]
        if muro[i,j] and r2>.42:      # moitas nas divisórias
            t_=tv[i,j]; bas=5 if t_==3 else 0
            if t_ in (1,2,3) and .17<dl[i,j]<.40 or t_==4 and r2>.93 and dl[i,j]>.22:
                r=.09+r1*.10; al=4+r1*6; s=(slice(max(i-int(r*36)-2,0),i+int(r*36)+3),slice(max(j-int(r*70)-2,0),j+int(r*70)+3)); xx,yy=X[s]-X[i,j],Y[s]-Y[i,j]; k=np.hypot(xx,yy)/r; t=bas+al*np.sqrt(np.clip(1-k*k,0,1)); u_=(k<1)&muro[s]&(t>A[s]); A[s][u_]=np.floor(t)[u_]; face[s][u_]=4
                e=np.clip(.55-(xx-yy)/r*.32+(t-bas)/al*.25-.15+(grao[s]-.5)*.30,0,.99); cor[s][u_]=tons([["3f4c2e","4d5a35","5d6b3d","708049"],["46532f","586538","6b7843","82894f"],["4a5a3c","5a6d47","6d8053","849261"]][int(r1*30)%3],e)[u_]
    peca=np.full((GH,W),-1,np.int32)
    for n,(x,y,base,tt) in enumerate(VIRA):
        ca,la=(x-y)*48-X0,(x+y)*24-Y0
        if not (-60<ca<W+60 and -60<la<GH+60): continue
        s=(slice(max(int(la)-40,0),min(int(la)+40,GH)),slice(max(int(ca)-70,0),min(int(ca)+70,W))); x_,y_=X[s],Y[s]; q=np.zeros(x_.shape,bool)
        if not q.size: continue
        for (ax,ay),(bx,by) in zip(base,base[1:]+base[:1]): q^=((ay>y_)!=(by>y_))&(x_<(bx-ax)*(y_-ay)/((by-ay) or 1e-9)+ax)
        dentro=np.full(x_.shape,9.); 
        for (ax,ay),(bx,by) in zip(base,base[1:]+base[:1]): dx,dy=bx-ax,by-ay; k=np.clip(((x_-ax)*dx+(y_-ay)*dy)/(dx*dx+dy*dy),0,1); dentro=np.minimum(dentro,np.hypot(x_-ax-k*dx,y_-ay-k*dy))
        g=grao[s]; w=ruido(2.2,245,2)[s]*.9+(g-.5)*.15+.05; z=np.zeros(q.shape)
        if tt=="antigo": z=np.clip(6+16*np.abs(np.sin((x_-x)*4.1+x))+(ruido(4.5,29,2)[s]-.5)*8,4,22); cl=tons(("8f866c","9c9278","a89e83","b3a98d"),w); fc=2
        elif tt=="canal": z=np.full(q.shape,7.); cl=tons(("a59a7b","b1a686","bcb190"),w); fc=0
        else:      # floreira: beira de pedra ou de adobe, terra e folhagem
            be=dentro<.05; z=np.where(be,8,6+7*np.clip(ruido(5.2,247,2)[s]*1.9-.45,0,1)); cl=np.where(be[...,None],tons(("a3987a","afa485","bab08f") if tt=="canteiro" else ("b8a47a","c4b187","cebc93"),w),tons(["3f4c2e","4d5a35","5d6b3d","708049","8b8f5a"],(z-6)/7*.7+g*.3)); fc=2 if tt=="canteiro" else 1; face[s][q&~be]=4
        q&=np.isin(P[s],(PISO,MURO)); A[s][q]=np.floor(z)[q]; cor[s][q]=cl[q]; peca[s][q]=n
        if fc!=2 or tt in("antigo","canteiro"): m=q if tt in ("antigo","canal") else q&(dentro<.05); face[s][m]=fc
    # ---------- vista 2:1
    H=LADO; W2=slice(PADX,PADX+LADO); y0=OY-Y0; out=np.zeros((H,W,4),np.float32); alto=np.zeros((H,W),np.int16); dono=np.full((H,W),-1,np.int32); feito=np.zeros((H,W),bool); An=np.floor(A); esq,dir_=np.roll(An,3,1),np.roll(An,-3,1); gd=np.roll(A,-3,1)-np.roll(A,3,1); gl=np.clip(gd/6,-1.2,1.2); gl[np.abs(gd)>9]=0; num=np.where(peca>=0,TH*TW+peca,jy*TW+jx); col=ax_[:H]
    FACES={0:["7e7356","8b8062","978c6d"],1:["a58d62","b0986c","baa477"],2:["82775a","8e8365","998e6f"]}
    hs=sorted(set(range(HMAX,HMIN-1,-1)),reverse=True)
    for h in hs:
        s=slice(y0+h,y0+h+H); a=An[s]; novo=~feito&(a>=h)
        if not novo.any(): continue
        frente=An[y0+h+1:y0+h+1+H]; lado=novo&(a>h)&(a-frente>2); cc=cor[s].copy(); cc=np.where((face[s]==4)[...,None],cc,cc*(1+.16*gl[s][...,None])); cc[(face[s]==4)&lado]*=.80
        if lado.any():
            luz=np.where(esq[s]<dir_[s],1.0,.70); luz=np.where(esq[s]==dir_[s],.86,luz); f=face[s]; fund=An[np.clip(np.arange(y0+h,y0+h+H)+4,0,GH-1)]; pe=np.where(fund>-50,h-fund,99)
            for t in (0,1,2):
                m=lado&(f==t)
                if not m.any(): continue
                af={0:10,1:5,2:8}[t]; hh=h+60; fi=hh//af; lf={0:34,1:22,2:26}[t]; u=col+(fi*37)%lf+((fi*fi*13)%9); q=tons(FACES[t],LOTE[(fi*5+t*90)%512,(u//lf)%512]*.95); j=(hh%af==0)|((u%lf)<1); q[j]*=.80 if t!=1 else .93; q[(hh%af==af-1)&~j]*=1.06; cc[m]=(q*luz[...,None])[m]
            ml=lado&(f!=1)&(h<-11); cc[ml]=(cc*.55+c("4a5638")*.35)[ml]; ba=lado&(pe<=2)&(h>-9); cc[ba]*=.80
        vis=firme[s]|(agua[s]&(a>-50)); raso=novo&(h<=AGUA); out[...,:3]=np.where(novo[...,None],cc,out[...,:3]); out[...,3]=np.where(novo,vis,out[...,3])
        if raso.any(): f=float(np.clip((h-HMIN)/(AGUA-HMIN),0,1)); out[raso,3]=0; m=raso&(f*1.05>grao[s])&vis; out[m,:3]=c("5c7462"); out[m,3]=.35+.45*f
        alto[novo]=h; dono[novo]=num[s][novo]; feito|=novo
    pt=slice(y0,y0+H)
    out[((tipo==MURO)&~novo_muro).ravel()[np.clip(dono,0,TH*TW-1)]&(dono>=0)&(dono<TH*TW),3]=0
    out=np.clip(out,0,1); esp=None
    if True:
        s=slice(y0+AGUA,y0+AGUA+H); dp=d[s]; pe_=np.where(bt==1,larg,0.)[s]; dag=(dp-pe_)*62; zona=agua[s]&(alto<=AGUA)&(dag>-20)&(dag<34)&(bt[s]!=4)&(d_mad[s]>.25)
        if zona[:,W2].any(): e=np.zeros((H,W,4),np.float32); e[...,0]=np.clip((dag+24)/58,0,1); e[...,1]=ruido(1.3,151,2)[s]; e[...,2]=ruido(4.5,153)[s]; e[...,3]=zona; esp=e[:,W2]
    su=np.where(mato|((B==7)&firme),2,1); su=np.where(pav|(A==1)|lj,4,su)[pt]; su=np.where(alto!=0,7,su); su=np.where(out[...,3]<.95,0,su)
    return out[:,W2],alto[:,W2],dono[:,W2],esp,su[::4,PADX:PADX+LADO:4]


def principal():
    t0=time.time(); D.mkdir(exist_ok=True,parents=True); quais=[tuple(map(int,q.split(","))) for q in op("--blocos","").split(";") if q] or [(i,j) for j in range(6) for i in range(8)]; CW,CH=96,48+HMAX; celas={}; lista=[]; espumas=[]
    M=None; mw,mh=8*LADO//4,6*LADO//2; M=np.zeros((mh,mw),np.uint8); S=np.zeros((6*LADO//4,8*LADO//4))
    def faz(q):
        r=bloco(*q); print("BLOCO",q,"vazio" if r is None else "ok",round(time.time()-t0),"s",flush=True); return q,r
    ex=ThreadPoolExecutor(int(op("--fios","3")))
    for (bi,bj),r in ex.map(faz,quais):
        if r is None: continue
        out,alto,dono,esp,su=r; S[bj*LADO//4:(bj+1)*LADO//4,bi*LADO//4:(bi+1)*LADO//4]=su; caixa=lambda a: (lambda l,k:(int(k[0])//2*2,int(l[0])//2*2,int(k[-1])+1,int(l[-1])+1))(np.where(a.any(1))[0],np.where(a.any(0))[0])
        if not (out[...,3]>0).any(): continue
        xa,ya,xb,yb=caixa(out[...,3]>0); R.save_png(out[ya:yb,xa:xb],D/f"chao_{bi}_{bj}.png"); lista.append([bi,bj,xa,ya])
        if esp is not None: xa,ya,xb,yb=caixa(esp[...,3]>0); xb+=(xb-xa)%2; yb+=(yb-ya)%2; e=np.pad(esp,((0,2),(0,2),(0,0)))[ya:yb,xa:xb]; R.save_png(e[::2,::2],D/f"espuma_{bi}_{bj}.png"); espumas.append([bi,bj,xa,ya])
        b=out[...,3].reshape(LADO//2,2,LADO//4,4).max((1,3)); M[bj*LADO//2:(bj+1)*LADO//2,bi*LADO//4:(bi+1)*LADO//4]=np.where(b>.95,2,np.where(b>.3,1,0))
        al=((alto>4)|((dono>=TH*TW)&(alto>0)))&(out[...,3]>0); OX,OY=GX+bi*LADO,GY+bj*LADO
        for i in np.unique(dono[al]):
            if i>=TH*TW: x,y=VIRA[int(i)-TH*TW][:2]
            else:
                x,y=int(i)%TW+TX0,int(i)//TW+TY0
                if not novo_muro[y-TY0,x-TX0]: continue
            cx,cy=math.floor((x-y)*48+.5)-OX-48,math.floor((x+y)*24+.5)-OY-24-HMAX; xa,xb,ya,yb=max(cx,0),min(cx+CW,LADO),max(cy,0),min(cy+CH,LADO)
            if xb<=xa or yb<=ya: continue
            q=out[ya:yb,xa:xb].copy(); q[~(al&(dono==i))[ya:yb,xa:xb]]=0; ce=celas.setdefault((x,y),np.zeros((CH,CW,4),np.float32)); ce[ya-cy:yb-cy,xa-cx:xb-cx]=np.maximum(ce[ya-cy:yb-cy,xa-cx:xb-cx],q)
    COL=40; altos=[]
    if celas:
        folha=np.zeros(((len(celas)+COL-1)//COL*CH,COL*CW,4),np.float32)
        for n,((x,y),ce) in enumerate(sorted(celas.items(),key=lambda p:(p[0][0]+p[0][1],p[0][0]))): folha[n//COL*CH:n//COL*CH+CH,n%COL*CW:n%COL*CW+CW]=ce; altos.append([x,y,n%COL*CW,n//COL*CH])
        R.save_png(folha,D/"altos.png")
    R.save_png(np.dstack([np.repeat(S[...,None]*32/255,3,2),np.ones(S.shape)]).astype(np.float32),D/"superficie.png"); margem.grava_mapa(D,M,(GX,GY)); cobre=[[x+TX0,y+TY0] for y in range(TH) for x in range(TW) if tipo[y,x] in (PISO,TERRA) or novo_muro[y,x]]
    json.dump({"parte":PARTE,"canto":[GX,GY],"lado":LADO,"blocos":lista,"espumas":espumas,"celula":[CW,CH],"topo":HMAX,"altos":altos,"tiles":cobre,"muros_fora":[[x,y] for x,y,q in plano["muros"] if q=="sai" and PARTE>=3],"muros_novos":[[x,y] for x,y,_b,_t in VIRA if not (y==31.35 and x>40)]},open(D/"porto.json","w"))
    print("PORTO ok parte",PARTE,"blocos",len(lista),"espumas",len(espumas),"altos",len(altos),round(time.time()-t0),"s")
principal()
