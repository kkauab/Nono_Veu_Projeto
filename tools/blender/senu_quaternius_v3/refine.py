"""Refine only hair/headband and cape. Keep all 65 body curves and equipment.
Cloth is simulated offline into a 3-column / 4-segment skin, not a rigid flap.
"""
import bpy,bmesh,math,json
from pathlib import Path
from mathutils import Matrix,Vector
ROOT=Path(__file__).resolve().parents[3]
OUT=ROOT/'assets/models/senu_quaternius_v3';QA=ROOT/'qa/senu_quaternius_v3'
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v2/senu.blend'))
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene;scene.render.fps=100
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE')
for track in rig.animation_data.nla_tracks:track.mute=True
spec=json.loads((ROOT/'assets/models/senu_quaternius_v2/motion_spec.json').read_text())
actions={name:bpy.data.actions[name] for name in spec['clips']}
def frame_at(value):scene.frame_set(math.floor(value),subframe=value%1);bpy.context.view_layer.update()
body_names=[b.name for b in rig.data.bones if not b.name.startswith('cape_')]
samples={}
for name,action in actions.items():
    rig.animation_data.action=action
    duration=spec['clips'][name];count=round(duration*100)
    rows=[]
    for i in range(count+1):
        frame=duration*100*i/count;frame_at(frame)
        rows.append({'frame':frame,'chest':rig.pose.bones['spine_03'].matrix.copy(),
                     'lower':rig.pose.bones['spine_01'].matrix.translation.copy(),
                     'upper':rig.pose.bones['neck_01'].matrix.translation.copy(),
                     'pelvis':rig.pose.bones['pelvis'].matrix.translation.copy()})
    samples[name]=rows
rig.animation_data.action=None
for b in rig.pose.bones:b.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
cloth=bpy.data.objects['Senu_Hair_Band_Scarf_Cape']
cape_mat=next(m for m in cloth.data.materials if 'painted_teal_cape' in m.name)
# Extract the original painted UV grid, subdividing its surface without changing
# the hand-painted trim. Scarf is kept in the old object, hair/band replaced.
cape=cloth.copy();cape.data=cloth.data.copy();bpy.context.collection.objects.link(cape)
cape.name='Senu_Soft_Cape'
def filter_faces(obj,predicate):
    bm=bmesh.new();bm.from_mesh(obj.data)
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if not predicate(obj.data.materials[f.material_index].name)],context='FACES')
    bm.to_mesh(obj.data);bm.free();obj.data.update()
filter_faces(cape,lambda name:'painted_teal_cape' in name)
filter_faces(cloth,lambda name:'teal' in name and 'painted_teal_cape' not in name)
cloth.name='Senu_Scarf'
bm=bmesh.new();bm.from_mesh(cape.data)
bmesh.ops.subdivide_edges(bm,edges=list(bm.edges),cuts=1,use_grid_fill=True)
bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(cape.data);bm.free();cape.data.update()
uv_by_vertex={}
for loop in cape.data.loops:uv_by_vertex[loop.vertex_index]=Vector(cape.data.uv_layers.active.data[loop.index].uv)
used=set(uv_by_vertex)
# Pin the upper edge behind the back, with a soft curved shoulder line.
for i in used:
    uv=uv_by_vertex[i];f=1-uv.y
    cape.data.vertices[i].co.y+=.095*(1-f)**2
def surface(u,f):
    # Actual grid includes the asymmetric torn hem. Nearest grid sample at the
    # four segment boundaries gives an exact bind point on that surface.
    key=min(used,key=lambda i:(uv_by_vertex[i].x-u)**2+(1-uv_by_vertex[i].y-f)**2)
    return cape.data.vertices[key].co.copy()
rest_nodes=[[surface(u,j/4) for j in range(5)] for u in [0,.5,1]]
for column in rest_nodes:
    # Mild initial folds rather than three flat rigid panels.
    for j,p in enumerate(column):p.y+=.012*math.sin(j*1.7)
bpy.context.view_layer.objects.active=rig;rig.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
for name in ['cape_l','cape_r']:
    if name in rig.data.edit_bones:rig.data.edit_bones.remove(rig.data.edit_bones[name])
for c in range(3):
    for j in range(4):
        b=rig.data.edit_bones.new('cape_%d_%d'%(c,j));b.head=rest_nodes[c][j];b.tail=rest_nodes[c][j+1]
        b.parent=rig.data.edit_bones['spine_03' if j==0 else 'cape_%d_%d'%(c,j-1)]
bpy.ops.object.mode_set(mode='OBJECT')
cape.vertex_groups.clear()
for c in range(3):
    for j in range(4):cape.vertex_groups.new(name='cape_%d_%d'%(c,j))
for i in used:
    uv=uv_by_vertex[i];x=max(0,min(2,uv.x*2));y=max(0,min(3,(1-uv.y)*4-.5))
    a=min(1,math.floor(x));b=min(2,a+1);t=x-a
    j=min(2,math.floor(y));k=min(3,j+1);s=y-j
    weights={}
    for c,w in [(a,1-t),(b,t)]:
        for row,v in [(j,1-s),(k,s)]:weights[(c,row)]=weights.get((c,row),0)+w*v
    pinned=max(0,min(1,(.30-(1-uv.y))/.30))
    combined={'cape_%d_%d'%key:w*(1-pinned) for key,w in weights.items()}
    if pinned>0:combined['spine_03']=pinned
    combined=dict(sorted(combined.items(),key=lambda item:item[1],reverse=True)[:4])
    total=sum(combined.values())
    if 'spine_03' not in cape.vertex_groups:cape.vertex_groups.new(name='spine_03')
    for name,w in combined.items():
        if w>1e-8:cape.vertex_groups[name].add([i],w/total,'REPLACE')
rest={b.name:b.matrix_local.copy() for b in rig.data.bones}

# A fitted scalp and swept locks replace the old oversized sphere clusters.
def linear(c):return c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4
def material(name,color):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*[linear(c) for c in color],1)
    bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=m.diffuse_color;bs.inputs['Roughness'].default_value=.93
    return m
hair_mats=[material('Hair_v3_dark',(.054,.039,.029)),material('Hair_v3_mid',(.077,.052,.034)),material('Hair_v3_highlight',(.105,.070,.043))]
eyebrows=bpy.data.objects['Ranger_Head_Eyebrows'];eyebrows.data.materials.clear();eyebrows.data.materials.append(hair_mats[1])
linen=next(m for m in cloth.data.materials if m.name=='Senu2D_band')
linen_dark=next(m for m in cloth.data.materials if m.name=='Senu2D_band_shadow')
def mesh(name,vertices,faces,mats,indices=None,smooth=True):
    data=bpy.data.meshes.new(name);data.from_pydata(vertices,[],faces);data.update()
    for mat in mats:data.materials.append(mat)
    if indices:
        for p,index in zip(data.polygons,indices):p.material_index=index
    for p in data.polygons:p.use_smooth=smooth
    obj=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(obj)
    obj.parent=rig;obj.matrix_parent_inverse=Matrix.Identity(4)
    group=obj.vertex_groups.new(name='Head');group.add(list(range(len(vertices))),1,'REPLACE')
    mod=obj.modifiers.new('Head_skin','ARMATURE');mod.object=rig
    return obj
vertices=[(-.006,.007,1.844)];faces=[];indices=[];segments=48;rings=8
for ring in range(1,rings+1):
    for i in range(segments):
        phi=i*math.tau/segments
        front=max(0,-math.sin(phi));back=max(0,math.sin(phi))
        distance=math.atan2(math.sin(phi-4.2),math.cos(phi-4.2))
        theta=(1.63-.29*front+.16*back+.12*math.exp(-distance*distance/.045)-.04*front*max(0,math.cos(phi)))*ring/rings
        wave=.004*math.sin(phi*5+ring*.55)*math.sin(theta)**1.5+.007*(ring/rings)**8*math.sin(phi*7+.4)
        vertices.append((-.003+.098*math.sin(theta)*math.cos(phi),.006+.112*math.sin(theta)*math.sin(phi),1.715+.128*math.cos(theta)+wave))
for i in range(segments):faces.append((0,1+i,1+(i+1)%segments));indices.append(1 if i in range(19,30) else 0)
for ring in range(rings-1):
    for i in range(segments):
        a=1+ring*segments+i;b=1+ring*segments+(i+1)%segments
        faces.append((a,a+segments,b+segments,b));indices.append(1 if (i//7+ring//3)%5==0 else 0)
scalp=mesh('Senu_Hair_v3_Scalp',vertices,faces,hair_mats,indices)
# A thin fitted band makes the hairline readable; tails stop above the collar.
verts=[]
for row in range(2):
    for i in range(64):
        phi=i*math.tau/64
        verts.append((.100*math.cos(phi),.006+.115*math.sin(phi),1.756+.004*math.cos(phi)+(row-.5)*.015))
mesh('Senu_Headband_v3',verts,[(i,(i+1)%64,(i+1)%64+64,i+64) for i in range(64)],[linen],smooth=False)
for j in range(2):
    x=-.066-j*.012
    mesh('Senu_Headband_v3_Tail_%d'%j,[(x,.093,1.762),(x+.013,.096,1.76),(x+.006,.140,1.62-j*.025),(x-.008,.136,1.615-j*.025)],[(0,1,2,3)],[linen if j==0 else linen_dark],smooth=False)
lock_obj=mesh('Senu_Headband_v3_Knot',[(-.078,.087,1.775),(-.050,.096,1.77),(-.052,.112,1.749),(-.077,.107,1.748),(-.071,.113,1.765)],[(0,1,4),(1,2,4),(2,3,4),(3,0,4),(0,3,2,1)],[linen_dark],smooth=False)

lengths=[[ (col[j+1]-col[j]).length for j in range(4)] for col in rest_nodes]
widths=[[(rest_nodes[c+1][j]-rest_nodes[c][j]).length for j in range(5)] for c in range(2)]
def smooth(t):t=max(0,min(1,t));return t*t*(3-2*t)
def anchors(row):
    delta=row['chest'] @ rest['spine_03'].inverted()
    return [delta @ rest_nodes[c][0] for c in range(3)]
def initialize(row):
    delta=row['chest'] @ rest['spine_03'].inverted()
    pos=[[delta @ p for p in col] for col in rest_nodes]
    return pos,[[p.copy() for p in col] for col in pos]
def closest(p,a,b):
    d=b-a;t=max(0,min(1,(p-a).dot(d)/max(1e-9,d.length_squared)));return a+d*t
def solve(pos,previous,row,dt,phase,speed):
    fixed=anchors(row);old=[[p.copy() for p in col] for col in pos]
    for c in range(3):
        pos[c][0]=fixed[c]
        for j in range(1,5):
            velocity=(pos[c][j]-previous[c][j])*math.exp(-2.5*dt)
            lift=speed*(.7+ .25*math.sin(phase*math.tau*2-j*.85-c*.7))
            side=speed*.48*math.sin(phase*math.tau*2-j*.95+c*.8)
            acceleration=Vector((side,lift,-9.81))
            pos[c][j]+=velocity+acceleration*(dt*dt)
    for iteration in range(9):
        for c in range(3):
            pos[c][0]=fixed[c]
            for j in range(4):
                d=pos[c][j+1]-pos[c][j];distance=max(1e-8,d.length);change=d*(1-lengths[c][j]/distance)
                if j==0:pos[c][j+1]-=change
                else:pos[c][j]+=change*.5;pos[c][j+1]-=change*.5
        for c in range(2):
            for j in range(1,5):
                d=pos[c+1][j]-pos[c][j];distance=max(1e-8,d.length);change=d*(1-widths[c][j]/distance)
                pos[c][j]+=change*.42;pos[c+1][j]-=change*.42
        for c in range(3):
            for j in range(1,5):
                p=pos[c][j];center=closest(p,row['lower'],row['upper']);d=p-center
                radius=.260 if j<3 else .235
                if d.length<radius:p=center+(d.normalized() if d.length>1e-6 else Vector((0,1,0)))*radius
                # Collision with the hip as well as the floor, including rolls.
                d=p-row['pelvis']
                if d.length<.21:p=row['pelvis']+d.normalized()*.21
                p.z=max(.045,p.z);pos[c][j]=p
    return pos,old
def copy_nodes(nodes):return [[p.copy() for p in col] for col in nodes]
simulated={};states={};periods={}
loop_names=['idle','walk','run','spear_idle','spear_walk','spear_run']
for name in loop_names:
    rows=samples[name]
    gait='walk' if 'walk' in name else ('run' if 'run' in name else 'idle')
    duration=1 if gait=='idle' else spec['stride_px'][gait]/(80 if gait=='walk' else 136)
    periods[name]=duration;dt=duration/(len(rows)-1)
    speed= .13 if gait=='idle' else (4.5 if gait=='walk' else 8.0)
    pos,prev=initialize(rows[0])
    captured=[];history=[]
    for cycle in range(10):
        captured=[];history=[]
        for i,row in enumerate(rows):
            pos,prev=solve(pos,prev,row,dt,i/(len(rows)-1),speed)
            captured.append(copy_nodes(pos));history.append((copy_nodes(pos),copy_nodes(prev)))
    # Close the last few samples into the first while preserving body curves.
    for i in range(max(0,len(rows)-9),len(rows)):
        t=smooth((i-(len(rows)-9))/8)
        for c in range(3):
            for j in range(1,5):captured[i][c][j]=captured[i][c][j].lerp(captured[0][c][j],t)
    simulated[name]=captured;states[name]=history
for name,rows in samples.items():
    if name in simulated:continue
    duration=spec['clips'][name];dt=duration/(len(rows)-1)
    standard='spear_idle' if name.startswith('spear_') else 'idle'
    if 'stop_' in name:
        gait='run' if 'run_' in name else 'walk';prefix='spear_' if name.startswith('spear_') else ''
        index=round(int(name[-2:])/8*(len(states[prefix+gait])-1))
        pos,prev=states[prefix+gait][index];pos=copy_nodes(pos);prev=copy_nodes(prev)
        # Convert the saved gait velocity into the new clip's physical timestep.
        ratio=dt/(periods[prefix+gait]/(len(samples[prefix+gait])-1))
        prev=[[p-(p-q)*ratio for p,q in zip(pc,qc)] for pc,qc in zip(pos,prev)]
    else:
        pos=copy_nodes(simulated[standard][0]);prev=copy_nodes(pos)
    values=[]
    for i,row in enumerate(rows):
        phase=i/(len(rows)-1)
        speed=(8 if 'run_' in name else 4.5)*(1-phase)**2 if 'stop_' in name else (.5+1.8*math.sin(phase*math.pi)**2)
        pos,prev=solve(pos,prev,row,dt,phase,speed)
        current=copy_nodes(pos)
        # Responsive short clips settle into the common idle cape without a pop.
        t=smooth((phase-(.55 if 'stop_' in name else .78))/(.45 if 'stop_' in name else .22))
        if name!='death':
            delta=row['chest'] @ samples[standard][0]['chest'].inverted()
            for c in range(3):
                for j in range(1,5):current[c][j]=current[c][j].lerp(delta @ simulated[standard][0][c][j],t)
        values.append(current)
    simulated[name]=values

# Keep every original body channel, stripping only the two old cape tracks.
for action in actions.values():
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in list(bag.fcurves):
                    if curve.data_path.startswith(('pose.bones["cape_l"]','pose.bones["cape_r"]')):bag.fcurves.remove(curve)
measurements={}
for name,action in actions.items():
    rig.animation_data.action=action
    rows=samples[name];poses=simulated[name]
    max_floor=1e9
    for i,(row,nodes) in enumerate(zip(rows,poses)):
        frame_at(row['frame']);desired={}
        for c in range(3):
            for j in range(4):
                bone='cape_%d_%d'%(c,j);a=nodes[c][j];b=nodes[c][j+1]
                direction=(b-a).normalized();before=(rest_nodes[c][j+1]-rest_nodes[c][j]).normalized()
                q=before.rotation_difference(direction) @ rest[bone].to_quaternion()
                desired[bone]=Matrix.LocRotScale(a,q,Vector((1,1,1)))
                parent='spine_03' if j==0 else 'cape_%d_%d'%(c,j-1)
                parent_pose=row['chest'] if j==0 else desired[parent]
                local=rest[bone].inverted() @ rest[parent] @ parent_pose.inverted() @ desired[bone]
                pb=rig.pose.bones[bone];pb.rotation_mode='QUATERNION';pb.matrix_basis=local
                for prop in ['location','rotation_quaternion','scale']:pb.keyframe_insert(prop,frame=row['frame'],group=bone)
        max_floor=min(max_floor,min(p.z for col in nodes for p in col))
    hem=[nodes[1][-1] for nodes in poses]
    measurements[name]={'hem_span':[max(p[a] for p in hem)-min(p[a] for p in hem) for a in range(3)],'lowest_node':max_floor,'loop_gap':max((poses[-1][c][j]-poses[0][c][j]).length for c in range(3) for j in range(5)) if name in loop_names else None}
rig.animation_data.action=None
for track in rig.animation_data.nla_tracks:track.mute=True
rig.animation_data.action=actions['idle'];frame_at(0);rig.animation_data.action=None
for image in bpy.data.images:
    if image.size[0]:image.pack()
spec.update({'bones':len(rig.data.bones),'revision':'v3 cape and hair only','cape':'offline constrained cloth, 3 columns x 4 segments, gravity, drag, torso/hip/floor collisions','hair':'fitted scalp, swept locks and thin fitted headband','unchanged_body_bones':body_names})
(OUT/'motion_spec.json').write_text(json.dumps(spec,indent=2),encoding='utf-8')
(QA/'cloth_simulation.json').write_text(json.dumps(measurements,indent=2),encoding='utf-8')
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'blender/personagens/senu_quaternius_v3/senu.blend'))
bpy.ops.export_scene.gltf(filepath=str(OUT/'senu.glb'),export_format='GLB',export_animations=True,export_animation_mode='ACTIONS',export_frame_range=False,export_force_sampling=True,export_skins=True,export_yup=True)
print('SENU_CAPE_HAIR_READY',len(rig.data.bones),'bones',len(actions),'clips',flush=True)
