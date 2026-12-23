"""Gera a base da Carta das Margens (caderno v2, 16/12/2026): terra, costa, mar com linhas de
costa e ondas, colinas, rosa dos ventos e serpente. As salas NÃO entram aqui: o jogo desenha só as
visitadas por cima (scripts/ui/notebook_chart_art.gd), usando a projeção gravada em carta_projecao.json.

Uso: python gerar_carta_base.py <D:/Nono_Veu>
"""
from PIL import Image
import random, math, json, sys, re, os
ROOT = sys.argv[1] if len(sys.argv) > 1 else "."
OUT = os.path.join(ROOT, "assets", "ui", "caderno_v2")

def parse_rooms(path):
    text = open(path, encoding="utf-8").read()
    body = text[text.index("const ROOMS := ["):text.index("const ROOM_LINKS")]
    rooms = []
    for chunk in re.split(r'\n\t\{"id": ', body)[1:]:
        rid = re.match(r'"([^"]+)"', chunk).group(1)
        rect = [int(v) for v in re.search(r'Rect2i\(([-\d]+), ([-\d]+), ([-\d]+), ([-\d]+)\)', chunk).groups()]
        theme = re.search(r'"theme": "([^"]+)"', chunk).group(1)
        outline = None
        m = re.search(r'"outline": \[(.*?)\]', chunk, re.S)
        if m: outline = [(float(a), float(b)) for a, b in re.findall(r'Vector2\(([-\d.]+), ([-\d.]+)\)', m.group(1))]
        rooms.append({"id": rid, "rect": rect, "theme": theme, "outline": outline})
    return rooms

rooms = parse_rooms(os.path.join(ROOT, "scripts", "world", "port_layout.gd"))
def c(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)
INK=c("3a2a1c"); INK2=c("6b5338"); PAP=c("d8c49a"); PAP2=c("cdb88c")
OCH=c("c98a5e"); OCH2=c("a96a44"); OCH3=c("e0a77a"); WAT=c("6f9a92"); WAT2=c("4f7d78"); WAT3=c("9cc0b4")
GRN=c("8c9a5c"); GRN2=c("6c7a44"); SAND=c("d9b97f"); SEAL=c("b5654a"); SEAL2=c("8a3324")
THEME={"mosaic":c("c99868"),"wood":c("a87a4a"),"sand":c("d4b27a"),"stone":c("a89a7c"),"crypt":c("8a7f86"),"garden":GRN,"aqueduct":c("7fa79c"),"arena":c("b98a5a")}
SQ=0.62
WASH=c("bcc6a8")
TEX={"mosaic":(lambda x,y:(x+y)%6==0 and (x-y)%6==0,c("c99868")),"wood":(lambda x,y:y%4==0 and x%7!=0,c("b89a70")),
"sand":(lambda x,y:(x*7+y*13)%17==0,c("c8a060")),"stone":(lambda x,y:(y%4==0) or (x+(y//4)*3)%6==0 and y%4!=0 and False,c("c4b494")),
"crypt":(lambda x,y:(x*5+y*11)%13==0,c("8a7f86")),"garden":(lambda x,y:(x*3+y*7)%9==0,c("8aa05c")),
"aqueduct":(lambda x,y:(y%3==0 and (x+y)%5<3),c("8ab0c0")),"arena":(lambda x,y:(x*7+y*13)%17==0,c("c8a060"))}
MPAL={'k':INK,'m':INK2,'g':c("8aa05c"),'G':c("4f6a34"),'b':c("6f9ab0"),'B':c("4f7d98"),'o':c("c8a060"),'O':c("a87a3a"),'s':c("a09a94"),'S':c("6a6460"),'w':c("b08050"),'W':c("7a5232"),'r':c("b5503a"),'t':c("6f9a92")}
MOTIF={"garden":[".gg.","gGgg","ggGg",".m.."],"crypt":[".SS.","SssS","SssS","SSSS"],"sand":["..O...",".OoO..","OoooO."],
"wood":["WwWwW","wwwww","W...W"],"stone":["mmmmm","m.m.m","mmmmm"],"aqueduct":["bb.bb",".BBB."],"mosaic":["..o..",".oto.","otOto",".oto.","..o.."],
"arena":["rr.","rrr","k..","k.."],"isle":[".G.G.","GgGgG","..m..","..m.."]}
HATCH={"mosaic":lambda x,y:(x+y)%4==0,"wood":lambda x,y:y%3==0,"sand":lambda x,y:(x%4==0 and y%4==0),"stone":lambda x,y:(x+y)%4==0 or (x-y)%4==0,
"crypt":lambda x,y:(x-y)%3==0,"garden":lambda x,y:(x%5==0 and y%3==0),"aqueduct":lambda x,y:x%3==0,"arena":lambda x,y:(x-y)%4==0}
def rot(tx,ty): return (tx-ty, (tx+ty)*SQ)
def corners(r_):
    if r_['outline']: return [tuple(p) for p in r_['outline']]
    x,y,w,h=r_['rect']; return [(x,y),(x+w,y),(x+w,y+h),(x,y+h)]
allp=[rot(*p) for r_ in rooms for p in corners(r_)]
U0=min(p[0] for p in allp)-6; U1=max(p[0] for p in allp)+6
V0=min(p[1] for p in allp)-10; V1=max(p[1] for p in allp)+5
def build(W,H,tag,current="p4"):
    rnd=random.Random(7)
    im=Image.new("RGBA",(W,H),(0,0,0,0)); px=im.load()
    F=6
    sc=min((W-2*F-8)/(U1-U0),(H-2*F-8)/(V1-V0))
    ox=F+4+((W-2*F-8)-(U1-U0)*sc)/2; oy=F+4+((H-2*F-8)-(V1-V0)*sc)/2
    def P(tx,ty):
        u,v=rot(tx,ty); return (ox+(u-U0)*sc, oy+(v-V0)*sc)
    def inv(x,y):
        u=(x-ox)/sc+U0; v=(y-oy)/sc+V0; s_=v/SQ
        return ((s_+u)/2,(s_-u)/2)
    def put(x,y,col):
        x=int(round(x)); y=int(round(y))
        if 0<=x<W and 0<=y<H: px[x,y]=col
    mainland=[r_ for r_ in rooms if not r_['outline']]
    def dist_rect(tx,ty,r_):
        x,y,w,h=r_['rect']; dx=max(x-tx,0,tx-(x+w)); dy=max(y-ty,0,ty-(y+h)); return math.hypot(dx,dy)
    # ground: land near the port or north of it, sea elsewhere
    isles=[[P(*p) for p in corners(r_)] for r_ in rooms if r_['outline']]
    def pin(pt,poly):
        x,y=pt; n=len(poly); ins=False
        for i in range(n):
            x1,y1=poly[i]; x2,y2=poly[(i+1)%n]
            if (y1>y)!=(y2>y) and x < (x2-x1)*(y-y1)/(y2-y1+1e-9)+x1: ins=not ins
        return ins
    LAND=[[False]*W for _ in range(H)]
    for y in range(F,H-F):
        for x in range(F,W-F):
            tx,ty=inv(x,y); u=tx-ty
            d=min(dist_rect(tx,ty,r_) for r_ in mainland)
            north = (tx+ty) < 12 - 0.25*u + 1.6*math.sin(u*0.33) + 0.8*math.sin(u*0.95+1)
            wob=1.2*math.sin(tx*0.7)+1.0*math.sin(ty*0.9)
            land = d < 3.2+wob or north or any(pin((x+.5,y+.5),q) for q in isles)
            LAND[y][x]=land
    # distance from land for sea pixels (chamfer)
    BIG=10**6
    D=[[0 if (F<=x<W-F and F<=y<H-F and LAND[y][x]) else BIG for x in range(W)] for y in range(H)]
    for y in range(H):
        for x in range(W):
            if D[y][x]:
                m=D[y][x]
                if x>0: m=min(m,D[y][x-1]+3)
                if y>0: m=min(m,D[y-1][x]+3)
                if x>0 and y>0: m=min(m,D[y-1][x-1]+4)
                if x<W-1 and y>0: m=min(m,D[y-1][x+1]+4)
                D[y][x]=m
    for y in range(H-1,-1,-1):
        for x in range(W-1,-1,-1):
            m=D[y][x]
            if x<W-1: m=min(m,D[y][x+1]+3)
            if y<H-1: m=min(m,D[y+1][x]+3)
            if x<W-1 and y<H-1: m=min(m,D[y+1][x+1]+4)
            if x>0 and y<H-1: m=min(m,D[y+1][x-1]+4)
            D[y][x]=m
    SEA=c("d2c7a0"); SHAL=c("c4c9a8"); L1=c("5f8fa0"); L2=c("7fa6b0")
    for y in range(F,H-F):
        for x in range(F,W-F):
            if LAND[y][x]:
                px[x,y]=PAP2 if rnd.random()<0.06 else PAP; continue
            d=D[y][x]/3.0
            n=0.9*math.sin(x*0.21+y*0.13)+0.6*math.sin(y*0.37-x*0.11)
            dd=d+n*0.5
            col=SEA
            if d<2.6: col=SHAL
            if 3.0<=dd<3.9: col=L1                       # first coast echo, solid
            elif 6.0<=dd<6.9 and (x+y)%5<3: col=L1        # second, dashed
            elif 9.5<=dd<10.4 and (x+y)%3==0: col=L2     # third, dotted
            elif d<2.6 and (x*7+y*5)%23==0: col=L2
            px[x,y]=col
    # open-sea wavelets
    WAVE=[".ab.ab.","a..a..a"]
    for gy in range(F+6,H-F-4,9):
        for gx in range(F+6+((gy//9)%2)*8,W-F-8,16):
            jx=gx+rnd.randint(-3,3); jy=gy+rnd.randint(-2,2)
            if not (0<=jy<H and 0<=jx<W) or D[jy][jx]/3.0<13: continue
            if rnd.random()<0.2: continue
            for j,row in enumerate(WAVE):
                for i,ch in enumerate(row):
                    if ch!='.': put(jx+i-3,jy+j,L1 if ch=='a' else L2)
    def land_at(x,y): return LAND[y][x]
    # coastline ink
    for y in range(F+1,H-F-1):
        for x in range(F+1,W-F-1):
            if land_at(x,y) and any(not land_at(x+dx,y+dy) for dx,dy in ((1,0),(-1,0),(0,1),(0,-1))): px[x,y]=INK2
    # hills: scallops on land far from rooms
    R=max(5,int(sc*2.6))
    for gy in range(F+R+2,H-F,int(R*1.6)):
        for gx in range(F+R+2+(R if (gy//int(R*1.6))%2 else 0),W-F-R,int(R*2.1)):
            tx,ty=inv(gx,gy)
            if not LAND[gy][gx] or px[gx,gy] not in (PAP,PAP2): continue
            dd=min(dist_rect(tx,ty,r_) for r_ in mainland)
            if dd < 6 or dd > 15: continue
            if rnd.random()<0.15: continue
            ochre = rnd.random()<0.2
            for dx in range(-R,R+1):
                for dy in range(-R,1):
                    d2=dx*dx+dy*dy
                    if d2<=R*R:
                        col=PAP if d2<(R-1.5)**2 else INK
                        if d2<(R-1.5)**2 and dx>0 and (dx+dy)%2==0: col=INK2
                        if d2<(R-1.5)**2 and ochre and dy<-R*0.45 and dx<0: col=OCH
                        put(gx+dx,gy+dy,col)
            for dx in range(-R,R+1): put(gx+dx,gy,INK)
    # palms on Bennu
    for r_ in rooms:
        if not r_['outline']: continue
        cx,cy=P(*r_['outline'][5])
    # boat
    bx,by=P(30,58)
    for i in range(-6,7): put(bx+i,by,INK)
    for j in range(1,8): put(bx,by-j,INK)
    for j in range(1,6):
        for i in range(1,6-j): put(bx+i,by-j-1,c("efe2c0"))
    SERP=["....ttt.......","...t.k.t......","..tt...t...tt.","..t.....t.t..t","........tt...t","t.........t..."]
    for sx_,sy_ in ([(F+20,H-F-40)] if tag=="pag" else [(F+40,H-F-30),(W-F-120,F+150)]):
        if 0<=sy_<H and D[sy_][sx_]/3.0>8:
            for j,row in enumerate(SERP):
                for i,ch in enumerate(row):
                    if ch!='.': put(sx_+i,sy_+j,c("4f7d78") if ch=='t' else INK)
            for i in range(-2,16,4): put(sx_+i,sy_+7,L2); put(sx_+i+1,sy_+7,L2)
    # compass rose
    cx,cy=W-F-18,H-F-20
    for d in range(-10,11): put(cx,cy+d,INK); put(cx+d,cy,INK2)
    for d in range(1,4): put(cx-d,cy-10+d,SEAL2); put(cx+d,cy-10+d,SEAL2)
    for d in range(-10,-3): put(cx,cy+d,SEAL2)
    for a in range(0,360,12): put(cx+7*math.cos(math.radians(a)),cy+7*math.sin(math.radians(a)),INK2)
    # frame
    for x in range(F-2,W-F+2):
        for t in range(2): put(x,F-2+t,INK); put(x,H-F+t,INK)
    for y in range(F-2,H-F+2):
        for t in range(2): put(F-2+t,y,INK); put(W-F+t,y,INK)
    return im, dict(W=W, H=H, sc=sc, ox=ox, oy=oy, U0=U0, V0=V0, SQ=SQ)
# Rolo de papiro da carta desdobrada: a carta (540 × 300) entra em (40, 25).
def scroll_frame():
    W,H=620,350
    im=Image.new("RGBA",(W,H),(0,0,0,0)); px=im.load()
    P0,P1,P2,P3,P4,P5=[c(x) for x in ["e2d0a8","d8c49a","cdb88c","bea677","a68c5e","7d6646"]]
    W0,W1,W2,W3,W4=[c(x) for x in ["c99a62","a5713f","7f532c","5a3820","2e1c10"]]
    r=random.Random(9)
    def put(x,y,col):
        if 0<=x<W and 0<=y<H: px[x,y]=col
    SX0,SX1,SY0,SY1=30,590,20,330
    # drop shadow
    for y in range(SY0+6,SY1+8):
        for x in range(SX0+4,SX1+6): put(x,y,(0,0,0,110))
    # papyrus with fibers
    top=[SY0+r.choice([0,0,0,1,1,2]) for _ in range(W)]
    bot=[SY1-r.choice([0,0,0,1,1,2]) for _ in range(W)]
    fib={y:r.random() for y in range(H)}
    for x in range(SX0,SX1):
        for y in range(top[x],bot[x]):
            f=fib[y]
            col=P1
            if f<0.12: col=P2
            elif f>0.9: col=P0
            if r.random()<0.05: col=P2 if col!=P2 else P3
            if (x-SX0)%92 in (0,1): col=P2 if (x-SX0)%92==0 else P0   # glued sheet seams
            d=min(y-top[x],bot[x]-1-y)
            if d<2: col=P4 if d==0 else P3
            put(x,y,col)
    # stains near edges
    for (cx,cy,rr) in []:
        for y in range(cy-rr,cy+rr):
            for x in range(cx-rr,cx+rr):
                if math.hypot(x-cx,(y-cy)*1.2)<rr*(0.8+0.3*math.sin(x*0.7+y*0.4)) and px[x,y][3]==255 and px[x,y] in (P1,P0,P2):
                    px[x,y]=P2 if px[x,y]!=P2 else P3
    # rods
    def rod(x0):
        for y in range(SY0-12,SY1+12):
            for x in range(x0,x0+18):
                t=(x-x0)/17
                col=W1 if 0.25<t<0.6 else (W0 if 0.12<t<=0.25 else (W2 if t<0.8 else W3))
                if x in (x0,x0+17): col=W4
                if y in (SY0-12,SY1+11): col=W4
                if (y//7)%5==0 and 0.2<t<0.7: col=W2   # grain
                put(x,y,col)
        for yy,sgn in ((SY0-12,-1),(SY1+11,1)):
            for k in range(1,7):
                w=9-k//2
                for x in range(x0+9-w,x0+9+w):
                    col=W0 if x<x0+9 else W2
                    if x in (x0+9-w,x0+9+w-1) or k==6: col=W4
                    put(x,yy+sgn*k,col)
    rod(SX0-16); rod(SX1-2)

    return im

os.makedirs(OUT, exist_ok=True)
scroll_frame().save(os.path.join(OUT, "rolo_moldura.png"))
projection = {}
for W, H, tag, name in ((286, 300, "pagina", "carta_base_pagina.png"), (540, 300, "rolo", "carta_base_rolo.png")):
    im, proj = build(W, H, tag)
    im.save(os.path.join(OUT, name))
    projection[tag] = proj
projection["rolo"]["frame_offset"] = [40, 25]
json.dump(projection, open(os.path.join(OUT, "carta_projecao.json"), "w"), indent=1)
print("ok", projection)
