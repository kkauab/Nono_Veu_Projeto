"""Rebake wrist pitch without changing the final costume or other pose curves."""
import bpy,math
from pathlib import Path
from mathutils import Matrix,Vector
root=Path(__file__).resolve().parents[3]
path=root/'blender/personagens/senu_hibrido_v2/senu_hibrido_v2.blend'
bpy.ops.wm.open_mainfile(filepath=str(path));bpy.context.preferences.filepaths.save_version=0
rig=bpy.data.objects['Senu_hibrido_rig'];scene=bpy.context.scene;pb=rig.pose.bones['hand.R']
def angle_at(kind,t):
    if not kind.startswith('attack'):return 2.08
    c=.12/.43 if kind=='attack_light' else .24/.7525
    keys=[(0,2.08),(c*.68,-.45),(c,1.47),(c+.20,1.85),(1,2.08)]
    for (a,v),(b,w) in zip(keys,keys[1:]):
        if t<=b:
            u=max(0,min(1,(t-a)/(b-a)));u=u*u*(3-2*u)
            return v+(w-v)*u
    return 2.08
for action in list(bpy.data.actions):
    rig.animation_data.action=action
    first,last=map(int,action.frame_range)
    for frame in range(first,last+1):
        scene.frame_set(frame);bpy.context.view_layer.update()
        at=(frame-first)/max(1,last-first);angle=angle_at(action.name,at)
        rotation=(Matrix.Rotation(angle,4,'X') @ Matrix.Rotation(.45,4,'Z')).to_quaternion() @ pb.bone.matrix_local.to_quaternion()
        desired=Matrix.LocRotScale(pb.matrix.translation.copy(),rotation,Vector((1,1,1)))
        pb.matrix_basis=pb.bone.matrix_local.inverted() @ pb.parent.bone.matrix_local @ pb.parent.matrix.inverted() @ desired
        for property in ['location','rotation_quaternion','scale']:pb.keyframe_insert(property,frame=frame,group='hand.R')
rig.animation_data.action=bpy.data.actions['idle'];scene.frame_set(0);bpy.context.view_layer.update()
rig.animation_data.action=None
bpy.ops.wm.save_as_mainfile(filepath=str(path))
bpy.ops.export_scene.gltf(filepath=str(root/'assets/models/senu_hibrido_v2/senu.glb'),export_format='GLB',
                         export_animations=True,export_animation_mode='ACTIONS',export_frame_range=False,
                         export_force_sampling=True,export_skins=True,export_yup=True)
print('SENU_WRIST_MODEL_SPACE_OK')
