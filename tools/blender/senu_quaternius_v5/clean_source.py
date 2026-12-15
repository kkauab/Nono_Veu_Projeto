import bpy,json
from pathlib import Path
root=Path(__file__).resolve().parents[3]
bpy.ops.wm.open_mainfile(filepath=str(root/'blender/personagens/senu_quaternius_v5/senu.blend'))
bpy.context.preferences.filepaths.save_version=0
keep=set(json.loads((root/'assets/models/senu_quaternius_v5/motion_spec.json').read_text())['clips'])
removed=[]
for action in list(bpy.data.actions):
 if action.name not in keep:removed.append(action.name);bpy.data.actions.remove(action)
assert len(bpy.data.actions)==52
bpy.ops.wm.save_as_mainfile(filepath=str(root/'blender/personagens/senu_quaternius_v5/senu.blend'))
print('SOURCE_CLEAN_52',len(removed),'unused actions removed',flush=True)
