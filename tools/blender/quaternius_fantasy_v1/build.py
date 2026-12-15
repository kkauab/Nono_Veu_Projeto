"""Assemble only free Quaternius Standard assets, retarget the author's clips.
Head is derived from the freely licensed full-body model; no paid files used.
The game's existing khopesh is attached to the new hand with rigid skinning.
"""
import bpy,bmesh,json,math,statistics
from pathlib import Path
from mathutils import Matrix,Vector
ROOT=Path(__file__).resolve().parents[3]
SRC=ROOT/'art/third_party/quaternius_fantasy_standard'
OUT=ROOT/'assets/models/quaternius_fantasy_v1'
QA=ROOT/'qa/quaternius_fantasy_v1'

# Read the game's own weapon, do not overwrite its source or Senu's model.
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/senu_hibrido_v2/senu_hibrido_v2.blend'))
bpy.context.preferences.filepaths.save_version=0
bpy.ops.object.select_all(action='DESELECT')
clones=[]
for obj in list(bpy.data.objects):
    if obj.type!='MESH' or not obj.name.startswith('Khopesh'):continue
    copy=obj.copy();copy.data=obj.data.copy();bpy.context.collection.objects.link(copy)
    copy.parent=None;copy.matrix_world=Matrix.Identity(4);copy.modifiers.clear();copy.vertex_groups.clear()
    for vertex in copy.data.vertices:vertex.co=(vertex.co-Vector((.43,-.18,1.06)))*.8
    copy.select_set(True);clones.append(copy)
bpy.ops.export_scene.gltf(filepath=str(SRC/'own_khopesh.glb'),export_format='GLB',use_selection=True,export_animations=False,export_skins=False)
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.scene.render.fps=100
scene=bpy.context.scene
def load(path):
    before=set(bpy.data.objects);before_actions=set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=str(path))
    return list(set(bpy.data.objects)-before),list(set(bpy.data.actions)-before_actions)
objects,_=load(SRC/'ranger/ranger.gltf');rig=next(o for o in objects if o.type=='ARMATURE')
rig.name='Quaternius_Ranger';meshes=[o for o in objects if o.type=='MESH' and not o.name.startswith('Icosphere')]
donors,_=load(SRC/'base/base.gltf');donor=next(o for o in donors if o.type=='ARMATURE')
head_parts=[]
for obj in donors:
    if obj.type!='MESH' or obj.name.startswith('Icosphere'):continue
    # Keep eyes/brows and only head/neck faces from the free full-body mesh.
    groups={g.index:g.name for g in obj.vertex_groups}
    if obj.name.startswith('SuperHero'):
        keep=set()
        for v in obj.data.vertices:
            amount=sum(g.weight for g in v.groups if groups.get(g.group) in ['Head','neck_01'])
            if amount>.55:keep.add(v.index)
        bm=bmesh.new();bm.from_mesh(obj.data);bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.index not in keep],context='VERTS')
        bm.to_mesh(obj.data);bm.free();obj.data.update()
    source_world=obj.matrix_world.copy();target_inverse=rig.matrix_world.inverted()
    for vertex in obj.data.vertices:
        world=source_world @ vertex.co;result=Vector();total=0
        for group in vertex.groups:
            name=groups.get(group.group)
            if name not in donor.data.bones or name not in rig.data.bones:continue
            source_bind=donor.matrix_world @ donor.data.bones[name].matrix_local
            target_bind=rig.matrix_world @ rig.data.bones[name].matrix_local
            result+=(target_bind @ source_bind.inverted() @ world)*group.weight;total+=group.weight
        if total:vertex.co=target_inverse @ (result/total)
    obj.parent=rig;obj.matrix_parent_inverse=Matrix.Identity(4);obj.matrix_basis=Matrix.Identity(4)
    for modifier in obj.modifiers:
        if modifier.type=='ARMATURE':modifier.object=rig
    obj.name='Ranger_Head_'+obj.name;head_parts.append(obj)
meshes+=head_parts

weapons,_=load(SRC/'own_khopesh.glb')
hand=rig.data.bones['hand_r'].head_local
forward=(rig.data.bones['middle_01_r'].head_local-hand).normalized()
axis=(rig.data.bones['index_01_r'].head_local-rig.data.bones['pinky_01_r'].head_local).normalized()
normal=axis.cross(forward).normalized();forward=normal.cross(axis).normalized()
bind=Matrix((forward,normal,axis)).transposed().to_4x4();bind.translation=hand+forward*.045-axis*.015
for obj in weapons:
    if obj.type!='MESH':continue
    for vertex in obj.data.vertices:vertex.co=bind @ vertex.co
    obj.parent=rig;obj.matrix_parent_inverse=Matrix.Identity(4);obj.matrix_basis=Matrix.Identity(4)
    group=obj.vertex_groups.new(name='hand_r');group.add(list(range(len(obj.data.vertices))),1.0,'REPLACE')
    modifier=obj.modifiers.new('Ranger_hand','ARMATURE');modifier.object=rig
    obj.name='Ranger_Weapon_'+obj.name;meshes.append(obj)

animated,original_actions=load(SRC/'animations/UAL1_Standard.glb')
source=next(o for o in animated if o.type=='ARMATURE')
for track in source.animation_data.nla_tracks:track.mute=True
source.animation_data.action=None
source_rest={b.name:b.matrix_local.copy() for b in source.data.bones}
target_rest={b.name:b.matrix_local.copy() for b in rig.data.bones}
order=[b.name for b in rig.data.bones]
# Explicit parent-first order; glTF source node order begins with leaf bones.
order.sort(key=lambda n:len(rig.data.bones[n].parent_recursive))
height_ratio=rig.data.bones['Head'].head_local.z/source.data.bones['Head'].head_local.z
def retarget(frame):
    scene.frame_set(math.floor(frame),subframe=frame-math.floor(frame));bpy.context.view_layer.update();desired={}
    for name in order:
        target=rig.pose.bones[name];s=source.pose.bones.get(name)
        if not s:continue
        pose=s.matrix.copy();rest=source_rest[name]
        rotation=pose.to_quaternion() @ rest.to_quaternion().inverted() @ target_rest[name].to_quaternion()
        if target.parent:
            parent=target.parent.name
            position=desired[parent] @ target_rest[parent].inverted() @ target_rest[name].translation
            src_parent=source.pose.bones[parent].matrix
            src_expected=src_parent @ source_rest[parent].inverted() @ rest.translation
            delta=pose.translation-src_expected
            delta=desired[parent].to_quaternion() @ src_parent.to_quaternion().inverted() @ delta
            position+=delta*height_ratio
        else:position=target_rest[name].translation+(pose.translation-rest.translation)*height_ratio
        desired[name]=Matrix.LocRotScale(position,rotation,Vector((1,1,1)))
        local=target_rest[name].inverted()
        if target.parent:local=local @ target_rest[target.parent.name] @ desired[target.parent.name].inverted()
        target.rotation_mode='QUATERNION';target.matrix_basis=local @ desired[name]
    bpy.context.view_layer.update()
def snapshot():return {b.name:b.matrix_basis.decompose() for b in rig.pose.bones}
def put(values):
    for b in rig.pose.bones:b.rotation_mode='QUATERNION';b.matrix_basis=Matrix.LocRotScale(*values[b.name])
    bpy.context.view_layer.update()
def smooth(t):t=max(0,min(1,t));return t*t*(3-2*t)
clips={};positions={}
for target_name,source_name,end in [('idle','Sword_Idle',100),('walk','Walk_Loop',100),('run','Sprint_Loop',100),('attack_light','Sword_Attack',43),('attack_heavy','Sword_Attack',75)]:
    action=next(a for a in original_actions if a.name==source_name)
    source.animation_data.action=action;first,last=action.frame_range
    values=[];feet=[]
    for i in range(end+1):
        t=i/end
        # Keep game contact times; map the presentation's strongest extension
        # to that event. No damage event is generated by the animation.
        sample=t
        if target_name.startswith('attack'):
            contact=(.12/.43 if target_name=='attack_light' else .24/.75)
            sample=.52*(t/contact) if t<=contact else .52+.48*(t-contact)/(1-contact)
        retarget(first+(last-first)*sample);values.append(snapshot())
        feet.append([list(rig.pose.bones['foot_l'].matrix.translation),list(rig.pose.bones['foot_r'].matrix.translation)])
    clips[target_name]=values;positions[target_name]=feet
source.animation_data.action=None
# Short stop variants keep the corresponding source pose/phase and settle.
for gait in ['walk','run']:
    for index in range(16):
        initial=clips[gait][round(index/16*100)];target=clips['idle'][0];values=[]
        for f in range(21):
            t=smooth(f/20);pose={}
            for name in initial:
                a,q,s=initial[name];b,r,u=target[name]
                pose[name]=(a.lerp(b,t),q.slerp(r,t),s.lerp(u,t))
            values.append(pose)
        clips['stop_%s_%02d'%(gait,index)]=values
clips['stop']=clips['stop_walk_00']

rig.animation_data_create()
for track in list(rig.animation_data.nla_tracks):rig.animation_data.nla_tracks.remove(track)
for name,values in clips.items():
    action=bpy.data.actions.new(name);rig.animation_data.action=action
    for frame,pose in enumerate(values):
        scene.frame_set(frame);put(pose)
        for b in rig.pose.bones:
            for prop in ['location','rotation_quaternion','scale']:b.keyframe_insert(prop,frame=frame,group=b.name)
    track=rig.animation_data.nla_tracks.new();track.name=name;track.strips.new(name,0,action);track.mute=True
rig.animation_data.action=None;scene.frame_set(0);put(clips['idle'][0])

# Keep the selected character only; archive files remain untouched on disk.
keep=set(meshes+[rig])
rig_world=rig.matrix_world.copy();rig.parent=None;rig.matrix_world=rig_world
for obj in list(bpy.data.objects):
    if obj not in keep:bpy.data.objects.remove(obj,do_unlink=True)
for action in original_actions:
    if action.name in bpy.data.actions:bpy.data.actions.remove(action)
# A preview needs no 4K maps for a forty-pixel actor. Pack derived copies.
for image in bpy.data.images:
    if image.size[0]==0:continue
    w,h=image.size
    if max(w,h)>1024:image.scale(round(w*1024/max(w,h)),round(h*1024/max(w,h)))
    image.pack()
points=[obj.matrix_world @ v.co for obj in meshes if not obj.name.startswith('Ranger_Weapon') for v in obj.data.vertices]
low=min(v.z for v in points);high=max(v.z for v in points)
scale=2.1/(high-low);rig.scale*=scale;rig.location.z-=low*scale
stride={}
for name in ['walk','run']:
    samples=positions[name];speeds=[]
    for leg in range(2):
        min_z=min(row[leg][2] for row in samples)
        max_z=max(row[leg][2] for row in samples)
        for i in range(1,len(samples)-1):
            if samples[i][leg][2]<=min_z+(max_z-min_z)*.15:
                velocity=(samples[i+1][leg][1]-samples[i-1][leg][1])*50
                if velocity>0:speeds.append(velocity)
    stride[name]=round((statistics.median(speeds) if speeds else (1.4 if name=='walk' else 2.5))*scale*(128/5.2),4)
spec={'author':'Quaternius','asset':'Male Ranger','edition':'Standard CC0','sources':['Modular Character Outfits - Fantasy','Universal Base Characters','Universal Animation Library'],
      'head':'derived from free Superhero Male head/neck; same named humanoid joints','stride_px':stride,'scale':scale,'bones':len(rig.data.bones),'clips':list(clips),'weapon':'project khopesh attached to hand_r; not part of Quaternius license'}
spec['stride_measurement']='Median backward foot velocity during the lowest 15 percent of its vertical excursion, scaled to native pixels. Approximate, without runtime foot IK.'
(OUT/'motion_spec.json').write_text(json.dumps(spec,indent=2),encoding='utf-8')
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'blender/personagens/quaternius_fantasy_v1/ranger.blend'))
bpy.ops.export_scene.gltf(filepath=str(OUT/'ranger.glb'),export_format='GLB',export_animations=True,export_animation_mode='ACTIONS',export_frame_range=False,export_force_sampling=True,export_skins=True,export_yup=True)
print('QUATERNIUS_RANGER_READY',json.dumps(spec))
