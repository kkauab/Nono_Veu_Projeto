"""Whole-body walk/run on the approved-for-review v2 costume.
Loads v2 read-only. Replaces locomotion actions in a new v3 source, preserves
idle/attacks and all geometry, and adds weighted lower-cape follow-through.
"""
import bpy,math,json
from pathlib import Path
from mathutils import Matrix,Vector,Euler
ROOT=Path(__file__).resolve().parents[3]
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/senu_hibrido_v2/senu_hibrido_v2.blend'))
bpy.context.preferences.filepaths.save_version=0
rig=bpy.data.objects['Senu_hibrido_rig'];scene=bpy.context.scene;scene.render.fps=100
rig.animation_data.action=None
for track in rig.animation_data.nla_tracks:track.mute=True
rest={b.name:(b.head_local.copy(),b.tail_local.copy()) for b in rig.data.bones}
L1=(rest['thigh.L'][1]-rest['thigh.L'][0]).length
L2=(rest['shin.L'][1]-rest['shin.L'][0]).length
A1=(rest['upper_arm.L'][1]-rest['upper_arm.L'][0]).length
A2=(rest['forearm.L'][1]-rest['forearm.L'][0]).length

# Two soft hem bones share the existing cape's vertex weights. Neutral shape
# stays identical; the seam at the shoulders remains attached to the chest.
bpy.context.view_layer.objects.active=rig
bpy.ops.object.mode_set(mode='EDIT')
for side,label in [(-1,'L'),(1,'R')]:
    bone=rig.data.edit_bones.new('cape_tip.'+label)
    bone.head=(side*.25,.48,.90);bone.tail=(side*.40,.67,.28)
    bone.parent=rig.data.edit_bones['cape']
bpy.ops.object.mode_set(mode='OBJECT')
for obj in bpy.data.objects:
    if obj.type!='MESH' or not obj.vertex_groups.get('cape'):continue
    upper=obj.vertex_groups['cape']
    left=obj.vertex_groups.new(name='cape_tip.L');right=obj.vertex_groups.new(name='cape_tip.R')
    for vertex in obj.data.vertices:
        try:weight=upper.weight(vertex.index)
        except RuntimeError:continue
        amount=max(0,min(.94,(1.32-vertex.co.z)/1.05))
        split=max(0,min(1,.5+vertex.co.x/.85))
        upper.add([vertex.index],weight*(1-amount),'REPLACE')
        left.add([vertex.index],weight*amount*(1-split),'REPLACE')
        right.add([vertex.index],weight*amount*split,'REPLACE')

# Existing attacks/idle explicitly reset the new bones. Their old tracks are
# left intact, including the final corrected wrist orientation.
for action in list(bpy.data.actions):
    rig.animation_data.action=action
    for frame in [int(action.frame_range[0]),int(action.frame_range[1])]:
        scene.frame_set(frame)
        for name in ['cape_tip.L','cape_tip.R']:
            pb=rig.pose.bones[name];pb.rotation_mode='QUATERNION'
            pb.location=Vector();pb.rotation_quaternion=(1,0,0,0);pb.scale=Vector((1,1,1))
            for prop in ['location','rotation_quaternion','scale']:pb.keyframe_insert(prop,frame=frame,group=name)
rig.animation_data.action=None

STRIDES={'walk':35.2,'run':52.8}
SUPPORT={'walk':.62,'run':.42}
def smooth(t):t=max(0,min(1,t));return t*t*(3-2*t)
def transport(name,a,b):
    h,t=rest[name]
    q=(t-h).normalized().rotation_difference((Vector(b)-Vector(a)).normalized()) @ rig.data.bones[name].matrix_local.to_quaternion()
    return Matrix.LocRotScale(Vector(a),q,Vector((1,1,1)))
def rotation_at(name,origin,rotation):
    return Matrix.LocRotScale(Vector(origin),rotation.to_quaternion() @ rig.data.bones[name].matrix_local.to_quaternion(),Vector((1,1,1)))
def ik(a,b,l1,l2,preferred):
    delta=b-a;d=min(l1+l2-.0001,delta.length);axis=delta.normalized()
    bend=(preferred-axis*preferred.dot(axis)).normalized()
    x=(l1*l1-l2*l2+d*d)/(2*d)
    return a+axis*x+bend*math.sqrt(max(0,l1*l1-x*x))
def params(kind,t):
    run=kind=='run';theta=t*math.tau
    return {'x':-(.035 if run else .018)*math.sin(theta+.3),
            'z':(-.145-.026*math.cos(2*theta-1.0)) if run else (-.115+.012*math.cos(2*theta-1.0)),
            'hip_yaw':(.17 if run else .115)*math.cos(theta),
            'hip_roll':-(.065 if run else .038)*math.sin(theta+.3),
            'chest_yaw':-(.22 if run else .14)*math.cos(theta-.08),
            'chest_roll':(.038 if run else .021)*math.sin(theta+.1),
            'lean':(.18 if run else .065)+(.025 if run else .012)*math.sin(2*theta-.6),
            'left_amp':.31 if run else .21,'right_amp':.22 if run else .15,
            'lift':.19 if run else .065,'arm_phase':theta,
            'arm_bounce':.025 if run else .012,'outset':.025,'nod_amp':.018 if run else .010,
            'cape_yaw':-(.19 if run else .115)*math.cos(theta-.70),
            'cape_flare':(.065 if run else .02)+(.045 if run else .02)*math.sin(2*theta-.9),
            'cape_side':(.055 if run else .025)*math.sin(theta-.6),
            'tip_amp':1.0 if run else .50,'tip_phase':theta}
def feet_at(kind,t):
    result={};fraction=SUPPORT[kind];stride=STRIDES[kind]/(128/5.2)
    for j,label in enumerate(['L','R']):
        phase=(t+j*.5)%1;foot=Vector(((-1 if j==0 else 1)*.145,0,.055))
        extent=stride*fraction*.5
        if phase<fraction:foot.y=-extent+stride*phase
        else:
            u=(phase-fraction)/(1-fraction)
            foot.y=extent-extent*2*smooth(u)
            foot.z+=(.29 if kind=='run' else .16)*math.sin(math.pi*u)**1.25
        result[label]=foot
    return result
def apply_pose(p,feet):
    hip_r=Matrix.Rotation(p['hip_yaw'],4,'Z') @ Matrix.Rotation(p['hip_roll'],4,'Y')
    root=Vector((p['x'],0,p['z']))
    # Do not extend the legs to reach a drifting foot. Lower the pelvis when
    # needed; contact targets are authoritative in the ground plane.
    for side,label in [(-1,'L'),(1,'R')]:
        offset=hip_r.to_3x3() @ Vector((side*.145,0,0))
        dx=root.x+offset.x-feet[label].x;dy=offset.y-feet[label].y
        available=math.sqrt(max(.001,(L1+L2-.001)**2-dx*dx-dy*dy))
        root.z=min(root.z,feet[label].z+available-.97-offset.z)
    hip_origin=Vector((0,0,.97))+root
    mats={'pelvis':rotation_at('pelvis',hip_origin,hip_r)}
    spine_origin=hip_origin+hip_r.to_3x3() @ Vector((0,0,.20))
    chest_r=Matrix.Rotation(p['chest_yaw'],4,'Z') @ Matrix.Rotation(p['chest_roll'],4,'Y') @ Matrix.Rotation(p['lean'],4,'X')
    mats['spine']=rotation_at('spine',spine_origin,chest_r)
    chest_deform=mats['spine'] @ rig.data.bones['spine'].matrix_local.inverted()
    neck=chest_deform @ rest['head'][0]
    head_r=Matrix.Rotation(p['chest_yaw']*.12,4,'Z') @ Matrix.Rotation(-p['hip_roll']*.12,4,'Y') @ Matrix.Rotation(p['nod_amp']*math.cos(2*p['arm_phase']),4,'X')
    mats['head']=rotation_at('head',neck,head_r)
    cape_origin=chest_deform @ rest['cape'][0]
    cape_r=Matrix.Rotation(p['cape_yaw'],4,'Z') @ Matrix.Rotation(p['cape_side'],4,'Y') @ Matrix.Rotation(p['cape_flare'],4,'X')
    mats['cape']=rotation_at('cape',cape_origin,cape_r)
    for side,label in [(-1,'L'),(1,'R')]:
        hip=hip_origin+hip_r.to_3x3() @ Vector((side*.145,0,0));foot=feet[label]
        knee=ik(hip,foot,L1,L2,Vector((0,-1,0)))
        mats['thigh.'+label]=transport('thigh.'+label,hip,knee)
        mats['shin.'+label]=transport('shin.'+label,knee,foot)
        mats['foot.'+label]=transport('foot.'+label,foot,foot+Vector((0,-.19,0)))
        shoulder=chest_deform @ rest['upper_arm.'+label][0]
        hand=chest_deform @ rest['hand.'+label][0]
        amplitude=p['left_amp'] if side<0 else p['right_amp']
        hand.y+=-side*amplitude*math.cos(p['arm_phase'])
        hand.z+=p['lift']+p['arm_bounce']*math.sin(2*p['arm_phase']-.3)
        hand.x+=side*p['outset']
        reach=hand-shoulder
        if reach.length>A1+A2-.001:hand=shoulder+reach.normalized()*(A1+A2-.001)
        elbow=ik(shoulder,hand,A1,A2,Vector((side*.8,.45,-.08)))
        mats['upper_arm.'+label]=transport('upper_arm.'+label,shoulder,elbow)
        mats['forearm.'+label]=transport('forearm.'+label,elbow,hand)
        pitch=2.08+amplitude*.60*math.cos(p['arm_phase']) if side>0 else -amplitude*.32*math.cos(p['arm_phase'])
        wrist=Matrix.Rotation(pitch,4,'X') @ Matrix.Rotation(.45+p['chest_yaw']*.25 if side>0 else p['chest_yaw']*.5,4,'Z')
        mats['hand.'+label]=rotation_at('hand.'+label,hand,wrist)
    for name,matrix in mats.items():
        pb=rig.pose.bones[name];pb.rotation_mode='QUATERNION'
        local=pb.bone.matrix_local.inverted()
        if pb.parent:local=local @ pb.parent.bone.matrix_local @ mats[pb.parent.name].inverted()
        pb.matrix_basis=local @ matrix
    for side,label in [(-1,'L'),(1,'R')]:
        pb=rig.pose.bones['cape_tip.'+label];pb.rotation_mode='QUATERNION'
        amount=p['tip_amp'];theta=p['tip_phase']
        pb.location=Vector();pb.scale=Vector((1,1,1))
        pb.rotation_quaternion=Euler((amount*(.04+.075*math.sin(2*theta-1.1+side*.2)),amount*.045*math.sin(theta-.9),side*amount*.065*math.sin(theta-.65)), 'XYZ').to_quaternion()
    bpy.context.view_layer.update()

def rest_params():
    p=params('walk',0)
    for key in p:p[key]=0.
    return p
def stop_pose(kind,phase,t):
    original=feet_at(kind,phase);p=params(kind,phase);target=rest_params()
    fade=smooth(t)
    for key in p:
        if key in ['arm_phase','tip_phase']:continue
        # Keep the body low until the first foot has caught its weight.
        u=smooth((t-.25)/.75) if key=='z' else fade
        p[key]=p[key]*(1-u)+target[key]*u
    # Choose a supporting foot or the first one about to land after flight.
    support=min(original,key=lambda label:original[label].z)
    free='R' if support=='L' else 'L';feet={}
    for label in ['L','R']:
        side=-1 if label=='L' else 1;goal=Vector((side*.145,0,.055))
        if label==free:
            u=smooth(t/.5);feet[label]=original[label].lerp(goal,u)
            feet[label].z+=.075*math.sin(math.pi*u)
        else:
            u=smooth((t-.5)/.5);feet[label]=original[label].lerp(goal,u)
            feet[label].z=.055+max(0,original[label].z-.055)*(1-smooth(t/.15))+.075*math.sin(math.pi*u)
    apply_pose(p,feet)

def new_action(name,frames,producer):
    old=bpy.data.actions.get(name)
    if old:
        for track in list(rig.animation_data.nla_tracks):
            if any(strip.action==old for strip in track.strips):rig.animation_data.nla_tracks.remove(track)
        bpy.data.actions.remove(old)
    action=bpy.data.actions.new(name);rig.animation_data.action=action
    for frame in range(frames+1):
        scene.frame_set(frame);producer(frame/frames)
        for pb in rig.pose.bones:
            for property in ['location','rotation_quaternion','scale']:pb.keyframe_insert(property,frame=frame,group=pb.name)
    track=rig.animation_data.nla_tracks.new();track.name=name;track.strips.new(name,0,action);track.mute=True
    rig.animation_data.action=None
for kind in ['walk','run']:
    new_action(kind,100,lambda t,k=kind:apply_pose(params(k,t),feet_at(k,t)))
    for i in range(16):new_action('stop_%s_%02d'%(kind,i),20,lambda t,k=kind,phase=i/16:stop_pose(k,phase,t))

rig.animation_data.action=bpy.data.actions['idle'];scene.frame_set(0);bpy.context.view_layer.update();rig.animation_data.action=None
dest=ROOT/'blender/personagens/senu_hibrido_v3/senu_hibrido_v3.blend'
bpy.ops.wm.save_as_mainfile(filepath=str(dest))
bpy.ops.export_scene.gltf(filepath=str(ROOT/'assets/models/senu_hibrido_v3/senu.glb'),export_format='GLB',export_animations=True,
                         export_animation_mode='ACTIONS',export_frame_range=False,export_force_sampling=True,export_skins=True,export_yup=True)
(ROOT/'qa/senu_hibrido_v3/motion_spec.json').write_text(json.dumps({'stride_px':STRIDES,'support_fraction':SUPPORT,'stop_duration':.20,'bones':len(rig.data.bones),'new_actions':['walk','run']+['stop_%s_%02d'%(k,i) for k in STRIDES for i in range(16)],'geometry_source':'v2 blend, only cape weights rebalanced, rest shape preserved','attack_actions':'preserved from v2'},indent=2),encoding='utf-8')
print('WHOLE_BODY_MOTION_OK walk/run; pelvis/chest/head/arms/weapon/cape; attacks preserved')
