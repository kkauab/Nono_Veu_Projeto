"""Arbustos, juncos e tronco caído das ilhas, com a paleta, o contorno e a luz das árvores 3D. Saída em qa/; instalar.py leva ao jogo."""
from pathlib import Path
exec(compile(Path("D:/Nono_Veu/tools/blender/arvores_3d/arvores.py").read_text(encoding="utf-8").split("\ndef uma(")[0],"arvores","exec"))
SAIDA=RAIZ/"qa/arvores_3d/saida_plantas"; SAIDA.mkdir(exist_ok=True)
def moita(tufos,flor=0,semente=0,virada=False):
    """virada: a mesma moita vista do outro lado, para variar sem espelhar a luz."""
    if virada: tufos=[(-x,-y,z,r) for x,y,z,r in tufos]
    def f():
        for _ in range(semente): U(0,1)
        m=cores(); pr=None
        for x,y,z,r in tufos:
            novo("tufo"); bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=r,location=(x,y,z)); o=bpy.context.object; pr=pr or o
            for v in o.data.vertices: v.co*=U(.84,1.14)
            o.scale=(1,1,.85); M.add(o,m["v1" if z>.3 and not flor else "v3"]); v=[[],[]]; g=[[],[]]
            for _ in range(60):
                h=U(-.3,1); w=U(0,math.tau); e=math.sqrt(1-h*h); d=Vector((e*math.cos(w),e*math.sin(w),h)); p=Vector((x,y,z))+Vector((d.x,d.y,d.z*.85))*r*U(.98,1.14)
                a=d.cross(Vector((U(-1,1),U(-1,1),1))).normalized(); b=(d.cross(a)+d*U(-.5,.5)).normalized(); t=U(.06,.095); k=0 if h>(U(-.5,.5) if flor else U(.2,1.1)) else 1; i=len(v[k])
                v[k]+=[p-a*t*1.6,p-b*t,p+a*t*1.6,p+b*t]; g[k].append((i,i+1,i+2,i+3))
            for k,c in ((0,"v1" if flor else "v2"),(1,"v3" if flor else "v1")):
                if g[k]: malha("folhas",v[k],g[k],m[c])
            for k in range(flor):
                w=U(-2.9,-.1)-.785; h=U(.25,.85); e=math.sqrt(1-h*h); novo("tamara"); bola(.055,Vector((x,y,z))+Vector((e*math.cos(w),e*math.sin(w),h*.85))*r*1.12,m["flor"])
        M.solid(pr); return (.5,.5)
    return f
_cores=cores
def cores():
    c=_cores(); c["flor"]=M.flat("fl",(.62,.40,.13)); return c
def juncos(n,alt,abre,semente,giro=0):
    def f():
        for _ in range(semente): U(0,1)
        m=cores(); pr=None
        for k in range(n):
            a=k*2.39996+giro; r=.42*math.sqrt((k+.5)/n); p=Vector((math.cos(a)*r,math.sin(a)*r,0)); d=Vector((math.cos(a),math.sin(a),0)); h=alt*U(.72,1.05)
            novo("folha"); q=[p+d*(abre*t**2)+Vector((0,0,h*t)) for t in (0,.35,.7,1)]; o=tubo(q,[.045,.04,.035,.03],m["v3" if k%3==0 else "v1"],5,"haste"); pr=pr or o
            if k%4!=3:
                novo("tufo")
                for j in range(9):      # umbela de papiro
                    w=j*math.tau/9; e=Vector((math.cos(w),math.sin(w),0)); tubo([q[-1],q[-1]+e*.10+Vector((0,0,.13)),q[-1]+e*.21+Vector((0,0,.10))],[.022,.026,.018],m["v2" if j%3 else "seca"],4,"raio")
        for k in range(9):      # folhas baixas arqueadas
            a=k*math.tau/9+.3; d=Vector((math.cos(a),math.sin(a),0)); novo("folha"); tubo([d*.3,d*.45+Vector((0,0,.38)),d*.72+Vector((0,0,.48)),d*.95+Vector((0,0,.28))],[.05,.05,.04,.015],m["v2" if k%2 else "v1"],4,"lamina")
        M.solid(pr); return (.5,.5)
    return f
def tronco(s=1):
    m=cores(); L=lambda t,z=.12: DRT*(t*.62*s)+CAM*(t*.20)+Vector((0,0,z)); novo("galho"); o=tubo([L(-1,.13),L(-.4),L(.3,.13),L(1,.10)],[.125,.11,.10,.075],m["casca"],9)
    novo("galho"); tubo([L(-.35),L(-.42,.30),L(-.66,.46)],[.05,.04,.025],m["casca"],6,"galho"); novo("galho"); tubo([L(.4),L(.52,.27),L(.72,.33)],[.045,.035,.02],m["casca"],6,"galho")
    novo("corte"); malha("corte",[L(-1.01,.13)+Vector((0,0,1))*math.sin(w)*.10+CAM*math.cos(w)*.10 for w in [k*math.tau/9 for k in range(9)]],[tuple(range(9))],m["seca"])
    M.solid(o); return (.5,.5)
DRT=DIR
VERDE=[[(-.02,.10,.34,.36),(.30,-.22,.24,.27),(-.30,.24,.25,.28),(-.14,-.18,.22,.27),(.18,.10,.46,.24)],[(.0,.0,.26,.32),(.42,-.36,.18,.22),(-.40,.36,.22,.26),(-.12,-.20,.20,.25),(-.2,.16,.40,.25)]]
FLOR=[[(0,.06,.34,.34),(.28,-.24,.24,.26),(-.28,.22,.24,.27),(-.12,-.16,.24,.27)],[(.12,-.02,.42,.32),(-.30,.26,.22,.25),(.32,-.26,.20,.23),(-.06,-.18,.24,.27)]]
# a e b são as versões da amostra; c e d, as mesmas viradas
B={"arbusto_a":moita(VERDE[0]),"arbusto_b":moita(VERDE[1],0,7),"arbusto_c":moita(VERDE[0],0,4,True),"arbusto_d":moita(VERDE[1],0,9,True),
"florido_a":moita(FLOR[0],3,3),"florido_b":moita(FLOR[1],3,12),"florido_c":moita(FLOR[0],3,5,True),"florido_d":moita(FLOR[1],3,8,True),
"juncos_a":juncos(17,1.45,.22,0),"juncos_b":juncos(13,1.15,.34,6),"juncos_c":juncos(17,1.45,.22,4,2.6),"juncos_d":juncos(13,1.15,.34,9,2.2),
"tronco_a":tronco,"tronco_b":lambda: tronco(-1)}
M.BUILDERS.update(B)
for n in B: M.CANVAS[n]=((96,96),(48,80))
ppm=(M.SENU_PX/M.senu_height())/math.cos(M.ELEVATION); M.SCRATCH=RAIZ/"tmp/arvore_render.png"
import json
VAR={}
for q,n in enumerate(B):
    M.render(n,ppm,SAIDA); x,y,w,h=json.loads((SAIDA/f"{n}.json").read_text())["used"]; x0,x1,alto=x-48,x+w-48,80-y
    VAR[n]={"folha":"plantas","quadro":q,"caixa":[x0,-alto,x1,y+h-80],"tamanho":[2*max(-x0,x1),alto],"poleiro":[0,alto]}
(SAIDA/"variantes.json").write_text(json.dumps(VAR)); print("PLANTAS",{n:v["tamanho"] for n,v in VAR.items()})
