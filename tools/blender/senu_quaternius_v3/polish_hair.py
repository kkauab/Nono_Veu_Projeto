import bpy,math
from pathlib import Path
from mathutils import Matrix
root=Path('D:/Nono_Veu')
bpy.ops.wm.open_mainfile(filepath=str(root/'blender/personagens/senu_quaternius_v3/senu.blend'))
bpy.context.preferences.filepaths.save_version=0
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE')
for o in list(bpy.data.objects):
 if o.name.startswith(('Senu_Hair_v3_Fringe_','Senu_Hair_v3_Swept_','Senu_Hair_v3_Temple_')):bpy.data.objects.remove(o,do_unlink=True)
obj=bpy.data.objects['Senu_Hair_v3_Scalp']
mats=list(obj.data.materials)
vertices=[(-.006,.007,1.844)];faces=[];indices=[];segments=48;rings=8
for ring in range(1,rings+1):
 for i in range(segments):
  phi=i*math.tau/segments;front=max(0,-math.sin(phi));back=max(0,math.sin(phi))
  distance=math.atan2(math.sin(phi-4.2),math.cos(phi-4.2))
  theta=(1.63-.29*front+.16*back+.12*math.exp(-distance*distance/.045)-.04*front*max(0,math.cos(phi)))*ring/rings
  wave=.004*math.sin(phi*5+ring*.55)*math.sin(theta)**1.5+.007*(ring/rings)**8*math.sin(phi*7+.4)
  vertices.append((-.003+.098*math.sin(theta)*math.cos(phi),.006+.112*math.sin(theta)*math.sin(phi),1.715+.128*math.cos(theta)+wave))
for i in range(segments):faces.append((0,1+i,1+(i+1)%segments));indices.append(1 if i in range(19,30) else 0)
for ring in range(rings-1):
 for i in range(segments):
  a=1+ring*segments+i;b=1+ring*segments+(i+1)%segments
  faces.append((a,a+segments,b+segments,b));indices.append(1 if (i//7+ring//3)%5==0 else 0)
data=bpy.data.meshes.new('Senu_Hair_v3_Continuous');data.from_pydata(vertices,[],faces);data.update()
for mat in mats:data.materials.append(mat)
for polygon,index in zip(data.polygons,indices):polygon.material_index=index;polygon.use_smooth=True
obj.data=data;obj.vertex_groups.clear();group=obj.vertex_groups.new(name='Head');group.add(list(range(len(vertices))),1,'REPLACE')
bpy.ops.wm.save_as_mainfile(filepath=str(root/'blender/personagens/senu_quaternius_v3/senu.blend'))
bpy.ops.export_scene.gltf(filepath=str(root/'assets/models/senu_quaternius_v3/senu.glb'),export_format='GLB',export_animations=True,export_animation_mode='ACTIONS',export_frame_range=False,export_force_sampling=True,export_skins=True,export_yup=True)
print('HAIR_FINISH_READY',flush=True)
