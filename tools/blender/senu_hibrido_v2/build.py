"""Versioned Senu rig. Rebuilt against the current 2D costume, in new sources.
Rigid weighted low-poly parts, two-bone leg IK baked offline, hand-bound khopesh.
The runtime only seeks these authored poses; it does not generate combat events.
"""
import bpy, sys, math, json, importlib.util
sys.dont_write_bytecode = True
from pathlib import Path
from mathutils import Vector, Matrix
ROOT = Path(__file__).resolve().parents[3]
spec = importlib.util.spec_from_file_location('senu_v2', ROOT/'tools/blender/senu_character_v2.py')
old = importlib.util.module_from_spec(spec); spec.loader.exec_module(old)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
sys.path.insert(0,str(Path(__file__).resolve().parent))
from design import build_character, finish_materials, combine_costume, finish_blade
assign, rest = build_character(old,ROOT)
arm=bpy.data.armatures.new('Senu_hibrido_rig');rig=bpy.data.objects.new('Senu_hibrido_rig',arm)
bpy.context.collection.objects.link(rig);bpy.context.view_layer.objects.active=rig;rig.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
for name,(a,b,parent) in rest.items():
    bone=arm.edit_bones.new(name);bone.head=a;bone.tail=b
    if parent:bone.parent=arm.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')
for o in list(bpy.data.objects):
    if o.type!='MESH':continue
    bpy.context.view_layer.objects.active=o
    bpy.ops.object.select_all(action='DESELECT');o.select_set(True)
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    if assign[o.name]=='head':
        # The sprite has a compact head and a thin band, rather than the tall
        # blockout crown. Scale actual geometry, retaining its neck attachment.
        anchor=Vector((0,0,1.77))
        for vertex in o.data.vertices:vertex.co=anchor+(vertex.co-anchor)*.85
    group=o.vertex_groups.new(name=assign[o.name]);group.add(list(range(len(o.data.vertices))),1.0,'REPLACE')
    mod=o.modifiers.new('Senu_articulated','ARMATURE');mod.object=rig;o.parent=rig
    # Strong flat color groups, no smooth specular aliasing at game size.
    for m in o.data.materials:
        m.surface_render_method='DITHERED'
        m.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value=0

finish_materials(ROOT)
finish_blade()

def matrix(a,b,name):
    # Transport the bind orientation instead of inventing a roll from world Z.
    # The old look-at frame could turn a vertical head/chest by half a turn.
    rest_head,rest_tail,_=rest[name]
    before=(Vector(rest_tail)-Vector(rest_head)).normalized()
    after=(Vector(b)-Vector(a)).normalized()
    rotation=before.rotation_difference(after) @ rig.data.bones[name].matrix_local.to_quaternion()
    return Matrix.LocRotScale(Vector(a),rotation,Vector((1,1,1)))
def mix(a,b,t):return Vector(a).lerp(Vector(b),t)
def smooth(t):return t*t*(3-2*t)
def interp(keys,t):
    for i in range(len(keys)-1):
        if t<=keys[i+1][0]:
            a,v=keys[i];b,w=keys[i+1];return mix(v,w,smooth(max(0,(t-a)/(b-a))))
    return Vector(keys[-1][1])
def ik(hip,ankle,l1=.4866,l2=.4423):
    d=ankle-hip;dist=min(l1+l2-.001,d.length);u=d.normalized()
    forward=Vector((0,-1,0)); bend=(forward-u*forward.dot(u)).normalized()
    x=(l1*l1-l2*l2+dist*dist)/(2*dist);h=math.sqrt(max(0,l1*l1-x*x))
    return hip+u*x+bend*h
def elbow_at(shoulder,hand,side):
    l1=.3300;l2=.3239
    d=hand-shoulder;dist=min(l1+l2-.0001,d.length);u=d.normalized()
    preferred=Vector((side*.8,.45,-.08))
    bend=(preferred-u*preferred.dot(u)).normalized()
    x=(l1*l1-l2*l2+dist*dist)/(2*dist)
    return shoulder+u*x+bend*math.sqrt(max(0,l1*l1-x*x))
def pose(kind,t):
    mats={}; root=Vector((0,0,0)); twist=0.; lean=0.
    if kind=='run': root.z=-.13+.018*math.cos(t*4*math.pi);lean=.10
    elif kind=='idle':root.z=.006*math.sin(t*2*math.pi)
    elif kind=='stop':lean=.10*(1-t)
    if kind.startswith('attack'):
        root.z=-.035
        contact=.12 if kind=='attack_light' else .24
        length=.43 if kind=='attack_light' else .7525
        c=contact/length
        twist=interp([(0,(0,0,0)),(c*.70,(.45,0,-.035)),(c,(-.38,0,-.04)),(c+.18,(-.62,0,-.01)),(1,(0,0,0))],t).x
        lean=.09 if kind=='attack_heavy' else .04
    pelvis=Vector((0,0,.97))+root; spine=Vector((0,-lean,1.70))+root
    mats['pelvis']=matrix(pelvis,pelvis+Vector((0,0,.20)),'pelvis')
    mats['spine']=matrix(pelvis+Vector((0,0,.20)),spine,'spine') @ Matrix.Rotation(twist,4,'Y')
    mats['head']=matrix(spine,spine+Vector((0,0,.52)),'head')
    cape_end=Vector((.04*math.sin(t*2*math.pi),.30+(.09*math.sin(t*2*math.pi) if kind=='run' else 0),.50))+root
    mats['cape']=matrix(Vector((0,.1,1.67))+root,cape_end,'cape')
    for side,label in [(-1,'L'),(1,'R')]:
        hip=Vector((side*.145,0,.97))+root
        foot=Vector((side*.145,0,.055))
        if kind=='run':
            phase=(t+(0 if side<0 else .5))%1
            if phase<.5:foot.y=-.455+1.82*phase
            else:
                s=(phase-.5)*2;foot.y=.455-.91*smooth(s);foot.z+=.27*math.sin(s*math.pi)
        if kind.startswith('attack'):
            foot.y= -.21 if side>0 else .18
        if kind=='stop':foot.y=side*.15*(1-t)
        knee=ik(hip,foot)
        mats['thigh.'+label]=matrix(hip,knee,'thigh.'+label);mats['shin.'+label]=matrix(knee,foot,'shin.'+label)
        mats['foot.'+label]=matrix(foot,foot+Vector((0,-.19,0)),'foot.'+label)
        sh=Matrix.Rotation(twist,3,'Z') @ Vector((side*.29,-lean,1.67))+root
        hand=Vector((side*.43,-.18,1.06))+root
        if kind=='run': hand.y+=side*.18*math.sin(t*math.tau);hand.z+=.10;hand.x+=side*.03
        if kind.startswith('attack'):
            c=(.12/.43 if kind=='attack_light' else .24/.7525)
            if side>0:
                contact=(.14,-.72,1.35) if kind=='attack_heavy' else (.14,-.63,1.34)
                hand=interp([(0,(.43,-.18,1.06)),(c*.68,(.40,.02,1.94)),(c,contact),(c+.20,(-.06,-.40,1.22)),(1,(.43,-.18,1.06))],t)+root
            else:hand=Vector((-.43,-.27,1.32))+root
        reach=hand-sh
        if reach.length>.6538:hand=sh+reach.normalized()*.6538
        elbow=elbow_at(sh,hand,side)
        mats['upper_arm.'+label]=matrix(sh,elbow,'upper_arm.'+label);mats['forearm.'+label]=matrix(elbow,hand,'forearm.'+label)
        # At contact the blade points forward toward the real damage reach.
        # The 2D idle carries the khopesh low and forward, not upright by the head.
        angle=2.08 if side>0 else 0.
        if kind.startswith('attack') and side>0:
            c=(.12/.43 if kind=='attack_light' else .24/.7525)
            angle=interp([(0,(2.08,0,0)),(c*.68,(-.45,0,0)),(c,(1.47,0,0)),(c+.20,(1.85,0,0)),(1,(2.08,0,0))],t).x
        if side>0:
            # Specify the blade pitch in model space, independent of bone roll:
            # bind +Z -> (0,-sin(angle),cos(angle)), forward/down while idle.
            rotation=(Matrix.Rotation(angle,4,'X') @ Matrix.Rotation(.45,4,'Z')).to_quaternion() @ rig.data.bones['hand.R'].matrix_local.to_quaternion()
            mats['hand.R']=Matrix.LocRotScale(hand,rotation,Vector((1,1,1)))
        else:mats['hand.L']=matrix(hand,hand+Vector((0,-.09,0)),'hand.L')
    for name in rest:
        pb=rig.pose.bones[name];pb.rotation_mode='QUATERNION'
        # Compute local poses from desired global bone matrices. No per-bone
        # full-scene evaluation: a detailed costume can have hundreds of parts.
        local=pb.bone.matrix_local.inverted()
        if pb.parent:
            local=local @ pb.parent.bone.matrix_local @ mats[pb.parent.name].inverted()
        pb.matrix_basis=local @ mats[name]
    bpy.context.view_layer.update()

scene=bpy.context.scene;scene.render.fps=100
clips={'idle':100,'run':100,'stop':12,'attack_light':43,'attack_heavy':75}
clips.update({f'stop_{i:02d}':12 for i in range(16)})
for kind,end in clips.items():
    rig.animation_data_create();rig.animation_data.action=bpy.data.actions.new(kind)
    if kind.startswith('stop_'):
        pose('run',int(kind[-2:])/16)
        start={pb.name:pb.matrix_basis.decompose() for pb in rig.pose.bones}
        pose('idle',0)
        finish={pb.name:pb.matrix_basis.decompose() for pb in rig.pose.bones}
    for f in range(end+1):
        scene.frame_set(f)
        if kind.startswith('stop_'):
            t=smooth(f/end)
            for pb in rig.pose.bones:
                a,r,s=start[pb.name];b,q,u=finish[pb.name]
                pb.matrix_basis=Matrix.LocRotScale(a.lerp(b,t),r.slerp(q,t),s.lerp(u,t))
            bpy.context.view_layer.update()
        else:pose(kind,f/end)
        for pb in rig.pose.bones:
            pb.keyframe_insert('location',frame=f,group=pb.name);pb.keyframe_insert('rotation_quaternion',frame=f,group=pb.name);pb.keyframe_insert('scale',frame=f,group=pb.name)
    track=rig.animation_data.nla_tracks.new();track.name=kind
    track.strips.new(kind,0,rig.animation_data.action);track.mute=True
    rig.animation_data.action=None
pose('idle',0);scene.frame_set(0)
combine_costume(rig)
rig.scale.z=.95 # Match the compact height of the actual sprite, feet stay at 0.
folder=ROOT/'blender/personagens/senu_hibrido_v2';folder.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.save_as_mainfile(filepath=str(folder/'senu_hibrido_v2.blend'))
# glTF action export samples all clips on the armature; NLA source strips are kept.
bpy.ops.export_scene.gltf(filepath=str(ROOT/'assets/models/senu_hibrido_v2/senu.glb'),export_format='GLB',
                         export_animations=True,export_animation_mode='ACTIONS',export_frame_range=False,
                         export_force_sampling=True,export_skins=True,export_yup=True)
(ROOT/'qa/senu_hibrido_v2/rig_report.json').write_text(json.dumps({'bones':list(rest),'clips':clips,'fps':100,'stride_model_units':1.82,'source':'redesigned from current 2D movement and combat sprites; articulated costume v2','polygons':sum(len(o.data.polygons) for o in bpy.data.objects if o.type=='MESH')},indent=2),encoding='utf-8')
print('SENU_HIBRIDO_BUILD_OK')
