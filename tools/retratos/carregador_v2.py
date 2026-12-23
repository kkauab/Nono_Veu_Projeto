"""Retrato do carregador com a roupa do sprite 3D+2D: turbante claro, lenço azul no pescoço, camisa de linho branco e saiote ocre.
Parte do retrato antigo (qa/retrato_carregador_antes_2026-12-22/carregador.png); o turbante usa a forma do que já existe no retrato do
mercador. Só Python puro. Uso, na raiz do projeto: python tools/retratos/carregador_v2.py [saida.png]"""
import struct, sys, zlib
W,H=160,192


def le(f):
    b=open(f,"rb").read(); p=8; d=b""
    while p<len(b):
        n,t=struct.unpack(">I4s",b[p:p+8]); c=b[p+8:p+8+n]; p+=n+12
        if t==b"IHDR": w,h,bits,tipo=struct.unpack(">IIBB",c[:10]); assert (w,h,bits,tipo)==(W,H,8,6),(w,h,bits,tipo)
        if t==b"IDAT": d+=c
    r=zlib.decompress(d); s=W*4; ant=bytearray(s); im=[]
    for y in range(H):
        f_=r[y*(s+1)]; l=bytearray(r[y*(s+1)+1:(y+1)*(s+1)])
        for i in range(s):
            a=l[i-4] if i>3 else 0; u=ant[i]; q=ant[i-4] if i>3 else 0
            if f_==1: l[i]=(l[i]+a)&255
            elif f_==2: l[i]=(l[i]+u)&255
            elif f_==3: l[i]=(l[i]+(a+u)//2)&255
            elif f_==4:
                k=a+u-q; pa,pb,pc=abs(k-a),abs(k-u),abs(k-q); l[i]=(l[i]+(a if pa<=pb and pa<=pc else u if pb<=pc else q))&255
        ant=l; im.append([tuple(l[x*4:x*4+4]) for x in range(W)])
    return im


def grava(im,f):
    c=lambda t,d: struct.pack(">I",len(d))+t+d+struct.pack(">I",zlib.crc32(t+d))
    r=b"".join(b"\0"+bytes(v for p in l for v in p) for l in im)
    open(f,"wb").write(b"\x89PNG\r\n\x1a\n"+c(b"IHDR",struct.pack(">IIBBBBB",W,H,8,6,0,0,0))+c(b"IDAT",zlib.compress(r,9))+c(b"IEND",b""))


def dentro(x,y,pol):
    x+=.5; y+=.5; r=False
    for (ax,ay),(bx,by) in zip(pol,pol[1:]+pol[:1]):
        if (ay>y)!=(by>y) and x<(bx-ax)*(y-ay)/(by-ay)+ax: r=not r
    return r


hx=lambda s: (int(s[:2],16),int(s[2:4],16),int(s[4:],16),255)
lum=lambda p: (p[0]*.3+p[1]*.59+p[2]*.11)/255
azul=lambda p: p[3]>0 and p[2]>=p[0]+6
pele=lambda p: p[0]-p[2]>78 and p[1]/max(p[0],1)<.70
TRACO=hx("14262d")
LINHO=[(.30,"5b5145"),(.40,"857a69"),(.50,"b0a58e"),(.60,"d3c8ac"),(9,"ebe2c6")]
OCRE=[(.17,"6f4722"),(.235,"a86f33"),(9,"cb8d42")]
CREME=[(.17,"8d7c58"),(.235,"bba878"),(9,"d8c693")]
def rampa(p,r):
    for lim,cor in r:
        if lum(p)<lim: return hx(cor)


def main():
    im=le("qa/retrato_carregador_antes_2026-12-22/carregador.png"); mer=le("assets/ui/dialogue_v15/mercador.png"); V=(0,0,0,0)
    for y in range(75):      # resto de outro recorte na beira esquerda
        for x in range(6): im[y][x]=V
    # ---------- camisa de linho; alça, saco e pele ficam como estavam
    MANGA=[(33,136),(41,108),(52,85),(63,77),(69,76),(91,106),(86,118),(72,129),(62,137),(40,138)]
    CORPO=[(95,92),(107,92),(113,104),(118,112),(121,92),(125,78),(130,88),(132,120),(131,170),(116,181),(74,181),(100,146),(112,126),(112,108),(100,104)]
    OMBRO=[(131,70),(138,70),(147,82),(147,88),(140,88)]
    for y in range(H):
        for x in range(W):
            p=im[y][x]
            if p[3] and lum(p)>.24 and not pele(p) and any(dentro(x,y,q) for q in (MANGA,CORPO,OMBRO)): im[y][x]=rampa(p,LINHO)
    linho={hx(cor) for _,cor in LINHO}; claro,meio,fundo=hx("ebe2c6"),hx("d3c8ac"),hx("b0a58e")
    viz=lambda x,y,r=1: [im[y+b][x+a] for a in range(-r,r+1) for b in range(-r,r+1) if (a or b) and 0<=x+a<W and 0<=y+b<H]
    for y in range(74,182):      # pontos soltos cor de pele no meio do pano
        for x in range(33,150):
            if im[y][x][3] and pele(im[y][x]) and any(dentro(x,y,q) for q in (MANGA,CORPO)) and sum(q in linho for q in viz(x,y))>=2 and sum(pele(q) for q in viz(x,y))<=3: im[y][x]=fundo
    base=[l[:] for l in im]; escuro=lambda x,y: 0<=x<W and 0<=y<H and base[y][x][3] and lum(base[y][x])<.24
    for y in range(74,182):      # luz da esquerda: sombra junto do contorno da direita, debaixo da mão e na barra
        for x in range(33,150):
            if base[y][x]!=claro: continue
            d=min([k for k in range(1,8) if escuro(x+k,y)]+[9]); e=min([k for k in range(1,6) if escuro(x,y-k)]+[9]); f=min([k for k in range(1,9) if escuro(x,y+k) or escuro(x-k,y+k)]+[12])
            prega=x>90 and (abs((x-112)*.32+(y-150)*.12-round((x-112)*.32/6+(y-150)*.12/6)*6)<.16) and y>128
            if d<=2 or e<=1: im[y][x]=fundo
            elif d<=5 or e<=3 or (f<=5 and x>90) or prega: im[y][x]=meio
    # ---------- cós do saiote
    for y in range(170,H):
        for x in range(44,134):
            p=im[y][x]
            if azul(p) and lum(p)>.13: im[y][x]=rampa(p,OCRE)
    # ---------- cabeça: sai a faixa azul, entra o turbante; a ponta cai atrás do pescoço
    for y in range(36,72):
        for x in range(66,82):
            p=im[y][x]
            if azul(p) and lum(p)>.135: im[y][x]=rampa(p,CREME)
    for y in range(0,34):
        for x in range(77,136): im[y][x]=V
    TURB=[(38,-1),(82,-1),(84,14),(84,27),(82,33),(79,34),(74,31),(54,30.6),(41,37),(24,47),(17,43),(14,34),(13,24),(18,16)]
    TURB=[(30+x,y) for x,y in TURB]; E=.90; ty={}
    for y in range(H):
        for x in range(W):
            u,v=108-(131-x)/E,31-(35-y)/E; i,j=int(u+.5),int(v+.5)
            if 0<=i<W and 0<=j<H and mer[j][i][3] and dentro(i,j,TURB): ty[x,y]=mer[j][i]
    for (x,y),p in ty.items():
        borda=any((x+a,y+b) not in ty for a,b in ((1,0),(-1,0),(0,1),(0,-1)))
        q=lum(p); im[y][x]=TRACO if borda else hx("4a3d2b") if q<.30 else hx("8d7c58") if q<.46 else hx("bba878") if q<.70 else hx("d8c693") if q<.82 else hx("e6d8ab")
    # ---------- lenço azul no pescoço, por baixo da alça
    LENCO=[(80,71),(87,79),(97,87),(108,92),(115,90),(120,80),(124,73),(127,79),(124,90),(118,99),(112,103),(104,100),(93,94),(83,83)]
    ALCA=[(64,70),(79,71),(102,105),(92,111)]
    le_={(x,y) for y in range(68,108) for x in range(74,130) if dentro(x,y,LENCO) and not dentro(x,y,ALCA)}
    for x,y in le_:
        if any((x+a,y+b) not in le_ for a,b in ((1,0),(-1,0),(0,1),(0,-1))): im[y][x]=TRACO; continue
        alt=min(k for k in range(1,30) if (x,y-k) not in le_); im[y][x]=hx("4f7f80") if alt<=3 else hx("35626a") if alt<=6 else hx("234550")
        if (x-y)%9==0 and alt>2: im[y][x]=hx("1d363f")
    grava(im,sys.argv[1] if len(sys.argv)>1 else "assets/ui/dialogue_v15/carregador.png")


main()
