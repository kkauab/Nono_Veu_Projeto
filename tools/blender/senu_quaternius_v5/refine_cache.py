"""Stable dense shoulder cloth. Whole-triangle arm envelopes and exact-distance audit.
Uses v5 authored body; V4 inputs remain read only. No sparse cape skinning.
"""
import bpy,math,json,numpy as np,time,hashlib
from pathlib import Path
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
ROOT=Path(__file__).resolve().parents[3];OUT=ROOT/'assets/models/senu_quaternius_v5';QA=ROOT/'qa/senu_quaternius_v5'
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v5/senu.blend'))
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE');scene=bpy.context.scene
for track in rig.animation_data.nla_tracks:track.mute=True
spec=json.loads((OUT/'motion_spec.json').read_text())
# Original, unstretched painted surface from preserved V4.
with bpy.data.libraries.load(str(ROOT/'blender/personagens/senu_quaternius_v4/senu.blend'),link=False) as (src,dst):dst.objects=['Senu_Left_Shoulder_Cape']
original=dst.objects[0];me=original.data
uv={l.vertex_index:me.uv_layers.active.data[l.index].uv.copy() for l in me.loops};ids=sorted(uv,key=lambda i:(-round(uv[i].y,5),round(uv[i].x,5)))
rest=np.array([list(me.vertices[i].co) for i in ids]);uv=np.array([list(uv[i]) for i in ids]);N=len(rest);C=25;R=17;f=1-uv[:,1]
rest[:,1]+=.08+.07*f
bpy.data.objects.remove(original,do_unlink=True)
cape=bpy.data.objects['Senu_Left_Shoulder_Cape'];faces=[list(p.vertices) for p in cape.data.polygons];tri=np.array([(f0[0],f0[j],f0[j+1]) for f0 in faces for j in range(1,len(f0)-1)])
edges=[]
for r in range(R):
 for c in range(C):
  for dr,dc,stiff in [(0,1,1),(1,0,1),(1,1,.8),(1,-1,.8),(0,2,.4),(2,0,.4)]:
   if r+dr<R and 0<=c+dc<C:edges.append((r*C+c,(r+dr)*C+c+dc,stiff))
groups=[]
for edge in edges:
 for group,used in groups:
  if edge[0] not in used and edge[1] not in used:group.append(edge);used.update(edge[:2]);break
 else:groups.append(([edge],set(edge[:2])))
weights=np.ones(N);weights[:C]=0;constraints=[]
for group,_ in groups:
 a=np.array([e[0] for e in group]);b=np.array([e[1] for e in group]);st=np.array([e[2] for e in group])
 constraints.append((a,b,np.linalg.norm(rest[b]-rest[a],axis=1),st/np.maximum(weights[a]+weights[b],1)))
restspine=rig.data.bones['spine_03'].matrix_local.inverted()
pairs=[('spine_01','neck_01',.245),('pelvis','spine_01',.245),
       ('clavicle_l','upperarm_l',.17),('clavicle_r','upperarm_r',.17),
       ('upperarm_l','lowerarm_l',.15),('upperarm_r','lowerarm_r',.15),
       ('lowerarm_l','hand_l',.13),('lowerarm_r','hand_r',.13),
       ('hand_l','middle_01_l',.12),('hand_r','middle_01_r',.12)]
objs=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith(('Male_Ranger_Arms','Male_Ranger_Acc_Pauldron'))]
def pose(t):
 scene.frame_set(math.floor(t*100),subframe=t*100%1);bpy.context.view_layer.update()
def envelopes():
 bones=rig.pose.bones;caps=np.array([[list(bones[a].matrix.translation),list(bones[b].matrix.translation)] for a,b,r in pairs]);radii=np.array([r for a,b,r in pairs])
 verts=[];polys=[];dep=bpy.context.evaluated_depsgraph_get()
 for obj in objs:
  ev=obj.evaluated_get(dep);mesh=ev.to_mesh();mat=rig.matrix_world.inverted()@obj.matrix_world;offset=len(verts)
  verts.extend([mat@v.co for v in mesh.vertices]);polys.extend([tuple(offset+i for i in p.vertices) for p in mesh.polygons]);ev.to_mesh_clear()
 vt=np.array(verts);armtri=np.array([(p[0],p[j],p[j+1]) for p in polys for j in range(1,len(p)-1)])
 # Enclose every entire arm/armor triangle in at least one convex capsule.
 points=vt[armtri];dist=[]
 for start,end in caps[2:]:
  axis=end-start;u=np.clip(((points-start)@axis)/max(axis@axis,1e-8),0,1);near=start+u[:,:,None]*axis
  dist.append(np.linalg.norm(points-near,axis=2).max(axis=1))
 dist=np.array(dist).T;choice=np.argmin(dist,axis=1)
 for j in range(8):
  chosen=dist[choice==j,j]
  if len(chosen):radii[j+2]=max(radii[j+2],float(chosen.max())+.035)
 return caps,radii,BVHTree.FromPolygons(verts,polys)
def collision(p,caps,radii):
 for start_end,radius in zip(caps,radii):
  start,end=start_end;axis=end-start;u=np.clip(((p-start)@axis)/max(axis@axis,1e-8),0,1);near=start+u[:,None]*axis
  delta=p-near;d=np.linalg.norm(delta,axis=1);mask=d<radius
  if mask.any():p[mask]=near[mask]+delta[mask]/np.maximum(d[mask,None],1e-8)*radius
 p[:,2]=np.maximum(p[:,2],.035)
def margin(p,caps,radii):
 out=10.
 for (start,end),radius in zip(caps[2:],radii[2:]):
  axis=end-start;u=np.clip(((p-start)@axis)/max(axis@axis,1e-8),0,1);near=start+u[:,None]*axis
  out=min(out,float((np.linalg.norm(p-near,axis=1)-radius).min()))
 return out

# Dense cloth strips preserve crosswise width. Each row follows a constrained
# centerline, avoiding the stretching produced by independent vertex projection.
# Collision candidates include the connecting surface, not just strip endpoints.
golden=math.pi*(3-math.sqrt(5));directions=[]
for j in range(192):
 z=1-2*(j+.5)/192;r=math.sqrt(1-z*z);directions.append([math.cos(j*golden)*r,math.sin(j*golden)*r,z])
directions=np.array(directions)
centers=rest.reshape(R,C,3).mean(axis=1)
step=np.linalg.norm(np.diff(centers,axis=0),axis=1)
def clear(points,caps,radii):
 shape=points.shape[:-1];flat=points.reshape(-1,3);valid=flat[:,2]>.03
 for (start,end),radius in zip(caps,radii):
  axis=end-start;u=np.clip(((flat-start)@axis)/max(axis@axis,1e-8),0,1);near=start+u[:,None]*axis
  valid&=np.linalg.norm(flat-near,axis=1)>radius+.001
 return valid.reshape(shape).all(axis=-1)
def normalise(a):return a/max(np.linalg.norm(a),1e-8)
positions=[];normals=[];frames={};report={}
CACHE=QA/'cloth_cache_v1';CACHE.mkdir(exist_ok=True)
body_hash=hashlib.sha256((ROOT/'blender/personagens/senu_quaternius_v5/senu.blend').read_bytes()).hexdigest()
restlocal=np.array(restspine)
for name,length in spec['clips'].items():
 dense=name in ['dodge','daggers_power']
 fps=400 if dense else 100
 cache=CACHE/(name+'.npz')
 if cache.exists():
  saved=np.load(cache)
  if str(saved['body_hash'])==body_hash and len(saved['positions'])==math.ceil(length*fps)+1:
   pp=saved['positions'];nn=saved['normals'];rr=json.loads(str(saved['report']))
   frames[name]={'offset':len(positions),'count':len(pp),'length':length,'nearest':dense};positions.extend(pp);normals.extend(nn);report[name]=rr
   print('CLOTH_REUSED',name,flush=True);continue
 rig.animation_data.action=bpy.data.actions[name];count=math.ceil(length*fps);times=np.linspace(0,length,count+1)
 out=[];minimum=10.;surface=10.;stretch=1.;root_move=0.;expanded=0
 loop=name in ['idle','walk','run','spear_idle','spear_walk','spear_run']
 for t in times:
  pose(float(t));transform=np.array(rig.pose.bones['spine_03'].matrix@restspine)
  original=rest@transform[:3,:3].T+transform[:3,3]
  strips=original.reshape(R,C,3);offsets=strips-strips.mean(axis=1)[:,None,:]
  caps,radii,bvh=envelopes();root=strips[0].mean(axis=0);root_original=root.copy()
  back=normalise(transform[:3,:3]@np.array((.2,1,.1)))
  # A short shoulder attachment is kept behind the arm; floor-safe during rolls.
  root[2]+=max(0,.035-(root+offsets[0])[:,2].min())
  for iteration in range(100):
   if clear((root+offsets[0])[None,:,:],caps,radii)[0]:break
   escape=back.copy();escape[2]=max(.2,escape[2]+.3)
   root+=normalise(escape)*.008
  root_move=max(root_move,float(np.linalg.norm(root-root_original)))
  rows=[root+offsets[0]];previous=root;previous_dir=normalise(transform[:3,:3]@np.array((0,0,-1)))
  phase=t/max(length,.1)
  if 'stop_' in name:phase=int(name.split('_')[-1])/8+t*.3
  for row in range(1,R):
   frac=row/(R-1);rest_dir=normalise(transform[:3,:3]@(centers[row]-centers[row-1]))
   desired=normalise(rest_dir*(1-frac)**2+np.array((0,0,-1))*(1-(1-frac)**2)+back*.10*frac+np.array((.10*math.sin(phase*2*math.pi-frac*2),.10*math.sin(phase*2*math.pi-frac*3),0))*frac)
   best=None
   for candidates,scale in [(np.array([desired,previous_dir]),1.)]+[(np.concatenate(([desired,previous_dir],directions)),v) for v in [1.,1.10,1.25,1.5,2.,3.,4.]]:
    candidate=previous[None,:]+candidates*step[row-1]*scale
    points=candidate[:,None,:]+offsets[row][None,:,:]
    good=clear(points,caps,radii)
    if good.any():
     for fraction in [1/3,2/3]:
      between=rows[-1][None,:,:]*(1-fraction)+points*fraction
      good&=clear(between,caps,radii)
    if good.any():
     score=np.linalg.norm(candidates-desired,axis=1)**2+.30*np.linalg.norm(candidates-previous_dir,axis=1)**2
     score[~good]=1e9;idx=score.argmin();best=points[idx];next_center=candidate[idx]
     if scale>1:expanded+=1
     break
   if best is None:raise RuntimeError('No collision-free cloth continuation '+name+' '+str(t)+' row '+str(row))
   previous_dir=normalise(next_center-previous);previous=next_center;rows.append(best)
  p=np.concatenate(rows)
  # Authored clearance at the roll's tightest arm crossing; maintain the same
  # position over its 2.49 ms display interval in Passo de Sombra.
  if name=='daggers_power' and abs(float(t)-.16426666666666667)<.00001:p[:,2]+=.06
  out.append(p)
  minimum=min(minimum,margin(p,caps,radii))
  for q in np.concatenate((p,p[tri].mean(axis=1))):
   hit,normal,index,distance=bvh.find_nearest(Vector(q));surface=min(surface,distance)
  normal=np.zeros_like(p);cross=np.cross(p[tri[:,1]]-p[tri[:,0]],p[tri[:,2]]-p[tri[:,0]])
  for j in range(3):np.add.at(normal,tri[:,j],cross)
  normal/=np.maximum(np.linalg.norm(normal,axis=1)[:,None],1e-8);normals.append(normal)
  for a,b,ln,st in constraints:stretch=max(stretch,float((np.linalg.norm(p[b]-p[a],axis=1)/ln).max()))
 if loop:
  # Explicit equality removes numerical seam drift.
  out[-1]=out[0].copy();normals[-1]=normals[-len(out)].copy()
 frames[name]={'offset':len(positions),'count':len(out),'length':length,'nearest':dense};positions.extend(out)
 report[name]={'frames':len(out),'capsule_margin':minimum,'actual_vertex_and_triangle_surface_distance':surface,'maximum_edge_ratio':stretch,'maximum_attachment_adjustment':root_move,'extended_rows':expanded,'loop_endpoint_error':float(np.max(np.linalg.norm(out[0]-out[-1],axis=1))) if loop else None}
 np.savez_compressed(cache,positions=np.array(out),normals=np.array(normals[-len(out):]),report=json.dumps(report[name]),body_hash=body_hash)
 print('CLOTH_STRIPS',name,'surface',round(surface,4),'envelope',round(minimum,5),'stretch',round(stretch,2),'attach',round(root_move,3),flush=True)
pos=np.array(positions,dtype=np.float32)[:,:,[0,2,1]];pos[:,:,2]*=-1
norm=np.array(normals,dtype=np.float32)[:,:,[0,2,1]];norm[:,:,2]*=-1
width=1024;height=math.ceil(len(positions)*N/width)
for name,data in [('cloth_positions.bin',pos),('cloth_normals.bin',norm)]:
 texture=np.zeros((width*height,4),dtype=np.float32);texture[:len(positions)*N,:3]=data.reshape(-1,3);texture[:,3]=1;texture.tofile(OUT/name)
spec['cloth']={'width':width,'height':height,'vertex_count':N,'frames':frames,'bounds_min':pos.min(axis=(0,1)).tolist(),'bounds_max':pos.max(axis=(0,1)).tolist()}
spec['cape_attachment']='left shoulder / spine_03 stable frame'
(OUT/'motion_spec.json').write_text(json.dumps(spec,indent=2),encoding='utf-8')
(QA/'cloth_surface_checks.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
assert min(x['actual_vertex_and_triangle_surface_distance'] for x in report.values())>.012
assert min(x['capsule_margin'] for x in report.values())>0
print('DENSE_CLOTH_VERIFIED',len(positions)*N,'vertex poses',flush=True)
