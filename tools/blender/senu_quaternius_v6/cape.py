"""Gathered side cape, pinned directly to a real posterior pauldron triangle.
The attachment never moves away from the shoulder to satisfy a broad collider.
Cloth strips follow gravity and bend around the actual animated surfaces.
"""
import bpy,numpy as np,math,json,hashlib,sys
from pathlib import Path
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
ROOT=Path(__file__).resolve().parents[3];OUT=ROOT/'assets/models/senu_quaternius_v6';QA=ROOT/'qa/senu_quaternius_v6'
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v5/senu.blend'))
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE');scene=bpy.context.scene;scene.render.fps=100
for tr in rig.animation_data.nla_tracks:tr.mute=True
spec=json.loads((ROOT/'assets/models/senu_quaternius_v5/motion_spec.json').read_text())
cape=bpy.data.objects['Senu_Left_Shoulder_Cape'];N=425;C=25;R=17
uv={l.vertex_index:cape.data.uv_layers[0].data[l.index].uv.copy() for l in cape.data.loops}
assert len(uv)==425
pauldron=bpy.data.objects['Male_Ranger_Acc_Pauldron'];anchor_vertices=[598,744,804]
rest_spine=rig.data.bones['spine_03'].matrix_local.inverted()
objects=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith(('Male_Ranger_Acc_Pauldron','Male_Ranger_Arms','Male_Ranger_Body','Male_Ranger_Legs'))]
polys=[tuple(p.vertices) for p in cape.data.polygons]
tri=np.array([(p[0],p[j],p[j+1]) for p in polys for j in range(1,len(p)-1)])
section_faces=[(j,j+1,C+j+1,C+j) for j in range(C-1)]
golden=math.pi*(3-math.sqrt(5))
directions=np.array([[math.cos(i*golden)*math.sqrt(1-(1-2*(i+.5)/128)**2),math.sin(i*golden)*math.sqrt(1-(1-2*(i+.5)/128)**2),1-2*(i+.5)/128] for i in range(128)])
def unit(v):return v/max(np.linalg.norm(v),1e-8)
def frame(t):scene.frame_set(math.floor(t*100),subframe=t*100%1);bpy.context.view_layer.update()
# Armature deformation preserves topology. Cache faces and use Blender's bulk
# coordinate transfer instead of transforming thousands of Python vectors.
topology=[];ranges={};total=0
for obj in objects:
 ranges[obj.name]=(total,len(obj.data.vertices))
 topology.extend([tuple(total+i for i in p.vertices) for p in obj.data.polygons])
 total+=len(obj.data.vertices)
buffers={o.name:np.empty(len(o.data.vertices)*3,dtype=np.float32) for o in objects}
def surfaces():
 dep=bpy.context.evaluated_depsgraph_get();verts=np.empty((total,3),dtype=np.float32)
 for obj in objects:
  ev=obj.evaluated_get(dep);me=ev.to_mesh();start,count=ranges[obj.name]
  assert len(me.vertices)==count
  me.vertices.foreach_get('co',buffers[obj.name])
  points=buffers[obj.name].reshape(-1,3);mat=np.array(rig.matrix_world.inverted()@obj.matrix_world,dtype=np.float32)
  verts[start:start+count]=points@mat[:3,:3].T+mat[:3,3]
  ev.to_mesh_clear()
 offset,_=ranges[pauldron.name];points=[Vector(x) for x in verts[offset+np.array(anchor_vertices)]]
 normal=(points[1]-points[0]).cross(points[2]-points[0]).normalized()
 center=sum(points,Vector())/3;pin=(np.array(center+normal*.014),np.array(normal))
 return pin,BVHTree.FromPolygons(verts.tolist(),topology)
current_floor=.018;current_caps=[];current_row=0;current_name=''
def safe(previous,row,bvh):
 if row[:,2].min()<current_floor:return False
 section=np.concatenate((previous,row))
 # The gathered fixing is tucked beneath the overlapping shoulder plate.
 # Free fabric begins after this covered attachment.
 if current_row<=2:return True
 if current_row==3:section=np.concatenate(((previous+row)*.5,row))
 # The clothing meshes have open cuffs/waist holes. Small interior guards
 # prevent the cloth entering those holes; the visible surface stays governed by triangles.
 if current_name!='death':
  check=np.concatenate((row,(previous+row)*.5))
  for a,b,radius,arm in current_caps:
   if arm and current_row<4:continue
   axis=b-a;u=np.clip(((check-a)@axis)/max(np.dot(axis,axis),1e-8),0,1)
   if (np.linalg.norm(check-(a+u[:,None]*axis),axis=1)<radius).any():return False
 tree=BVHTree.FromPolygons([Vector(x) for x in section],section_faces)
 if tree.overlap(bvh):return False
 # Reserve a small gap so interpolation does not cut through moving skin.
 if current_row>=3:
  for point in np.concatenate((row,(section[:C]+row)*.5)):
   if bvh.find_nearest(Vector(point),.012)[0] is not None:return False
 return True
CACHE=QA/'cape_cache';CACHE.mkdir(exist_ok=True);revision='direct_pauldron_gathered_06'
allpos=[];allnorm=[];frames={};reports={}
clips={'idle':spec['clips']['idle']} if '--preview' in sys.argv else spec['clips']
if '--probe-power' in sys.argv:clips={'spear_power':spec['clips']['spear_power']}
for name,length in clips.items():
 path=CACHE/(name+'.npz')
 if path.exists():
  saved=np.load(path)
  if str(saved['revision'])==revision:
   pp=saved['positions'];nn=saved['normals'];report=json.loads(str(saved['report']))
   frames[name]={'offset':len(allpos),'count':len(pp),'length':length};allpos.extend(pp);allnorm.extend(nn);reports[name]=report
   print('CAPE_REUSED',name,flush=True);continue
 rig.animation_data.action=bpy.data.actions[name]
 count=math.ceil(length*100);times=np.linspace(0,length,count+1);positions=[];normals=[];worst=0;minheight=10;previous_dirs=None
 for time in times:
  frame(float(time));(root,normal),body=surfaces()
  current_name=name
  current_caps=[]
  for a,b,radius,arm in [('spine_01','neck_01',.16,False),('pelvis','spine_01',.17,False),('thigh_l','calf_l',.09,False),('thigh_r','calf_r',.09,False),('upperarm_l','lowerarm_l',.065,True),('upperarm_r','lowerarm_r',.065,True),('lowerarm_l','hand_l',.055,True),('lowerarm_r','hand_r',.055,True)]:
   current_caps.append((np.array(rig.pose.bones[a].matrix.translation),np.array(rig.pose.bones[b].matrix.translation),radius,arm))
  torso=np.array((rig.pose.bones['spine_03'].matrix@rest_spine).to_3x3())
  # The narrow gathered top sits immediately outside the bronze shoulder plate.
  tangent=unit(torso@np.array((1,0,0))-normal*np.dot(torso@np.array((1,0,0)),normal))
  xaxis=unit(torso@np.array((1,0,0)));back=unit(torso@np.array((0,1,0)))
  phase=time/max(length,.1)
  if 'stop_' in name:phase=int(name.split('_')[-1])/8+time*.3
  rows=[];chosen_dirs=[];center=root.copy();previous_direction=unit(torso@np.array((0,.13,-1)))
  for row in range(R):
   current_row=row
   f=row/(R-1);width=.025+.295*math.sin(f*math.pi*.5)
   axis=unit(tangent*(1-f)+xaxis*f)
   u=np.linspace(-.5,.5,C)
   offsets=u[:,None]*width*axis
   # Small folds and delayed hem movement soften the silhouette without a rigid connector.
   offsets+=np.sin(u*4*math.pi)[:,None]*back*.007*math.sin(f*math.pi)
   offsets[:,2]-=.008*np.cos((u+.5)*2*math.pi)*f*f
   if row==0:
    # Pin directly to the real shoulder plate, without ray-switching onto a passing arm.
    current_floor=min(.018,float((center+offsets)[:,2].min())-.01) if name=='death' else .018
    rows.append(center+offsets);chosen_dirs.append(previous_direction);continue
   local=unit(torso@np.array((.12,.14,-1)))
   gravity=np.array((0,0,-1.))
   desired=unit(gravity*.92+back*(.26+f*.045*math.sin(phase*math.pi*2-f*2))+normal*(.10*(1-f))+xaxis*(f*.14+f*.025*math.sin(phase*math.pi*2-f*3)))
   if row<=2:desired=unit(gravity*.6+back*.8)
   candidates=[desired,previous_direction]
   if previous_dirs is not None:candidates.insert(1,previous_dirs[row])
   candidates.extend(directions)
   candidates=np.array(candidates);score=.4*np.sum((candidates-desired)**2,axis=1)+.2*np.sum((candidates-previous_direction)**2,axis=1)
   if previous_dirs is not None:score+=.8*np.sum((candidates-previous_dirs[row])**2,axis=1)
   candidates=candidates[np.argsort(score,kind='stable')]
   chosen=None
   for fold in [1.,.85,.65,.45,.25]:
    for scale in [1.,1.12,1.3,1.6,2.]:
     for direction in candidates:
      candidate=center+direction*(.78/(R-1))*scale
      surface=candidate+offsets*fold
      if safe(rows[-1],surface,body):chosen=(surface,candidate,direction,scale);break
     if chosen is not None:break
    if chosen is not None:break
   if chosen is None:raise RuntimeError('No drape path '+name+' '+str(time)+' '+str(row))
   surface,center,previous_direction,scale=chosen;worst=max(worst,scale);rows.append(surface);chosen_dirs.append(previous_direction)
  p=np.concatenate(rows);positions.append(p);previous_dirs=chosen_dirs
  normal_mesh=np.zeros_like(p);cross=np.cross(p[tri[:,1]]-p[tri[:,0]],p[tri[:,2]]-p[tri[:,0]])
  for k in range(3):np.add.at(normal_mesh,tri[:,k],cross)
  normal_mesh/=np.maximum(np.linalg.norm(normal_mesh,axis=1)[:,None],1e-8);normals.append(normal_mesh)
  minheight=min(minheight,float(p[:,2].min()))
 if name in ['idle','walk','run','spear_idle','spear_walk','spear_run']:
  positions[-1]=positions[0].copy();normals[-1]=normals[0].copy()
 report={'samples':len(positions),'maximum_segment_scale':worst,'minimum_floor_height':minheight,'attachment_triangle':1008,'attachment_offset':.015,'gathered_top_width':.025,'length':.78}
 np.savez_compressed(path,positions=np.array(positions),normals=np.array(normals),report=json.dumps(report),revision=revision)
 frames[name]={'offset':len(allpos),'count':len(positions),'length':length};allpos.extend(positions);allnorm.extend(normals);reports[name]=report
 print('DIRECT_CAPE',name,len(positions),'stretch',worst,'floor',round(minheight,4),flush=True)
pos=np.array(allpos,dtype=np.float32)[:,:,[0,2,1]];pos[:,:,2]*=-1
norm=np.array(allnorm,dtype=np.float32)[:,:,[0,2,1]];norm[:,:,2]*=-1
width=1024;height=math.ceil(len(pos)*N/width)
for name,data in [('cloth_positions.bin',pos),('cloth_normals.bin',norm)]:
 tex=np.zeros((width*height,4),dtype=np.float32);tex[:len(pos)*N,:3]=data.reshape(-1,3);tex[:,3]=1;tex.tofile(OUT/name)
spec['revision']='v6 direct pauldron attachment, narrow gathered top and soft shorter drape'
spec['cape_attachment']='actual posterior left pauldron triangle 714'
spec['cloth']={'width':width,'height':height,'vertex_count':N,'frames':frames,'bounds_min':pos.min(axis=(0,1)).tolist(),'bounds_max':pos.max(axis=(0,1)).tolist()}
(OUT/'motion_spec.json').write_text(json.dumps(spec,indent=2),encoding='utf-8')
(QA/'direct_cape.json').write_text(json.dumps(reports,indent=2),encoding='utf-8')
if '--preview' not in sys.argv:
 bpy.context.preferences.filepaths.save_version=0;rig.animation_data.action=bpy.data.actions['idle'];frame(0)
 for vertex,point in zip(cape.data.vertices,allpos[0]):vertex.co=point
 bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v6/senu.blend'))
print('DIRECT_CAPE_READY',len(frames),'clips',flush=True)
