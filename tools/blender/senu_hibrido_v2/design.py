"""Senu costume rebuilt against the current 2D sheets, not the old blockout.
All details are model geometry or original painted material maps. No billboard.
"""
import bpy, math, random, struct, zlib
from pathlib import Path
from mathutils import Vector

def png(path,w,h,rgb):
    def chunk(kind,data):return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
    raw=b''.join(b'\0'+bytes(rgb[y*w*3:(y+1)*w*3]) for y in range(h))
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(raw))+chunk(b'IEND',b''))

def build_character(old,root):
    assign={}
    def linear(c):return c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4
    colors={
      'skin':(.43,.255,.135),'skin_light':(.54,.345,.20),'skin_shadow':(.29,.155,.075),
      'hair':(.045,.032,.022),'hair_light':(.10,.065,.035),'hair_mid':(.07,.045,.025),
      'linen':(.73,.65,.50),'linen_light':(.88,.80,.64),'linen_shadow':(.51,.43,.30),
      'band':(.79,.70,.52),'band_shadow':(.56,.46,.30),
      'teal':(.135,.25,.28),'teal_light':(.23,.36,.38),'teal_dark':(.075,.145,.17),
      'bronze':(.51,.34,.14),'bronze_light':(.76,.56,.25),'gold':(.63,.46,.23),
      'leather':(.22,.12,.06),'leather_light':(.36,.22,.105),'leather_dark':(.105,.06,.035),
      'blade':(.64,.55,.33),'edge':(.86,.76,.49),'eye':(.022,.018,.013),
    }
    mats={}
    for name,rgb in colors.items():
        mat=old.mat('Senu2D_'+name,tuple(linear(c) for c in rgb))
        mat.diffuse_color=(*[linear(c) for c in rgb],1)
        mats[name]=mat
    def bind(o,bone):assign[o.name]=bone;return o
    def orb(name,loc,scale,color,bone,segments=12):return bind(old.orb(name,loc,scale,mats[color],None,segments),bone)
    def box(name,loc,scale,color,bone):return bind(old.box(name,loc,scale,mats[color],None),bone)
    def mesh(name,vertices,faces,color,bone,uv=None):
        o=bind(old.mesh(name,vertices,faces,mats[color] if isinstance(color,str) else color,None),bone)
        if uv:
            layer=o.data.uv_layers.new(name='CostumeUV')
            for loop in o.data.loops:layer.data[loop.index].uv=uv[loop.vertex_index]
        return o
    def line(name,a,b,r,color,bone):
        before=set(bpy.data.objects);old.line(name,a,b,r,mats[color],None)
        return bind(next(iter(set(bpy.data.objects)-before)),bone)
    def cone(name,loc,r,depth,color,bone,top=None,vertices=12):return bind(old.cone(name,loc,r,depth,mats[color],None,top,vertices),bone)

    # Original cloth paint at a deliberate, finite texel density.
    folder=root/'assets/models/senu_hibrido_v2'
    w,h=128,192;rng=random.Random(2102);pixels=[]
    for y in range(h):
        for x in range(w):
            fold=.88+.13*math.cos(x*.21)+.035*math.cos(x*.71)
            grain=1+(rng.random()-.5)*.07
            base=colors['teal']
            if y>h-14 and (x*37+y*19)%31<8:base=colors['teal_dark']
            pixels.extend(round(min(1,max(0,c*fold*grain))*255) for c in base)
    def dot(x,y,c,alpha=1):
        if 0<=x<w and 0<=y<h:
            i=(y*w+x)*3
            for k in range(3):pixels[i+k]=round(pixels[i+k]*(1-alpha)+c[k]*255*alpha)
    def stroke(a,b,c,alpha=.8,width=1):
        n=max(abs(b[0]-a[0]),abs(b[1]-a[1]),1)
        for j in range(n+1):
            x=round(a[0]+(b[0]-a[0])*j/n);y=round(a[1]+(b[1]-a[1])*j/n)
            for dx in range(-width+1,width):
                for dy in range(-width+1,width):dot(x+dx,y+dy,c,alpha)
    gold=colors['gold']
    for inset in [5,10]:
        stroke((inset,10),(inset,h-14),gold,.65)
        stroke((w-1-inset,10),(w-1-inset,h-14),gold,.65)
        for x in range(8,w-12,16):
            stroke((x,h-inset-9),(x+8,h-inset-19),gold,.70)
            stroke((x+8,h-inset-19),(x+16,h-inset-9),gold,.70)
    for y in range(28,h-35,34):
        for x in range(22,w-15,30):
            for a,b in [((x,y-4),(x+3,y)),((x+3,y),(x,y+6)),((x,y+6),(x-3,y)),((x-3,y),(x,y-4))]:stroke(a,b,gold,.60)
    # Weathered hermetic diamond / nested triangles, visible in the back sheet.
    for a,b in [((64,67),(46,98)),((46,98),(81,98)),((81,98),(64,67)),((64,84),(51,108)),((51,108),(77,108)),((77,108),(64,84))]:stroke(a,b,gold,.7)
    cape_path=folder/'cape_painted.png';png(cape_path,w,h,pixels)
    cape_mat=old.mat('Senu2D_painted_teal_cape',(1,1,1))
    image=bpy.data.images.load(str(cape_path));image.pack()
    tex=cape_mat.node_tree.nodes.new('ShaderNodeTexImage');tex.image=image;tex.interpolation='Closest'
    cape_mat.node_tree.links.new(tex.outputs['Color'],cape_mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])

    # Broad fitted chest, short layered linen at the hips: no long conical gown.
    orb('Linen_chest',(0,.005,1.41),(.275,.18,.30),'linen','spine',16)
    mesh('Chest_front_linen',[(-.22,-.173,1.62),(.22,-.173,1.62),(.21,-.20,1.15),(-.22,-.20,1.15)],[(0,1,2,3)],'linen_light','spine')
    cone('Waist_linen',(0,0,1.09),.255,.19,'linen','pelvis',top=.24)
    # Overlapping asymmetric front panels with deep warm folds.
    for j,(x0,x1,z) in enumerate([(-.25,-.08,.70),(-.09,.10,.65),(.09,.26,.73)]):
        mesh('Linen_skirt_panel_%d'%j,[(x0,-.19,1.10),(x1,-.19,1.10),(x1+.025,-.205,z),(x0-.025,-.20,z+.025)],[(0,1,2,3)],'linen_light' if j!=1 else 'linen','pelvis')
        line('Linen_panel_seam_%d'%j,(x0,-.211,1.04),(x0-.025,-.214,z+.04),.006,'linen_shadow','pelvis')
    # Belts create the strong dark horizontal break in the 2D design.
    cone('Leather_waist_belt',(0,0,1.105),.269,.095,'leather','pelvis',vertices=16)
    cone('Belt_edge_top',(0,0,1.145),.273,.012,'leather_light','pelvis',vertices=16)
    cone('Belt_edge_bottom',(0,0,1.065),.273,.012,'leather_dark','pelvis',vertices=16)
    box('Bronze_belt_buckle',(0,-.276,1.105),(.10,.027,.085),'bronze','pelvis')
    box('Belt_buckle_inset',(0,-.294,1.105),(.056,.013,.047),'leather_dark','pelvis')
    for side in [-1,1]:
        box('Travel_pouch_'+str(side),(side*.28,-.025,1.00),(.145,.135,.20),'leather','pelvis')
        box('Pouch_flap_'+str(side),(side*.28,-.100,1.065),(.155,.018,.075),'leather_light','pelvis')
        orb('Pouch_stud_'+str(side),(side*.28,-.114,1.045),(.017,.012,.017),'bronze_light','pelvis',8)
    # Two crossing straps, partly covered by the scarf as in the current sprite.
    for side in [-1,1]:
        a=(side*.19,-.195,1.56);b=(-side*.17,-.22,1.13)
        d=Vector((.025,0,0))
        mesh('Chest_cross_strap_'+str(side),[tuple(Vector(a)-d),tuple(Vector(a)+d),tuple(Vector(b)+d),tuple(Vector(b)-d)],[(0,1,2,3)],'leather','spine')
        line('Strap_stitch_'+str(side),(a[0]-.012,-.226,a[2]-.04),(b[0]-.012,-.237,b[2]+.02),.004,'leather_light','spine')

    # Full blue-grey scarf, resting over both shoulders, with three readable folds.
    cone('Scarf_neck',(0,-.015,1.735),.145,.17,'teal','spine',top=.125,vertices=16)
    scarf=[(-.34,-.07,1.72),(-.18,-.235,1.77),(.18,-.235,1.77),(.34,-.07,1.70),(.22,-.265,1.50),(.015,-.298,1.36),(-.22,-.263,1.48)]
    mesh('Broad_teal_scarf',scarf,[(0,1,6),(1,2,5,6),(2,3,4,5),(6,5,4)],'teal','spine')
    for i,(z,depth,width) in enumerate([(1.68,-.278,.23),(1.58,-.293,.19),(1.48,-.302,.12)]):
        line('Scarf_fold_%d'%i,(-width,depth+.025,z+.035),(0,depth,z-.025),.014,'teal_light','spine')
        line('Scarf_fold_r_%d'%i,(0,depth,z-.025),(width,depth+.025,z+.035),.012,'teal_dark','spine')

    # Cape is broad, long and asymmetric. Grid/UVs carry the actual painted trim.
    verts=[];uv=[];nx,ny=12,8
    for row in range(ny+1):
        v=row/ny
        for col in range(nx+1):
            u=col/nx
            width=.52*(1-v)+.30*v
            x=(u*2-1)*width
            bottom=[.33,.29,.37,.24,.31,.27,.36,.30,.40,.29,.39,.32,.43][col]
            z=bottom*(1-v)+1.70*v
            y=.68*(1-v)+.10*v +.075*math.sin(u*math.pi*5)*(1-v)
            if col<3:y-=.20*(1-v)*(1-col/3)
            verts.append((x,y,z));uv.append((u,v))
    faces=[]
    for row in range(ny):
        for col in range(nx):
            i=row*(nx+1)+col;faces.append((i,i+1,i+nx+2,i+nx+1))
    cloak=mesh('Long_tattered_embroidered_cape',verts,faces,cape_mat,'cape',uv)
    # glTF materials are double sided; a worn hem stays visible while turning.
    cape_mat.use_backface_culling=False
    # More substantial neck and expressive young face; hair does not cover it.
    cone('Neck',(0,-.015,1.795),.095,.16,'skin','head')
    orb('Head',(0,-.015,1.985),(.185,.176,.245),'skin','head',16)
    orb('Jaw',(0,-.073,1.875),(.135,.125,.105),'skin','head',12)
    for side in [-1,1]:
        orb('Ear_'+str(side),(side*.18,-.01,1.98),(.031,.043,.058),'skin_light','head',10)
        orb('Eye_socket_'+str(side),(side*.066,-.176,2.022),(.040,.015,.025),'skin_shadow','head',10)
        box('Eye_'+str(side),(side*.066,-.193,2.025),(.029,.012,.013),'eye','head')
        line('Eyebrow_'+str(side),(side*.033,-.188,2.066),(side*.101,-.181,2.075),.009,'hair','head')
        orb('Cheek_'+str(side),(side*.11,-.142,1.96),(.054,.035,.045),'skin_light','head',10)
    mesh('Nose',[(-.023,-.174,2.035),(.023,-.174,2.035),(.034,-.205,1.965),(0,-.236,1.977),(-.032,-.205,1.965)],[(0,1,3),(1,2,3),(0,3,4),(4,3,2)],'skin_light','head')
    box('Mouth',(0,-.186,1.905),(.058,.012,.010),'skin_shadow','head')
    orb('Chin',(0,-.139,1.868),(.066,.036,.033),'skin_light','head',10)
    # Dark, wavy crown and side-swept fringe. Narrow linen band, never a cap.
    orb('Hair_crown',(0,.012,2.135),(.207,.19,.147),'hair','head',16)
    for i in range(15):
        a=i*math.tau/15
        x=.165*math.cos(a);y=.015+.15*math.sin(a)
        z=2.133+(.012 if i%3==0 else -.005)
        orb('Hair_wave_%02d'%i,(x,y,z),(.071,.065,.083),'hair_mid' if i%4==0 else 'hair','head',8)
    # A diagonal fringe crosses the top of the band, leaving brows visible.
    for i in range(6):
        x=-.14+i*.052
        orb('Hair_fringe_%02d'%i,(x,-.151,2.137-i*.010),(.051,.056,.058),'hair_light' if i==2 else 'hair','head',8)
    # Raised cream ribbon follows the scalp at the temples, beneath the fringe.
    for i in range(24):
        a=i*math.tau/24;b=(i+1)*math.tau/24
        p=(.202*math.cos(a),.012+.183*math.sin(a),2.104+.018*math.cos(a))
        q=(.202*math.cos(b),.012+.183*math.sin(b),2.104+.018*math.cos(b))
        line('Thin_linen_headband_%02d'%i,p,q,.018,'band','head')
    orb('Headband_knot',(-.14,.153,2.10),(.055,.042,.04),'band_shadow','head',8)
    for j in range(2):
        x=-.15-j*.04
        mesh('Headband_tail_%d'%j,[(x,.16,2.10),(x+.043,.17,2.10),(x+.003,.28,1.79-j*.07),(x-.035,.25,1.75-j*.07),(x-.04,.22,1.83)],[(0,1,2,3,4)],'band','head')
        line('Headband_tail_fold_%d'%j,(x+.008,.18,2.06),(x-.012,.273,1.80-j*.07),.004,'band_shadow','head')

    rest={'pelvis':((0,0,.97),(0,0,1.17),None),'spine':((0,0,1.17),(0,0,1.70),'pelvis'),
          'head':((0,0,1.70),(0,0,2.22),'spine'),'cape':((0,.1,1.67),(0,.3,.50),'spine')}
    for side,label in [(-1,'L'),(1,'R')]:
        hip=(side*.145,0,.97);knee=(side*.145,-.08,.49);ankle=(side*.145,0,.055)
        sh=(side*.29,0,1.67);el=(side*.38,-.07,1.36);hand=(side*.43,-.18,1.06)
        rest.update({f'thigh.{label}':(hip,knee,'pelvis'),f'shin.{label}':(knee,ankle,f'thigh.{label}'),
                     f'foot.{label}':(ankle,(side*.145,-.19,.055),f'shin.{label}'),f'upper_arm.{label}':(sh,el,'spine'),
                     f'forearm.{label}':(el,hand,f'upper_arm.{label}'),f'hand.{label}':(hand,(side*.43,-.27,1.06),f'forearm.{label}')})
        # Puffy white trousers, articulated below the waist, tucked into boots.
        orb('Loose_linen_trousers_'+label,(side*.15,-.005,.74),(.16,.16,.285),'linen_light','thigh.'+label,16)
        for j in range(3):
            x=side*.145+(j-1)*.055
            line('Trouser_fold_'+label+str(j),(x,-.143,.89),(x+(j-1)*.02,-.134,.55),.009,'linen' if j!=1 else 'linen_shadow','thigh.'+label)
        # Large leather boots and wrapped shafts: brown, not white greaves.
        line('Boot_shaft_'+label,knee,ankle,.100,'leather','shin.'+label)
        orb('Boot_toe_'+label,(side*.145,-.095,.073),(.118,.185,.083),'leather','foot.'+label,12)
        orb('Boot_sole_'+label,(side*.145,-.095,.023),(.122,.19,.023),'leather_dark','foot.'+label,12)
        line('Boot_toe_seam_'+label,(side*.145-.07,-.216,.085),(side*.145+.07,-.216,.085),.009,'leather_light','foot.'+label)
        for j,z in enumerate([.13,.21,.30,.39,.46]):
            cone('Boot_wrap_'+label+str(j),(side*.145,-.015,z),.105,.025,'leather_light' if j%2==0 else 'leather_dark','shin.'+label,vertices=12)
        box('Boot_buckle_'+label,(side*.145+.09,-.025,.35),(.023,.060,.045),'bronze','shin.'+label)
        # Both small bronze shoulder plates, layered linen sleeve and long bracer.
        line('Linen_sleeve_'+label,sh,el,.11,'linen_light','upper_arm.'+label)
        orb('Bronze_pauldron_'+label,(side*.31,.005,1.65),(.17,.165,.12),'bronze','upper_arm.'+label,12)
        orb('Pauldron_raised_plate_'+label,(side*.32,-.025,1.69),(.14,.135,.075),'bronze_light','upper_arm.'+label,12)
        line('Sleeve_hem_'+label,(side*.35,-.10,1.43),(side*.44,-.08,1.44),.024,'linen_shadow','upper_arm.'+label)
        line('Forearm_'+label,el,hand,.073,'skin','forearm.'+label)
        a=Vector(el).lerp(Vector(hand),.18);b=Vector(el).lerp(Vector(hand),.88)
        line('Leather_bracer_'+label,a,b,.081,'leather','forearm.'+label)
        for j in range(4):
            t=.27+j*.16;c=Vector(el).lerp(Vector(hand),t)
            line('Bracer_lacing_'+label+str(j),c+Vector((-.04,-.06,0)),c+Vector((.04,-.06,.01)),.008,'leather_light','forearm.'+label)
        orb('Palm_'+label,hand,(.069,.075,.073),'skin','hand.'+label)
        for j in range(4):orb('Curled_finger_'+label+str(j),(hand[0]+.045,hand[1]-.032+j*.021,hand[2]),(.031,.012,.037),'skin_light','hand.'+label,8)
        orb('Thumb_'+label,(hand[0]-.03,hand[1]-.02,hand[2]+.035),(.028,.04,.025),'skin_light','hand.'+label,8)

    hx,hy,hz=rest['hand.R'][0]
    line('Khopesh_leather_grip',(hx,hy,hz-.085),(hx,hy,hz+.105),.028,'leather_dark','hand.R')
    box('Khopesh_guard',(hx,hy,hz+.12),(.14,.045,.035),'bronze_light','hand.R')
    outline=[(-.028,.14),(.027,.14),(.045,.35),(.17,.49),(.27,.65),(.29,.82),(.23,.91),(.21,.74),(.12,.61),(-.015,.46)]
    vertices=[(hx+x,hy+y,hz+z) for y in [-.017,.017] for x,z in outline];n=len(outline)
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    mesh('Khopesh_curved_bronze',vertices,faces,'blade','hand.R')
    for i in range(1,7):
        a=outline[i];b=outline[i+1]
        line('Khopesh_sharpened_edge_'+str(i),(hx+a[0],hy-.02,hz+a[1]),(hx+b[0],hy-.02,hz+b[1]),.009,'edge','hand.R')
    return assign,rest

def finish_materials(root):
    """Paint linen grain/folds so clothing isn't a flat plastic-colored mass."""
    colors={'linen':(.73,.65,.50),'linen_light':(.88,.80,.64),'linen_shadow':(.51,.43,.30)}
    for number,(name,rgb) in enumerate(colors.items()):
        rng=random.Random(109+number);pixels=[];w=h=64
        for y in range(h):
            for x in range(w):
                fold=.93+.045*math.cos(x*.44)+.02*math.sin(x*.85+y*.015)
                weave=(.025 if x%3==0 else 0)-(.018 if y%4==0 else 0)
                wear=(rng.random()-.5)*.065
                if y>53 and (x*7+y*3)%19<3:wear-=.09
                pixels.extend(round(max(0,min(1,c*(fold+weave+wear)))*255) for c in rgb)
        path=root/'assets/models/senu_hibrido_v2'/('painted_'+name+'.png')
        png(path,w,h,pixels)
        image=bpy.data.images.load(str(path));image.pack()
        mat=bpy.data.materials.get('Senu2D_'+name)
        if not mat:continue
        tex=mat.node_tree.nodes.new('ShaderNodeTexImage');tex.image=image;tex.interpolation='Closest'
        shader=mat.node_tree.nodes.get('Principled BSDF')
        shader.inputs['Base Color'].default_value=(1,1,1,1)
        mat.node_tree.links.new(tex.outputs['Color'],shader.inputs['Base Color'])
    for obj in bpy.data.objects:
        if obj.type!='MESH' or obj.data.uv_layers:continue
        if any(mat and mat.name.startswith('Senu2D_linen') for mat in obj.data.materials):
            uv=obj.data.uv_layers.new(name='LinenUV')
            for loop in obj.data.loops:
                pos=obj.data.vertices[loop.vertex_index].co
                uv.data[loop.index].uv=((pos.x+.4)/.8,(pos.z-.4)/1.4)

def combine_costume(rig):
    """Keep detailed geometry, batch the costume into shared skinned surfaces.
    Right hand/weapon pieces retain names for the grip audit. All UV layers are
    normalized first so the cloak keeps its own original painted coordinates.
    """
    candidates=[o for o in bpy.data.objects if o.type=='MESH' and not o.name.startswith(('Khopesh','Palm_R','Curled_finger_R','Thumb_R'))]
    if len(candidates)<2:return
    for obj in candidates:
        if obj.data.uv_layers:obj.data.uv_layers.active.name='UVMap'
    bpy.ops.object.select_all(action='DESELECT')
    for obj in candidates:obj.select_set(True)
    bpy.context.view_layer.objects.active=candidates[0]
    bpy.ops.object.join()
    bpy.context.object.name='Senu2D_Costume_Skinned'

def finish_blade():
    """A dark metal rim keeps the khopesh readable over the warm game floor."""
    blade=bpy.data.objects.get('Khopesh_curved_bronze')
    if not blade or bpy.data.objects.get('Khopesh_inset_blade'):return
    def lin(c):return c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4
    dark=bpy.data.materials.new('Senu2D_blade_dark_rim');dark.diffuse_color=(*[lin(c) for c in (.25,.205,.115)],1)
    dark.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=dark.diffuse_color
    dark.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.85
    blade.data.materials.clear();blade.data.materials.append(dark)
    source=[v.co.copy() for v in blade.data.vertices]
    n=len(source)//2
    center=sum(source[:n],Vector())/n
    verts=[]
    for i,v in enumerate(source):
        p=v.copy();p.x=center.x+(v.x-center.x)*.90;p.z=center.z+(v.z-center.z)*.92
        p.y+=-.004 if i<n else .004
        verts.append(p)
    data=bpy.data.meshes.new('Khopesh_inset_blade');data.from_pydata(verts,[],[tuple(range(n-1,-1,-1)),tuple(range(n,n*2))]);data.update()
    obj=bpy.data.objects.new('Khopesh_inset_blade',data);bpy.context.collection.objects.link(obj)
    obj.data.materials.append(bpy.data.materials['Senu2D_blade']);obj.parent=blade.parent
    group=obj.vertex_groups.new(name='hand.R');group.add(list(range(len(verts))),1.0,'REPLACE')
    modifier=obj.modifiers.new('Senu_articulated','ARMATURE');modifier.object=blade.parent
