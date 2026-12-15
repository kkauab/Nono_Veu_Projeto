"""Route the free shoulder ribbon around the actual animated arms."""
from pathlib import Path
ROOT=Path(__file__).resolve().parents[3]
source=(ROOT/'tools/blender/senu_quaternius_v5/intersections.py').read_text(encoding='utf-8-sig')
exec(compile(source.split('report={};failed=[];checks=0')[0],str(__file__),'exec'))
report={}
for name in ['daggers_heavy','dodge','daggers_power','death']:
 if '--power-only' in __import__('sys').argv and name!='daggers_power':continue
 e=info['frames'][name];rig.animation_data.action=bpy.data.actions[name];count=e['count'];controls=[];maximum=0
 for i in range(2*(count-1)+1):
  t=e['length']*i/(2*(count-1));value=i*.5
  if e.get('nearest',False):value=math.floor(value+.5)
  j=int(value);p=raw[e['offset']+j].copy()
  if value%1:p=(p+raw[e['offset']+j+1])*.5
  arm=tree_at(t);transform=rig.pose.bones['spine_03'].matrix@rig.data.bones['spine_03'].matrix_local.inverted()
  start=transform@Vector((.18,.11,1.53));end=Vector(p[12]);width=transform.to_3x3()@Vector((.032,0,0))
  back=transform.to_3x3()@Vector((0,1,0));back.normalize()
  chosen=None
  candidates=sorted([(h,side) for h in [.018,.04,.07,.11,.16,.23,.32,.45,.65] for side in [0,.06,-.06,.14,-.14,.25,-.25]],key=lambda x:x[0]*x[0]+x[1]*x[1])
  for height,sideways in candidates:
   control=start.lerp(end,.5)+Vector((0,0,height))+back*sideways
   # The fastening itself sits under the pauldron. Both exposed ribbon spans are tested.
   origin=start.lerp(control,.4)
   points=[origin-width,control-width,control+width,origin+width,control-width,end-width,end+width,control+width]
   ribbon=BVHTree.FromPolygons(points,[(0,1,2),(0,2,3),(4,5,6),(4,6,7)],all_triangles=True)
   if ribbon.overlap(arm):continue
   nearest=10
   for u in [.15,.3,.5,.7,.85]:
    for side in [-1,0,1]:
     q=control.lerp(end,u)+width*side
     hit,normal,index,distance=arm.find_nearest(q);nearest=min(nearest,distance)
   if nearest<.018:continue
   chosen=control;maximum=max(maximum,height);break
  if chosen is None:raise RuntimeError('Ribbon path unavailable '+name+' '+str(t))
  controls.append([chosen.x,chosen.z,-chosen.y])
 e['attachment_controls']=controls
 report[name]={'controls':len(controls),'maximum_lift':maximum}
 print('RIBBON_ROUTED',name,len(controls),'maxlift',maximum,flush=True)
(OUT/'motion_spec.json').write_text(json.dumps(spec,indent=2),encoding='utf-8')
(QA/'ribbon_paths.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print('RIBBON_PATHS_READY',flush=True)
