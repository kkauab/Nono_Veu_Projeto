"""Bases de chão das árvores (só desenho): canteiro, lajes quebradas e monte de areia. Pixel a pixel, projeção 2:1, paleta do chão v8."""
import sys, numpy as np
from pathlib import Path
sys.path.insert(0,"D:/Nono_Veu/tools/blender/senu_3d2d_v1")
import senu_rig as R
RAIZ=Path("D:/Nono_Veu"); W,H=128,80; CX,CY=64,40
c=lambda s: tuple(int(s[i:i+2],16)/255 for i in (0,2,4))
TERRA=[c("5e4630"),c("4b3b2d"),c("674d34")]; MATO=[c("5a623e"),c("7d8051"),c("465b36")]; PEDRA=[c("a49a7c"),c("8c8870"),c("bdad89")]; AREIA=[c("c39e65"),c("b08a58"),c("d8bd86")]; ESC=c("332e28"); PRE=c("14252c")
def tufo(a,r,x,y,alt=4):
    for k in (-2,-1,0,1,2):
        n=max(1,alt-abs(k)+int(r.integers(-1,2)))
        for j in range(n):
            xx,yy=x+k+(k//2 if j>1 else 0),y-j
            if 0<=yy<H and 0<=xx<W: a[yy,xx]=(*MATO[1 if j==n-1 else (0 if k%2 else 2)],1)
def terra(r,x,y): 
    v=r.random(); return TERRA[1] if v<.22 else TERRA[2] if v<.40 else MATO[0] if v<.46 else TERRA[0]
def canteiro(rx,seed,redondo=False):
    """Moldura de blocos de pedra com 4 px de altura; terra e mato dentro."""
    a=np.zeros((H,W,4)); r=np.random.default_rng(seed); ALT=4
    def d(x,y):
        u,v=abs(x-CX+.5)/rx,abs(y-CY+.5)/(rx/2)
        return max(u+v,(u*u+v*v)**.5*1.28) if redondo else u+v
    borda=1-8/rx
    for y in range(H-1,-1,-1):      # face da frente
        for x in range(W):
            if d(x,y)<=1:
                for j in range(ALT+1):
                    if y+j<H and a[y+j,x,3]==0: a[y+j,x]=(*(ESC if j==ALT else (c("5e5b4c") if x>CX else c("716c58"))),1)
    for y in range(H):
        for x in range(W):
            q=d(x,y)
            if q>1: continue
            if q>borda:
                lado=(x-CX)*(1 if y>=CY else -1); bloco=int(abs(x-CX)//9)+(3 if x>CX else 0)+(5 if y>CY else 0); cor=PEDRA[(bloco*7+seed)%3]
                if abs(x-CX)%9==0 and abs(x-CX)>1: cor=c("5e5b4c")
                if q>1-1.9/rx: cor=PEDRA[2] if y<CY or x<CX else PEDRA[0]
                a[y,x]=(*cor,1)
            else: a[y,x]=(*(ESC if q>borda-2.6/rx and y<CY else terra(r,x,y)),1)
    for k in range(int(rx/3.2)):
        t=r.random()*6.283; m=(borda-.18)*(.55+.45*r.random()); tufo(a,r,int(CX+np.cos(t)*rx*m*.7),int(CY+np.sin(t)*rx*.5*m*.7),int(r.integers(3,6)))
    return a
def quebrada(rx,seed):
    """Terra aberta pelas raízes, com lajes partidas e levantadas em volta."""
    a=np.zeros((H,W,4)); r=np.random.default_rng(seed); f=r.random(4)*6.28
    def raio(t): return 1+.13*np.sin(3*t+f[0])+.10*np.sin(5*t+f[1])+.06*np.sin(9*t+f[2])
    for y in range(H):
        for x in range(W):
            u,v=(x-CX+.5)/rx,(y-CY+.5)/(rx/2); q=np.hypot(u,v)/raio(np.arctan2(v,u))*1.22
            if q<=1: a[y,x]=(*(ESC if q>.90 and v<.1 else MATO[0] if q>.80 and r.random()<.55 else terra(r,x,y)),1)
    for k in range(int(rx/3.4)):      # lajes soltas: losangos 2:1 com espessura
        t=k*6.283/int(rx/3.4)+r.random()*.5; px=int(CX+np.cos(t)*rx*.80); py=int(CY+np.sin(t)*rx*.40); m=int(r.integers(5,10)); n=int(r.integers(3,5)); cor=PEDRA[int(r.integers(0,2))]; ex=int(r.integers(1,4))
        for j in range(ex+1,-1,-1):
            for y in range(-n,n+1):
                for x in range(-m,m+1):
                    q=abs(x)/m+abs(y)/n
                    if q<=1 and 0<=py+y+j-ex<H and 0<=px+x<W: a[py+y+j-ex,px+x]=(*((PEDRA[2] if q>.72 and y<0 else cor) if j==0 else ESC if j==ex+1 else c("5e5b4c")),1)
    for k in range(int(rx/3)):
        t=r.random()*6.283; tufo(a,r,int(CX+np.cos(t)*rx*.55),int(CY+np.sin(t)*rx*.27),int(r.integers(3,6)))
    return a
def monte(rx,seed):
    """Areia e terra acumuladas no pé: borda pontilhada que some no chão."""
    a=np.zeros((H,W,4)); r=np.random.default_rng(seed); f=r.random(3)*6.28; bayer=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16
    for y in range(H):
        for x in range(W):
            u,v=(x-CX+.5)/rx,(y-CY+.5)/(rx/2); t=np.arctan2(v,u); q=np.hypot(u,v)/(1+.12*np.sin(2*t+f[0])+.09*np.sin(5*t+f[1]))*1.18
            if q<=1 and (1-q)*2.6>bayer[y%4,x%4]:
                cor=(TERRA[0] if r.random()<.6 else TERRA[2]) if q<.36 else AREIA[1] if q<.62 or v>.15 else AREIA[2] if v<-.25 and r.random()<.5 else AREIA[0]
                a[y,x]=(*cor,1)
    for k in range(3): 
        t=r.random()*6.283; tufo(a,r,int(CX+np.cos(t)*rx*.45),int(CY+np.sin(t)*rx*.22),int(r.integers(2,5)))
    return a
def relva(rx,seed):
    """Pé na grama: terra escura das raízes que some no capim, com tufos em volta. Sem pedra."""
    a=np.zeros((H,W,4)); r=np.random.default_rng(seed); f=r.random(3)*6.28; bayer=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16
    for y in range(H):
        for x in range(W):
            u,v=(x-CX+.5)/rx,(y-CY+.5)/(rx/2); t=np.arctan2(v,u); q=np.hypot(u,v)/(1+.15*np.sin(2*t+f[0])+.12*np.sin(5*t+f[1]))*1.2
            if q<=1 and (1-q)*2.1>bayer[y%4,x%4]: a[y,x]=(*(TERRA[1] if q<.34 else terra(r,x,y) if q<.62 else MATO[2] if r.random()<.6 else MATO[0]),1)
    for k in range(int(rx/1.7)):
        t=k*2.4+r.random(); m=.45+.5*r.random(); tufo(a,r,int(CX+np.cos(t)*rx*m),int(CY+np.sin(t)*rx*.5*m),int(r.integers(4,8)))
    return a
BASES={"canteiro_a":canteiro(31,3),"canteiro_b":canteiro(31,11,True),"canteiro_g":canteiro(43,5,True),"quebrada_a":quebrada(29,2),"quebrada_b":quebrada(29,9),"quebrada_g":quebrada(42,4),"monte_a":monte(25,1),"monte_b":monte(25,6),"monte_c":monte(28,8),"canteiro_m":canteiro(36,7,True),"canteiro_l":canteiro(39,12),
"quebrada_p":quebrada(24,13),"quebrada_q":quebrada(24,21),"monte_p":monte(21,3),"monte_q":monte(21,14),"monte_t":monte(27,17),
"relva_a":relva(25,4),"relva_b":relva(25,15),"relva_g":relva(36,8),"relva_p":relva(19,22),"relva_q":relva(19,30)}      # menores: arbustos, juncos e tronco caído
if __name__=="__main__":
    S=RAIZ/"qa/arvores_3d/saida_v3"; o=np.concatenate(list(BASES.values()),1).astype(np.float32); R.save_png(o,S/"bases.png")
    al=o[...,3:]; z=np.dstack([o[...,:3]*al+np.array((.53,.53,.42))*(1-al),np.ones(o.shape[:2])]).astype(np.float32); R.save_png(z.repeat(4,0).repeat(4,1),RAIZ/"tmp/bases.png"); print("BASES ok",list(BASES))