import bpy,json
from pathlib import Path
root=Path(__file__).resolve().parents[2];source=root/'art/third_party/quaternius_fantasy_standard'
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.scene.render.fps=60
report={}
for label,path in [('ranger',source/'ranger/ranger.gltf'),('base',source/'base/base.gltf'),('animations',source/'animations/UAL1_Standard.glb')]:
    before=set(bpy.data.objects);before_actions=set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=str(path))
    objects=set(bpy.data.objects)-before;rigs=[o for o in objects if o.type=='ARMATURE']
    report[label]={'rigs':[{ 'name':o.name,'scale':list(o.scale),'bones':[{ 'name':b.name,'head':list(b.head_local),'tail':list(b.tail_local)} for b in o.data.bones]} for o in rigs],
                   'meshes':[{ 'name':o.name,'vertices':len(o.data.vertices),'groups':[g.name for g in o.vertex_groups],'materials':[m.name for m in o.data.materials]} for o in objects if o.type=='MESH'],
                   'actions':[{'name':a.name,'range':list(a.frame_range)} for a in set(bpy.data.actions)-before_actions]}
q=root/'qa/quaternius_fantasy_v1';q.mkdir(parents=True,exist_ok=True);(q/'audit.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
for name,data in report.items():print(name,'rigs',[(r['name'],len(r['bones'])) for r in data['rigs']],'meshes',[(m['name'],m['vertices']) for m in data['meshes']],'actions',data['actions'])
