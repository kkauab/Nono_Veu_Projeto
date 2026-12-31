"""Pinta o chão e as paredes das Catacumbas do Eco (docs/CATACUMBAS.md) no estilo do Porto.

Lê as salas de scripts/world/catacombs_layout.gd e grava blocos de 1024 px em assets/world/catacumbas_v1.
Só desenho: tiles, colisão, água que se move, luzes, peças, escada, porta e laje continuam no jogo.
O Nicho Velado sai em blocos próprios (velado_*), usados depois que a laje se abre.

Uso: python3 tools/catacumbas_pintadas/pintar.py   (numpy, scipy e Pillow)
"""
import json,re,numpy as np
from pathlib import Path
from PIL import Image
from scipy import ndimage as nd
R=str(Path(__file__).resolve().parents[2])+'/'
OUT=Path(R+'assets/world/catacumbas_v1')
src=open(R+'scripts/world/catacombs_layout.gd').read()
def block(n):
    s=src[src.index('const '+n+' :='):];s=s[s.index(':=')+2:];d=0
    for i,c in enumerate(s):
        if c in'[{(':d+=1
        if c in']})':
            d-=1
            if d==0: s=s[:i+1];break
    s=re.sub(r'(?m)^\s*#.*$','',s)
    V=lambda *a:tuple(a)
    return eval(s,{'Vector2':V,'Vector2i':V,'Rect2':V,'Rect2i':V,'Color':str,'true':True,'false':False})
# O jogo já escurece e esfria as Catacumbas; a pintura sai mais clara e neutra para compensar.
AMB=np.array([1.12,1.04,.96],np.float32)
FUNDO=np.array([7,13,16])
ROOMS=block('ROOMS');PAS=block('PASSAGES');SE=block('SEALS');LUZES=block('LIGHTS');LUZ_VELADA=block('SECRET_LIGHTS');DRY=block('DRY');DEEP=block('DEEP');MH=block('MAZE_H');MV=block('MAZE_V');MS=[0,4,9,13]
x0,x1,y0,y1=-22,47,-14,50
S=32;W=int((x1-x0+y1-y0)*S)+40;TOP=340;OX=-x0*S+y1*S+20;OY=-(x0+y0)*S//2+TOP
# corta o alto/baixo vazio
P=lambda x,y:(OX+(x-y)*S,OY+(x+y)*S/2)
H=int(P(45.5,27.5)[1]+110)
hx=lambda s:np.array([int(s[i:i+2],16) for i in(0,2,4)],np.float32)
yy,xx=np.mgrid[0:H,0:W].astype(np.float32)
a=(xx-OX)/S;b=(yy-OY)/(S/2);X=(a+b)/2;Y=(b-a)/2;del a,b
def noise(f,seed,oc=3):
    out=np.zeros((H,W),np.float32);amp=1;tot=0
    for o in range(oc):
        g=np.random.default_rng(seed*31+o).random((96,96)).astype(np.float32);ff=f*2**o
        out+=amp*nd.map_coordinates(g,[(Y*ff)%96,(X*ff)%96],order=1,mode='grid-wrap');tot+=amp;amp*=.5
    return out/tot
grain=np.random.default_rng(9).random((H,W)).astype(np.float32)
def tone(cs,v,g=.1):
    p=np.array([hx(c) for c in cs]);return p[np.clip(((v+(grain-.5)*g)*len(cs)).astype(int),0,len(cs)-1)]
hsh=lambda i,j,s:(lambda q:(q-np.floor(q)).astype(np.float32))(np.sin(i*127.1+j*311.7+s*74.7)*43758.5453)
def pintar(REVELADO):
    pass
    # grade de tiles
    G=np.full((90,90),-1)
    salas=[q for q in ROOMS if REVELADO or not q.get('secret')];passagens=[q for q in PAS if REVELADO or not q.get('secret')];gi=lambda t:(t[1]+20,t[0]+30)
    ids=[r['id'] for r in ROOMS]
    def put(x,y,k): G[y+20,x+30]=k
    for k,r in enumerate(salas):
        x,y,w,h=r['rect'];c=r['cut']
        if r['id']=='cata_nichos':
            cells=set()
            for i in range(4):
                for j in range(4): cells|={(MS[i]+p,MS[j]+q) for p in(0,1) for q in(0,1)}
            for c_,r_ in MH: cells|={(p,MS[r_]+q) for p in range(MS[c_],MS[c_+1]+2) for q in(0,1)}
            for c_,r_ in MV: cells|={(MS[c_]+q,p) for p in range(MS[r_],MS[r_+1]+2) for q in(0,1)}
            for i in range(w):
                for j in range(h): put(x+i,y+j,k if (i,j) in cells else k+40)
            continue
        for i in range(w):
            for j in range(h):
                if min(i,w-1-i)+min(j,h-1-j)<c: continue
                put(x+i,y+j,k)
    for p in passagens:
        x,y,w,h=p['rect'];k=ids.index(p['room'])
        for i in range(w):
            for j in range(h):
                if G[y+j+20,x+i+30]<0: put(x+i,y+j,k+20)
    wob=(noise(1.4,5,2)-.5)*.16
    TI=np.clip(np.floor(X+.5+wob).astype(int)+30,0,89);TJ=np.clip(np.floor(Y+.5+wob).astype(int)+20,0,89)
    L=G[TJ,TI];floor=L>=0;rocha=L>=40;room=np.where(L>=40,L-40,np.where(L>=20,L-20,L));is_pas=(L>=20)&~rocha
    inr=lambda r:(X>r[0]-.5)&(X<r[0]+r[2]-.5)&(Y>r[1]-.5)&(Y<r[1]+r[3]-.5)
    K={i:n for n,i in enumerate(ids)}
    v=noise(.5,21,3);v2=noise(1.6,22,3);v=np.clip((v*.6+v2*.4-.5)*1.7+.5,0,1)
    # lajes
    def slabs(u,w,lu,lw,seed):
        row=np.floor(w/lw+wob*.5);fw=(w/lw+wob*.5)%1;uu=u/lu+hsh(row,0,seed)*3+wob*.4;c=np.floor(uu);fu=uu%1
        return hsh(c,row,seed+3)*.55+v*.45,(fw<.09)|(fu<.05),((fw>=.09)&(fw<.18))|((fu>=.05)&(fu<.10))
    img=np.zeros((H,W,3),np.float32)
    PAL={'cata_rotunda':['5d5a66','6c6974','7b7782','8a8690','9a96a0'],'cata_banquete':['5e5359','6e6066','7d6d70','8c7b7a','9a8984'],'cata_sombra':['403f53','4d4c62','5b5a70','69687f','78778e'],'cata_vozes':['55555c','65656b','75757a','858488','959396'],'cata_alagado':['3d5159','4a6169','587178','668087','739096'],'cata_lamento':['5e565f','6d646b','7d7277','8c8183','9b9090'],'cata_tumba':['444255','514f63','5f5d71','6d6b7f','7c7a8d'],'cata_nichos':['4a4854','585662','666470','73717c','818089'],'cata_velado':['494660','56526e','645f7c','726d8a','817c98']}
    SZ={'cata_rotunda':(1.0,.6),'cata_banquete':(1.1,.7),'cata_sombra':(1.6,1.6),'cata_vozes':(1.9,1.0),'cata_alagado':(1.5,.8),'cata_lamento':(.9,.6),'cata_tumba':(2.4,1.2),'cata_nichos':(1.1,1.0),'cata_velado':(1.2,1.0)}
    for n,k in K.items():
        m=(room==k)
        if n=='cata_rotunda':
            rr=np.hypot(X-6,Y-6);th=np.arctan2(Y-6,X-6);u=th*np.maximum(np.floor(rr/.62)*.62,.6);t,j,e=slabs(u,rr,.95,.62,k)
            t2,j2,e2=slabs(X,Y,1.,.6,k);t=np.where(is_pas,t2,t);j=np.where(is_pas,j2,j);e=np.where(is_pas,e2,e)
        else: t,j,e=slabs(X,Y,*SZ[n],k)
        c=tone(PAL[n],t);c[j]*=.62;c[e]*=1.10;img[m]=c[m]
    def band(m,c,al): 
        m=m&floor;img[m]=img[m]*(1-al)+hx(c)*al
    wear=noise(2.2,41,2)>.40
    rr=np.hypot(X-6,Y-6)
    for r0,r1,c in((2.95,3.1,'b58f4e'),(3.1,3.45,'35516b'),(3.45,3.6,'b58f4e'),(5.2,5.32,'8f6f42')): band((rr>r0)&(rr<r1)&(room==0)&~is_pas&wear,c,.8)
    tri=(np.floor(np.arctan2(Y-6,X-6)*18/np.pi)%2==0);band((rr>3.15)&(rr<3.4)&tri&(room==0)&~is_pas&wear,'c9b68c',.75)
    def frame(r,ins,w,c,al=.7):
        d=np.minimum.reduce([X-r[0]+.5,r[0]+r[2]-.5-X,Y-r[1]+.5,r[1]+r[3]-.5-Y]);band((d>ins)&(d<ins+w)&wear,c,al)
    frame((19,1,9,8),0,.16,'8a4436');frame((19,1,9,8),.3,.08,'b58f4e');frame((22,4,3,4),0,.1,'8a4436')
    m=inr((22,4,3,5))&(((np.floor(X*2)+np.floor(Y*2))%2)==0);band(m&wear,'8a4436',.45)
    frame((-1,18,11,10),.55,.14,'35516b');frame((-1,18,11,10),.8,.06,'b58f4e')
    for (cx,cy),r,c in SE:
        r=r/S/1.35
        d=np.hypot(X-cx,Y-cy)
        for q,w in((r,.09),(r*.9,.04),(r*.5,.05)): band((np.abs(d-q)<w)&wear,c,.8)
    # duas vozes: metade gasta e metade nova
    m=(room==K['cata_vozes'])&((X-39.6)-(Y-22.4)*0<0);img[m]*=np.array([.90,.92,1.02]);
    # rachaduras, po e salitre junto das paredes
    dist=nd.distance_transform_edt(floor,sampling=(2,1))/S
    cr=np.abs(noise(.9,61,3)-.5)<.006;img[cr&floor]*=.55
    du=(noise(.7,62,3)+(grain-.5)*.25+np.clip(.55-dist,0,.55)*.55>.72)&floor;img[du]=img[du]*.45+tone(['8d8577','a29a8a'],v2)[du]*.55
    sa=(noise(2.4,63,2)+np.clip(.35-dist,0,.35)*1.1>.90)&floor;img[sa]=img[sa]*.35+hx('c9c7d2')*.65
    sh=np.clip(dist/.5,0,1)*.32+.68;img*=np.where(floor,sh,1)[...,None]
    # sepulturas no chao da Tumba e dos Nichos
    # agua do Nivel Alagado
    al=(room==K['cata_alagado'])&inr((14,17,14,13));dry=np.zeros_like(al);deep=np.zeros_like(al)
    for r in DRY: dry|=inr(r)
    for r in DEEP: deep|=inr(r)
    wat=al&~(dry|nd.binary_dilation(dry&al,iterations=0 or 1));deep&=wat
    wv=np.sin(yy*.55+np.sin(xx*.05+noise(.6,71,2)*9)*2.4);img[wat]=img[wat]*.52+hx('1f5a66')*.48;img[deep]=tone(['071823','0a202d','0d2937'],v)[deep]
    m=wat&(wv>.90)&(noise(1.3,73,2)>.50);img[m]=img[m]*.5+hx('8fc4c6')*.5
    e=wat&nd.binary_dilation(~wat&floor,iterations=2);img[e]=hx('8fb9b8');e=deep&~nd.binary_erosion(deep,iterations=2);img[e]=hx('3f7d86')
    for z in range(9,0,-1):
        q=np.zeros_like(wat);q[z:]=(dry&al)[:-z];q&=wat;img[q]=hx('3c4a4f')*(1.1-z*.05)
    # poco
    well=(np.abs(X-6)<1.5)&(np.abs(Y-6)<1.5);d1=np.minimum(X-4.5,Y-4.5)*S  # profundidade aparente
    dep=np.clip(np.minimum((X-4.5),(Y-4.5))*S*1.0,0,99);t,j,_=slabs(X+Y,dep/20,.8,.5,3);c=tone(['3c3a48','4a4856','5a5764'],t);c[j]*=.6;c*=np.clip(1-dep/58,0,1)[...,None];c+=np.clip(dep/40-.6,0,1)[...,None]*np.array([6,10,22]);img[well]=c[well]
    # ------------ paredes
    HW=62
    nx=np.full((H,W),30000,np.int32);cur=np.full(W,30000)
    for y in range(H-1,-1,-1): cur=np.where(floor[y],y,cur);nx[y]=cur
    z=nx-yy.astype(np.int32);wall=(~floor)&(z<=HW)
    _b=np.clip(nx,0,H-1);_x=xx.astype(int);boca=(np.abs(Y[_b,_x]+7.5)<.3)&(X[_b,_x]>4.5)&(X[_b,_x]<7.6);wall&=~boca
    by=np.clip(nx,0,H-1);xi=xx.astype(int)
    rm=room[by,xi];pas=is_pas[by,xi]
    s5=nd.gaussian_filter1d(np.where(wall,0,0).astype(np.float32),1,axis=1)
    lf=nx[:,:].astype(np.float32);g=np.zeros((H,W),np.float32);g[:,6:-6]=lf[:,12:]-lf[:,:-12]
    left=g<0  # parede que sobe para a direita (lado noroeste)
    u=xx/S;zf=z.astype(np.float32)
    c=tone(['4c4a60','58566d','65637a','737087'],hsh(np.floor((xx+(z//12%2)*16)/32),z//12,7)*.6+v2*.4)
    j=(z%12==0)|(((xx+(z//12%2)*16)%32)<1.4);c[j]*=.72
    def motif(rows,k0,cols,scale,z0,per,sel,skip=()):
        h=len(rows);w=len(rows[0]);px=np.floor((xx%per-(per-w*scale)/2)/scale).astype(int);py=h-1-np.floor((zf-z0)/scale).astype(int)
        ok=wall&sel&(px>=0)&(px<w)&(py>=0)&(py<h);arr=np.array([list(r) for r in rows]);ch=np.full((H,W),'.',dtype='<U1');ch[ok]=arr[py[ok],px[ok]]
        for s,col in cols.items(): c[ch==s]=hx(col)
    nic=lambda lo,hi,per,a0,a1:(zf>lo)&(zf<hi)&((xx%per)/per>a0)&((xx%per)/per<a1)
    def loculi(sel,rows,per=44):
        cu=np.floor(xx/per);f=(xx%per)/per
        for i,(lo,hi) in enumerate(rows):
            n=sel&(zf>lo)&(zf<hi)&(f>.13)&(f<.87);s=hsh(cu,np.full_like(cu,i),4);ed=n&((zf<lo+2)|(zf>hi-2)|(f<.17)|(f>.83));op=n&~ed
            c[ed]=hx('343247');o=op&(s>.42);c[o]=hx('0d0d19');bone=o&(zf<lo+5)&(np.abs(f-.5)<.2);c[bone]=hx('8f8a86')
            sl=op&(s<=.42);c[sl]=(hx('8a8496')*(.9+.2*v2[...,None]))[sl];ln=sl&(np.abs(f-.5)<.2)&((zf-lo)%5<1);c[ln]=hx('4a465c')
    R_=lambda n:rm==K[n]
    W_={}
    loculi(R_('cata_nichos')|R_('cata_velado'),[(7,24),(30,47)]);loculi(R_('cata_tumba')|(pas&~R_('cata_rotunda')),[(9,27)],52)
    def bandw(sel,lo,hi,col): m=wall&sel&(zf>=lo)&(zf<hi);c[m]=hx(col);return m
    al_=np.ones_like(wall)
    bandw(al_,53,55,'b58f4e');bandw(al_,55,62,'2d3f5e');bandw(al_,0,4,'33314a')
    m=wall&(zf>=56)&(zf<61)&(xx%14<6);c[m]=hx('c2a25f')
    s=R_('cata_rotunda');bandw(s,24,26,'b58f4e')
    motif(['..gg..','..tt..','.rrrr.','r.rr.t','..rr..','..ww..','..ww..','..w.w.','.tt.tt'],0,{'g':'c9a45a','t':'8a5a44','r':'8c4b3c','w':'cfc3a6'},2.4,28,36,s)
    s=R_('cata_banquete');bandw(s,0,13,'6b3a34');bandw(s,13,15,'b58f4e')
    ga=wall&s&(np.abs(zf-(47-12*np.sin(np.pi*((xx%52)/52))))<3.2);c[ga]=hx('5c7a4e');m=ga&(grain>.72);c[m]=hx('b3503f');m=wall&s&((xx%52)<4)&(zf>38)&(zf<50);c[m]=hx('b58f4e')
    s=R_('cata_sombra');sil=['..ss..','..ss..','.ssss.','ssssss','s.ss.s','..ss..','.ssss.','.s..s.','.s..s.','.s..s.'];motif(sil,0,{'s':'22203a'},3.6,8,58,s)
    s=R_('cata_vozes');motif(['.kkkkkk.','kppppppk','kpkppkpk','kppppppk','kppkkppk','kpkddkpk','kpkddkpk','kppkkppk','.kkkkkk.'],0,{'k':'4a4658','p':'a39c98','d':'0f0e1b'},3.2,18,64,s)
    s=R_('cata_alagado');m=wall&s&(zf<16+noise(1.2,77,2)*10);c[m]=c[m]*.55+hx('2f5f5a')*.45;m=wall&s&(noise(3,78,2)>.68)&(zf<44);c[m]=c[m]*.5+hx('4f7d66')*.5;loculi(s,[(29,47)],56)
    s=R_('cata_lamento');bandw(s,8,10,'8f6f42')
    car=['t......t','t..kk..t','.tkkkkt.','.tkttkt.','..tttt..','..kttk..','..wwww..','..wwww..','..wrrw..','..wwww..','..wwww..','..wwww..','.wwwwww.','.wwwwww.'];motif(car,0,{'w':'c8bca2','k':'2c2433','t':'94604a','r':'8c4b3c'},2.7,12,32,s)
    cu=np.floor(xx/30);wx=cu*30;tx0,ty0=P(-1.5,21.5);sc=wall&s&((np.abs(xx-tx0)<30))&(zf>9)&(zf<51);c[sc]=tone(['8d8592','9f97a2'],v2)[sc];e=sc&((np.abs(xx-tx0)>27)|(zf<11)|(zf>49));c[e]=hx('b3503f')
    s=R_('cata_tumba')&~pas;bandw(s,34,53,'232a4c');m=wall&s&(zf>36)&(zf<52)&(hsh(np.floor(xx/5),np.floor(zf/5),6)>.86)&(xx%5<2)&(zf%5<2);c[m]=hx('e2c987');bandw(s,32,34,'b58f4e')
    c*=np.where(left,1.0,.74)[...,None];c*=np.clip(.72+zf/HW*.0+ (zf>4)*.28,0,1)[...,None]
    sal=wall&(noise(2.6,79,3)>.66)&(zf<30);c[sal]=c[sal]*.55+hx('b9b7c6')*.45
    img[wall]=c[wall]
    # rocha
    rock=~floor&~wall;dr=nd.distance_transform_edt(rock,sampling=(2,1));t=noise(.8,81,4)
    rk=tone(['2a2938','333243','3d3b4d','474557'],t);
    ck=np.abs(noise(.6,82,3)-.5)<.012;rk[ck]*=.7;q=np.clip(dr/300,0,1)[...,None]**.6;rk=rk*(1-q)+hx('070d10')*q/AMB;img[rock]=rk[rock]
    e=rock&(z>HW)&(z<=HW+4);img[e]=hx('57557a')
    bot=np.zeros_like(floor)
    for q in range(1,15): m=np.zeros_like(floor);m[q:]=floor[:-q];m&=rock&~bot;img[m]=hx('4a4862')*(1-q*.035);bot|=m
    img[rocha]=tone(['2a2938','333243','3d3b4d'],v)[rocha]
    # Calor das lâmpadas na pedra; os anéis de luz do jogo somam por cima.
    luz=np.ones((H,W),np.float32)*0;chao=(~rock)
    for (x,y),r in LUZES+(LUZ_VELADA if REVELADO else []):
        px,py=P(x,y);r*=2.1;a0,a1=int(max(0,px-r)),int(min(W,px+r));b0,b1=int(max(0,py-r)),int(min(H,py+r))
        d=np.hypot(xx[b0:b1,a0:a1]-px,(yy[b0:b1,a0:a1]-py+14)*np.where(yy[b0:b1,a0:a1]<py,1.25,1.9))/r
        f=np.clip(1-d,0,1)**1.35;luz[b0:b1,a0:a1]+=np.floor(f*12+grain[b0:b1,a0:a1]*.9)/12
    img=img*(1+(luz*chao)[...,None]*np.array([.62,.36,.10],np.float32))
    return np.clip(img*AMB,0,255).astype(np.uint8)


LADO=1024
def gravar(nome,img,igual=None):
    blocos=[]
    for l in range(0,H,LADO):
        for c in range(0,W,LADO):
            q=img[l:l+LADO,c:c+LADO]
            if (np.abs(q.astype(int)-FUNDO)<=2).all() or (igual is not None and (q==igual[l:l+LADO,c:c+LADO]).all()): continue
            Image.fromarray(q).save(OUT/f'{nome}_{c//LADO}_{l//LADO}.png',optimize=True);blocos.append([c//LADO,l//LADO])
    return blocos
if __name__=='__main__':
    OUT.mkdir(parents=True,exist_ok=True)
    from multiprocessing import get_context
    with get_context('fork').Pool(2) as p: base,aberto=p.map(pintar,[False,True])
    ficha={'lado':LADO,'origem':[OX,OY],'chao':gravar('chao',base),'velado':gravar('velado',aberto,base)}
    (OUT/'catacumbas.json').write_text(json.dumps(ficha)+'\n')
    print(W,H,ficha)
