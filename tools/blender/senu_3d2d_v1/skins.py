"""Skins do Senu (01/01/2027): roupas vestidas sobre o mesmo rig, os mesmos clipes e os mesmos tempos.

Uso: render_senu_3d2d.py -- --skin chacal --rapido --paleta v2 --figurino capa4 [as opções de cada atlas]
Todos os atlas de uma skin de uma vez: bash tools/blender/senu_3d2d_v1/skins.sh chacal
Saída: assets/sprites/senu_3d2d_v1/skins/<skin>/, com os mesmos nomes de arquivo da roupa original.
Os visuais foram aprovados por Kauã em 01/01/2027; nomes e desbloqueio ficam em scripts/progression/senu_skins.gd.
"""
import math
import types

import bpy
from mathutils import Vector

import figurino_classico as FC
from figurino_nilo import _material, _skinned

M = types.SimpleNamespace(rig=None)
WHO = ""

H='Head'
def mat(n,c): return _material('Sk_'+n,c)
def lathe(name,rings,w,m,seg=20,arc=(0,360),open_front=0,thick=.016,mats=None,pick=None):
    """rings: (z, rx, ry, cy). ângulo 0 = frente (-y)."""
    V,W=[],[];a0,a1=arc;full=a1-a0>=360;n=seg if full else seg+1
    for r,(z,rx,ry,cy) in enumerate(rings):
        for i in range(n):
            a=math.radians(a0+(a1-a0)*i/seg)
            p=Vector((math.sin(a)*rx,-math.cos(a)*ry+cy,z)); V.append(p); W.append(w(p,r) if callable(w) else dict(w))
    F=[];I=[]
    for r in range(len(rings)-1):
        for i in range(seg):
            j=(i+1)%n; F.append((r*n+i,r*n+j,(r+1)*n+j,(r+1)*n+i)); I.append(pick(r,i) if pick else 0)
    o=_skinned(name,V,F,W,M.rig,(mats or [m])[0])
    for x in (mats or [m])[1:]: o.data.materials.append(x)
    for p,i in zip(o.data.polygons,I): p.material_index=i
    if thick: o.modifiers.new('Espessura','SOLIDIFY').thickness=thick
    return o
def cone(name,base,tip,r,w,m,seg=6,flat=1.0):
    base,tip=Vector(base),Vector(tip);ax=(tip-base).normalized();u=ax.orthogonal().normalized();v=ax.cross(u)
    V=[base+(u*math.cos(2*math.pi*i/seg)*r+v*math.sin(2*math.pi*i/seg)*r*flat) for i in range(seg)]+[tip]
    return _skinned(name,V,[(i,(i+1)%seg,seg) for i in range(seg)]+[tuple(range(seg))],[dict(w)]*(seg+1),M.rig,m)
def dome(name,c,r,w,m,z0=-.15,seg=14,rings=7,mats=None,pick=None):
    rr=[]
    for i in range(rings+1):
        t=i/rings; z=1-(1-z0)*t; q=math.sqrt(max(0,1-z*z)); rr.append((c[2]+z*r[2],max(q*r[0],.002),max(q*r[1],.002),c[1]))
    o=lathe(name,rr,w,m,seg,thick=.012,mats=mats,pick=pick)
    for v in o.data.vertices: v.co.x+=c[0]
    return o
def skirt(name,z1,z2,r1,r2,m,mats=None,pick=None,rows=6,arc=(0,360)):
    def w(p,r):
        t=r/rows; s='l' if p.x>0 else 'r'; q=min(.72,t*1.1); mid=max(0,1-abs(p.x)/.07)*.5
        return {'pelvis':1-q,'thigh_'+s:q*(1-mid),'thigh_'+('r' if s=='l' else 'l'):q*mid}
    return lathe(name,[(z1+(z2-z1)*i/rows,r1+.014+(r2-r1+.028)*i/rows,(r1+.014+(r2-r1+.034)*i/rows)*.9,.03) for i in range(rows+1)],w,m,24,arc=arc,mats=mats,pick=pick)
SP={'spine_03':.8,'neck_01':.2}
def hood(m,trim,deep=0):
    # aberto na frente; borda clara
    c=[(1.50,.155,.15,.05),(1.58,.150,.155,.05),(1.66,.148,.158,.045),(1.74,.142,.152,.045),(1.81,.118,.125,.05),(1.86,.070,.080,.06),(1.885,.012,.015,.07)]
    lathe('Senu_Xale_capuz',c,{H:1},m,22,arc=(50,310),mats=[m,trim],pick=lambda r,i: 1 if i in(0,21) else 0)
    lathe('Senu_Xale_testa',[(1.775,.150,.158,.045),(1.81,.122,.13,.05),(1.86,.072,.082,.06),(1.885,.012,.015,.07)],{H:1},m,10,arc=(-52,52),mats=[trim,m],pick=lambda r,i:min(r,1))
def hide(*pre):
    for o in list(bpy.data.objects):
        if o.name.startswith(pre): bpy.data.objects.remove(o,do_unlink=True)
def cape_pick(fn,*cols):
    o=bpy.data.objects['Senu_Manto_Pano']; n0=len(o.data.materials)
    for i,c in enumerate(cols): o.data.materials.append(mat('capa%d'%i,c))
    nc=29-1; nc=len(o.data.polygons)//14 if len(o.data.polygons)%14==0 else 28
    nl=len(o.data.polygons)//nc
    for i,p in enumerate(o.data.polygons):
        q=fn(i//nc/nl,(i%nc)/nc,i//nc,i%nc)
        if q is not None: p.material_index=n0+q
def collar(mats,z=1.43):
    lathe('Senu_Xale_usekh',[(1.53,.115,.105,.02),(1.49,.165,.15,.01),(1.45,.205,.185,0),(1.405,.235,.215,-.01)],lambda p,r:{'spine_03':.8,('clavicle_l' if p.x>0 else 'clavicle_r'):.2},mats[0],24,mats=mats,pick=lambda r,i:r%len(mats))
def shoulder(m,rx=.115,rz=.08,only=None,mats=None,pick=None):
    for s,g in(('l',1),('r',-1)):
        if only and s!=only: continue
        dome('Senu_Ombreira_x'+s,(.215*g,.07,1.475),(rx,rx*.95,rz),{'upperarm_'+s:.7,'clavicle_'+s:.3},m,mats=mats,pick=pick)

def base(): pass
def eco():
    hide('Senu_Hair','Senu_Headband','Senu_Faixa')
    g,v=mat('ouro',(.62,.36,.06)),mat('viol',(.17,.055,.36))
    hood(mat('capuz',(.055,.03,.115)),g)
    cape_pick(lambda t,u,r,c:(2 if r>=12 else 0 if c<14 else 1),(.50,.28,.05),(.17,.055,.36),(.80,.66,.95))
    collar([g,v])
    skirt('Senu_Saia',1.00,.62,.165,.235,v,mats=[g,mat('v2',(.10,.035,.22))],pick=lambda r,i:0 if i<12 else 1)
def escriba():
    hide('Senu_Ombreira','Senu_Hair_v3','Senu_Faixa','Senu_Headband')
    lin,az,ink,au=mat('linho',(.72,.62,.44)),mat('azul',(.02,.09,.30)),mat('tinta',(.03,.025,.03)),mat('ouro',(.60,.34,.05))
    # peruca curta de escriba, com fita azul e a pena
    dome('Senu_Xale_peruca',(0,.045,1.72),(.137,.145,.145),{H:1},ink,z0=-.1,mats=[ink,az],pick=lambda r,i:1 if r==4 else 0)
    lathe('Senu_Xale_nuca',[(1.72,.137,.145,.045),(1.60,.155,.15,.05)],{H:1},ink,16,arc=(62,298))
    cone('Senu_Xale_pena',(.13,.0,1.68),(.20,.22,2.02),.022,{H:1},mat('pena',(.85,.83,.75)),flat=.5)
    cape_pick(lambda t,u,r,c:(1 if r>=12 else 2 if c in(1,26) else 0 if (c<5 or c>23 or r%2==0 or (r*7+c*3)%11<3) else 3),(.72,.62,.44),(.02,.09,.30),(.60,.34,.05),(.10,.07,.05))
    collar([az,au,mat('coral',(.45,.06,.03))])
    skirt('Senu_Saia',1.02,.52,.165,.215,lin,mats=[lin,mat('linho2',(.50,.41,.27)),az],pick=lambda r,i:2 if r==5 else (i//2)%2)
    lathe('Senu_Saia_estola',[(1.0,.18,.158,.03),(.76,.205,.18,.025),(.54,.228,.20,.02)],lambda p,r:{'pelvis':1-.35*r,'thigh_r':.175*r,'thigh_l':.175*r},az,4,arc=(-16,16))
def porteiro():
    hide('Senu_Hair','Senu_Headband','Senu_Faixa')
    w,g,b=mat('vinho',(.22,.014,.03)),mat('ouro',(.72,.42,.06)),mat('bronze',(.42,.20,.04))
    dome('Senu_Xale_nemes',(0,.045,1.72),(.143,.15,.15),{H:1},w,z0=-.05,seg=24,mats=[w,g],pick=lambda r,i:1 if r==6 or (i%4==0 and r>1) else 0)
    for s in(1,-1):
        lathe('Senu_Xale_aba%d'%s,[(1.72,.143,.145,.045),(1.60,.20,.15,.03),(1.46,.19,.17,.0),(1.38,.16,.18,-.01)],{H:.55,'spine_03':.45},w,6,arc=(42,105) if s>0 else(-105,-42),mats=[w,g],pick=lambda r,i:i%2)
    lathe('Senu_Xale_cauda',[(1.72,.143,.15,.045),(1.55,.15,.15,.06),(1.40,.08,.16,.07)],{H:.6,'spine_03':.4},w,10,arc=(105,255),mats=[w,g],pick=lambda r,i:i%2)
    cone('Senu_Xale_ureu',(0,-.10,1.80),(0,-.17,1.92),.03,{H:1},g)
    cape_pick(lambda t,u,r,c:(1 if r>=11 or c in(0,27) else 0),(.22,.014,.03),(.72,.42,.06))
    shoulder(b,.135,.10,mats=[g,b],pick=lambda r,i:0 if r in(0,6,3) else 1)
    lathe('Male_Ranger_Body_couraca',[(1.44,.19,.165,.01),(1.30,.20,.17,0),(1.14,.175,.15,.02),(1.04,.17,.145,.03)],lambda p,r:{'spine_03':[1,.8,.2,0][r],'spine_01':[0,.2,.8,1][r]},b,20,mats=[g,b],pick=lambda r,i:0 if r==2 or i in(0,19) else 1)
    skirt('Senu_Saia',1.03,.66,.17,.225,b,mats=[w,g],pick=lambda r,i:1 if i%6==0 or r==5 else 0)
def mare():
    hide('Senu_Hair','Senu_Headband','Senu_Faixa','Senu_Ombreira_r')
    az,cl,co=mat('mar',(.012,.16,.34)),mat('areia',(.66,.54,.34)),mat('coral',(.62,.11,.05))
    for q,(z,rx,rz,m) in enumerate([(1.735,.155,.05,cl),(1.785,.145,.05,az),(1.83,.110,.045,cl)]):
        dome('Senu_Xale_turb%d'%q,(0,.045,z),(rx,rx*1.03,rz),{H:1},m,z0=-.95,rings=6)
    cone('Senu_Xale_ponta',(.05,.17,1.76),(.20,.34,1.50),.05,{H:1},co,flat=.4)
    lathe('Senu_Xale_lenco',[(1.56,.12,.115,.03),(1.49,.185,.165,.01),(1.42,.20,.18,0)],SP,co,18)
    cape_pick(lambda t,u,r,c:(1 if r in(3,4,8,9) else 2 if r>=12 else 0),(.012,.16,.34),(.66,.54,.34),(.62,.11,.05))
    hide('Senu_Ombreira'); sh=mat('concha',(.80,.66,.50))
    shoulder(sh,.13,.095,only='l',mats=[sh,co],pick=lambda r,i:i%2)
    skirt('Senu_Saia',1.02,.70,.17,.225,cl,mats=[cl,az],pick=lambda r,i:1 if r in(2,5) else 0)
def chacal():
    hide('Senu_Hair','Senu_Headband','Senu_Faixa')
    k_,g,c=mat('preto',(.022,.02,.032)),mat('ouro',(.72,.42,.06)),mat('cinza',(.16,.16,.20))
    hood(k_,g)
    dome('Senu_Xale_mascara',(0,.02,1.72),(.118,.135,.13),{H:1},k_,z0=-.6)
    cone('Senu_Xale_focinho',(0,-.07,1.70),(0,-.33,1.64),.07,{H:1},k_,seg=8)
    cone('Senu_Xale_nariz',(0,-.26,1.66),(0,-.345,1.64),.03,{H:1},g)
    for s in(1,-1):
        cone('Senu_Xale_orelha%d'%s,(.085*s,.06,1.80),(.13*s,.07,2.10),.058,{H:1},k_,flat=.55)
        cone('Senu_Xale_orelhad%d'%s,(.085*s,.03,1.81),(.125*s,.045,2.03),.032,{H:1},g,flat=.5)
        dome('Senu_Xale_olho%d'%s,(.058*s,-.10,1.755),(.022,.02,.016),{H:1},mat('olho',(1,.62,.10)),z0=-.9)
    cape_pick(lambda t,u,r,c:(1 if r>=12 else 2 if (r*5+c*3)%17==0 else 0),(.03,.03,.05),(.72,.42,.06),(.55,.55,.62))
    collar([g,mat('lapis',(.015,.05,.25))])
    shoulder(k_,.12,.085,mats=[g,k_],pick=lambda r,i:0 if r==6 else 1)
    skirt('Senu_Saia',1.02,.64,.17,.23,c,mats=[mat('cz2',(.07,.07,.10)),g],pick=lambda r,i:1 if i in(0,23) or r==5 else 0)
COL={'base':None,
 'eco':dict(CAPE_RGB=(.17,.055,.36),TRIM_RGB=(.8,.66,.95),BRONZE_RGB=(.62,.36,.06)),
 'escriba':dict(CAPE_RGB=(.72,.62,.44),TRIM_RGB=(.02,.09,.30)),
 'porteiro':dict(CAPE_RGB=(.22,.014,.03),TRIM_RGB=(.72,.42,.06),BRONZE_RGB=(.72,.42,.06)),
 'mare':dict(CAPE_RGB=(.012,.16,.34),TRIM_RGB=(.62,.11,.05)),
 'chacal':dict(CAPE_RGB=(.03,.03,.05),TRIM_RGB=(.72,.42,.06))}
T={'eco':{'Senu_linho_clavi':(.30,.24,.42),'Senu_linho_mangas':(.30,.24,.42),'Senu2D_linen_light':(.24,.19,.33)},
 'escriba':{'Senu_linho_clavi':(1.5,1.4,1.15),'Senu_linho_mangas':(1.5,1.4,1.15),'Senu2D_linen_light':(1.2,1.1,.9)},
 'porteiro':{'Senu_linho_clavi':(.55,.20,.20),'Senu_linho_mangas':(.55,.20,.20),'Senu2D_linen_light':(.42,.26,.20)},
 'mare':{'Senu_linho_clavi':(1.25,1.12,.88),'Senu_linho_mangas':(1.25,1.12,.88),'Senu2D_linen_light':(.30,.52,.72)},
 'chacal':{'Senu_linho_clavi':(.22,.22,.28),'Senu_linho_mangas':(.22,.22,.28),'Senu2D_linen_light':(.20,.20,.25)}}


def vestir(RS, quem):
    """Troca cores e peças antes de montar a cena. RS: o módulo render_senu_3d2d."""
    global WHO
    import figurino_capa4 as F4
    if quem not in COL or quem == "base":
        raise SystemExit("skin desconhecida: " + quem)
    WHO = quem
    for nome, cor in COL[quem].items():
        setattr(FC, nome, cor)
    F4.TINT.update(T.get(quem, {}))
    FC.TINT.update(T.get(quem, {}))
    antes = F4.build

    def build(rig):
        antes(rig)
        M.rig = rig
        globals()[quem]()
    F4.build = build
    RS.R.TILE, RS.R.PIVOT = (176, 176), (88, 112)      # cabe orelha, pena e turbante em qualquer golpe
    RS.OUT_DIR = RS.ROOT / "assets/sprites/senu_3d2d_v1/skins" / quem
    RS.OUT_DIR.mkdir(parents=True, exist_ok=True)
