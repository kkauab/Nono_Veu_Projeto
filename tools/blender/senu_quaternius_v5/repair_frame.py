"""Add clearance to a held cloth frame over its entire display interval."""
from pathlib import Path
ROOT=Path(__file__).resolve().parents[3]
source=(ROOT/'tools/blender/senu_quaternius_v5/intersections.py').read_text(encoding='utf-8-sig')
exec(compile(source.split('report={};failed=[];checks=0')[0],str(__file__),'exec'))
name='daggers_power';e=info['frames'][name];rig.animation_data.action=bpy.data.actions[name];length=e['length'];count=e['count']
fail=json.loads((QA/'cloth_intersections.json').read_text())['clips'][name]['cloth_intersections']
fixed=[]
for issue in fail:
 index=math.floor(issue['time']/length*(count-1)+.5);dt=length/(count-1)
 p=raw[e['offset']+index].copy();trees=[tree_at(dt*(index+u)) for u in [-.5,-.25,0,.25,.5]]
 scene.frame_set(math.floor(index*dt*100),subframe=index*dt*100%1);bpy.context.view_layer.update()
 back=rig.pose.bones['spine_03'].matrix.to_3x3()@Vector((.2,1,.2));back.normalize()
 vectors=[Vector((0,0,1)),back,Vector((1,0,0)),Vector((-1,0,0)),Vector((0,1,0)),Vector((0,-1,0))]
 chosen=None
 for distance in [.025,.04,.06,.09,.12]:
  for direction in vectors:
   delta=direction*distance;q=p+np.array(delta)
   if q[:,2].min()<.03:continue
   test=BVHTree.FromPolygons([Vector(v) for v in q],polys)
   if all(not test.overlap(tree) for tree in trees):chosen=q;break
  if chosen is not None:break
 if chosen is None:raise RuntimeError('Frame correction unavailable')
 raw[e['offset']+index]=chosen;fixed.append({'frame':index,'display_interval':[dt*(index-.5),dt*(index+.5)],'translation':list(delta)})
 # Preserve the deterministic producer cache too.
 cache_path=QA/'cloth_cache_v1'/(name+'.npz');saved=np.load(cache_path);values={k:saved[k] for k in saved.files};values['positions'][index]=chosen;np.savez_compressed(cache_path,**values)
data=np.fromfile(OUT/'cloth_positions.bin',dtype=np.float32).reshape(-1,4)
converted=raw[:,:,[0,2,1]].copy();converted[:,:,2]*=-1;data[:total*N,:3]=converted.reshape(-1,3);data.tofile(OUT/'cloth_positions.bin')
(QA/'cloth_frame_correction.json').write_text(json.dumps(fixed,indent=2),encoding='utf-8')
print('CLOTH_FRAME_CLEARANCE_READY',fixed,flush=True)
