"""Render-safe cape cache with inertia, direct shoulder binding and interval clearance."""
import bpy,numpy as np,math,json,struct
from pathlib import Path
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
ROOT=Path(__file__).resolve().parents[3];OUT=ROOT/'assets/models/senu_quaternius_v6';QA=ROOT/'qa/senu_quaternius_v6'
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v5/senu.blend'))
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE');scene=bpy.context.scene
for tr in rig.animation_data.nla_tracks:tr.mute=True
spec=json.loads((ROOT/'assets/models/senu_quaternius_v5/motion_spec.json').read_text());N=425;C=25
objects=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith(('Male_Ranger_Acc_Pauldron','Male_Ranger_Arms','Male_Ranger_Body','Male_Ranger_Legs','Male_Ranger_Feet'))]
topology=[];ranges={};total=0
for obj in objects:
 ranges[obj.name]=(total,len(obj.data.vertices))
 for face in obj.data.polygons:
  ids=[total+i for i in face.vertices]
  topology.extend([(ids[0],ids[j],ids[j+1]) for j in range(1,len(ids)-1)])
 total+=len(obj.data.vertices)
topology=np.array(topology);buffers={o.name:np.empty(len(o.data.vertices)*3,dtype=np.float32) for o in objects}
blob=(OUT/'senu.glb').read_bytes();size=struct.unpack_from('<I',blob,12)[0];doc=json.loads(blob[20:20+size]);binary=blob[28+size:]
def acc(index):
 a=doc['accessors'][index];v=doc['bufferViews'][a['bufferView']];d={'SCALAR':1,'VEC2':2}[a['type']];fmt='<'+{5123:'H',5125:'I',5126:'f'}[a['componentType']]*d
 stride=v.get('byteStride',struct.calcsize(fmt));offset=v.get('byteOffset',0)+a.get('byteOffset',0)
 return [struct.unpack_from(fmt,binary,offset+i*stride) for i in range(a['count'])]
node=next(n for n in doc['nodes'] if n.get('name')=='Senu_Left_Shoulder_Cape');tri=[]
for prim in doc['meshes'][node['mesh']]['primitives']:
 ids=[round(u[0]*N-.5) for u in acc(prim['attributes']['TEXCOORD_1'])];ii=[v[0] for v in acc(prim['indices'])]
 tri.extend([tuple(ids[j] for j in ii[i:i+3]) for i in range(0,len(ii),3)])
tri=np.array(tri);free=tri[(tri//25).min(axis=1)>=3]
# Store actual skinning data for the narrow fixing; renderer can bind it at its exact time.
pauldron=bpy.data.objects['Male_Ranger_Acc_Pauldron'];restparts=[]
rr=[pauldron.data.vertices[i].co.copy() for i in [598,744,804]];normal=(rr[1]-rr[0]).cross(rr[2]-rr[0]).normalized()
for index,point in zip([598,744,804],rr):
 weights={pauldron.vertex_groups[g.group].name:g.weight for g in pauldron.data.vertices[index].groups if pauldron.vertex_groups[g.group].name in rig.data.bones}
 point=point+normal*.014
 restparts.append({'point':[point.x,point.z,-point.y],'weights':weights})
def pose(t):
 scene.frame_set(math.floor(t*100),subframe=t*100%1);bpy.context.view_layer.update()
def root_at():
 answer=Vector()
 for part in restparts:
  v=part['point'];point=Vector((v[0],-v[2],v[1]))
  for name,w in part['weights'].items():answer+=(rig.pose.bones[name].matrix@rig.data.bones[name].matrix_local.inverted()@point)*(w/3)
 return np.array(answer)
def body_at(t):
 pose(t);dep=bpy.context.evaluated_depsgraph_get();vertices=np.empty((total,3),dtype=np.float32)
 for obj in objects:
  ev=obj.evaluated_get(dep);mesh=ev.to_mesh();start,count=ranges[obj.name];mesh.vertices.foreach_get('co',buffers[obj.name])
  m=np.array(rig.matrix_world.inverted()@obj.matrix_world,dtype=np.float32)
  vertices[start:start+count]=buffers[obj.name].reshape(-1,3)@m[:3,:3].T+m[:3,3];ev.to_mesh_clear()
 points=vertices[topology];norm=np.cross(points[:,1]-points[:,0],points[:,2]-points[:,0]);norm/=np.maximum(np.linalg.norm(norm,axis=1)[:,None],1e-8)
 return (BVHTree.FromPolygons(vertices.tolist(),topology.tolist(),all_triangles=True),points[:,0],norm)
def fix(p,bodies):
 maximum=0
 for iteration in range(18):
  tree=BVHTree.FromPolygons(p.tolist(),free.tolist(),all_triangles=True);change=np.zeros_like(p);counts=np.zeros(N);hits=0
  for body,origins,norm in bodies:
   pairs=tree.overlap(body);hits+=len(pairs)
   touched=set()
   for a,b in pairs:
    n=norm[b];o=origins[b]
    for vertex in free[a]:
     key=(int(vertex),b)
     if key in touched:continue
     touched.add(key);distance=float(np.dot(p[vertex]-o,n));amount=min(.04,max(0,.02-distance))
     change[vertex]+=n*amount;counts[vertex]+=1
  if not hits:return p,maximum,0
  delta=change/np.maximum(counts[:,None],1);p+=delta;maximum=max(maximum,float(np.linalg.norm(delta,axis=1).max()))
 # Rare intersecting garment layers: move the free fabric outward, keeping the fixing.
 for step in range(25):
  tree=BVHTree.FromPolygons(p.tolist(),free.tolist(),all_triangles=True)
  hits=sum(len(tree.overlap(b[0])) for b in bodies)
  if not hits:return p,maximum,0
  p[75:]+=np.array((.012,.018,.006));maximum=max(maximum,.022)
 return p,maximum,hits
allpos=[];allnorm=[];frames={};reports={};failures=[]
seed_path=ROOT/'blender/personagens/senu_quaternius_v6/cloth_pose_seeds.npz'
seed_bank=np.load(seed_path) if seed_path.exists() else None
for name,length in spec['clips'].items():
 path=QA/'cape_cache'/(name+'.npz');seed=(seed_bank[name] if seed_bank is not None else np.load(path)['positions']).astype(np.float64)
 count=len(seed)-1;rig.animation_data.action=bpy.data.actions[name];out=[];nn=[];last=None;velocity=np.zeros((N,3));next_body=None;corrected=0;maxcorrection=0
 for i in range(count+1):
  t=length*i/count;pose(t);goal=root_at();p=seed[i].copy()
  old=p[:C].mean(axis=0);shift=goal-old
  for row in range(3):p[row*C:(row+1)*C]+=shift*(1-row/3)
  tangent=np.array((rig.pose.bones['spine_03'].matrix@rig.data.bones['spine_03'].matrix_local.inverted()).to_3x3())@np.array((1.,0,0));tangent/=np.linalg.norm(tangent)
  p[:C]=goal+np.linspace(-.5,.5,C)[:,None]*tangent*.025
  if last is not None:
   amount=(np.maximum(0,np.arange(N)//C-3)/13)**2*.45
   p=p*(1-amount[:,None])+(last+velocity*.55)*amount[:,None]
  center_body=body_at(t);left=next_body if next_body is not None else center_body
  right=body_at(length*min(count,i+.5)/count) if i<count else center_body
  p,correction,remaining=fix(p,[left,center_body,right]);maxcorrection=max(maxcorrection,correction)
  if correction>0:corrected+=1
  if remaining:failures.append([name,i,remaining])
  if last is not None:velocity=p-last
  last=p.copy();next_body=right;out.append(p)
  normals=np.zeros_like(p);cross=np.cross(p[tri[:,1]]-p[tri[:,0]],p[tri[:,2]]-p[tri[:,0]])
  for j in range(3):np.add.at(normals,tri[:,j],cross)
  normals/=np.maximum(np.linalg.norm(normals,axis=1)[:,None],1e-8);nn.append(normals)
 frames[name]={'offset':len(allpos),'count':len(out),'length':length,'nearest':True}
 allpos.extend(out);allnorm.extend(nn);reports[name]={'samples':len(out),'corrected_frames':corrected,'largest_projection_step':maxcorrection}
 print('SAFE_CAPE',name,len(out),'corrected',corrected,'remaining',len(failures),flush=True)
pos=np.array(allpos,dtype=np.float32)[:,:,[0,2,1]];pos[:,:,2]*=-1
norm=np.array(allnorm,dtype=np.float32)[:,:,[0,2,1]];norm[:,:,2]*=-1
width=1024;height=math.ceil(len(pos)*N/width)
for name,data in [('cloth_positions.bin',pos),('cloth_normals.bin',norm)]:
 tex=np.zeros((width*height,4),dtype=np.float32);tex[:len(pos)*N,:3]=data.reshape(-1,3);tex[:,3]=1;tex.tofile(OUT/name)
spec['revision']='v6 outer shoulder fixing, soft drape and render-surface clearance'
spec['cloth']={'width':width,'height':height,'vertex_count':N,'frames':frames,'attachment_skin':restparts,'bounds_min':pos.min(axis=(0,1)).tolist(),'bounds_max':pos.max(axis=(0,1)).tolist()}
spec['cape_attachment']='outer left shoulder; actual skin binding; no rigid bridge'
(OUT/'motion_spec.json').write_text(json.dumps(spec,indent=2),encoding='utf-8')
(QA/'render_safe_cape.json').write_text(json.dumps({'clips':reports,'failures':failures},indent=2),encoding='utf-8')
print('RENDER_SAFE_CAPE_READY',len(frames),'failures',failures,flush=True)
assert not failures
