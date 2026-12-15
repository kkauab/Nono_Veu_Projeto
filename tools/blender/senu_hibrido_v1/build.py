"""Versioned Senu rig. Reuses the original v2 costume, never writes its sources.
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
character = old.build_character()
original = list(bpy.data.objects)
mats = {m.name:m for m in bpy.data.materials}
skin=mats['Senu_warm_brown_skin']; light=mats['Senu_skin_light']
linen=mats['Undyed_worn_linen']; wrap=mats['Sand_head_wrap']
leather=mats['Brown_leather']; bronze=mats['Worn_bronze']; gold=mats['Talisman_and_trim']
dark=mats['Boot_and_eye_shadows']
# glTF color factors are linear. Convert the costume's intended sRGB palette
# before export so Compatibility does not wash the cloth/skin into cream.
def linear(c):return c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4
for material in mats.values():
    rgb=material.diffuse_color[:3]
    material.diffuse_color=(*[linear(c) for c in rgb],1)
    material.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=material.diffuse_color
# Replace the unsplit old limbs. Keep head, facial features, asymmetric costume.
remove_prefix = ('Linen_trouser','Calf_wrap','Boot_tie','Travel_boot','Sole','Linen_sleeve','Forearm','Wrist_wrap','Open_weapon_hand')
for o in original:
    if o.type=='MESH' and o.name.startswith(remove_prefix): bpy.data.objects.remove(o, do_unlink=True)
bpy.context.view_layer.update()
assign={}
for o in list(bpy.data.objects):
    if o.type!='MESH': continue
    world=o.matrix_world.copy(); o.parent=None; o.matrix_world=world
    n=o.name
    bone='spine'
    if n.startswith(('Head','Short_dark','Ear','Eye','Nose','Mouth','Sand_fabric','Eyebrow')):bone='head'
    if n.startswith(('Split_linen','Front_tunic','Leather_belt','Bronze_belt','Belt_clasp','Scribe_pouch','Pouch','Scroll')):bone='pelvis'
    if n.startswith(('Single_bronze','Shoulder_engraving')):bone='upper_arm.L'
    assign[o.name]=bone
for o in list(bpy.data.objects):
    if o.type=='EMPTY':bpy.data.objects.remove(o,do_unlink=True)

rest={
 'pelvis':((0,0,.97),(0,0,1.17),None),
 'spine':((0,0,1.17),(0,0,1.70),'pelvis'),
 'head':((0,0,1.70),(0,0,2.22),'spine'),
 'cape':((0,.1,1.67),(0,.3,.50),'spine'),
}
for side,label in [(-1,'L'),(1,'R')]:
    hip=(side*.145,0,.97);knee=(side*.145,-.08,.49);ankle=(side*.145,0,.055)
    sh=(side*.29,0,1.67);el=(side*.38,-.07,1.36);hand=(side*.43,-.18,1.06)
    rest.update({f'thigh.{label}':(hip,knee,'pelvis'),f'shin.{label}':(knee,ankle,f'thigh.{label}'),
                 f'foot.{label}':(ankle,(side*.145,-.19,.055),f'shin.{label}'),
                 f'upper_arm.{label}':(sh,el,'spine'),f'forearm.{label}':(el,hand,f'upper_arm.{label}'),
                 f'hand.{label}':(hand,(side*.43,-.27,1.06),f'forearm.{label}')})
    before=set(bpy.data.objects)
    old.line('Upper_linen_'+label,hip,knee,.106,linen,None)
    assign[next(o.name for o in set(bpy.data.objects)-before)]=f'thigh.{label}'
    before=set(bpy.data.objects)
    old.line('Lower_wrap_'+label,knee,ankle,.077,wrap,None)
    assign[next(o.name for o in set(bpy.data.objects)-before)]=f'shin.{label}'
    for z in [.18,.28,.38]:
        o=old.cone('Calf_lacing_'+label,(side*.145,0,z),.082,.018,leather,None)
        assign[o.name]=f'shin.{label}'
    for name,loc,scale,mat in [('Boot', (side*.145,-.075,.065),(.10,.165,.065),leather),('Sole',(side*.145,-.075,.022),(.105,.17,.022),dark)]:
        o=old.orb(name+'_'+label,loc,scale,mat,None);assign[o.name]=f'foot.{label}'
    for name,a,b,r,mat,bone in [('Sleeve',sh,el,.105,linen,'upper_arm'),('Forearm',el,hand,.068,skin,'forearm')]:
        before=set(bpy.data.objects);old.line(name+'_'+label,a,b,r,mat,None)
        assign[next(o.name for o in set(bpy.data.objects)-before)]=bone+'.'+label
    o=old.orb('Palm_'+label,hand,(.064,.072,.07),skin,None);assign[o.name]='hand.'+label
    # Four curled fingers around the leather grip, with a separate opposing thumb.
    for j in range(4):
        o=old.orb('Curled_finger_'+label+str(j),(hand[0]+.045,hand[1]-.032+j*.021,hand[2]),(.031,.012,.037),light,None,8)
        assign[o.name]='hand.'+label
    o=old.orb('Thumb_'+label,(hand[0]-.03,hand[1]-.02,hand[2]+.035),(.028,.04,.025),light,None,8);assign[o.name]='hand.'+label

# Khopesh lies in the hand's vertical plane, not a floating overlay.
# Rest hand axis points forward (-Y); blade extends upward (+Z).
hx,hy,hz=rest['hand.R'][0]
before=set(bpy.data.objects)
old.line('Khopesh_leather_grip',(hx,hy,hz-.085),(hx,hy,hz+.105),.028,leather,None)
old.box('Khopesh_guard',(hx,hy,hz+.12),(.14,.045,.035),bronze,None)
outline=[(-.028,.14),(.027,.14),(.045,.35),(.17,.49),(.27,.65),(.29,.82),(.23,.91),(.21,.74),(.12,.61),(-.015,.46)]
verts=[(hx+x,hy+y,hz+z) for y in [-.017,.017] for x,z in outline]; n=len(outline)
faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
old.mesh('Khopesh_curved_bronze',verts,faces,gold,None)
for o in set(bpy.data.objects)-before:assign[o.name]='hand.R'
# Lower cape sways independently; shoulder scarf remains with the chest.
for o in bpy.data.objects:
    if o.name.startswith(('Asymmetric','Cape_')):assign[o.name]='cape'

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
    group=o.vertex_groups.new(name=assign[o.name]);group.add(list(range(len(o.data.vertices))),1.0,'REPLACE')
    mod=o.modifiers.new('Senu_articulated','ARMATURE');mod.object=rig;o.parent=rig
    # Strong flat color groups, no smooth specular aliasing at game size.
    for m in o.data.materials:
        m.surface_render_method='DITHERED'
        m.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value=0

def matrix(a,b):
    return Matrix.LocRotScale(Vector(a),(Vector(b)-Vector(a)).to_track_quat('Y','Z'),Vector((1,1,1)))
def mix(a,b,t):return Vector(a).lerp(Vector(b),t)
def smooth(t):return t*t*(3-2*t)
def interp(keys,t):
    for i in range(len(keys)-1):
        if t<=keys[i+1][0]:
            a,v=keys[i];b,w=keys[i+1];return mix(v,w,smooth(max(0,(t-a)/(b-a))))
    return Vector(keys[-1][1])
def ik(hip,ankle,l1=.50,l2=.52):
    d=ankle-hip;dist=min(l1+l2-.001,d.length);u=d.normalized()
    forward=Vector((0,-1,0)); bend=(forward-u*forward.dot(u)).normalized()
    x=(l1*l1-l2*l2+dist*dist)/(2*dist);h=math.sqrt(max(0,l1*l1-x*x))
    return hip+u*x+bend*h
def pose(kind,t):
    mats={}; root=Vector((0,0,0)); twist=0.; lean=0.
    if kind=='run': root.z=-.025+.025*math.cos(t*4*math.pi);lean=.10
    elif kind=='idle':root.z=.006*math.sin(t*2*math.pi)
    elif kind=='stop':lean=.10*(1-t)
    if kind.startswith('attack'):
        contact=.12 if kind=='attack_light' else .24
        length=.43 if kind=='attack_light' else .7525
        c=contact/length
        twist=interp([(0,(0,0,0)),(c*.70,(-.45,0,-.035)),(c,(.38,0,-.04)),(c+.18,(.62,0,-.01)),(1,(0,0,0))],t).x
        lean=.04
    pelvis=Vector((0,0,.97))+root; spine=Vector((0,-lean,1.70))+root
    mats['pelvis']=matrix(pelvis,pelvis+Vector((0,0,.20)))
    mats['spine']=matrix(pelvis+Vector((0,0,.20)),spine) @ Matrix.Rotation(twist,4,'Y')
    mats['head']=matrix(spine,spine+Vector((0,0,.52)))
    cape_end=Vector((.04*math.sin(t*2*math.pi),.30+(.09*math.sin(t*2*math.pi) if kind=='run' else 0),.50))+root
    mats['cape']=matrix(Vector((0,.1,1.67))+root,cape_end)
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
        mats['thigh.'+label]=matrix(hip,knee);mats['shin.'+label]=matrix(knee,foot)
        mats['foot.'+label]=matrix(foot,foot+Vector((0,-.19,0)))
        sh=Matrix.Rotation(twist,3,'Z') @ Vector((side*.29,-lean,1.67))+root
        hand=Vector((side*.43,-.18,1.06))+root
        if kind=='run': hand.y+=side*.18*math.sin(t*math.tau);hand.z+=.10;hand.x+=side*.03
        if kind.startswith('attack'):
            c=(.12/.43 if kind=='attack_light' else .24/.7525)
            if side>0:
                hand=interp([(0,(.43,-.18,1.06)),(c*.68,(.40,.02,1.94)),(c,(.10,-.87,1.13)),(c+.20,(-.36,-.40,.99)),(1,(.43,-.18,1.06))],t)+root
            else:hand=Vector((-.43,-.27,1.32))+root
        elbow=(sh+hand)*.5+Vector((side*.13,.055,-.075))
        mats['upper_arm.'+label]=matrix(sh,elbow);mats['forearm.'+label]=matrix(elbow,hand)
        # At contact the blade points forward toward the real damage reach.
        angle=0.
        if kind.startswith('attack') and side>0:
            c=(.12/.43 if kind=='attack_light' else .24/.7525)
            angle=interp([(0,(0,0,0)),(c*.68,(-.45,0,0)),(c,(1.47,0,0)),(c+.20,(1.85,0,0)),(1,(0,0,0))],t).x
        mats['hand.'+label]=matrix(hand,hand+Vector((0,-.09,0))) @ Matrix.Rotation(-angle,4,'X')
    for name in rest:
        pb=rig.pose.bones[name];pb.rotation_mode='QUATERNION';pb.matrix=mats[name]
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
folder=ROOT/'blender/personagens/senu_hibrido_v1';folder.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.save_as_mainfile(filepath=str(folder/'senu_hibrido_v1.blend'))
# glTF action export samples all clips on the armature; NLA source strips are kept.
bpy.ops.export_scene.gltf(filepath=str(ROOT/'assets/models/senu_hibrido_v1/senu.glb'),export_format='GLB',
                         export_animations=True,export_animation_mode='ACTIONS',export_frame_range=False,
                         export_force_sampling=True,export_skins=True,export_yup=True)
(ROOT/'qa/senu_hibrido_v1/rig_report.json').write_text(json.dumps({'bones':list(rest),'clips':clips,'fps':100,'stride_model_units':1.82,'source':'v2 costume copied into new rig; rebuilt limbs and grip','polygons':sum(len(o.data.polygons) for o in bpy.data.objects if o.type=='MESH')},indent=2),encoding='utf-8')
print('SENU_HIBRIDO_BUILD_OK')
