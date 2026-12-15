import bpy,math
from pathlib import Path
r=Path(__file__).resolve().parents[3]
bpy.ops.wm.open_mainfile(filepath=str(r/'blender/personagens/senu_quaternius_v5/senu.blend'))
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE')
for tr in rig.animation_data.nla_tracks:tr.mute=True
for name,t in [('daggers_light',.17),('dodge',.16)]:
 for copied in [False,True]:
  action=bpy.data.actions[name].copy() if copied else bpy.data.actions[name]
  rig.animation_data.action=action;bpy.context.scene.frame_set(math.floor(t*100),subframe=t*100%1);bpy.context.view_layer.update()
  print('SLOT_TEST',name,copied,'active',rig.animation_data.action_slot,'slots',list(action.slots),'pelvis',list(rig.pose.bones['pelvis'].matrix.translation),'upper',list(rig.pose.bones['upperarm_l'].matrix.translation),flush=True)
  if copied:
   rig.animation_data.action_slot=action.slots[0];bpy.context.view_layer.update()
   print('SLOT_EXPLICIT','pelvis',list(rig.pose.bones['pelvis'].matrix.translation),'upper',list(rig.pose.bones['upperarm_l'].matrix.translation),flush=True)
p=bpy.data.objects['Male_Ranger_Acc_Pauldron']
print('WEIGHT_SUM',[sum(g.weight for g in p.data.vertices[i].groups if p.vertex_groups[g.group].name in rig.data.bones) for i in [598,744,804]],flush=True)
