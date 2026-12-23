"""Monta arvores.png (14 quadros de 192 px) e plantas.png (14 de 96 px), copia bases.png e junta as variantes; grava também folhas para olhar."""
import bpy,numpy as np,sys,shutil,json
from pathlib import Path
sys.path.insert(0,"D:/Nono_Veu/tools/blender/senu_3d2d_v1")
import senu_rig as R
S=Path("D:/Nono_Veu/qa/arvores_3d/saida_v3"); D=Path("D:/Nono_Veu/assets/world/arvores_3d_v1"); V=json.loads((S/"variantes.json").read_text())
def L(p):
    i=bpy.data.images.load(str(p));w,h=i.size;return np.array(i.pixels[:],dtype=np.float32).reshape(h,w,4)[::-1]
o=np.concatenate([L(S/f"{n}.png") for n in V],1); al=o[...,3:]
z=np.dstack([o[...,:3]*al+np.array((.58,.53,.42))*(1-al),np.ones(o.shape[:2])]).astype(np.float32); R.save_png(np.concatenate([z[:,:7*192],z[:,7*192:]],0),S.parent/"folha_v3.png")
P=S.parent/"saida_plantas"; VP=json.loads((P/"variantes.json").read_text()); op=np.concatenate([L(P/f"{n}.png") for n in VP],1); ap=op[...,3:]
zp=np.dstack([op[...,:3]*ap+np.array((.58,.53,.42))*(1-ap),np.ones(op.shape[:2])]).astype(np.float32); R.save_png(np.concatenate([zp[:,:7*96],zp[:,7*96:]],0).repeat(2,0).repeat(2,1),S.parent/"folha_plantas.png")
if "--ver" not in sys.argv: R.save_png(o,D/"arvores.png"); shutil.copy2(S/"bases.png",D/"bases.png"); R.save_png(op,D/"plantas.png"); (D/"variantes.json").write_text(json.dumps({**V,**VP}))
print("ATLAS ok",o.shape)