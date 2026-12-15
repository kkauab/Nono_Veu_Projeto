import bpy,numpy as np,json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[3];OUT=ROOT/'assets/models/senu_quaternius_v6';QA=ROOT/'qa/senu_quaternius_v6'
spec=json.loads((OUT/'motion_spec.json').read_text())
seeds={n:np.load(QA/'cape_cache'/(n+'.npz'))['positions'].astype(np.float32) for n in spec['clips']}
np.savez_compressed(ROOT/'blender/personagens/senu_quaternius_v6/cloth_pose_seeds.npz',**seeds)
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v5/senu.blend'))
bpy.context.preferences.filepaths.save_version=0
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE')
for track in rig.animation_data.nla_tracks:track.mute=True
rig.animation_data.action=bpy.data.actions['idle'];bpy.context.scene.frame_set(0);bpy.context.view_layer.update()
cloth=spec['cloth'];offset=cloth['frames']['idle']['offset'];data=np.fromfile(OUT/'cloth_positions.bin',dtype=np.float32).reshape(-1,4)[offset*425:(offset+1)*425,:3]
cape=bpy.data.objects['Senu_Left_Shoulder_Cape']
for vertex,p in zip(cape.data.vertices,data):vertex.co=(float(p[0]),-float(p[2]),float(p[1]))
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v6/senu.blend'))
print('V6_SOURCE_AND_SEEDS_READY',len(seeds),flush=True)
