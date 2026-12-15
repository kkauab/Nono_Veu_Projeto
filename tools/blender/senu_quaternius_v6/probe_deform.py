import bpy,math
from pathlib import Path
r=Path(__file__).resolve().parents[3]
bpy.ops.wm.open_mainfile(filepath=str(r/'blender/personagens/senu_quaternius_v5/senu.blend'))
rigs=[o for o in bpy.data.objects if o.type=='ARMATURE']
print('RIGS',[(o.name,len(o.users_collection),o.animation_data.action.name if o.animation_data and o.animation_data.action else None) for o in rigs],flush=True)
obj=bpy.data.objects['Male_Ranger_Acc_Pauldron']
print('MODIFIERS',[(m.name,m.type,m.show_viewport,m.object.name if m.type=='ARMATURE' and m.object else None) for m in obj.modifiers],flush=True)
for rig in rigs:
 if not rig.animation_data:continue
 for tr in rig.animation_data.nla_tracks:tr.mute=True
 rig.animation_data.action=bpy.data.actions['idle']
bpy.context.scene.frame_set(0);bpy.context.view_layer.update()
for state,t in [('idle',0),('daggers_heavy',.24),('dodge',.16)]:
 rig=rigs[0];rig.animation_data.action=bpy.data.actions[state];bpy.context.scene.frame_set(math.floor(t*100),subframe=t*100%1);bpy.context.view_layer.update()
 ev=obj.evaluated_get(bpy.context.evaluated_depsgraph_get());me=ev.to_mesh();mat=rig.matrix_world.inverted()@obj.matrix_world
 print('POSE',state,'bone',list(rig.pose.bones['upperarm_l'].matrix.translation),'vertex',list(mat@me.vertices[629].co),flush=True);ev.to_mesh_clear()
