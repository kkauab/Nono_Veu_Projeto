import math
from PIL import Image
def hexc(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)
class Canvas:
    def __init__(s,w,h):
        s.w,s.h=w,h; s.mat=[[None]*w for _ in range(h)]
    def paint(s,fn,mat):
        for y in range(s.h):
            for x in range(s.w):
                if fn(x+0.5,y+0.5): s.mat[y][x]=mat
    def inside(s,x,y): return 0<=x<s.w and 0<=y<s.h and s.mat[y][x] is not None
    def dist(s):
        # chamfer distance to outside
        INF=99; d=[[0 if s.mat[y][x] is None else INF for x in range(s.w)] for y in range(s.h)]
        for _ in range(2):
            for y in range(s.h):
                for x in range(s.w):
                    if d[y][x]:
                        for dx,dy,c in((-1,0,1),(0,-1,1),(-1,-1,1.4),(1,-1,1.4)):
                            X,Y=x+dx,y+dy
                            v=d[Y][X] if 0<=X<s.w and 0<=Y<s.h else 0
                            d[y][x]=min(d[y][x],v+c)
            for y in range(s.h-1,-1,-1):
                for x in range(s.w-1,-1,-1):
                    if d[y][x]:
                        for dx,dy,c in((1,0,1),(0,1,1),(1,1,1.4),(-1,1,1.4)):
                            X,Y=x+dx,y+dy
                            v=d[Y][X] if 0<=X<s.w and 0<=Y<s.h else 0
                            d[y][x]=min(d[y][x],v+c)
        return d
    def render(s,ramps,light=(-0.7,-0.7),outline='#120c08',bevel=2.5,extra=None):
        d=s.dist(); im=Image.new('RGBA',(s.w,s.h),(0,0,0,0)); px=im.load()
        lx,ly=light
        for y in range(s.h):
            for x in range(s.w):
                m=s.mat[y][x]
                if m is None: continue
                r=ramps[m]; n=len(r)
                # gradient of distance (normal points outward = -grad)
                def g(X,Y): return d[Y][X] if 0<=X<s.w and 0<=Y<s.h else 0
                gx=g(x+1,y)-g(x-1,y); gy=g(x,y+1)-g(x,y-1)
                nx,ny=-gx,-gy; L=math.hypot(nx,ny) or 1
                dot=(nx*lx+ny*ly)/L if d[y][x]<bevel else 0
                base=(n-1)/2
                t=base+dot*(n-1)/2*0.95
                if d[y][x]<=1.0 and dot<-0.2: t-=0.6
                i=max(0,min(n-1,int(round(t))))
                c=hexc(r[i]); px[x,y]=c
        # outline
        o=hexc(outline); out=im.copy(); op=out.load()
        for y in range(s.h):
            for x in range(s.w):
                if s.mat[y][x] is None and any(s.inside(x+a,y+b) for a,b in((1,0),(-1,0),(0,1),(0,-1))):
                    op[x,y]=o
        if extra: extra(out,d)
        return out
def save(im,path,scale):
    im.save(path); im.resize((im.width*scale,im.height*scale),Image.NEAREST).save(path.replace('.png',f'@{scale}x.png'))
