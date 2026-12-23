from PIL import Image
import random, math
W,H=960,540
img=Image.new("RGBA",(W,H),(0,0,0,0)); px=img.load()
def c(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)
P=[c(x) for x in ["e3d3ae","dccaa3","d1bd93","c4ad82","b39a6e","9c835b","7d6646","5a4630","3a2a18"]]
L=[c(x) for x in ["4a5753","3c4946","303c3a","27312f","1d2524","131a19","0a0f10"]]
G=[c(x) for x in ["e6cc92","b6975f","8a6a3e","5e4423"]]
R=[c(x) for x in ["9a5238","6f3322","5a281a","3f1b10"]]
BAYER=[[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]]
rnd=random.Random(42)
def put(x,y,col):
    if 0<=x<W and 0<=y<H: px[x,y]=col
def rect(x0,y0,x1,y1,col):
    for y in range(y0,y1):
        for x in range(x0,x1): put(x,y,col)
# value noise
def make_noise(seed,cell):
    r=random.Random(seed); g={}
    def v(i,j):
        if (i,j) not in g: g[(i,j)]=r.random()
        return g[(i,j)]
    def f(x,y):
        i,j=int(x//cell),int(y//cell); fx,fy=(x%cell)/cell,(y%cell)/cell
        fx=fx*fx*(3-2*fx); fy=fy*fy*(3-2*fy)
        a=v(i,j)*(1-fx)+v(i+1,j)*fx; b=v(i,j+1)*(1-fx)+v(i+1,j+1)*fx
        return a*(1-fy)+b*fy
    return f
n1=make_noise(1,40); n2=make_noise(2,9); n3=make_noise(3,22)

# ---------- cover ----------
CX0,CY0,CX1,CY1=98,14,862,474
RAD=7
def in_round(x,y,x0,y0,x1,y1,r):
    if x<x0 or x>=x1 or y<y0 or y>=y1: return False
    cx = x0+r if x<x0+r else (x1-1-r if x>x1-1-r else x)
    cy = y0+r if y<y0+r else (y1-1-r if y>y1-1-r else y)
    return (x-cx)**2+(y-cy)**2 <= r*r+r*0.6
# drop shadow + board thickness
for y in range(CY0,CY1+12):
    for x in range(CX0-2,CX1+6):
        if in_round(x,y-10,CX0,CY0,CX1,CY1,RAD) and not in_round(x,y,CX0,CY0,CX1,CY1,RAD):
            put(x,y,(0,0,0,90))
for y in range(CY0,CY1+5):
    for x in range(CX0,CX1):
        if in_round(x,y-4,CX0,CY0,CX1,CY1,RAD) and not in_round(x,y,CX0,CY0,CX1,CY1,RAD):
            put(x,y,L[5] if y< CY1+3 else L[6])
for y in range(CY0,CY1):
    for x in range(CX0,CX1):
        if not in_round(x,y,CX0,CY0,CX1,CY1,RAD): continue
        edge = not (in_round(x-1,y,CX0,CY0,CX1,CY1,RAD) and in_round(x+1,y,CX0,CY0,CX1,CY1,RAD) and in_round(x,y-1,CX0,CY0,CX1,CY1,RAD) and in_round(x,y+1,CX0,CY0,CX1,CY1,RAD))
        if edge: put(x,y,L[6]); continue
        v = n1(x,y)*0.6+n2(x,y)*0.4 + (rnd.random()-0.5)*0.18
        # wear: lighter scuffs near edges
        d = min(x-CX0,CX1-1-x,y-CY0,CY1-1-y)
        if d<=2: col = L[1] if (y-CY0<=2 or x-CX0<=2) else L[4]
        else:
            lvl = 2
            if v>0.68: lvl=1
            elif v<0.32: lvl=3
            if d<14 and n3(x*2,y*2)>0.62 and BAYER[y%4][x%4]<6: lvl=max(0,lvl-1)  # scuffed edge
            col=L[lvl]
        put(x,y,col)
# stitching
S=7
def stitch(x,y,k):
    if (k//3)%2==0: put(x,y,G[2])
k=0
for x in range(CX0+S+4,CX1-S-4): stitch(x,CY0+S,k); stitch(x,CY1-1-S,k); k+=1
k=0
for y in range(CY0+S+4,CY1-S-4): stitch(CX0+S,y,k); stitch(CX1-1-S,y,k); k+=1
# brass corners
def corner(cx,cy,sx,sy):
    N=22
    for i in range(N):
        for j in range(N-i):
            x=cx+sx*i; y=cy+sy*j
            if not in_round(x,y,CX0,CY0,CX1,CY1,RAD): continue
            if i+j>=N-2: col=G[3]
            elif i+j>=N-4: col=G[0]
            elif i==0 or j==0: col=G[2]
            else: col=G[1] if BAYER[y%4][x%4]>2 else G[2]
            put(x,y,col)
    for (dx,dy) in [(5,5)]:
        put(cx+sx*dx,cy+sy*dy,G[0]); put(cx+sx*(dx+1),cy+sy*dy,G[3]); put(cx+sx*dx,cy+sy*(dy+1),G[3]); put(cx+sx*(dx+1),cy+sy*(dy+1),G[3])
corner(CX0,CY0,1,1); corner(CX1-1,CY0,-1,1); corner(CX0,CY1-1,1,-1); corner(CX1-1,CY1-1,-1,-1)

# ---------- pages ----------
PY0,PY1=27,457
SP=476
LX0,RX1=126,826
N=18
def sheet_tone(k,r):
    if k%6==0: return P[6]
    if k%3==0: return P[5]
    return r.choice([P[2],P[3],P[2],P[4]])
for side in ("L","R"):
    r=random.Random(5 if side=="L" else 9)
    tones={k:sheet_tone(k,r) for k in range(1,N+1)}
    nicks={k:set(r.randrange(PY0,PY1) for _ in range(6)) for k in range(1,N+1)}
    for k in range(N,0,-1):
        tone=tones[k]
        for u in range(0,351+k):
            x = SP-1-u if side=="L" else SP+u
            t=min(u,350)/350
            top=PY0-round(k*0.30*t)-(1 if k>9 and t>0.95 else 0)
            bot=PY1+round(k*0.62*t)
            if u>350:
                # outer edge columns: slightly rounded corners of each sheet
                top+= (u-350)//3; bot-=(u-350)//3
            for y in range(top,bot):
                if u>=350+k-1 and y in nicks[k]: continue
                col=tone
                if y==bot-1 or (u>350 and u==350+k-1): col=P[min(8,P.index(tone)+1)] if tone in P else tone
                put(x,y,col)
    # gutter shadow on sheets near spine at bottom/top handled by front page
# front page paper
stains=[("L",158,412,30,0.55),("R",800,52,20,0.52),("L",205,62,12,0.5),("R",756,418,16,0.5)]
def page_shade(x,y,side):
    u = (SP-1-x) if side=="L" else (x-SP)       # distance from spine
    o = 350-1-u                                   # distance from outer edge
    s=0.0
    if u<44: s=max(s,((44-u)/44)**1.6*4.2)      # curvature into spine
    if o<6: s=max(s,(6-o)/6*2.2)
    dt=min(y-PY0,PY1-1-y)
    if dt<5: s=max(s,(5-dt)/5*1.8)
    # outer corners worn darker
    if o<26 and dt<26:
        cd=math.hypot(26-o,26-dt)
        if cd>14: s=max(s,(cd-14)/12*2.0)
    return s
for side in ("L","R"):
    for u in range(350):
        x=SP-1-u if side=="L" else SP+u
        o=349-u
        for y in range(PY0,PY1):
            dt=min(y-PY0,PY1-1-y)
            # rounded worn outer corner
            if o<4 and dt<4 and (3-o)**2+(3-dt)**2>9: continue
            s=page_shade(x,y,side)
            v=n2(x*1.3,y*1.3)*0.5+n1(x,y)*0.5
            lvl=1
            q=rnd.random()
            if v>0.66 and q<0.22: lvl=0
            if v<0.34 and q<0.18: lvl=2
            for (sd,sx,sy,rr,th) in stains:
                if sd!=side: continue
                d=math.hypot(x-sx,(y-sy)*1.15)/rr
                m=n3(x*3,y*3)*0.5+0.75-d*0.55
                if m>th: lvl=max(lvl,2)
                if th-0.04<m<=th: lvl=max(lvl,3)
            add=int(s)+(1 if (s-int(s))*16>BAYER[y%4][x%4] else 0)
            lvl=min(7,lvl+add)
            if o==0: lvl=max(lvl,4)
            put(x,y,P[lvl])
    # tiny nicks on outer edge
    for _ in range(9):
        y=r.randrange(PY0+10,PY1-10); x=(SP-350) if side=="L" else SP+349
        put(x,y,(0,0,0,0)) if False else put(x,y,P[5])
        put(x+(1 if side=="L" else -1),y,P[4])
# foxing spots
r=random.Random(77)
for side in ("L","R"):
    for _ in range(14):
        u=r.choice([r.randrange(250,345),r.randrange(60,345)])
        y=r.choice([r.randrange(PY0+4,PY0+60),r.randrange(PY1-70,PY1-4),r.randrange(PY0+4,PY1-4)])
        x=SP-1-u if side=="L" else SP+u
        put(x,y,P[4])
        for dx,dy in [(1,0),(0,1),(-1,0),(0,-1)]:
            if r.random()<0.5: put(x+dx,y+dy,P[3])
# dog-ear bottom outer corner of right page
F=26
x1=SP+349; y1=PY1-1
def P_(i,j,col): put(x1-i,y1-j,col)
for i in range(F):
    for j in range(F):
        if i+j<F-1:
            d=F-2-(i+j)
            P_(i,j, P[6] if d<1 else (P[5] if (i+j)%3==0 else P[4]))
for a_ in range(F):
    for b_ in range(F):
        if a_+b_>=F-1:
            t=(a_+b_)-(F-1)
            col = P[0] if t<3 else (P[1] if t<12 else P[2])
            if a_==F-1 or b_==F-1: col=P[3]
            P_(a_,b_,col)
for k in range(F-1):
    P_(F,k+1,P[2]); P_(k+1,F,P[2])
# spine
for y in range(PY0-3,PY1+2):
    put(SP-1,y,P[8]); put(SP,y,P[7])
for y in range(PY0+4,PY1-4,14):
    for d in range(5): put(SP-1 if d%2==0 else SP, y+d, G[2])
# headbands
for (yy) in (PY0-10, PY1+3):
    for x in range(SP-7,SP+7):
        for y in range(yy,yy+6):
            edge = x in (SP-7,SP+6) or y in (yy,yy+5)
            put(x,y,L[6] if edge else (R[1] if ((x-SP)//2)%2==0 else G[1]))
# bookmark
BX=486
for y in range(PY0-4,PY0+38):
    for x in range(BX,BX+9):
        col = R[0] if x==BX else (R[2] if x>=BX+7 else R[1])
        put(x,y,col)
    put(BX+9,y,P[5]); put(BX+10,y,P[4])
for y in range(PY1-2,494):
    w=9
    for x in range(BX,BX+w):
        tail=494-y; mid=BX+4
        if tail<5 and abs(x-mid)<5-tail: continue
        col = R[0] if x==BX else (R[2] if x>=BX+7 else R[1])
        if y>=CY1 and x==BX: col=R[1]
        put(x,y,col)
# elastic band
EX=844
for y in range(CY0-5,CY1+8):
    for x in range(EX,EX+8):
        col = L[6] if x in (EX,EX+7) else (L[3] if x==EX+2 else L[5])
        if y in (CY0-5,CY1+7): col=L[6]
        put(x,y,col)
img.save('/tmp/art/livro_caderno.png')
img.resize((1920,1080),Image.NEAREST).save('/tmp/art/livro_caderno@2x.png')
crop=img.crop((90,0,500,540)).resize((820,1080),Image.NEAREST); crop.save('/tmp/art/crop_l.png')
crop=img.crop((470,0,880,540)).resize((820,1080),Image.NEAREST); crop.save('/tmp/art/crop_r.png')
print("ok")
