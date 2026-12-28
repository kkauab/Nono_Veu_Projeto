# O pôr do sol é o véu: o céu é um pano que se abre no deserto e mostra a noite atrás dele. 640x360, tudo desenhado aqui.
# python pintar.py grava veu-loop.webp (assets/ui/titulo_veu/veu_laco.webp), veu-abre.webp (veu_abre.webp) e veu-still.png na pasta atual; `pintar.py capa` faz a capa.
import numpy as np, math, sys
from PIL import Image
CAPA=len(sys.argv)>1
W,H=(320,480) if CAPA else (640,360)
CX,YB=(166,250) if CAPA else (440,244)
yy,xx=np.mgrid[0:H,0:W].astype(float)
B4=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16.+1/32-.5
Q=np.tile(B4,(H//4+1,W//4+1))[:H,:W]
hx=lambda s:np.array([[int(c[i:i+2],16) for i in (0,2,4)] for c in s.split()],float)
SUN=hx('1c0f1e 2c1426 431b2e 5f2432 7f2f33 a03f33 bf5532 d87234 e9923f f3b154 fbcf74 ffe7a3 fff6d2')   # ameixa -> ferrugem -> ouro
SAND=hx('24121f 3a1a28 54252e 733431 934833 b36238 cd8042 e09f53 efbd6c f9d98f fff0c0')
NIGHT=hx('050716 090d26 0f1739 172450 21366b 2f4f88 4a76a6 7fa9c4 c4dde0')
COOL=hx('160f26 1f1838 2b264f 3a3a68 4d5682 68799a 8ea3b4 bccbcb')
ramp=lambda R,v,d=.9:R[np.clip(np.floor(v+Q*d+.5),0,len(R)-1).astype(int)]
rng=np.random.default_rng(9)
def noise(x,y,s=0):
    i,j=np.floor(x),np.floor(y); f,g=x-i,y-j; f=f*f*(3-2*f); g=g*g*(3-2*g)
    h=lambda a,b:np.modf(np.abs(np.sin(a*127.1+b*311.7+s*17.3)*43758.5453))[0]
    return (h(i,j)*(1-f)+h(i+1,j)*f)*(1-g)+(h(i,j+1)*(1-f)+h(i+1,j+1)*f)*g
def scene(t=0.,opn=0.):
    lean=CX+10*np.sin((yy-40)/95.)*np.clip(1-yy/YB,0,1)
    dx=xx-lean; side=np.where(dx<0,-1.,1.); gap=np.maximum(YB+16-yy,3.)
    c=np.abs(dx)*gap; c0=(2900+230*np.sin(yy/37.+side)+90*np.sin(t+yy/30.))*(1+opn)
    u=np.log(np.maximum(c,1.)/(2700.*(1+opn)))+.0
    # ---- pregas do pano: seguem da fenda até deitar no horizonte e virar areia
    wob=.35*np.sin(yy/52.+side*1.3)+.10*np.sin(t+u*2+side)+.5*noise(u*1.2+9,yy/90.,2)
    def crease(p,sh): # perfil assimétrico: dobra viva e barriga macia
        m=np.mod(p/(2*np.pi),1.); return np.where(m<sh,m/sh,(1-m)/(1-sh))*2-1
    A=crease(u*13+wob*2.6+side*.7,.24 ); B=crease(u*29+wob*4+2,.35); C=crease(u*5.5+wob*1.5+1,.3)
    fold=(.55*A+.25*B+.45*C); fold=np.where(side<0,fold,-fold)
    near=np.exp(-u/1.1)
    amp=1.0+1.25*np.clip(near,0,1)
    sunx,suny=(52,204) if CAPA else (292,196)
    # ---- o pôr do sol estampado no pano, torcido pelas pregas
    sxx=xx+fold*(3.5+5.5*near)*np.clip(np.hypot(xx-sunx,yy-suny)/40,.45,1); syy=yy+fold*(3+4*near)+7*np.exp(-u/.8)
    h=np.clip(syy/YB,0,1.05); g=1.6+8.2*h**1.55
    
    d=np.hypot((sxx-sunx),(syy-suny)*1.05); g+=3.4*np.exp(-(d/92)**1.25)
    cl=noise(sxx/70.+3,syy/8.5,4)*.65+noise(sxx/26.,syy/4.5,5)*.35; band=np.clip((cl-.56)*6,0,1)*np.clip((h-.18)*3,0,1)*np.clip((1.0-h)*6,0,1)
    g+=np.where(syy<suny-12,-1,1)*0-band*1.5+np.clip((cl-.50)*8,0,1)*(1-band)*.8*(h>.3)
    disc=d<25; g=np.where(disc,11.7-.02*(syy-suny),g)
    g+=fold*amp
    if not CAPA: q=1/(1+np.exp((xx-212-28*np.clip((190-yy)/40,0,1))/22.)); g=g*(1-q)+q*np.minimum(1.3+g*.21,3.9)
    img=ramp(SUN,g)
    # ---- barra bordada do pano
    e=(c-c0)/np.hypot(gap,np.abs(dx)); op=e<0
    along=np.cumsum(np.ones_like(yy),0)
    trim=(e>=0)&(e<7); 
    pat=np.where(e<1.2,10,np.where(e<2.2,3,np.where(e<5.2,np.where(np.mod(yy+np.abs(e-3.7)*1.6,7)<3.2,9,4),np.where(e<6.1,3,8))))
    img=np.where(trim[...,None],ramp(SUN,pat+fold*1.1-1.0*(side>0)*1.0,.5),img)
    under=(e>=7)&(e<10); img=np.where(under[...,None],ramp(SUN,g-3.2),img)
    # ---- a noite atrás do véu
    neb=noise(xx/38.+yy/60.,yy/44.,7)*.6+noise(xx/15.,yy/17.,8)*.4
    n=.9+3.4*np.clip(1-np.abs(xx-CX-8*np.sin(yy/40.))/ (46+120*opn),0,1)*neb+2.0*np.clip((yy/YB)-.55,0,1)*2
    if opn: k=min(1,opn/6); way=np.exp(-((yy-95-.42*(xx-CX)+14*np.sin(xx/60.))/46.)**2); n=n*(1-k)+k*(.7+3.6*way*(.35+.9*neb)+1.9*np.clip(yy/YB-.5,0,1)*2)
    n-=2.2*np.exp(e/5.)*(e<0)
    night=ramp(NIGHT,n)
    r=np.random.default_rng(4); 
    for _ in range(420 if not CAPA else 220):
        x=int(np.clip(r.normal(CX,60+0*opn) if r.random()<.28 else r.uniform(0,W),1,W-2)); y=int(r.uniform(0,YB+6)); b=r.random(); ph=r.uniform(0,6.28)
        if y>=H-1: continue
        k=6+b*2+.9*math.sin(t+ph); night[y,x]=NIGHT[int(np.clip(k,3,8))]
        if b>.93:
            for a,bb in((1,0),(-1,0),(0,1),(0,-1)): night[y+bb,x+a]=NIGHT[6 if math.sin(t+ph)>0 else 5]
    # lua velada: um anel fino
    mx,my=CX+4,YB-112; md=np.hypot(xx-mx,yy-my); 
    night=np.where((md<14)[...,None],NIGHT[1],night); md2=np.hypot(xx-mx-3.5,yy-my+3)
    night=np.where(((md<14)&(md2>13))[...,None],hx('ffe7a3')[0],night); night=np.where(((md<15.4)&(md>=14))[...,None],NIGHT[4],night)
    img=np.where(op[...,None],night,img)
    return img,dict(op=op,e=e,fold=fold)
def dunes(img,t=0.,opn=0.):
    """oito dunas até o pano, que é o nono véu"""
    n=8; r=np.random.default_rng(21); base=YB-3
    for i in range(n):
        f=i/(n-1); y0=base+ (H-base-26)*f**1.55; am=2.2+19*f; wl=150+330*f; ph=[.4,2.2,4.1,.9,3.0,5.2,1.55,4.55][i]
        x=xx[0]; s=x/wl*2*np.pi+ph
        cr=y0-am*(.62*np.sin(s+.55*np.sin(s))+.28*np.sin(s*2.3+ph*2)+.04*np.sin(s*5+i))
        dip=np.exp(-((x-CX)/(46+70*f))**2); cr=cr+dip*am*.7*(i<6)
        if i==6: cr=cr*(1-dip)+dip*(YB+62-7*np.cos((x-CX)/38))
        if i==7: cr=cr+dip*14
        below=yy>=cr[None,:]; dep=yy-cr[None,:]
        # crista sinuosa: divide a face de sol da face de sombra
        ss=(xx+dep*(1.5-.5*f)+ (6+16*f)*np.sin(dep/(9+20*f)+i))/wl*2*np.pi+ph
        slope=np.cos(ss+.55*np.sin(ss))*(1+.55*np.cos(ss))+.35*np.cos(ss*2.3+ph*2)
        lit=np.clip(slope*2.2,-1,1)
        v=4.6-1.0*f+2.6*lit+.9*np.exp(-dep/(3+4*f))-dep/(60+30*f)*1.3
        rip=np.sin((dep*(1.25-.75*f)+3.2*np.sin(xx/(14+20*f)+i)+xx*.10)*(1.15)); v+=np.where(lit>0,.55,.32)*rip*np.clip(dep/8,0,1)*(f>.25)
        v+=1.3*np.exp(-((xx-(52 if CAPA else 292))/150)**2)*(1-f)
        if not CAPA: q=1/(1+np.exp((xx-205)/24.)); v=v*(1-q)+q*(.3+v*.27)
        col=ramp(SAND,v,.85)
        beam=np.exp(-(((xx-CX)/(20+dep*0+ (yy-base)*.62+30*opn))**2))*np.clip(1.15-(yy-base)/(135.*(1+opn/4)),0,1)
        cv=2.6+1.6*lit+3.0*beam+.5*rip*(f>.25)-dep/80
        m=(beam+Q*.35)>.42; col=np.where(m[...,None],ramp(COOL,cv,.85),col)
        rim=(dep>=0)&(dep<1.0)&(slope>-.2); col=np.where(rim[...,None],np.where(m[...,None],COOL[7],SAND[np.where(xx<215,3,10 if f<.7 else 9)] if not CAPA else SAND[10]),col)
        img=np.where(below[...,None],col,img)
        yield_i[i]=cr
    return img
yield_i={}
SENU='''
......hhhh........
.....hhhhhh.......
.....hhhhhh.......
.....wwwwwwww.....
.....hhhhhh..ww...
.....hhhhhh....w..
......ssss........
.....ggggg........
....ccccccc.......
...cCcccDccc......
...cCccDcccc......
...cCccDccDc......
...cCccDccDcc.....
...cCcccDcDcc.....
..ccCccDccDccc....
..cCcccDccDccc....
..cCccDcccDcccc...
..cCccDccDcccDcc..
..cCccDccDcccDcc..
..cCccDcccDccDccc.
..cCcccDccDcccDcc.
..gCcccDccDcccDcg.
...ggccDccDccDgg..
.....ggggggggg....
......bb..bb......
......bb..bb......
......bb..bb......
......BB...BB.....'''.strip('\n').split('\n')
PAL=dict(h='170d16',w='f6e6c4',s='9a5a3a',c='1f8077',C='38b3a0',D='125049',g='f0c46c',b='6a3f2a',B='2b1720')
def senu(img,x,y,t):
    px={}; n=len(SENU)
    for j,row in enumerate(SENU):
        for i,ch in enumerate(row):
            if ch=='.': continue
            o=0
            if 8<j<24 and i>9: o=round(1.3*math.sin(t*2-j*.45)*(j-8)/13)
            dy=round(.8*math.sin(t*2+i)) if ch=='w' and i>9 else 0
            px[(x-8+i+o,y-n+2+j+dy)]=ch
    for (a,b) in list(px):
        for c,d in ((a+1,b),(a-1,b),(a,b-1)):
            if (c,d) not in px and 0<=c<W and 0<=d<H: img[d,c]=hx('150b18')[0]
    for (a,b),ch in px.items():
        if 0<=a<W and 0<=b<H: img[b,a]=hx(PAL[ch])[0]
    return img
def frame(t=0.,opn=0.):
    img,_=scene(t,opn); img=dunes(img.copy(),t,opn)
    x=CX-6; y=int(yield_i[6][x])+1
    # pegadas: a memória que a areia apaga
    cr=yield_i[6]
    for k in range(26):
        fy=y+4+k*(3.0+k*.13); fx=x+1-7*math.sin(k*.22)-k*2.1+(2 if k%2 else -2)
        if fy<H-1 and 1<fx<W-3 and k<24: 
            a=max(0,1-k/24); q=img[int(fy),int(fx):int(fx)+2+(k>8)]; img[int(fy),int(fx):int(fx)+2+(k>8)]=q*(1-.72*a); q2=img[int(fy)+1,int(fx):int(fx)+2+(k>8)]; img[int(fy)+1,int(fx):int(fx)+2+(k>8)]=q2*(1-.5*a)+COOL[6]*.5*a
    for k in range(34): # sombra longa
        sx,sy=x+4+k,int(y+k*.32)
        if sx<W and sy<H: img[sy:sy+max(1,3-k//12),sx]=img[sy:sy+max(1,3-k//12),sx]*.55
    img=senu(img,x,y,t)
    # aves rumo à fenda
    for k,(bx,by) in enumerate(((-92,-150),(-80,-157),(-71,-147),(-58,-155),(-104,-143))):
        up=math.sin(t*2+k*1.4)>0; X,Y=int(CX+bx),int(YB+by)
        for a,b in ((0,0),(-1,-1 if up else 0),(1,-1 if up else 0),(-2,-2 if up else 1),(2,-2 if up else 1)): img[Y+b,X+a]=hx('24121f')[0]
    # areia no vento
    r=np.random.default_rng(2)
    for _ in range(60):
        x0,y0,o,l=r.uniform(-40,W),r.uniform(YB-4,H-16),r.random(),r.integers(1,4); p=(t/(2*math.pi)+o)%1
        if .12<p<.8:
            X,Y=int(x0+64*p),int(y0+2.5*math.sin(p*5+o*9))
            if (0 if CAPA else 215)<=X<W-4: img[Y,X:X+l]=SAND[9]
    return img.astype(np.uint8)
def one(a):
    k,i=a; return frame(2*math.pi*i/16,0) if k=='l' else frame(2*math.pi*(i*2%16)/16,((i+1)/10)**2.4*60)
if __name__=='__main__' and CAPA: Image.fromarray(frame()).resize((W*2,H*2),0).save('veu-capa.webp',lossless=True)
elif __name__=='__main__':
    from multiprocessing import Pool
    with Pool(4) as p: L=p.map(one,[('l',i) for i in range(16)]); O=p.map(one,[('o',i) for i in range(10)])
    grid=lambda F,c:Image.fromarray(np.vstack([np.hstack(F[r:r+c]) for r in range(0,len(F),c)]))
    grid(L,4).save('veu-loop.webp',lossless=True); grid(O,5).save('veu-abre.webp',lossless=True); Image.fromarray(L[0]).save('veu-still.png')
