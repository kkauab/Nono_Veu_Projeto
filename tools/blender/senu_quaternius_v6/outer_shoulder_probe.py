import bpy,json
from pathlib import Path
from mathutils import Matrix
r=Path(__file__).resolve().parents[3]
bpy.ops.wm.open_mainfile(filepath=str(r/'blender/personagens/senu_quaternius_v5/senu.blend'))
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE');rig.animation_data.action=None
for tr in rig.animation_data.nla_tracks:tr.mute=True
for b in rig.pose.bones:b.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
o=bpy.data.objects['Male_Ranger_Acc_Pauldron'];ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get());me=ev.to_mesh();mat=rig.matrix_world.inverted()@o.matrix_world
faces=[]
for p in me.polygons:
 pts=[mat@me.vertices[i].co for i in p.vertices];c=sum(pts,pts[0]*0)/len(pts);n=(pts[1]-pts[0]).cross(pts[2]-pts[0]).normalized()
 if c.x>.08 and n.y>.65:faces.append({'index':p.index,'center':list(c),'normal':list(n),'vertices':list(p.vertices)})
faces.sort(key=lambda f:(f['center'][0]-.31)**2+(f['center'][1]-.13)**2+(f['center'][2]-1.46)**2)
(r/'qa/senu_quaternius_v6/shoulder_faces.json').write_text(json.dumps(faces[:10],indent=2))
print('LEFT_BACK_SHOULDER',faces[:3],flush=True)
ev.to_mesh_clear()
