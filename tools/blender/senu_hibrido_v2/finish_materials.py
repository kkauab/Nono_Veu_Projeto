"""Refresh the painted cloth in an already animated source, preserving poses."""
import bpy,sys
from pathlib import Path
sys.dont_write_bytecode=True
root=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(Path(__file__).resolve().parent))
from design import finish_materials, combine_costume, finish_blade
path=root/'blender/personagens/senu_hibrido_v2/senu_hibrido_v2.blend'
bpy.ops.wm.open_mainfile(filepath=str(path))
bpy.context.preferences.filepaths.save_version=0
finish_materials(root)
finish_blade()
combine_costume(bpy.data.objects['Senu_hibrido_rig'])
bpy.ops.wm.save_as_mainfile(filepath=str(path))
bpy.ops.export_scene.gltf(filepath=str(root/'assets/models/senu_hibrido_v2/senu.glb'),export_format='GLB',
                         export_animations=True,export_animation_mode='ACTIONS',export_frame_range=False,
                         export_force_sampling=True,export_skins=True,export_yup=True)
print('SENU_PAINTED_CLOTH_OK')
