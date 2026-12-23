"""As 14 árvores 3D no mesmo processo dos monumentos (docs/ARVORES_3D.md). Saída em qa/; instalar.py leva ao jogo."""
import math, sys
from pathlib import Path
import bpy
from mathutils import Vector, Matrix
RAIZ=Path("D:/Nono_Veu"); sys.path.insert(0,str(RAIZ/"tools/blender/monumentos_3d2d"))
import monumentos as M
SAIDA=RAIZ/"qa/arvores_3d/saida_v3"; U=lambda a,b: float(M.RNG.uniform(a,b))
import numpy as np
GRUPO=[""]      # prefixo do grupo: folha/gomo/tamara/tufo; separa as peças para as linhas internas
def grupo(o): o["g"]=GRUPO[0]; return o
_add=M.add
def add_g(o,mat): return grupo(_add(o,mat))
M.add=add_g
_passe=M.palette_pass
def passe(px):
    """Contorno preto e azul-escuro da arte atual (medido no atlas v7) e linhas entre as peças por profundidade."""
    out=_passe(px); sc=bpy.context.scene; cam=sc.camera; h,w=px.shape[:2]; mw=cam.matrix_world; q=cam.data.view_frame(scene=sc)
    x0,x1=min(p.x for p in q),max(p.x for p in q); y0,y1=min(p.y for p in q),max(p.y for p in q); dg=bpy.context.evaluated_depsgraph_get(); d=(mw.to_3x3()@Vector((0,0,-1))).normalized()
    z=np.full((h,w),1e6); g=np.full((h,w),"",dtype=object); luz=np.zeros((h,w)); al=px[...,3]>=.5
    for y in range(h):
        for x in range(w):
            if not al[y,x]: continue
            o=mw@Vector((x0+(x+.5)/w*(x1-x0),y1-(y+.5)/h*(y1-y0),0)); ok,loc,nor,_,ob,_=sc.ray_cast(dg,o,d)
            if ok: z[y,x]=(loc-o).length; g[y,x]=ob.get("g",""); luz[y,x]=(ob.matrix_world.to_3x3()@nor).normalized().dot(DIR)
    ESC=M._rgb("14252c"); PRE=np.zeros(3)
    LIM={"folha":.10,"gomo":-1,"tamara":.03,"tufo":.42,"galho":.05}
    for y in range(h):
        for x in range(w):
            if al[y,x] and g[y,x].split(":")[0] in ("gomo","galho"):
                l=luz[y,x]+(((x+y)%2)*.16-.08); out[y,x,:3]=M._rgb("332e28" if l>.72 else "4b3b2d" if l>.30 else "674d34" if l>-.35 else "846443" if l>-.70 or (x*3+y)%5 else "a27d50")
    for y in range(h):
        for x in range(w):
            viz=[(y+a,x+b) for a,b in ((-1,0),(1,0),(0,-1),(0,1)) if 0<=y+a<h and 0<=x+b<w]
            if al[y,x]:
                for v in viz:
                    if not al[v] or g[v]==g[y,x] or not g[v]: continue
                    t=g[v].split(":")[0]; lim=LIM.get(t,.1)
                    if t=="gomo" and g[y,x].startswith("gomo"):
                        if v[0]<y and v[1]==x: out[y,x,:3]=ESC if (x*5+y)%4 else M._rgb("332e28")
                    elif z[y,x]-z[v]>abs(lim): out[y,x,:3]=ESC if t in("tufo","folha") else PRE
            elif out[y,x,3]>.5:
                emcima=y+1<h and al[y+1,x]; out[y,x,:3]=ESC if emcima and (x*7+y*3)%5<3 else PRE
    return out
M.palette_pass=passe
def malha(nome,v,f,mat):
    me=bpy.data.meshes.new(nome); me.from_pydata([tuple(p) for p in v],[],f); me.update(); o=bpy.data.objects.new(nome,me); bpy.context.scene.collection.objects.link(o); return M.add(o,mat)
def tubo(pontos,raios,mat,lados=8,nome="tronco"):
    v=[];f=[]
    for i,(p,r) in enumerate(zip(pontos,raios)):
        t=(pontos[min(i+1,len(pontos)-1)]-pontos[max(i-1,0)]).normalized(); a=t.cross(Vector((0.3,1,0.1))).normalized(); b=t.cross(a)
        for k in range(lados):
            w=2*math.pi*k/lados; v.append(p+(a*math.cos(w)+b*math.sin(w))*r)
    for i in range(len(pontos)-1):
        for k in range(lados): q=(k+1)%lados; f.append((i*lados+k,i*lados+q,(i+1)*lados+q,(i+1)*lados+k))
    f.append(tuple(range(lados))[::-1]); f.append(tuple((len(pontos)-1)*lados+k for k in range(lados)))
    return malha(nome,v,f,mat)
def folha(base,az,comp,sobe,cai,mat):
    """Folha de tamareira: arco que sobe e cai, com folíolos inclinados para a ponta."""
    d=Vector((math.cos(az),math.sin(az),0)); lado=Vector((-d.y,d.x,0)); n=11; P=[]
    for i in range(n+1):
        t=i/n; P.append(base+d*(comp*(t-0.12*t*t))+Vector((0,0,comp*(sobe*t-cai*t*t))))
    v=[];f=[]
    for i in range(n):
        t=(i+.5)/n; larg=comp*0.20*math.sin(math.pi*min(1,.18+t*.86))**.7; a,b=P[i],P[i+1]; ta=(b-a)
        for s in (1,-1):
            k=len(v); v+=[a,a+ta*1.02,a+ta*1.5+lado*s*larg+Vector((0,0,-larg*.45))]; f.append((k,k+1,k+2))
    o=malha("folha",v,f,mat); o.modifiers.new("e","SOLIDIFY").thickness=.02
    return tubo(P,[.035*(1-.7*i/n) for i in range(n+1)],mat,4,"nervura")
def cores():
    return dict(tronco=M.flat("t",(.150,.098,.058)),anel=M.flat("a",(.095,.060,.036)),v1=M.flat("v1",(.052,.095,.040)),v2=M.flat("v2",(.105,.150,.052)),v3=M.flat("v3",(.020,.052,.045)),seca=M.flat("s",(.24,.16,.075)),tamara=M.flat("d",(.20,.105,.05)),tamara2=M.flat("d2",(.40,.17,.05)),casca=M.flat("c",(.20,.150,.095)),figo=M.flat("f",(.50,.25,.09)))
CONT=[0]
def novo(t): CONT[0]+=1; GRUPO[0]=f"{t}:{CONT[0]}"
def bola(r,p,mat,sub=1):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub,radius=r,location=p); return M.add(bpy.context.object,mat)
DIR=Vector((.7071,-.7071,0)); CAM=Vector((-.7071,-.7071,0))      # direita da tela e lado da câmera
TOPO=[None]
def palmeira(m,pe,alt,curva,az,nf=15,comp=1.75,giro=0,secas=0,frutos=True):
    c=Vector((math.cos(az),math.sin(az),0)); n=max(6,round(alt/.31)); at=lambda t: pe+c*(curva*t**1.8)+Vector((0,0,alt*t)); primeiro=None
    for i in range(n):      # cada gomo abre para cima, como o corte das folhas velhas
        a,b=i/n,(i+1)/n; r=.215-.065*a+(.05 if i==0 else 0); novo("gomo")
        o=tubo([at(a),at(a+(b-a)*.55),at(b)],[r*(1.12 if i==0 else .88),r*.98,r*1.08],m["tronco"],9,"gomo"); primeiro=primeiro or o
        for k in range(4):     # lascas da casca
            w=U(0,math.tau); p=at(a+(b-a)*U(.3,.8)); M.box((.05,.05,.11),p+Vector((math.cos(w),math.sin(w),0))*r*.95,m["casca" if k%2 else "anel"],"lasca",(0,0,w))
    for k in range(7):     # pé alargado
        novo("galho"); w=k*math.tau/7; bola(.125,pe+Vector((math.cos(w)*.25,math.sin(w)*.25,.08)),m["tronco"],2).scale=(1,1,1.1)
    topo=at(1); TOPO[0]=topo if TOPO[0] is None or topo.z>TOPO[0].z else TOPO[0]; cachos=[(DIR*s*.47+CAM*.42).normalized() for s in (1,-1)]
    perto=lambda a: max(Vector((math.cos(a),math.sin(a),0)).dot(q) for q in cachos+[CAM])
    for k in range(7):
        a=k*math.tau/7+U(-.15,.15)+giro
        if perto(a)<.55: novo("folha"); folha(topo-Vector((0,0,.12)),a,comp*.72,-.10,.95,m["seca" if k%2 else "v3"])
    for k in range(nf):
        a=k*2.39996+U(-.12,.12)+giro; q=k/nf; sobe=.35+.85*q
        if perto(a)>.6 and frutos: sobe=max(sobe,.95)
        novo("folha"); folha(topo+Vector((0,0,.04)),a,comp*U(.92,1.08),sobe,1.0-.15*q,m["seca" if k==nf-1-(giro>0) or (k*7)%nf<secas else "v3" if q<.3 else "v1" if q<.72 else "v2"])
    for s in (1,-1) if frutos else ():       # dois cachos pendentes, do tamanho dos da palmeira atual
        b=topo+DIR*s*.56+CAM*.50; novo("galho"); tubo([topo,topo+DIR*s*.32+CAM*.3+Vector((0,0,.10)),b+Vector((0,0,-.12))],[.05,.045,.04],m["seca"],5,"haste")
        for j in range(44):
            t=j/43; r=.235*math.sin(math.pi*min(1,.30+t*.68))**.8; w=j*2.39996; novo("tamara")
            bola(.066,b+Vector((math.cos(w)*r,math.sin(w)*r,-.16-.80*t)),m["tamara" if j%4 else "tamara2"])
    return primeiro
def tamareira():
    m=cores(); M.solid(palmeira(m,Vector((0,0,0)),3.3,.30,-2.2)); return (.5,.5)
def tamareira_dupla():
    m=cores(); M.solid(palmeira(m,Vector((-.08,.1,0)),3.5,.80,2.35,14,1.6)); palmeira(m,Vector((.12,-.12,0)),2.2,.85,-.75,12,1.35); return (.6,.6)
def copa(m,c,r,ach,n,folhas=70):
    """Copa em tufos: cada tufo é uma esfera irregular, clara em cima e escura embaixo."""
    for k in range(n):
        q=(k+.5)/n; z=1-1.55*q; a=k*2.39996; h=math.sqrt(max(0,1-z*z)); s=r*U(.34,.46); novo("tufo")
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=s,location=c+Vector((math.cos(a)*h*r*.72,math.sin(a)*h*r*.72,z*r*.62*ach))); o=bpy.context.object
        for v in o.data.vertices: v.co*=U(.80,1.16)
        o.scale=(1,1,.72); M.add(o,m["v1" if z>.1 else "v3"])
        v=[[],[]]; f=[[],[]]
        for _ in range(folhas):      # folhas soltas na casca do tufo: quebram o liso e a borda
            y=U(-.55,1); w=U(0,math.tau); e=math.sqrt(1-y*y); d=Vector((e*math.cos(w),e*math.sin(w),y)); p=o.location+Vector((d.x,d.y,d.z*.72))*s*U(.98,1.12)
            a=d.cross(Vector((U(-1,1),U(-1,1),1))).normalized(); b=(d.cross(a)+d*U(-.5,.5)).normalized(); t=U(.075,.125); q=0 if y+z*.6>U(.1,1.1) else 1; i=len(v[q])
            v[q]+=[p-a*t*1.5,p-b*t,p+a*t*1.5,p+b*t]; f[q].append((i,i+1,i+2,i+3))
        for q,cor in ((0,"v2"),(1,"v1" if z>-.2 else "v3")):
            if f[q]: malha("folhas",v[q],f[q],m[cor])
def sicomoro():
    m=cores(); novo("galho"); t=tubo([Vector(p) for p in ((0,0,0),(.03,0,.35),(-.02,.04,.9),(.02,0,1.45))],[.46,.31,.27,.25],m["casca"],10)
    for a,l in ((.3,1.15),(2.2,1.05),(3.7,1.2),(5.2,1.0)):
        d=Vector((math.cos(a),math.sin(a),0)); tubo([Vector((0,0,1.25)),Vector((0,0,1.6))+d*l*.45,Vector((0,0,2.15))+d*l*.95],[.19,.13,.07],m["casca"],7,"galho"); r=tubo([Vector((0,0,.22))+d*.2,Vector((0,0,.03))+d*.72],[.14,.05],m["casca"],6,"raiz")
    copa(m,Vector((0,0,2.75)),1.75,1.0,26)
    for k in range(9):
        a=k*math.tau/9; bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=.07,location=(math.cos(a)*.33,math.sin(a)*.33,1.05+.09*(k%4))); M.add(bpy.context.object,m["figo"])
    M.solid(t); return (.8,.8)
def acacia():
    m=cores(); novo("galho"); t=tubo([Vector(p) for p in ((0,0,0),(.05,.03,.6),(-.08,.02,1.2),(.02,-.05,1.7))],[.20,.13,.115,.10],m["anel"],8)
    for a,l,z in ((.6,1.15,2.55),(2.5,1.25,2.75),(4.0,1.0,2.45),(5.4,1.2,2.8)):
        d=Vector((math.cos(a),math.sin(a),0)); tubo([Vector((0,0,1.55)),Vector((0,0,2.05))+d*l*.5,Vector((0,0,z))+d*l*.9],[.09,.065,.035],m["anel"],6,"galho"); copa(m,Vector((0,0,z+.12))+d*l*.8,.82,.42,9)
    copa(m,Vector((0,0,2.95)),.9,.42,9); M.solid(t); return (.45,.45)
M.PALETTE+=["1a2a24","25392b","34492f","465b36","64733f","828a4c"]      # verdes de folhagem, só nas árvores
def uma(*a,**k):
    def f():
        for _ in range(k.get("semente",0)): U(0,1)
        q={x:y for x,y in k.items() if x!="semente"}; m=cores(); M.solid(palmeira(m,Vector((0,0,0)),*a,**q)); return (.5,.5)
    return f
def tamareira_dupla_b():
    m=cores(); M.solid(palmeira(m,Vector((.10,-.12,0)),3.3,.75,-.95,14,1.6,giro=1.1)); palmeira(m,Vector((-.12,.12,0)),2.0,.90,2.2,12,1.35,giro=.5); return (.6,.6)
ESQ,DRT=2.356,-.785      # inclinação para a esquerda e para a direita da tela
B={"tamareira":tamareira,"tamareira_dupla":tamareira_dupla,"sicomoro":sicomoro,"acacia":acacia,
"tamareira_b":uma(3.1,.45,ESQ,giro=1.3,semente=5),"tamareira_dupla_b":tamareira_dupla_b,"alta":uma(4.3,.40,DRT,giro=.6,semente=3),"alta_b":uma(4.0,.60,ESQ,14,1.65,giro=2.0,semente=9),
"jovem":uma(.75,.05,DRT,13,1.30,frutos=False,semente=2),"jovem_b":uma(1.15,.12,ESQ,13,1.35,giro=.9,frutos=False,semente=8),"inclinada":uma(2.7,1.45,DRT,giro=.4,semente=4),"inclinada_b":uma(2.5,1.30,ESQ,giro=1.7,semente=11),
"seca":uma(2.6,.25,DRT,15,1.6,giro=.8,secas=6,semente=6),"seca_b":uma(2.8,.35,ESQ,15,1.65,giro=2.4,secas=7,semente=13)}; M.BUILDERS.update(B)
for n in B: M.CANVAS[n]=((192,192),(96,176))
ppm=(M.SENU_PX/M.senu_height())/math.cos(M.ELEVATION)
M.SCRATCH=RAIZ/"tmp/arvore_render.png"
import json
VAR={}
for q,n in enumerate(B):
    TOPO[0]=None; M.render(n,ppm,SAIDA); j=json.loads((SAIDA/f"{n}.json").read_text()); x,y,w,h=j["used"]; x0,x1=x-96,x+w-96; alto=176-y; e=j["base_m"][0]/2
    if TOPO[0] is not None:
        t=TOPO[0]; px=[round((t.x-t.y)*.7071*ppm)+1, round((t.z*math.cos(M.ELEVATION)+(t.x+t.y+2*e)*.7071*math.sin(M.ELEVATION))*ppm)+10]
    else: px=[2,alto-12]
    VAR[n]={"quadro":q,"caixa":[x0,-alto,x1,176-y-h and -(y+h-176)*-1],"tamanho":[2*max(-x0,x1),alto],"poleiro":px}
    VAR[n]["caixa"][3]=y+h-176
(SAIDA/"variantes.json").write_text(json.dumps(VAR)); print("VARIANTES",json.dumps(VAR))
