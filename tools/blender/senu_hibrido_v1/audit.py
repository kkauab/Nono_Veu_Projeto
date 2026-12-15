"""Read-only audit of the two previous Blender studies."""
import bpy, json
from pathlib import Path
root = Path(__file__).resolve().parents[3]
result = {}
for name in ['senu_blockout', 'senu_v2']:
    bpy.ops.wm.open_mainfile(filepath=str(root / 'blender/personagens' / (name + '.blend')))
    result[name] = {'objects': len(bpy.data.objects),
                    'armatures': [o.name for o in bpy.data.objects if o.type == 'ARMATURE'],
                    'actions': [a.name for a in bpy.data.actions],
                    'mesh_vertices': sum(len(o.data.vertices) for o in bpy.data.objects if o.type == 'MESH'),
                    'hand_nodes': [o.name for o in bpy.data.objects if 'hand' in o.name.lower()]}
(root / 'qa/senu_hibrido_v1/model_audit.json').write_text(json.dumps(result, indent=2), encoding='utf-8')
print(json.dumps(result))
