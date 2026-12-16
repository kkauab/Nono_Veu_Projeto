"""Independent surface-intersection check of shipped VAT and animated arm meshes.
Checks every cache sample and every midpoint, including triangle interiors.
"""
import bpy,json,math,numpy as np
from pathlib import Path
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
ROOT=Path(__file__).resolve().parents[3];QA=ROOT/'qa/senu_quaternius_v5';OUT=ROOT/'assets/models/senu_quaternius_v5'
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v5/senu.blend'))
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE');scene=bpy.context.scene
for tr in rig.animation_data.nla_tracks:tr.mute=True
spec=json.loads((OUT/'motion_spec.json').read_text());info=spec['cloth'];N=info['vertex_count']
total=sum(e['count'] for e in info['frames'].values())
raw=np.fromfile(OUT/'cloth_positions.bin',dtype=np.float32).reshape(-1,4)[:total*N,:3].reshape(total,N,3)
raw=raw[:,:,[0,2,1]].copy();raw[:,:,1]*=-1
cape=bpy.data.objects['Senu_Left_Shoulder_Cape'];polys=[tuple(p.vertices) for p in cape.data.polygons]
objects=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith(('Male_Ranger_Arms','Male_Ranger_Acc_Pauldron'))]
def tree_at(t):
 scene.frame_set(math.floor(t*100),subframe=t*100%1);bpy.context.view_layer.update();dep=bpy.context.evaluated_depsgraph_get();v=[];f=[]
 for obj in objects:
  ev=obj.evaluated_get(dep);mesh=ev.to_mesh();mat=rig.matrix_world.inverted()@obj.matrix_world;offset=len(v)
  v.extend([mat@vert.co for vert in mesh.vertices]);f.extend([tuple(offset+i for i in p.vertices) for p in mesh.polygons]);ev.to_mesh_clear()
 return BVHTree.FromPolygons(v,f)
report={};failed=[];checks=0
focused='--focused' in __import__('sys').argv
power_only='--power-only' in __import__('sys').argv
focused=focused or power_only
if focused:report=json.loads((QA/'cloth_intersections.json').read_text())['clips']
for name,e in info['frames'].items():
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
  if overlap:hits.append({'time':t,'triangles':len(overlap)})
  # The first half is the fastening under the pauldron; audit the free strap tail.
  transform=rig.pose.bones['spine_03'].matrix@rig.data.bones['spine_03'].matrix_local.inverted()
  start=transform@Vector((.18,.11,1.53));end=Vector(p[12]);mid=start.lerp(end,.5)+Vector((0,0,.018))
  if 'attachment_controls' in e:
   curve=e['attachment_controls'];value=t/e['length']*(len(curve)-1);j=int(value);a=Vector(curve[j]);b=Vector(curve[min(j+1,len(curve)-1)])
   mixed=a.lerp(b,value-j);mid=Vector((mixed.x,-mixed.z,mixed.y))
  width=transform.to_3x3()@Vector((.032,0,0))
  tail=BVHTree.FromPolygons([mid-width,end-width,end+width,mid+width],[(0,1,2),(0,2,3)],all_triangles=True)
  overlap=tail.overlap(arm)
  if overlap:tail_hits.append({'time':t,'triangles':len(overlap)})
 report[name]={'samples_and_midpoints':samples,'cloth_intersections':hits,'free_strap_intersections':tail_hits}
 if hits or tail_hits:failed.append(name)
 print('SURFACE_INTERSECTIONS',name,samples,'cloth',len(hits),'strap',len(tail_hits),flush=True)
if focused:checks=sum(x['samples_and_midpoints'] for x in report.values())
(QA/'cloth_intersections.json').write_text(json.dumps({'checks':checks,'failures':failed,'clips':report},indent=2),encoding='utf-8')
assert not failed,failed
print('CLOTH_INTERSECTIONS_OK',checks,'poses and midpoints',flush=True)
