"""Native Blender cloth with a gathered pin on the outer left shoulder plate."""
import bpy,math,json,numpy as np,sys
from pathlib import Path
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
ROOT=Path(__file__).resolve().parents[3];OUT=ROOT/'assets/models/senu_quaternius_v6';QA=ROOT/'qa/senu_quaternius_v6'
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v5/senu.blend'))
bpy.context.preferences.filepaths.save_version=0
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE');scene=bpy.context.scene
for tr in rig.animation_data.nla_tracks:tr.mute=True
rig.animation_data.action=None
for bone in rig.pose.bones:bone.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
cape=bpy.data.objects['Senu_Left_Shoulder_Cape'];pauldron=bpy.data.objects['Male_Ranger_Acc_Pauldron'];N=425;C=25;R=17
spec=json.loads((ROOT/'assets/models/senu_quaternius_v5/motion_spec.json').read_text())
mat=rig.matrix_world.inverted()@pauldron.matrix_world
verts=[mat@pauldron.data.vertices[i].co for i in [598,744,804]]
normal=(verts[1]-verts[0]).cross(verts[2]-verts[0]).normalized();root=sum(verts,Vector())/3+normal*.014
tangent=Vector((1,0,0));tangent=(tangent-normal*tangent.dot(normal)).normalized()
for modifier in list(cape.modifiers):cape.modifiers.remove(modifier)
cape.vertex_groups.clear();bone_weights={}
for idx in [598,744,804]:
 for group in pauldron.data.vertices[idx].groups:
  name=pauldron.vertex_groups[group.group].name
  if name in rig.data.bones:bone_weights[name]=bone_weights.get(name,0)+group.weight/3
groups={n:cape.vertex_groups.new(name=n) for n in set(bone_weights)|{'spine_03'}}
pin=cape.vertex_groups.new(name='Senu_Cape_Pin')
for row in range(R):
 f=row/(R-1);width=.025+.295*math.sin(f*math.pi/2);axis=tangent.lerp(Vector((1,0,0)),f).normalized()
 for col in range(C):
  idx=row*C+col;u=col/(C-1)-.5
  p=root+Vector((.075*f,.085*f,-.78*f))+axis*(u*width)+Vector((0,.006*math.sin(u*4*math.pi)*math.sin(f*math.pi),0))
  cape.data.vertices[idx].co=p
  mix=max(0,1-f*4)
  for name,weight in bone_weights.items():groups[name].add([idx],weight*mix,'ADD')
  if mix<1:groups['spine_03'].add([idx],1-mix,'ADD')
  if row==0:pin.add([idx],1.,'REPLACE')
  
arm=cape.modifiers.new('Senu shoulder skin','ARMATURE');arm.object=rig
colliders=[];render_bodies=[]
for obj in list(bpy.data.objects):
 if obj.type=='MESH' and obj.name.startswith(('Male_Ranger_Acc_Pauldron','Male_Ranger_Arms','Male_Ranger_Body','Male_Ranger_Legs','Male_Ranger_Feet')):
  render_bodies.append(obj);obj.modifiers.new('Senu cloth collision','COLLISION')
  if hasattr(obj.collision,'use'):obj.collision.use=True
  obj.collision.thickness_outer=.02;obj.collision.thickness_inner=.005;obj.collision.damping=.5;obj.collision.cloth_friction=1
  if hasattr(obj.collision,'use_culling'):obj.collision.use_culling=True
  colliders.append(obj)
print('ACTUAL_BODY_COLLIDERS',[(o.name,getattr(o.collision,'use',True)) for o in colliders],flush=True)
bpy.ops.mesh.primitive_plane_add(size=20,location=(0,0,0));floor=bpy.context.object;floor.name='Senu_Cloth_Floor';floor.modifiers.new('Floor collision','COLLISION');floor.collision.thickness_outer=.005;floor.collision.cloth_friction=1
def curves(action):return [fc for layer in action.layers for strip in layer.strips for bag in strip.channelbags for fc in bag.fcurves]
def pose_frame(i):scene.frame_set(i);bpy.context.view_layer.update()
positions=[];normals=[];frames={};report={}
CACHE=QA/'native_cloth_cache';CACHE.mkdir(exist_ok=True)
REVISION='native_world_rear_initial_06'
clips={n:spec['clips'][n] for n in ['daggers_light','dodge']} if '--probe' in sys.argv else spec['clips']
for name,length in clips.items():
 cache=CACHE/(name+'.npz')
 if cache.exists():
  saved=np.load(cache)
  if str(saved['revision'])==REVISION:
   pp=saved['positions'];nn=saved['normals'];frames[name]={'offset':len(positions),'count':len(pp),'length':length};positions.extend(pp);normals.extend(nn);report[name]=json.loads(str(saved['report']))
   print('NATIVE_CLOTH_REUSED',name,flush=True);continue
 source=bpy.data.actions[name];sim=source.copy();sim.name='__Senu_Cloth_Simulation'
 count=math.ceil(length*60);factor=count/(length*100)
 for fc in curves(sim):
  for key in fc.keyframe_points:
   key.co.x*=factor;key.handle_left.x*=factor;key.handle_right.x*=factor
 loop=name in ['idle','walk','run','spear_idle','spear_walk','spear_run']
 if loop:
  for fc in curves(sim):fc.modifiers.new('CYCLES')
 rig.animation_data.action=sim
 physical=length
 if name in ['walk','spear_walk']:physical=spec['stride_px']['walk']/80
 elif name in ['run','spear_run']:physical=spec['stride_px']['run']/136
 scene.render.fps=100;scene.render.fps_base=physical*100/count
 start=-2*count if loop else (-8 if 'stop_' not in name else 0)
 scene.frame_start=start;scene.frame_end=count
 floor.location.z=-.085 if name=='death' else 0
 # Initialize on the exterior of the posed body, not inside a deformed sleeve.
 # Only the fixing remains pinned; the rest is free cloth.
 pose_frame(0);dep=bpy.context.evaluated_depsgraph_get();vv=[];ff=[];posed_pin=None
 for obj in render_bodies:
  ev=obj.evaluated_get(dep);me=ev.to_mesh();transform=rig.matrix_world.inverted()@obj.matrix_world;offset=len(vv);points=[transform@v.co for v in me.vertices]
  if obj==pauldron:
   pp=[points[i] for i in [598,744,804]];pn=(pp[1]-pp[0]).cross(pp[2]-pp[0]).normalized();posed_pin=(sum(pp,Vector())/3+pn*.014,pn)
  vv.extend(points);ff.extend([tuple(offset+i for i in face.vertices) for face in me.polygons]);ev.to_mesh_clear()
 body=BVHTree.FromPolygons(vv,ff)
 center,pn=posed_pin;rotation=(rig.pose.bones['spine_03'].matrix@rig.data.bones['spine_03'].matrix_local.inverted()).to_3x3()
 back=Vector((0,1,0));left=(rotation@Vector((1,0,0))).normalized();tangent=(left-pn*left.dot(pn)).normalized()
 transforms={n:np.array(rig.pose.bones[n].matrix@rig.data.bones[n].matrix_local.inverted()) for n in groups}
 for row in range(R):
  f=row/(R-1);width=.025+.295*math.sin(f*math.pi/2);axis=tangent.lerp(left,f).normalized();mix=max(0,1-f*4)
  deform=np.zeros((4,4))
  for n,w in bone_weights.items():deform+=transforms[n]*(w*mix)
  deform+=transforms['spine_03']*(1-mix);inverse=np.linalg.inv(deform)
  for col in range(C):
   u=col/(C-1)-.5;point=center+Vector((0,0,-.78*f))+back*(.10*f)+left*(.075*f)+axis*(u*width)
   if row>0:
    hit,hn,face,d=body.ray_cast(point+back*.6,-back,1.2)
    if hit is not None:point+=back*max(0,(hit+back*.045-point).dot(back))
   if row>0:point.z=max(point.z,(floor.location.z-rig.location.z)/rig.scale.z+.035)
   source=inverse@np.array([point.x,point.y,point.z,1.]);cape.data.vertices[row*C+col].co=source[:3]
 cape.data.update();bpy.context.view_layer.update()
 cloth=cape.modifiers.new('Senu physical cloth','CLOTH')
 settings=cloth.settings;settings.quality=6;settings.mass=.05;settings.air_damping=5
 settings.tension_stiffness=25;settings.compression_stiffness=25;settings.shear_stiffness=8;settings.bending_stiffness=.15
 settings.tension_damping=8;settings.compression_damping=8;settings.shear_damping=6;settings.bending_damping=1
 settings.vertex_group_mass=pin.name;settings.pin_stiffness=1
 cloth.collision_settings.use_collision=True;cloth.collision_settings.collision_quality=3;cloth.collision_settings.distance_min=.012;cloth.collision_settings.friction=5;cloth.collision_settings.use_self_collision=False
 cloth.point_cache.frame_start=start;cloth.point_cache.frame_end=count
 rows=[];nn=[];maximum=0
 for i in range(start,count+1):
  pose_frame(i)
  ev=cape.evaluated_get(bpy.context.evaluated_depsgraph_get());mesh=ev.to_mesh()
  if i>=0:
   buf=np.empty(N*3,dtype=np.float32);mesh.vertices.foreach_get('co',buf);p=buf.reshape(N,3).copy()
   normalbuf=np.array([list(v.normal) for v in mesh.vertices],dtype=np.float32)
   rows.append(p);nn.append(normalbuf);maximum=max(maximum,float(np.max(np.abs(p))))
   if maximum>5:raise RuntimeError('Unstable cloth '+name)
  ev.to_mesh_clear()
 frames[name]={'offset':len(positions),'count':len(rows),'length':length}
 positions.extend(rows);normals.extend(nn);report[name]={'samples':len(rows),'quality':6,'collider_count':len(colliders),'maximum_coordinate':maximum}
 np.savez_compressed(cache,positions=np.array(rows),normals=np.array(nn),report=json.dumps(report[name]),revision=REVISION)
 print('PHYSICAL_CAPE',name,len(rows),'extent',round(maximum,3),flush=True)
 cape.modifiers.remove(cloth);rig.animation_data.action=None;bpy.data.actions.remove(sim)
pos=np.array(positions,dtype=np.float32)[:,:,[0,2,1]];pos[:,:,2]*=-1
norm=np.array(normals,dtype=np.float32)[:,:,[0,2,1]];norm[:,:,2]*=-1
width=1024;height=math.ceil(len(pos)*N/width)
for name,data in [('cloth_positions.bin',pos),('cloth_normals.bin',norm)]:
 tex=np.zeros((width*height,4),dtype=np.float32);tex[:len(pos)*N,:3]=data.reshape(-1,3);tex[:,3]=1;tex.tofile(OUT/name)
spec['revision']='v6 native cloth, direct gathered outer shoulder pin'
spec['cloth']={'width':width,'height':height,'vertex_count':N,'frames':frames,'bounds_min':pos.min(axis=(0,1)).tolist(),'bounds_max':pos.max(axis=(0,1)).tolist()}
spec['cape_attachment']='outer left pauldron skin; no rigid bridge'
(OUT/'motion_spec.json').write_text(json.dumps(spec,indent=2),encoding='utf-8')
(QA/'physical_cloth.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
if '--probe' not in sys.argv:
 rig.animation_data.action=bpy.data.actions['idle'];scene.render.fps=100;scene.render.fps_base=1;scene.frame_start=0;scene.frame_end=100;pose_frame(0)
 bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v6/senu.blend'))
print('PHYSICAL_CAPE_READY',len(frames),flush=True)
