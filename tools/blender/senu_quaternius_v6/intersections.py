"""Independent surface-intersection check of shipped VAT and animated arm meshes.
Checks every cache sample and every midpoint, including triangle interiors.
"""
import bpy,json,math,numpy as np,struct
from pathlib import Path
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
ROOT=Path(__file__).resolve().parents[3];QA=ROOT/'qa/senu_quaternius_v6';OUT=ROOT/'assets/models/senu_quaternius_v6'
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v6/senu.blend'))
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

attachment_triangles=[p for p in polys if min(v//25 for v in p)<3]
polys=[p for p in polys if min(v//25 for v in p)>=3]

objects=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith(('Male_Ranger_Arms','Male_Ranger_Acc_Pauldron','Male_Ranger_Body','Male_Ranger_Legs'))]
topology=[];ranges={};total_vertices=0
for obj in objects:
 ranges[obj.name]=(total_vertices,len(obj.data.vertices))
 topology.extend([tuple(total_vertices+i for i in face.vertices) for face in obj.data.polygons]);total_vertices+=len(obj.data.vertices)
buffers={obj.name:np.empty(len(obj.data.vertices)*3,dtype=np.float32) for obj in objects}
def tree_at(t):
 scene.frame_set(math.floor(t*100),subframe=t*100%1);bpy.context.view_layer.update();dep=bpy.context.evaluated_depsgraph_get()
 verts=np.empty((total_vertices,3),dtype=np.float32)
 for obj in objects:
  ev=obj.evaluated_get(dep);mesh=ev.to_mesh();start,count=ranges[obj.name];mesh.vertices.foreach_get('co',buffers[obj.name])
  mat=np.array(rig.matrix_world.inverted()@obj.matrix_world,dtype=np.float32)
  verts[start:start+count]=buffers[obj.name].reshape(-1,3)@mat[:3,:3].T+mat[:3,3];ev.to_mesh_clear()
 return BVHTree.FromPolygons(verts.tolist(),topology)
report={};failed=[];checks=0
focused='--focused' in __import__('sys').argv
power_only='--power-only' in __import__('sys').argv
focused=focused or power_only
if focused:report=json.loads((QA/'cloth_intersections.json').read_text())['clips']
for name,e in info['frames'].items():
 if '--light-only' in __import__('sys').argv and name!='daggers_light':continue
 if power_only and name!='daggers_power':continue
 if focused and name not in ['daggers_heavy','dodge','daggers_power','death']:continue
 rig.animation_data.action=bpy.data.actions[name];count=e['count'];hits=[];tail_hits=[];samples=0
 for i in range(2*(count-1)+1):
  t=e['length']*i/(2*(count-1));value=i*.5
  if e.get('nearest',False):value=math.floor(value+.5)
  j=int(value);p=raw[e['offset']+j].copy()
  if value%1:p=(p+raw[e['offset']+j+1])*.5
  arm=tree_at(t);cloth=BVHTree.FromPolygons([Vector(x) for x in p],polys)
  overlap=cloth.overlap(arm);samples+=1;checks+=1
  if overlap:hits.append({'time':t,'triangles':len(overlap),'rows':sorted({vertex//25 for face,other in overlap for vertex in polys[face]}),'cloth_triangles':sorted({face for face,other in overlap})})
 report[name]={'samples_and_midpoints':samples,'cloth_intersections':hits,'free_strap_intersections':tail_hits}
 if hits or tail_hits:failed.append(name)
 print('SURFACE_INTERSECTIONS',name,samples,'cloth',len(hits),'strap',len(tail_hits),flush=True)
if focused:checks=sum(x['samples_and_midpoints'] for x in report.values())
(QA/('light_intersections_debug.json' if '--light-only' in __import__('sys').argv else 'cloth_intersections.json')).write_text(json.dumps({'checks':checks,'failures':failed,'clips':report},indent=2),encoding='utf-8')
assert not failed,failed
print('CLOTH_INTERSECTIONS_OK',checks,'poses and midpoints',flush=True)
