"""Senu costume on the approved Quaternius rig; original locomotion retained.
New actions use the player's real clocks. All source files are read-only.
"""
import bpy,bmesh,math,json,sys
from pathlib import Path
from mathutils import Matrix,Vector
ROOT=Path(__file__).resolve().parents[3]
OUT=ROOT/'assets/models/senu_quaternius_v2';QA=ROOT/'qa/senu_quaternius_v2'
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/quaternius_fantasy_v1/ranger.blend'))
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene;scene.render.fps=100
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE')
rig.name='Senu_Quaternius_Rig'
for track in rig.animation_data.nla_tracks:track.mute=True
def set_frame(frame):scene.frame_set(math.floor(frame),subframe=frame%1);bpy.context.view_layer.update()
def snapshot():return {b.name:b.matrix_basis.copy() for b in rig.pose.bones}
def put(pose):
    for name,mat in pose.items():rig.pose.bones[name].rotation_mode='QUATERNION';rig.pose.bones[name].matrix_basis=mat
    bpy.context.view_layer.update()
approved={}
for name in ['idle','walk','run']:
    rig.animation_data.action=bpy.data.actions[name];a,b=rig.animation_data.action.frame_range
    approved[name]=[]
    for i in range(101):set_frame(a+(b-a)*i/100);approved[name].append(snapshot())
rig.animation_data.action=None
for b in rig.pose.bones:b.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
rest={b.name:b.matrix_local.copy() for b in rig.data.bones}

# Ranger body and proportions remain; replace hood with Senu's hair/band and
# add the actual project costume's scarf/cape. Recolour only green cloth texels.
for o in list(bpy.data.objects):
    if o.type=='MESH' and ('Head_Hood' in o.name or o.name.startswith('Ranger_Weapon_')):bpy.data.objects.remove(o,do_unlink=True)
for image in list(bpy.data.images):
    if 'Ranger_BaseColor' not in image.name:continue
    import numpy as np
    data=np.array(image.pixels[:],dtype=np.float32).reshape((-1,4))
    mask=(data[:,1]>data[:,0]*1.10)&(data[:,1]>data[:,2]*1.06)
    luminance=data[mask,:3]@np.array([.2126,.7152,.0722])
    data[mask,:3]=np.clip((luminance[:,None]*1.7+.12)*np.array([1,.91,.73]),0,1)
    image.pixels.foreach_set(data.ravel());image.update();image.pack()
def material(name,rgb,metal=0):
    m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*rgb,1);p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=.85
    return m
bronze=material('Senu_bronze_pauldron',(.36,.21,.075),.15)
for o in bpy.data.objects:
    if o.type=='MESH' and 'Acc_Pauldron' in o.name:o.data.materials.clear();o.data.materials.append(bronze)
with bpy.data.libraries.load(str(ROOT/'blender/personagens/senu_hibrido_v2/senu_hibrido_v2.blend'),link=False) as (data,loaded):
    loaded.objects=['Senu2D_Costume_Skinned']
cloth=loaded.objects[0];bpy.context.collection.objects.link(cloth)
cloth.name='Senu_Hair_Band_Scarf_Cape'
for obj in bpy.data.objects:
    if obj.type=='MESH' and 'Male_Ranger_Legs' in obj.name:
        obj.data.materials.clear();obj.data.materials.append(bpy.data.materials['Senu2D_linen_light'])
groups={g.index:g.name for g in cloth.vertex_groups}
keep_materials=[m.name for m in cloth.data.materials]
bm=bmesh.new();bm.from_mesh(cloth.data);bm.faces.ensure_lookup_table()
remove=[]
for face in bm.faces:
    name=keep_materials[face.material_index]
    if not any(token in name for token in ['teal','hair','band']):remove.append(face)
bmesh.ops.delete(bm,geom=remove,context='FACES');bm.to_mesh(cloth.data);bm.free()
for v in cloth.data.vertices:v.co=v.co*.82+Vector((0,.005,.1537))
cloth.parent=rig;cloth.matrix_parent_inverse=Matrix.Identity(4);cloth.matrix_basis=Matrix.Identity(4)
cloth.modifiers.clear()
mapping={'pelvis':'pelvis','spine':'spine_03','head':'Head','cape':'spine_03'}
weights=[]
for v in cloth.data.vertices:weights.append({mapping.get(groups[g.group],'spine_03'):g.weight for g in v.groups})
cloth.vertex_groups.clear()
for name in set(n for row in weights for n in row):cloth.vertex_groups.new(name=name)
for i,row in enumerate(weights):
    for name,w in row.items():cloth.vertex_groups[name].add([i],w,'REPLACE')
mod=cloth.modifiers.new('Senu_Skin','ARMATURE');mod.object=rig
# A cape has its own delayed lower edge, independent from the approved body.
bpy.context.view_layer.objects.active=rig;rig.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
for side in ['l','r']:
    b=rig.data.edit_bones.new('cape_'+side);b.head=((.12 if side=='l' else -.12),.16,1.50);b.tail=(b.head.x,.45,.55);b.parent=rig.data.edit_bones['spine_03']
bpy.ops.object.mode_set(mode='OBJECT')
for side in ['l','r']:cloth.vertex_groups.new(name='cape_'+side)
cape_material=next(i for i,m in enumerate(cloth.data.materials) if 'painted_teal_cape' in m.name)
cape_vertices={v for p in cloth.data.polygons if p.material_index==cape_material for v in p.vertices}
for i in cape_vertices:
    v=cloth.data.vertices[i];amount=max(0,min(.85,(1.52-v.co.z)/1.15))
    for g in cloth.vertex_groups:g.remove([i])
    cloth.vertex_groups['spine_03'].add([i],1-amount,'REPLACE')
    cloth.vertex_groups['cape_l' if v.co.x>0 else 'cape_r'].add([i],amount,'REPLACE')
rest={b.name:b.matrix_local.copy() for b in rig.data.bones}
for values in approved.values():
    for pose in values:
        for side in ['l','r']:pose['cape_'+side]=Matrix.Identity(4)

# Hand-space equipment, all geometry bound to the correct wrist.
hands={}
for side in ['r','l']:
    hand=rest['hand_'+side].translation
    forward=(rest['middle_01_'+side].translation-hand).normalized()
    axis=(rest['index_01_'+side].translation-rest['pinky_01_'+side].translation).normalized()
    if side=='l':axis=-axis
    normal=axis.cross(forward).normalized();forward=normal.cross(axis).normalized()
    bind=Matrix((forward,normal,axis)).transposed().to_4x4();bind.translation=hand+forward*.045-axis*.015
    hands[side]=bind
def bind_mesh(obj,name,side):
    obj.name=name
    obj.parent=None;obj.matrix_world=Matrix.Identity(4);obj.modifiers.clear();obj.vertex_groups.clear()
    for v in obj.data.vertices:v.co=hands[side] @ v.co
    obj.parent=rig;obj.matrix_parent_inverse=Matrix.Identity(4)
    g=obj.vertex_groups.new(name='hand_'+side);g.add(list(range(len(obj.data.vertices))),1,'REPLACE')
    m=obj.modifiers.new('Hand_attachment','ARMATURE');m.object=rig
def mesh(name,vertices,faces,mat,side,prefix):
    data=bpy.data.meshes.new(name);data.from_pydata(vertices,[],faces);data.materials.append(mat);data.update()
    o=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(o);bind_mesh(o,prefix+name,side);return o
def cylinder(name,a,b,radius,mat,side,prefix,vertices=12):
    a,b=Vector(a),Vector(b);d=b-a
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices,radius=radius,depth=d.length,location=(a+b)*.5)
    o=bpy.context.object;o.rotation_euler=d.to_track_quat('Z','Y').to_euler();bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    o.data.materials.append(mat);bind_mesh(o,prefix+name,side);return o
before=set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=str(ROOT/'art/third_party/quaternius_fantasy_standard/own_khopesh.glb'))
for o in set(bpy.data.objects)-before:
    if o.type=='MESH':bind_mesh(o,'Weapon_Khopesh_'+o.name,'r')
leather=material('Weapon_leather',(.075,.038,.019));steel=material('Dagger_aged_silver',(.43,.46,.52),.3);edge=material('Dagger_edge',(.72,.73,.70),.3)
for side in ['l','r']:
    prefix='Weapon_Daggers_'+side+'_'
    cylinder('grip',(0,0,-.09),(0,0,.06),.022,leather,side,prefix)
    cylinder('guard',(-.065,0,.065),(.065,0,.065),.015,bronze,side,prefix)
    verts=[(-.045,-.012,.09),(.045,-.012,.09),(0,-.012,.45),(-.045,.012,.09),(.045,.012,.09),(0,.012,.45)]
    mesh('blade',verts,[(0,2,1),(3,4,5),(0,1,4,3),(1,2,5,4),(2,0,3,5)],steel,side,prefix)
    cylinder('blade_ridge',(0,-.015,.10),(0,-.015,.43),.008,edge,side,prefix,6)
prefix='Weapon_Spear_'
cylinder('wood_shaft',(0,0,-.9),(0,0,1.37),.026,leather,'r',prefix)
for i,z in enumerate([-.82,-.48,-.1,.23,.62,1.03,1.30]):cylinder('ring_%02d'%i,(0,0,z-.018),(0,0,z+.018),.035,bronze,'r',prefix)
profile=[(-.03,1.31),(-.16,1.35),(-.23,1.49),(-.2,1.67),(-.07,1.80),(.07,1.83),(.20,1.76),(.30,1.61),(.30,1.48),(.20,1.61),(.10,1.69),(0,1.69),(-.10,1.62),(-.13,1.49),(-.07,1.42),(0,1.42)]
verts=[(x,y,z) for y in [-.025,.025] for x,z in profile];n=len(profile)
mesh('key_halberd_head',verts,[tuple(range(n-1,-1,-1)),tuple(range(n,n*2))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],bronze,'r',prefix)
for i,z in enumerate([1.37,1.47,1.57]):cylinder('key_tooth_%d'%i,(-.04,0,z),(.17,0,z),.027,bronze,'r',prefix)
for i,z in enumerate([.45,.98]):
    cylinder('bell_cord_%d'%i,(.02,0,z),(.13,0,z-.12),.008,bronze,'r',prefix,8)
    cylinder('bell_%d'%i,(.13,0,z-.12),(.13,0,z-.20),.046,bronze,'r',prefix,10)

# Retarget additional official clips to exactly the approved Ranger bind pose.
before=set(bpy.data.objects);before_actions=set(bpy.data.actions)
bpy.ops.import_scene.gltf(filepath=str(ROOT/'art/third_party/quaternius_fantasy_standard/animations/UAL1_Standard.glb'))
donors=set(bpy.data.objects)-before;source=next(o for o in donors if o.type=='ARMATURE')
original=list(set(bpy.data.actions)-before_actions)
for track in source.animation_data.nla_tracks:track.mute=True
source_rest={b.name:b.matrix_local.copy() for b in source.data.bones}
order=sorted(rest,key=lambda n:len(rig.data.bones[n].parent_recursive))
height_ratio=rest['Head'].translation.z/source_rest['Head'].translation.z
def retarget(frame):
    set_frame(frame);desired={}
    for name in order:
        b=rig.pose.bones[name];s=source.pose.bones.get(name)
        if not s:b.matrix_basis=Matrix.Identity(4);continue
        pose=s.matrix.copy();sr=source_rest[name]
        q=pose.to_quaternion() @ sr.to_quaternion().inverted() @ rest[name].to_quaternion()
        if b.parent:
            parent=b.parent.name;position=desired[parent] @ rest[parent].inverted() @ rest[name].translation
            sp=source.pose.bones[parent].matrix;delta=pose.translation-(sp @ source_rest[parent].inverted() @ sr.translation)
            position+=(desired[parent].to_quaternion() @ sp.to_quaternion().inverted() @ delta)*height_ratio
        else:position=rest[name].translation+(pose.translation-sr.translation)*height_ratio
        desired[name]=Matrix.LocRotScale(position,q,Vector((1,1,1)))
        local=rest[name].inverted()
        if b.parent:local=local @ rest[b.parent.name] @ desired[b.parent.name].inverted()
        b.matrix_basis=local @ desired[name]
    bpy.context.view_layer.update()
    return snapshot()
def source_pose(name,t):
    action=next(a for a in original if a.name==name);source.animation_data.action=action
    first,last=action.frame_range;return retarget(first+(last-first)*max(0,min(1,t)))
def mix_pose(a,b,t):
    result={}
    for name in rest:
        x,q,s=a[name].decompose();y,r,u=b[name].decompose();result[name]=Matrix.LocRotScale(x.lerp(y,t),q.slerp(r,t),s.lerp(u,t))
    return result
def contact_map(t,contact,length):
    c=contact/length;return .52*t/c if t<=c else .52+.48*(t-c)/(1-c)
def global_matrices(pose):
    mats={}
    for name in order:
        parent=rig.data.bones[name].parent
        mats[name]=(mats[parent.name] @ rest[parent.name].inverted() if parent else Matrix.Identity(4)) @ rest[name] @ pose[name]
    return mats
def local_matrices(mats):
    pose={}
    for name in order:
        parent=rig.data.bones[name].parent
        pose[name]=rest[name].inverted() @ (rest[parent.name] @ mats[parent.name].inverted() if parent else Matrix.Identity(4)) @ mats[name]
    return pose
def mirror(pose):
    src=global_matrices(pose);out={};reflection=Matrix.Diagonal(Vector((-1,1,1,1)))
    for name in order:
        other=name[:-2]+('_r' if name.endswith('_l') else '_l') if name.endswith(('_r','_l')) and not name.startswith('cape_') else name
        if other not in src:other=name
        out[name]=reflection @ src[other] @ rest[other].inverted() @ reflection @ rest[name]
    return local_matrices(out)
def solve_arm(mats,side,desired):
    names=['upperarm_'+side,'lowerarm_'+side,'hand_'+side]
    upper,lower,hand=[mats[n] for n in names];a=upper.translation;b=lower.translation;c=hand.translation
    l1=(rest[names[1]].translation-rest[names[0]].translation).length;l2=(rest[names[2]].translation-rest[names[1]].translation).length
    delta=desired.translation-a;length=min(l1+l2-.001,delta.length);axis=delta.normalized()
    preferred=Vector(((-.8 if side=='r' else .8),.55,-.4));bend=(preferred-axis*preferred.dot(axis)).normalized()
    x=(l1*l1-l2*l2+length*length)/(2*length);elbow=a+axis*x+bend*math.sqrt(max(0,l1*l1-x*x));wrist=a+axis*length
    upper_new=Matrix.LocRotScale(a,(b-a).rotation_difference(elbow-a) @ upper.to_quaternion(),Vector((1,1,1)))
    lower_new=Matrix.LocRotScale(elbow,(c-b).rotation_difference(wrist-elbow) @ lower.to_quaternion(),Vector((1,1,1)))
    hand_new=desired.copy();hand_new.translation=wrist
    old_hand=hand.copy();mats[names[0]]=upper_new;mats[names[1]]=lower_new;mats[names[2]]=hand_new
    for bone in rig.data.bones:
        if bone.name not in names and rig.data.bones[names[2]] in bone.parent_recursive:mats[bone.name]=hand_new @ old_hand.inverted() @ mats[bone.name]
def spear_pose(pose,t=0,kind='carry'):
    mats=global_matrices(pose)
    chest=mats['spine_03'] @ rest['spine_03'].inverted()
    grip=Vector((-.12,-.18,1.16));axis=Vector((.40,-.45,.48)).normalized()
    if kind in ['light','heavy','power']:
        c={'light':.34/ .90,'heavy':.62/1.34,'power':.72/1.50}[kind]
        pulse=max(0,1-abs(t-c)/(c if t<c else 1-c));pulse=pulse*pulse*(3-2*pulse)
        pivot=mats['pelvis'].translation;turn=Matrix.Translation(pivot) @ Matrix.Rotation(-.70*pulse,4,'Z') @ Matrix.Translation(-pivot)
        for n in order:
            if n not in ['root','pelvis'] and not n.startswith(('thigh_','calf_','foot_','ball_')):mats[n]=turn @ mats[n]
        if kind=='light':grip=grip.lerp(Vector((0,-.15,1.13)),pulse);axis=axis.lerp(Vector((0,-1,0)),pulse).normalized()
        elif kind=='heavy':
            wind=math.sin(math.pi*min(1,t/max(.001,c))) if t<c else 0
            grip=grip.lerp(Vector((0,-.18,1.13)),pulse)+Vector((0,0,.18*wind))
            axis=(Vector((0,-.20,1)).lerp(Vector((0,-.86,-.50)),pulse)).normalized()
        else:
            grip=Vector((-.05,-.18,1.10+.17*math.sin(math.pi*min(1,t/max(.001,c)))-.20*pulse));axis=Vector((0,0,1))
    else:grip=chest @ grip;axis=chest.to_quaternion() @ axis
    x=Vector((1,0,0));x=(x-axis*x.dot(axis)).normalized();y=axis.cross(x).normalized()
    frame=Matrix((x,y,axis)).transposed().to_4x4();frame.translation=grip
    for side,offset in [('r',0),('l',.28)]:
        f=frame.copy();f.translation=grip+axis*offset
        desired=f @ hands[side].inverted() @ rest['hand_'+side]
        solve_arm(mats,side,desired)
    return local_matrices(mats)
clips={k:v for k,v in approved.items()};durations={'idle':1,'walk':1,'run':1};contacts={}
for name in ['idle','walk','run']:
    clips['spear_'+name]=[spear_pose(p) for p in approved[name]];durations['spear_'+name]=1
for name,length,contact in [('khopesh_light',.43,.12),('khopesh_heavy',.7525,.24),('khopesh_power',.72,.15),('daggers_heavy',.5075,.24)]:
    clips[name]=[source_pose('Sword_Attack',contact_map(i/round(length*100),contact,length)) for i in range(round(length*100)+1)]
    durations[name]=length;contacts[name]=[contact]
clips['daggers_light']=[]
for i in range(30):
    t=i/100
    second=t>.135;local=(t-.135)/(.29-.135) if second else t/.135
    contact=(.17-.135)/(.29-.135) if second else .075/.135
    pose=source_pose('Sword_Attack',contact_map(local,contact,1))
    if second:pose=mirror(pose)
    clips['daggers_light'].append(pose)
durations['daggers_light']=.29;contacts['daggers_light']=[.075,.17]
for name,length,source_name in [('dodge',.32,'Roll'),('daggers_power',.448,'Roll'),('hurt',.3,'Hit_Chest'),('death',1.2,'Death01')]:
    clips[name]=[source_pose(source_name,i/round(length*100)) for i in range(round(length*100)+1)];durations[name]=length
clips['parry']=[p.copy() for p in approved['idle'][:26]];durations['parry']=.25
data=json.loads((ROOT/'resources/weapons/key_spear_moves.json').read_text())
for kind in ['light','heavy','power']:
    move=data['moves'][kind];length=sum(move['seconds']);contact=sum(move['seconds'][:data['contact_pose']]);name='spear_'+kind
    clips[name]=[]
    for i in range(round(length*100)+1):
        t=i/round(length*100);base=source_pose('Sword_Attack',contact_map(t,contact,length))
        clips[name].append(spear_pose(base,t,kind))
    durations[name]=length;contacts[name]=[contact]
# Polearm evasion uses a short lowered step, avoiding a long staff through the
# floor during the full somersault used by the shorter weapons.
clips['spear_dodge']=[spear_pose(approved['run'][min(100,round(i/32*100))]) for i in range(33)];durations['spear_dodge']=.32
for gait in ['walk','run']:
    for phase in range(8):
        for prefix in ['','spear_']:
            name=prefix+'stop_'+gait+'_%02d'%phase
            start=clips[prefix+gait][round(phase/8*100)];end=clips[prefix+'idle'][0]
            clips[name]=[mix_pose(start,end,(i/20)**2*(3-2*i/20)) for i in range(21)];durations[name]=.20
for name,poses in clips.items():
    for i,pose in enumerate(poses):
        phase=i/max(1,len(poses)-1)
        moving='walk' in name or 'run' in name
        mats=global_matrices(pose)
        parent=mats['spine_03'];chest_delta=parent @ rest['spine_03'].inverted()
        for j,side in enumerate(['l','r']):
            flutter=(.07 if 'walk' in name else .14)*math.sin(phase*4*math.pi-j*.55) if moving else .018*math.sin(phase*2*math.pi-j*.4)
            bone='cape_'+side
            wind=Matrix.Rotation(flutter,4,'X') @ Matrix.Rotation(flutter*.3,4,'Y')
            if name in ['dodge','daggers_power','death']:
                pose[bone]=wind
            else:
                # Upper cloth follows the shoulders; the weighted lower hem
                # counter-rotates chest pitch/roll, retaining downward gravity.
                origin=chest_delta @ rest[bone].translation
                rotation=(Matrix.Rotation(chest_delta.to_euler().z,4,'Z') @ rest[bone] @ wind).to_quaternion()
                desired=Matrix.LocRotScale(origin,rotation,Vector((1,1,1)))
                pose[bone]=rest[bone].inverted() @ rest['spine_03'] @ parent.inverted() @ desired
source.animation_data.action=None
# Remove donor objects and every old/donor action before authoring final clips.
donor_names={o.name for o in donors}
for o in list(bpy.data.objects):
    if o.name in donor_names or (o!=rig and o.type!='MESH'):bpy.data.objects.remove(o,do_unlink=True)
for track in list(rig.animation_data.nla_tracks):rig.animation_data.nla_tracks.remove(track)
rig.animation_data.action=None
for action in list(bpy.data.actions):bpy.data.actions.remove(action)
for name,poses in clips.items():
    action=bpy.data.actions.new(name);rig.animation_data.action=action
    # Exact endpoints incl. .7525/.5075, and explicit event keys.
    length=durations[name]
    for i,pose in enumerate(poses):
        frame=length*100*i/(len(poses)-1);set_frame(frame);put(pose)
        for b in rig.pose.bones:
            for prop in ['location','rotation_quaternion','scale']:b.keyframe_insert(prop,frame=frame,group=b.name)
    track=rig.animation_data.nla_tracks.new();track.name=name;track.strips.new(name,0,action);track.mute=True
rig.animation_data.action=None;set_frame(0);put(clips['idle'][0])
for image in bpy.data.images:
    if image.size[0]:image.pack()
spec=json.loads((ROOT/'assets/models/quaternius_fantasy_v1/motion_spec.json').read_text())
spec.update({'asset':'Senu costume on Quaternius humanoid','bones':len(rig.data.bones),'clips':durations,'contacts':contacts,'directions':['right','down_right','down','down_left','left','up_left','up','up_right'],'stop_phases':8,'approved_locomotion_source':'quaternius_fantasy_v1/ranger.blend','weapons':['khopesh','daggers','spear'],'costume':'project Senu v2 hair/band/scarf/cape on Ranger body, green cloth recoloured linen'})
(OUT/'motion_spec.json').write_text(json.dumps(spec,indent=2),encoding='utf-8')
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v2/senu.blend'))
bpy.ops.export_scene.gltf(filepath=str(OUT/'senu.glb'),export_format='GLB',export_animations=True,export_animation_mode='ACTIONS',export_frame_range=False,export_force_sampling=True,export_skins=True,export_yup=True)
print('SENU_QUATERNIUS_READY',len(clips),'clips',len(rig.data.bones),'bones',flush=True)
