import bpy
from pathlib import Path
ROOT=Path(__file__).resolve().parents[3]
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v5/senu.blend'))
bpy.context.preferences.filepaths.save_version=0
cape=bpy.data.objects['Senu_Left_Shoulder_Cape']
slot=next(i for i,m in enumerate(cape.data.materials) if m.name=='Senu2D_painted_teal_cape')
for p in cape.data.polygons:p.material_index=slot
cape.data.uv_layers.active_index=0
cape.data.uv_layers[0].active_render=True
# Dense cache supplies motion. Keep a clean, painted rest surface in the source.
with bpy.data.libraries.load(str(ROOT/'blender/personagens/senu_quaternius_v4/senu.blend'),link=False) as (src,dst):dst.objects=['Senu_Left_Shoulder_Cape']
o=dst.objects[0];uv={l.vertex_index:o.data.uv_layers.active.data[l.index].uv.copy() for l in o.data.loops}
ids=sorted(uv,key=lambda i:(-round(uv[i].y,5),round(uv[i].x,5)))
for v,i in zip(cape.data.vertices,ids):v.co=o.data.vertices[i].co;v.co.y+=.14+.07*(1-uv[i].y)
bpy.data.objects.remove(o,do_unlink=True)
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v5/senu.blend'))
bpy.ops.export_scene.gltf(filepath=str(ROOT/'assets/models/senu_quaternius_v5/senu.glb'),export_format='GLB',export_animations=True,export_animation_mode='ACTIONS',export_frame_range=False,export_force_sampling=True,export_skins=True,export_yup=True)
print('PAINTED_CAPE_EXPORT_READY',flush=True)
