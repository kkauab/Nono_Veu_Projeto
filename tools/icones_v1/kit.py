import math
from PIL import Image
def hx(h,a=255): h=h.lstrip('#'); return (int(h[0:2],16),int(h[2:4],16),int(h[4:6],16),a)
L=(-0.55,-0.65,0.52); n_=math.sqrt(sum(v*v for v in L)); L=tuple(v/n_ for v in L)
B2=[[0,2],[3,1]]
class Img:
    def __init__(s,w,h): s.w,s.h=w,h; s.m=[[None]*w for _ in range(h)]; s.c=[[None]*w for _ in range(h)]
    def put(s,x,y,col,mat='x'):
        if 0<=x<s.w and 0<=y<s.h: s.c[y][x]=col; s.m[y][x]=mat
    def fill(s,test,ramp,normal=None,mat='x',dither=False,amb=0.0):
        n=len(ramp)
        for y in range(s.h):
            for x in range(s.w):
                X,Y=x+.5,y+.5
                if not test(X,Y): continue
                if normal:
                    nx,ny,nz=normal(X,Y); l=math.sqrt(nx*nx+ny*ny+nz*nz) or 1
                    d=(nx*L[0]+ny*L[1])/l + nz/l*L[2]-0.1
                    d=max(-1,min(1,d+amb))
                    t=(d*0.5+0.5)*(n-1)
                else: t=(n-1)/2
                f=t-int(t); i=int(t)
                if dither and 0.35<f<0.65 and B2[y%2][x%2]>=2: i+=1
                elif f>=0.65: i+=1
                i=max(0,min(n-1,i))
                s.put(x,y,ramp[i],mat)
    def has(s,x,y): return 0<=x<s.w and 0<=y<s.h and s.c[y][x] is not None
    def outline(s,col='#140c08',lit=None):
        pts=[]
        for y in range(s.h):
            for x in range(s.w):
                if s.c[y][x] is None:
                    nb=[(a,b) for a,b in((1,0),(-1,0),(0,1),(0,-1)) if s.has(x+a,y+b)]
                    if nb: pts.append((x,y,nb))
        for x,y,nb in pts:
            s.c[y][x]=col; s.m[y][x]='ol'
    def image(s):
        im=Image.new('RGBA',(s.w,s.h),(0,0,0,0)); p=im.load()
        for y in range(s.h):
            for x in range(s.w):
                c=s.c[y][x]
                if c is not None: p[x,y]=hx(c) if isinstance(c,str) else c
        return im
def ell(cx,cy,rx,ry):
    return (lambda x,y: ((x-cx)/rx)**2+((y-cy)/ry)**2<=1, lambda x,y:( (x-cx)/rx, (y-cy)/ry, math.sqrt(max(0.05,1-((x-cx)/rx)**2-((y-cy)/ry)**2))))
def cyl(cx,r):  # vertical cylinder normal
    return lambda x,y:((x-cx)/r,0,math.sqrt(max(0.05,1-((x-cx)/r)**2)))
def save(im,path,sc=8):
    im.save(path); im.resize((im.width*sc,im.height*sc),Image.NEAREST).save(path.replace('.png',f'@{sc}x.png'))
def poly(P):
    def f(x,y):
        ins=False; n=len(P)
        for i in range(n):
            x1,y1=P[i];x2,y2=P[(i+1)%n]
            if (y1>y)!=(y2>y) and x<(x2-x1)*(y-y1)/(y2-y1)+x1: ins=not ins
        return ins
    return f
