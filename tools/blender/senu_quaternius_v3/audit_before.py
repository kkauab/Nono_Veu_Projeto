import bpy,json
from pathlib import Path
root=Path('D:/Nono_Veu')
bpy.ops.wm.open_mainfile(filepath=str(root/'blender/personagens/senu_quaternius_v2/senu.blend'))
report={}
for obj in bpy.data.objects:
 if obj.type!='MESH':continue
 if obj.name not in ['Senu_Hair_Band_Scarf_Cape','Ranger_Head_SuperHero_Male']:continue
 mats={}
 for face in obj.data.polygons:
  name=obj.data.materials[face.material_index].name
  mats.setdefault(name,set()).update(face.vertices)
 report[obj.name]={name:{'vertices':len(ids),'bounds':[[min(obj.data.vertices[i].co[a] for i in ids),max(obj.data.vertices[i].co[a] for i in ids)] for a in range(3)]} for name,ids in mats.items()}
(root/'qa/senu_quaternius_v3/geometry_before.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report))
