"""Contorno final do que o chão natural desenha (areia, areia molhada, lama, rocha, degrau, pedra), para quem precisa ficar fora dele, como os navios.
Cada gerador chama grava(pasta, alfa, (OX, OY)) com a imagem que acabou de pintar. Saída: margem.json, lido por scripts/world/margem.gd.
Célula de 4×2 px do mundo: 0 nada, 1 só água rasa (transparente), 2 margem desenhada. Dados em zlib + base64, linha a linha.
Avulso (refaz a partir dos chao.png já pintados): blender --background --factory-startup --python tools/blender/ilha_natural/margem.py"""
import json, zlib, base64, sys
from pathlib import Path
import numpy as np
def grava(pasta,alfa,origem):
    h,w=alfa.shape[0]//2,alfa.shape[1]//4; b=alfa[:h*2,:w*4].reshape(h,2,w,4).max((1,3)); grava_mapa(pasta,np.where(b>.95,2,np.where(b>.3,1,0)),origem)
def grava_mapa(pasta,m,origem):
    h,w=m.shape; m=m.astype(np.uint8); (Path(pasta)/"margem.json").write_text(json.dumps({"origem":list(origem),"celula":[4,2],"largura":w,"altura":h,"dados":base64.b64encode(zlib.compress(m.tobytes(),9)).decode()}),encoding="utf8")
if __name__=="__main__" and "margem.py" in " ".join(sys.argv):
    import bpy
    M=Path("D:/Nono_Veu/assets/world")
    for p,o in (("ilha_bennu_v1",(-2100,2190)),("ilha_ibis_v1",(-3700,1640)),("ilha_recife_v1",(-150,3170)),("porto_natural_v1",(240,-190))):
        im=bpy.data.images.load(str(M/p/"chao.png")); w,h=im.size; grava(M/p,np.array(im.pixels[:],dtype=np.float32).reshape(h,w,4)[::-1][...,3],o); print("MARGEM",p,w,h)
