import bpy,json
from pathlib import Path
root=Path('D:/Nono_Veu');out={}
for label,p in [('senu','blender/personagens/senu_hibrido_v2/senu_hibrido_v2.blend'),('ranger','blender/personagens/quaternius_fantasy_v1/ranger.blend')]:
 bpy.ops.wm.open_mainfile(filepath=str(root/p))
 out[label]=[{'name':o.name,'groups':[g.name for g in o.vertex_groups],'materials':[m.name for m in o.data.materials], 'bounds':[[min((o.matrix_world@v.co)[i] for v in o.data.vertices),max((o.matrix_world@v.co)[i] for v in o.data.vertices)] for i in range(3)]} for o in bpy.data.objects if o.type=='MESH']
(root/'qa/senu_quaternius_v2/mesh_audit.json').write_text(json.dumps(out,indent=2))
print(json.dumps(out))
