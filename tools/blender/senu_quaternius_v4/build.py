"""One-shoulder cape and two distinct dagger cuts, on the preserved v3 base.
Damage/contact rules stay in SenuPlayer. Reuse the verified offline cloth solver.
"""
import bpy,math,json
from pathlib import Path
from mathutils import Matrix,Vector
ROOT=Path(__file__).resolve().parents[3];OUT=ROOT/'assets/models/senu_quaternius_v4';QA=ROOT/'qa/senu_quaternius_v4'
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v3/senu.blend'))
bpy.context.preferences.filepaths.save_version=0
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE');scene=bpy.context.scene;scene.render.fps=100
for track in rig.animation_data.nla_tracks:track.mute=True
spec=json.loads((ROOT/'assets/models/senu_quaternius_v3/motion_spec.json').read_text())
rest={b.name:b.matrix_local.copy() for b in rig.data.bones}
order=sorted(rest,key=lambda n:len(rig.data.bones[n].parent_recursive))
body_names=[n for n in order if not n.startswith('cape_')]
def frame_at(frame):scene.frame_set(math.floor(frame),subframe=frame%1);bpy.context.view_layer.update()
rig.animation_data.action=bpy.data.actions['idle'];frame_at(0)
idle={b.name:b.matrix.copy() for b in rig.pose.bones}
rig.animation_data.action=None
def smooth(t):t=max(0,min(1,t));return t*t*(3-2*t)
def lerp_matrix(a,b,t):
    x,q,s=a.decompose();y,r,u=b.decompose();return Matrix.LocRotScale(x.lerp(y,t),q.slerp(r,t),s.lerp(u,t))
def curve(keys,t):
    if t<=keys[0][0]:return keys[0][1]
    for (a,x),(b,y) in zip(keys,keys[1:]):
        if t<=b:return x+(y-x)*smooth((t-a)/(b-a))
    return keys[-1][1]
def frame_curve(keys,t):
    if t<=keys[0][0]:return keys[0][1].copy()
    for (a,x),(b,y) in zip(keys,keys[1:]):
        if t<=b:return lerp_matrix(x,y,smooth((t-a)/(b-a)))
    return keys[-1][1].copy()
def local_pose(mats):
    result={}
    for n in order:
        parent=rig.data.bones[n].parent
        result[n]=rest[n].inverted() @ (rest[parent.name] @ mats[parent.name].inverted() if parent else Matrix.Identity(4)) @ mats[n]
    return result
def solve_arm(mats,side,desired):
    names=['upperarm_'+side,'lowerarm_'+side,'hand_'+side]
    upper,lower,hand=[mats[n] for n in names];a=upper.translation;b=lower.translation;c=hand.translation
    l1=(rest[names[1]].translation-rest[names[0]].translation).length;l2=(rest[names[2]].translation-rest[names[1]].translation).length
    delta=desired.translation-a;length=min(l1+l2-.001,delta.length);axis=delta.normalized()
    preferred=Vector((-.8 if side=='r' else .8,.55,-.4));bend=(preferred-axis*preferred.dot(axis)).normalized()
    x=(l1*l1-l2*l2+length*length)/(2*length);elbow=a+axis*x+bend*math.sqrt(max(0,l1*l1-x*x));wrist=a+axis*length
    mats[names[0]]=Matrix.LocRotScale(a,(b-a).rotation_difference(elbow-a) @ upper.to_quaternion(),Vector((1,1,1)))
    mats[names[1]]=Matrix.LocRotScale(elbow,(c-b).rotation_difference(wrist-elbow) @ lower.to_quaternion(),Vector((1,1,1)))
    hand_new=desired.copy();hand_new.translation=wrist;mats[names[2]]=hand_new
    for bone in rig.data.bones:
        if bone.name not in names and rig.data.bones[names[2]] in bone.parent_recursive:mats[bone.name]=hand_new @ hand.inverted() @ mats[bone.name]
mount={};relative={};initial={}
for side in ['r','l']:
    hand=rest['hand_'+side].translation
    forward=(rest['middle_01_'+side].translation-hand).normalized()
    axis=(rest['index_01_'+side].translation-rest['pinky_01_'+side].translation).normalized()
    if side=='l':axis=-axis
    normal=axis.cross(forward).normalized();forward=normal.cross(axis).normalized()
    m=Matrix((forward,normal,axis)).transposed().to_4x4();m.translation=hand+forward*.045-axis*.015
    mount[side]=m;relative[side]=rest['hand_'+side].inverted() @ m;initial[side]=idle['hand_'+side] @ relative[side]
center=idle['spine_03'].translation
def blade_frame(offset,axis):
    z=Vector(axis).normalized();x=Vector((1,0,0));x=(x-z*x.dot(z)).normalized();y=z.cross(x).normalized()
    m=Matrix((x,y,z)).transposed().to_4x4();m.translation=center+Vector(offset);return m
light_keys={
 'r':[(0,initial['r']),(.075,blade_frame((.025,-.31,.10),(.15,-.98,-.02))),(.095,blade_frame((.13,-.26,.03),(.70,-.65,-.25))),(.145,blade_frame((-.17,-.16,.03),(-.3,-.85,.25))),(.23,blade_frame((-.20,-.18,.02),(-.2,-.85,.3))),(.29,initial['r'])],
 'l':[(0,initial['l']),(.115,blade_frame((.26,-.10,.10),(.65,-.3,.65))),(.17,blade_frame((-.025,-.31,.10),(-.15,-.98,-.05))),(.19,blade_frame((-.13,-.26,.03),(-.7,-.65,-.25))),(.24,blade_frame((.18,-.18,.03),(.2,-.85,.25))),(.29,initial['l'])]}
heavy_keys={}
for side,sign in [('r',-1),('l',1)]:
    heavy_keys[side]=[(0,initial[side]),(.10,blade_frame((sign*.23,-.13,.22),(sign*.4,-.25,.88))),(.19,blade_frame((sign*.20,-.12,.24),(sign*.45,-.25,.85))),(.24,blade_frame((-sign*.04,-.31,.06),(-sign*.26,-.95,-.15))),(.29,blade_frame((-sign*.12,-.24,-.01),(-sign*.7,-.6,-.35))),(.40,blade_frame((sign*.18,-.18,.03),(sign*.2,-.85,.3))),(.5075,initial[side])]
reflection=Matrix.Diagonal(Vector((-1,1,1,1)))
mirror_idle={}
for name in body_names:
    other=name[:-2]+('_r' if name.endswith('_l') else '_l') if name.endswith(('_r','_l')) else name
    mirror_idle[name]=reflection @ idle[other] @ rest[other].inverted() @ reflection @ rest[name]
tips={};blade_metrics={}
for name,keys in [('daggers_light',light_keys),('daggers_heavy',heavy_keys)]:
    length=spec['clips'][name]
    old=bpy.data.actions[name]
    for track in list(rig.animation_data.nla_tracks):
        if any(strip.action==old for strip in track.strips):rig.animation_data.nla_tracks.remove(track)
    rig.animation_data.action=None;bpy.data.actions.remove(old)
    action=bpy.data.actions.new(name);rig.animation_data.action=action
    times=sorted(set([length*i/round(length*100) for i in range(round(length*100)+1)]+spec['contacts'][name]+[t for series in keys.values() for t,m in series]))
    values=[]
    for time in times:
        frame_at(time*100);mats={n:m.copy() for n,m in idle.items()}
        if name=='daggers_light':angle=curve([(0,0),(.025,.07),(.075,-.15),(.095,-.13),(.13,.04),(.17,.15),(.19,.13),(.25,0),(.29,0)],time)
        else:angle=curve([(0,0),(.12,.18),(.19,.18),(.24,-.22),(.30,-.18),(.5075,0)],time)
        pivot=idle['spine_01'].translation
        lean=.035*math.sin(math.pi*time/length)
        transform=Matrix.Translation(pivot) @ Matrix.Rotation(angle,4,'Z') @ Matrix.Rotation(lean,4,'X') @ Matrix.Translation(-pivot)
        for n in body_names:
            if n=='spine_01' or rig.data.bones['spine_01'] in rig.data.bones[n].parent_recursive:mats[n]=transform @ idle[n]
        for side in ['r','l']:
            weapon=transform @ frame_curve(keys[side],time)
            solve_arm(mats,side,weapon @ relative[side].inverted())
        # Grip the off-hand dagger rather than keeping the idle hand open.
        grip=smooth(time/.045)*(1-smooth((time-(length-.055))/.055))
        for n in body_names:
            if n.endswith('_l') and rig.data.bones['hand_l'] in rig.data.bones[n].parent_recursive:
                desired=mats['hand_l'] @ mirror_idle['hand_l'].inverted() @ mirror_idle[n]
                mats[n]=lerp_matrix(mats[n],desired,grip)
        pose=local_pose(mats)
        for n in body_names:
            pb=rig.pose.bones[n];pb.rotation_mode='QUATERNION';pb.matrix_basis=pose[n]
            for prop in ['location','rotation_quaternion','scale']:pb.keyframe_insert(prop,frame=time*100,group=n)
        bpy.context.view_layer.update()
        values.append({'t':time,**{side:list((rig.pose.bones['hand_'+side].matrix @ relative[side]) @ Vector((0,0,.45))) for side in ['r','l']}})
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for fcurve in bag.fcurves:
                    for point in fcurve.keyframe_points:point.interpolation='LINEAR'
    track=rig.animation_data.nla_tracks.new();track.name=name;track.strips.new(name,0,action);track.mute=True
    tips[name]=values
    blade_metrics[name]=values
rig.animation_data.action=None
for b in rig.pose.bones:b.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()

# Move the cape surface and its bind chains onto the left shoulder only.
cape=bpy.data.objects['Senu_Soft_Cape'];cape.name='Senu_Left_Shoulder_Cape'
uv_by_vertex={loop.vertex_index:Vector(cape.data.uv_layers.active.data[loop.index].uv) for loop in cape.data.loops}
used=set(uv_by_vertex)
for i in used:
    v=cape.data.vertices[i];f=1-uv_by_vertex[i].y
    v.co.x=.40*v.co.x+.22+.10*f;v.co.y=.80*v.co.y
def surface(u,f):
    i=min(used,key=lambda i:(uv_by_vertex[i].x-u)**2+(1-uv_by_vertex[i].y-f)**2)
    return cape.data.vertices[i].co.copy()
rest_nodes=[[surface(u,j/4) for j in range(5)] for u in [0,.5,1]]
bpy.context.view_layer.objects.active=rig;rig.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
for c in range(3):
    for j in range(4):
        bone=rig.data.edit_bones['cape_%d_%d'%(c,j)];bone.head=rest_nodes[c][j];bone.tail=rest_nodes[c][j+1]
        bone.parent=rig.data.edit_bones['clavicle_l' if j==0 else 'cape_%d_%d'%(c,j-1)]
bpy.ops.object.mode_set(mode='OBJECT')
cape.vertex_groups['spine_03'].name='clavicle_l'
rest={b.name:b.matrix_local.copy() for b in rig.data.bones}
actions={n:bpy.data.actions[n] for n in spec['clips']};samples={}
for name,action in actions.items():
    rig.animation_data.action=action;duration=spec['clips'][name];count=round(duration*100);rows=[]
    for i in range(count+1):
        frame=duration*100*i/count;frame_at(frame)
        rows.append({'frame':frame,'chest':rig.pose.bones['clavicle_l'].matrix.copy(),'lower':rig.pose.bones['spine_01'].matrix.translation.copy(),'upper':rig.pose.bones['neck_01'].matrix.translation.copy(),'pelvis':rig.pose.bones['pelvis'].matrix.translation.copy()})
    samples[name]=rows
# The v3 solver is reused with the left clavicle as its attachment frame.
source=(ROOT/'tools/blender/senu_quaternius_v3/refine.py').read_text(encoding='utf-8')
start=source.index('lengths=[[');end=source.index("rig.animation_data.action=None\nfor track in rig.animation_data.nla_tracks:track.mute=True",start)
solver=source[start:end].replace("'spine_03'","'clavicle_l'")
solver=solver.replace("curve.data_path.startswith(('pose.bones[\"cape_l\"]','pose.bones[\"cape_r\"]'))","curve.data_path.startswith('pose.bones[\"cape_')")
solver=solver.replace('Vector((side,lift,-9.81))','Vector((side+.45,lift,-9.81))')
exec(compile(solver,'v3_cloth_solver_for_left_shoulder','exec'),globals())
rig.animation_data.action=actions['idle'];frame_at(0);rig.animation_data.action=None
for track in rig.animation_data.nla_tracks:track.mute=True

# Actual blade-tip paths, projected with the same orthographic camera as B/C.
trails={}
for direction in range(8):
    yaw=math.pi*.5-direction*math.pi*.25;trails[str(direction)]={}
    for side in ['r','l']:
        entries=[]
        for row in tips['daggers_light']:
            p=rig.matrix_world @ Vector(row[side]);x=p.x;z=-p.y;y=p.z
            sx=math.cos(yaw)*x+math.sin(yaw)*z;sz=-math.sin(yaw)*x+math.cos(yaw)*z
            entries.append([row['t'],sx*128/5.2,(-y+sz)*math.sqrt(.5)*128/5.2])
        trails[str(direction)][side]=entries
spec.update({'revision':'v4 left-shoulder cape and authored alternating dagger cuts','cape_attachment':'clavicle_l','cape_mesh':'Senu_Left_Shoulder_Cape','dagger_trails':trails,
             'presentation_keys':{'daggers_light':[.025,.05,.075,.095,.115,.14,.17,.19,.22,.25,.29],'daggers_heavy':[.10,.19,.24,.29,.40,.5075]}})
(OUT/'motion_spec.json').write_text(json.dumps(spec,indent=2),encoding='utf-8')
(QA/'cloth_simulation.json').write_text(json.dumps(measurements,indent=2),encoding='utf-8')
(QA/'dagger_tip_samples.json').write_text(json.dumps(blade_metrics,indent=2),encoding='utf-8')
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v4/senu.blend'))
bpy.ops.export_scene.gltf(filepath=str(OUT/'senu.glb'),export_format='GLB',export_animations=True,export_animation_mode='ACTIONS',export_frame_range=False,export_force_sampling=True,export_skins=True,export_yup=True)
print('SENU_SHOULDER_DAGGERS_READY',len(actions),'clips; damage rules untouched',flush=True)
