"""Full-body dagger refinement and dense, collision-aware shoulder cloth.
V4 source is read only. Render deformation is identical in live3D and baked sprites.
"""
import bpy, math, json, time, numpy as np
from pathlib import Path
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
ROOT=Path(__file__).resolve().parents[3]; OUT=ROOT/'assets/models/senu_quaternius_v5'; QA=ROOT/'qa/senu_quaternius_v5'
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v4/senu.blend'))
bpy.context.preferences.filepaths.save_version=0
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE');scene=bpy.context.scene;scene.render.fps=100
for track in rig.animation_data.nla_tracks:track.mute=True
spec=json.loads((ROOT/'assets/models/senu_quaternius_v4/motion_spec.json').read_text())
rest={b.name:b.matrix_local.copy() for b in rig.data.bones}
order=sorted(rest,key=lambda n:len(rig.data.bones[n].parent_recursive));body=[n for n in order if not n.startswith('cape_')]
def frame_at(t):scene.frame_set(math.floor(t*100),subframe=(t*100)%1);bpy.context.view_layer.update()
def smooth(t):t=max(0,min(1,t));return t*t*(3-2*t)
def curve(keys,t):
    if t<=keys[0][0]:return keys[0][1]
    for (a,x),(b,y) in zip(keys,keys[1:]):
        if t<=b:return x+(y-x)*smooth((t-a)/(b-a))
    return keys[-1][1]
def rotation_at(pivot,angle,axis='Z'):return Matrix.Translation(pivot)@Matrix.Rotation(angle,4,axis)@Matrix.Translation(-pivot)
def hierarchy(mats,name,transform):
    bone=rig.data.bones[name]
    for n in body:
        if n==name or bone in rig.data.bones[n].parent_recursive:mats[n]=transform@mats[n]
def solve_chain(mats,names,target,pole=None,desired=None):
    upper,lower,end=[mats[n].copy() for n in names];a=upper.translation;b=lower.translation;c=end.translation
    l1=(b-a).length;l2=(c-b).length
    delta=target-a;distance=max(.0001,min(l1+l2-.0001,delta.length));axis=delta.normalized()
    bend=(b-a) if pole is None else Vector(pole);bend-=axis*bend.dot(axis)
    if bend.length<.001:bend=Vector((0,-1,0))-axis*axis.dot(Vector((0,-1,0)))
    bend.normalize();x=(l1*l1-l2*l2+distance*distance)/(2*distance)
    joint=a+axis*x+bend*math.sqrt(max(0,l1*l1-x*x));tip=a+axis*distance
    mats[names[0]]=Matrix.LocRotScale(a,(b-a).rotation_difference(joint-a)@upper.to_quaternion(),Vector((1,1,1)))
    mats[names[1]]=Matrix.LocRotScale(joint,(c-b).rotation_difference(tip-joint)@lower.to_quaternion(),Vector((1,1,1)))
    endnew=desired.copy() if desired is not None else end.copy();endnew.translation=tip;mats[names[2]]=endnew
    bone=rig.data.bones[names[2]]
    for n in body:
        if n not in names and bone in rig.data.bones[n].parent_recursive:mats[n]=endnew@end.inverted()@mats[n]
def fcurves(action):
    return [fc for layer in action.layers for strip in layer.strips for bag in strip.channelbags for fc in bag.fcurves]
relative={}
for side in ['r','l']:
    hand=rest['hand_'+side].translation;forward=(rest['middle_01_'+side].translation-hand).normalized()
    axis=(rest['index_01_'+side].translation-rest['pinky_01_'+side].translation).normalized()
    if side=='l':axis=-axis
    normal=axis.cross(forward).normalized();forward=normal.cross(axis).normalized()
    mount=Matrix((forward,normal,axis)).transposed().to_4x4();mount.translation=hand+forward*.045-axis*.015
    relative[side]=rest['hand_'+side].inverted()@mount

tips={};metrics={}
for name in ['daggers_light','daggers_heavy']:
    length=spec['clips'][name];heavy=name.endswith('heavy')
    times=sorted(set([i*length/round(length*100) for i in range(round(length*100)+1)]+spec['contacts'][name]+spec['presentation_keys'][name]))
    old=bpy.data.actions[name];rig.animation_data.action=old;source=[]
    for t in times:
        frame_at(t);source.append({n:rig.pose.bones[n].matrix.copy() for n in order})
    for track in list(rig.animation_data.nla_tracks):
        if any(s.action==old for s in track.strips):rig.animation_data.nla_tracks.remove(track)
    rig.animation_data.action=None;bpy.data.actions.remove(old)
    action=bpy.data.actions.new(name);rig.animation_data.action=action;previous={};values=[];rows=[]
    for t,original in zip(times,source):
        mats={n:m.copy() for n,m in original.items()}
        if not heavy:
            keys=[0,.025,.075,.105,.13,.17,.205,.25,.29]
            dx=[0,-.008,.023,.012,0,-.024,-.015,0,0];dy=[0,.018,-.040,-.025,-.005,-.055,-.030,-.005,0]
            dz=[0,-.012,-.035,-.020,-.012,-.042,-.025,-.005,0];yaw=[0,.07,-.11,-.06,.06,.12,.07,0,0]
            chest=[0,.07,-.20,-.13,.06,.20,.12,0,0]
            lean=curve(list(zip(keys,[0,-.015,.055,.035,0,.06,.035,0,0])),t)
            footroll={'r':curve([(0,0),(.025,0),(.075,.24),(.12,.10),(.145,0),(.29,0)],t),'l':curve([(0,0),(.13,0),(.17,.12),(.23,0),(.29,0)],t)}
            step=Vector((0,0,0))
        else:
            keys=[0,.10,.19,.24,.30,.40,.5075]
            dx=[0,.012,.018,-.025,-.02,-.005,0];dy=[0,.035,.025,-.095,-.075,-.025,0]
            dz=[0,-.055,-.055,-.080,-.050,-.015,0];yaw=[0,.14,.16,-.18,-.13,-.035,0];chest=[0,.15,.18,-.24,-.18,-.05,0]
            lean=curve(list(zip(keys,[0,-.04,-.03,.10,.07,.02,0])),t)
            footroll={'r':curve([(0,0),(.10,.15),(.19,.24),(.24,.32),(.33,.10),(.5075,0)],t),'l':0}
            step=Vector((0,curve([(0,0),(.10,-.01),(.19,-.075),(.24,-.085),(.33,-.08),(.5075,0)],t),curve([(0,0),(.10,.032),(.19,.012),(.24,0),(.36,0),(.43,.02),(.5075,0)],t)))
        shift=Vector([curve(list(zip(keys,v)),t) for v in [dx,dy,dz]])
        angle=curve(list(zip(keys,yaw)),t);twist=curve(list(zip(keys,chest)),t)
        hierarchy(mats,'pelvis',Matrix.Translation(shift)@rotation_at(original['pelvis'].translation,angle))
        for n,weight in [('spine_01',.45),('spine_02',.30),('spine_03',.25)]:
            hierarchy(mats,n,rotation_at(mats[n].translation,twist*weight)@rotation_at(mats[n].translation,lean*weight,'X'))
        hierarchy(mats,'neck_01',rotation_at(mats['neck_01'].translation,-(angle+twist)*.48))
        hierarchy(mats,'Head',rotation_at(mats['Head'].translation,-(angle+twist)*.28))
        for side in ['r','l']:
            foot='foot_'+side;ball='ball_'+side
            balltarget=original[ball].translation+(step if side=='r' else Vector((0,0,0)))
            roll=rotation_at(original[ball].translation,footroll[side],'X')
            desired=Matrix.Translation(balltarget-original[ball].translation)@roll@original[foot]
            solve_chain(mats,['thigh_'+side,'calf_'+side,foot],desired.translation,desired=desired)
            mats[ball]=original[ball].copy();mats[ball].translation=balltarget
        # Preserve the approved blade orientations and trajectories; body drive adds reach.
        for side in ['r','l']:
            desired=original['hand_'+side].copy();desired.translation+=shift
            solve_chain(mats,['upperarm_'+side,'lowerarm_'+side,'hand_'+side],desired.translation,(-.8 if side=='r' else .8,.55,-.4),desired)
        for n in body:
            parent=rig.data.bones[n].parent
            basis=rest[n].inverted()@(rest[parent.name]@mats[parent.name].inverted() if parent else Matrix.Identity(4))@mats[n]
            loc,quat,scale=basis.decompose()
            if n in previous and previous[n].dot(quat)<0:quat.negate()
            previous[n]=quat.copy();pb=rig.pose.bones[n];pb.rotation_mode='QUATERNION';pb.location=loc;pb.rotation_quaternion=quat;pb.scale=scale
            for prop in ['location','rotation_quaternion','scale']:pb.keyframe_insert(prop,frame=t*100,group=n)
        bpy.context.view_layer.update()
        rows.append({'t':t,**{n:list(mats[n].translation) for n in ['pelvis','spine_03','Head','foot_l','foot_r','ball_l','ball_r']},
                     'pelvis_yaw':angle,'extra_chest_yaw':twist,'heel_roll_r':footroll['r']})
        values.append({'t':t,**{s:list((rig.pose.bones['hand_'+s].matrix@relative[s])@Vector((0,0,.45))) for s in ['r','l']}})
    for fc in fcurves(action):
        for point in fc.keyframe_points:point.interpolation='LINEAR'
    track=rig.animation_data.nla_tracks.new();track.name=name;track.strips.new(name,0,action);track.mute=True
    tips[name]=values;metrics[name]=rows
print('FULL_BODY_AUTHORED',flush=True)

rig.animation_data.action=None
for pb in rig.pose.bones:pb.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
cape=bpy.data.objects['Senu_Left_Shoulder_Cape'];old=cape.data
uv={l.vertex_index:old.uv_layers.active.data[l.index].uv.copy() for l in old.loops}
ids=sorted(uv,key=lambda i:(-round(uv[i].y,5),round(uv[i].x,5)));remap={i:j for j,i in enumerate(ids)}
positions=[]
for i in ids:
    p=old.vertices[i].co.copy();p.y+=.08+.07*(1-uv[i].y);positions.append(p)
faces=[[remap[i] for i in p.vertices] for p in old.polygons]
mesh=bpy.data.meshes.new('Senu_Dense_Collision_Cloth');mesh.from_pydata(positions,[],faces);mesh.update()
for material in old.materials:mesh.materials.append(material)
slot=next(i for i,m in enumerate(mesh.materials) if m.name=='Senu2D_painted_teal_cape')
for face in mesh.polygons:face.material_index=slot;face.use_smooth=True
layer=mesh.uv_layers.new(name='UVMap');indices=mesh.uv_layers.new(name='VAT_index')
for loop in mesh.loops:
    layer.data[loop.index].uv=uv[ids[loop.vertex_index]]
    indices.data[loop.index].uv=((loop.vertex_index+.5)/len(ids),.5)
mesh.uv_layers.active_index=0;layer.active_render=True
cape.data=mesh
for modifier in list(cape.modifiers):cape.modifiers.remove(modifier)
cape.vertex_groups.clear();cape.parent=rig;cape.matrix_parent_inverse=Matrix.Identity(4);cape.matrix_basis=Matrix.Identity(4)
trails={}
for direction in range(8):
    yaw=math.pi*.5-direction*math.pi*.25;trails[str(direction)]={}
    for side in ['r','l']:
        entries=[]
        for row in tips['daggers_light']:
            point=rig.matrix_world@Vector(row[side]);x,z,y=point.x,-point.y,point.z
            sx=math.cos(yaw)*x+math.sin(yaw)*z;sz=-math.sin(yaw)*x+math.cos(yaw)*z
            entries.append([row['t'],sx*128/5.2,(-y+sz)*math.sqrt(.5)*128/5.2])
        trails[str(direction)][side]=entries
spec.update({'revision':'v5 full-body dagger mechanics and dense vertex cloth collision','dagger_trails':trails})
(OUT/'motion_spec.json').write_text(json.dumps(spec,indent=2),encoding='utf-8')
(QA/'full_body_samples.json').write_text(json.dumps(metrics,indent=2),encoding='utf-8')
(QA/'dagger_tip_samples.json').write_text(json.dumps(tips,indent=2),encoding='utf-8')
rig.animation_data.action=bpy.data.actions['idle'];frame_at(0)
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v5/senu.blend'))
bpy.ops.export_scene.gltf(filepath=str(OUT/'senu.glb'),export_format='GLB',export_animations=True,export_animation_mode='ACTIONS',export_frame_range=False,export_force_sampling=True,export_skins=True,export_yup=True)
print('SENU_V5_BODY_READY; run refine_cache.py before importing/baking',flush=True)
