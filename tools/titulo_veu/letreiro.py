# Desenho do letreiro O NONO VÉU e do símbolo dos nove véus, em curvas (precisa de shapely). Grava mark.json com os caminhos SVG,
# que viraram assets/ui/titulo_veu/logo.png e nove_veus.png (uma célula por véu: disco, oito véus e o nono, a letra V).
import numpy as np, json
from shapely.geometry import Polygon, Point, MultiPolygon
from shapely.ops import unary_union
from shapely import affinity as A
P=Polygon
def q(a,b,c,n=24):
    t=np.linspace(0,1,n)[:,None]; a,b,c=map(np.array,(a,b,c)); return ((1-t)**2*a+2*t*(1-t)*b+t*t*c).tolist()
def stroke(p0,p1,w0,wm,w1,cut0=0,cut1=0):
    """traço talhado: largo nas pontas, fino no meio, pontas em corte inclinado"""
    p0,p1=np.array(p0,float),np.array(p1,float); d=(p1-p0)/np.linalg.norm(p1-p0); n=np.array([-d[1],d[0]]); m=(p0+p1)/2
    f=lambda s:q(p0+n*s*w0/2+d*s*cut0,m+n*s*(2*wm-(w0+w1)/2)/2,p1+n*s*w1/2+d*s*cut1)
    return P(f(1)+f(-1)[::-1])
def ell(cx,cy,rx,ry,n=96):
    t=np.linspace(0,2*np.pi,n,endpoint=False); return P(np.c_[cx+rx*np.cos(t),cy+ry*np.sin(t)])
def lens(cx,cy,rx,ry,p=1.0):
    y=np.linspace(-1,1,40); x=(1-y*y)**p
    return P(np.r_[np.c_[cx+rx*x,cy+ry*y],np.c_[cx-rx*x[::-1],cy+ry*y[::-1]]]).buffer(0)
def O(H=100):
    return ell(49,H/2,49,H/2+2).difference(A.rotate(lens(49,H/2,27.5,H/2-5,.86),10,origin=(49,H/2)))
def N(H=100):
    l=stroke((9,0),(9,H),13,7,17)
    r=P([(68,0),(89,0)]+q((83.5,3),(82.5,30),(82.5,H*.6))+[(82.5,H+13),(81,H+13)]+q((75.5,H*.8),(75.5,8),(68,0))).buffer(0)
    d=P(q((-7,-3),(16,4),(81.5,H+13))+[(82.5,H+13),(82.5,H*.74)]+q((80,H*.70),(58,H*.46),(27,0))).buffer(0)
    return unary_union([l,r,d])
def U(H=100):
    out=[(0,0)]+q((3,0),(6,28),(6,H*.58))+q((6,H*.60),(6,H+2),(46,H+2))+q((46,H+2),(86,H+2),(86,H*.58))+q((86,H*.55),(85,25),(92,0))
    inn=[(70,0)]+q((78,4),(79.5,25),(79,H*.58))+q((79,H*.6),(79,H-7),(52,H-7))+q((52,H-7),(23.5,H-7),(23,H*.55))+q((22.6,H*.40),(22.6,22),(28,0))
    return P(out+inn).buffer(0)
def E(H=100):
    s=stroke((12,0),(12,H),23,15,25)
    def bar(y,L,up,dn,t,cut):
        return P(q((8,y-t/2),(L*.72,y-t/2),(L,y-up))+q((L+cut,y+dn),(L*.70,y+t/2),(8,y+t/2))).buffer(0)
    a=bar(3,60,3,15,6,3); b=bar(H*.47,47,9,9,5.4,0); c=bar(H-3,64,17,3,6,5)
    acc=P(q((25,-9),(36,-18),(55,-36))+q((52,-24),(44,-14),(28,-6))).buffer(0)
    return unary_union([s,a,b,c,acc])
def V(H=100,W=128,m=8,b=1.0):
    """nove véus pendurados nos mesmos dois pontos; o nono, o mais fundo, é a letra"""
    cx=W/2; vx=(cx,H+17)
    oL=q((0,0),(22,44),vx); oR=q(vx,(W-22,44),(W,0))
    iL=q((22,0),(35,40),(cx,H-10)); iR=q((cx,H-10),(W-27,40),(W-12,0))
    nono=P([(-11,0)]+q((-9,.4),(-1,1),(3,7))+oL[4:]+oR+iR[::-1]+iL[::-1]).buffer(0)
    hull=P([(10,-5)]+oL[6:]+oR[:-6]+[(W-6,-5)]).buffer(0).buffer(-3)
    iL,iR=np.array(iL),np.array(iR)[::-1]; x=np.linspace(-1,1,161); out=[nono]
    for k in range(m):
        f=k/(m-1) if m==8 else .12+.76*k/(m-1); y0=5+f*25; dep=13+f*41
        l=np.interp(y0,iL[:,1],iL[:,0])-4; r=np.interp(y0,iR[:,1],iR[:,0])+4
        c,w=(l+r)/2,(r-l)/2; p=2.4-f*1.0
        up=np.c_[c+w*x,y0+dep*(1-np.abs(x)**p)]; t=b*(3.9-1.0*f)*(.30+.70*(1-x**2))
        out.append(P(np.r_[up,np.c_[up[:,0],up[:,1]+t][::-1]]).buffer(0).intersection(hull))
    return unary_union(out)
def place(items,gap):
    x=0; res=[]
    for g,k in items:
        b=g.bounds; res.append(A.translate(g,x-b[0]+k,0)); x+=b[2]-b[0]+gap+k
    return unary_union(res)
def path(g,s=1,dx=0,dy=0):
    g=g.simplify(.06); r=''
    for p in (g.geoms if isinstance(g,MultiPolygon) else [g]):
        for ring in [p.exterior,*p.interiors]:
            c=list(ring.coords)[:-1]; r+='M'+'L'.join(f'{a*s+dx:.1f} {b*s+dy:.1f}' for a,b in c)+'Z'
    return r
def fit(g,w): 
    b=g.bounds; s=w/(b[2]-b[0]); return A.translate(A.scale(g,s,s,origin=(0,0)),-b[0]*s,0),s
nono=lambda gap=9:place([(O(),0),(N(),40),(O(),0),(N(),0),(O(),0)],gap)
veu=lambda gap=9:place([(V(),0),(E(),-12),(U(),1)],gap)
if __name__=='__main__':
    W=400
    b,sb=fit(veu(),W); a,sa=fit(nono(),W)
    ab=a.bounds; bb=b.bounds
    b=A.translate(b,0,ab[3]-bb[1]+0); 
    stack=dict(a=path(a,dy=-ab[1]),b=path(b,dy=-ab[1]),w=W,h=b.bounds[3]-ab[1])
    line=[A.scale(nono(),1,1),A.translate(veu(),nono().bounds[2]+44,0)]; y=min(g.bounds[1] for g in line)
    ln=dict(a=path(line[0],dy=-y),b=path(line[1],dy=-y),w=line[1].bounds[2],h=max(g.bounds[3] for g in line)-y)
    v=V(); disc=ell(66,-9,14,14); vb=v.union(disc).bounds
    sym=dict(a=path(disc,dx=-vb[0],dy=-vb[1]),b=path(v,dx=-vb[0],dy=-vb[1]),w=vb[2]-vb[0],h=vb[3]-vb[1])
    v=V(m=3,b=2.3); disc=ell(65,-6,17,17); vb=v.union(disc).bounds
    ico=dict(a=path(disc,dx=-vb[0],dy=-vb[1]),b=path(v,dx=-vb[0],dy=-vb[1]),w=vb[2]-vb[0],h=vb[3]-vb[1])
    json.dump(dict(stack=stack,line=ln,sym=sym,ico=ico),open('mark.json','w'))
