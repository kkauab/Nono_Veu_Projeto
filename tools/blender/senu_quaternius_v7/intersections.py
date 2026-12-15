"""Independent surface-intersection check of shipped VAT and animated arm meshes.
Checks every cache sample and every midpoint, including triangle interiors.
"""
import bpy,json,math,numpy as np,struct,sys
from pathlib import Path
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
ROOT=Path(__file__).resolve().parents[3];QA=ROOT/'qa/senu_quaternius_v7';OUT=ROOT/'assets/models/senu_quaternius_v7'
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v7/senu.blend'))
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE');scene=bpy.context.scene
for tr in rig.animation_data.nla_tracks:tr.mute=True
spec=json.loads((OUT/'motion_spec.json').read_text());info=spec['cloth'];N=info['vertex_count']
total=sum(e['count'] for e in info['frames'].values())
raw=np.fromfile(OUT/'cloth_positions.bin',dtype=np.float32).reshape(-1,4)[:total*N,:3].reshape(total,N,3)
raw=raw[:,:,[0,2,1]].copy();raw[:,:,1]*=-1
# Decode the exact triangles and vertex IDs used by the GPU renderer.
blob=(OUT/'senu.glb').read_bytes();jsize=struct.unpack_from('<I',blob,12)[0];doc=json.loads(blob[20:20+jsize]);binary=blob[28+jsize:]
def read_accessor(index):
 a=doc['accessors'][index];v=doc['bufferViews'][a['bufferView']];width={'SCALAR':1,'VEC2':2}[a['type']]
 fmt='<'+{5123:'H',5125:'I',5126:'f'}[a['componentType']]*width;stride=v.get('byteStride',struct.calcsize(fmt));offset=v.get('byteOffset',0)+a.get('byteOffset',0)
 return [struct.unpack_from(fmt,binary,offset+i*stride) for i in range(a['count'])]
node=next(n for n in doc['nodes'] if n.get('name')=='Senu_Left_Shoulder_Cape');polys=[]
for prim in doc['meshes'][node['mesh']]['primitives']:
 ids=[round(u[0]*N-.5) for u in read_accessor(prim['attributes']['TEXCOORD_1'])];indices=[x[0] for x in read_accessor(prim['indices'])]
 polys.extend([tuple(ids[j] for j in indices[i:i+3]) for i in range(0,len(indices),3)])

full_cloth=polys
polys=[p for p in polys if min(v//25 for v in p)>=3]

objects=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith(('Male_Ranger_Arms','Male_Ranger_Acc_Pauldron','Male_Ranger_Body','Male_Ranger_Legs'))]
topology=[];arm_topology=[];ranges={};total_vertices=0
for obj in objects:
 ranges[obj.name]=(total_vertices,len(obj.data.vertices))
 faces=[tuple(total_vertices+i for i in face.vertices) for face in obj.data.polygons]
 topology.extend(faces)
 if obj.name.startswith('Male_Ranger_Arms'):arm_topology.extend(faces)
 total_vertices+=len(obj.data.vertices)
buffers={obj.name:np.empty(len(obj.data.vertices)*3,dtype=np.float32) for obj in objects}
def tree_at(t):
 scene.frame_set(math.floor(t*100),subframe=t*100%1);bpy.context.view_layer.update();dep=bpy.context.evaluated_depsgraph_get()
 verts=np.empty((total_vertices,3),dtype=np.float32)
 for obj in objects:
  ev=obj.evaluated_get(dep);mesh=ev.to_mesh();start,count=ranges[obj.name];mesh.vertices.foreach_get('co',buffers[obj.name])
  mat=np.array(rig.matrix_world.inverted()@obj.matrix_world,dtype=np.float32)
  verts[start:start+count]=buffers[obj.name].reshape(-1,3)@mat[:3,:3].T+mat[:3,3];ev.to_mesh_clear()
 vertices=verts.tolist();return BVHTree.FromPolygons(vertices,topology),BVHTree.FromPolygons(vertices,arm_topology)
report={};failed=[];checks=0
review={"idle","run","daggers_light","daggers_heavy","dodge","spear_heavy","spear_power"}
for name,e in info["frames"].items():
 if "--review" in sys.argv and name not in review:continue
 rig.animation_data.action=bpy.data.actions[name];count=e["count"];hits=[]
 for i in range(2*(count-1)+1):
  t=e["length"]*i/(2*(count-1));body,arm=tree_at(t)
  for index in {i//2,(i+1)//2}:
   points=raw[e["offset"]+index].tolist()
   skirt=BVHTree.FromPolygons(points,polys,all_triangles=True)
   fabric=BVHTree.FromPolygons(points,full_cloth,all_triangles=True)
   free_hits=len(skirt.overlap(body))
   arm_hits=len(fabric.overlap(arm))
   checks+=1
   if free_hits or arm_hits:hits.append({"time":t,"frame":index,"free_fabric":free_hits,"arm":arm_hits})
 report[name]=hits
 if hits:failed.append(name)
 print("SURFACE_INTERSECTIONS",name,"overlaps",len(hits),flush=True)
(QA/"cloth_intersections.json").write_text(json.dumps({"checks":checks,"failures":failed,"clips":report},indent=2),encoding="utf-8")
if failed:raise RuntimeError(failed)
print("CLOTH_INTERSECTIONS_OK",checks,"held poses against body and arms",flush=True)

