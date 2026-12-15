import bpy,json,math
from pathlib import Path
ROOT=Path(__file__).resolve().parents[3]
report={}
for label,path in [('source',ROOT/'art/third_party/quaternius_fantasy_standard/animations/UAL1_Standard.glb'),('target',ROOT/'blender/personagens/quaternius_fantasy_v1/ranger.blend')]:
    bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.scene.render.fps=100
    if path.suffix=='.blend':bpy.ops.wm.open_mainfile(filepath=str(path))
    else:bpy.ops.import_scene.gltf(filepath=str(path))
    rig=next(o for o in bpy.data.objects if o.type=='ARMATURE')
    for track in rig.animation_data.nla_tracks:track.mute=True
    rows={}
    for name in (['Sword_Idle','Idle_Loop','Walk_Loop','Jog_Fwd_Loop','Sprint_Loop'] if label=='source' else ['idle','walk','run']):
        action=bpy.data.actions[name];rig.animation_data.action=action
        poses=[]
        for fraction in [i/100 for i in range(101)]:
            frame=action.frame_range[0]+fraction*(action.frame_range[1]-action.frame_range[0]);bpy.context.scene.frame_set(math.floor(frame),subframe=frame%1)
            poses.append({n:{'xyz':list(rig.pose.bones[n].matrix.translation),'euler_deg':[math.degrees(v) for v in (rig.pose.bones[n].matrix.to_quaternion() @ rig.data.bones[n].matrix_local.to_quaternion().inverted()).to_euler()]} for n in ['root','pelvis','Head','foot_l','foot_r','hand_r']})
        rows[name]=poses
    report[label]={'world':[list(row) for row in rig.matrix_world],'poses':rows}
(ROOT/'qa/quaternius_fantasy_v1/inspect_motion.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report))
