from pathlib import Path
import json,hashlib,struct,zipfile
ROOT=Path(__file__).resolve().parents[3];QA=ROOT/'qa/senu_quaternius_v5'
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
baseline=json.loads((QA/'baseline.json').read_text())
preserved={p:sha(ROOT/p)==s for p,s in baseline['hashes'].items()};assert all(preserved.values()),preserved
blob=(ROOT/'assets/models/senu_quaternius_v5/senu.glb').read_bytes()
size=struct.unpack_from('<I',blob,12)[0];doc=json.loads(blob[20:20+size]);binary=blob[28+size:]
assert len(doc.get('animations',[]))==52,'Export must contain exactly the 52 used clips'
def accessor(index):
    a=doc['accessors'][index];v=doc['bufferViews'][a['bufferView']]
    count={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
    fmt='<'+{5121:'B',5123:'H',5125:'I',5126:'f'}[a['componentType']]*count
    stride=v.get('byteStride',struct.calcsize(fmt));offset=v.get('byteOffset',0)+a.get('byteOffset',0)
    return [struct.unpack_from(fmt,binary,offset+i*stride) for i in range(a['count'])]
vertices=0;equipment={}
for node in doc['nodes']:
    if 'mesh' not in node or 'skin' not in node:continue
    names=[doc['nodes'][i]['name'] for i in doc['skins'][node['skin']]['joints']]
    for primitive in doc['meshes'][node['mesh']]['primitives']:
        attr=primitive['attributes'];weights=accessor(attr['WEIGHTS_0']);joints=accessor(attr['JOINTS_0'])
        assert all(abs(sum(w)-1)<.0001 for w in weights),node['name'];vertices+=len(weights)
        if node['name'].startswith('Weapon_'):
            used={names[j] for js,ws in zip(joints,weights) for j,w in zip(js,ws) if w>.0001}
            expected='hand_l' if node['name'].startswith('Weapon_Daggers_l_') else 'hand_r'
            assert used=={expected},(node['name'],used,expected);equipment[node['name']]=list(used)
for prefix in ['Weapon_Khopesh_','Weapon_Daggers_l_','Weapon_Daggers_r_','Weapon_Spear_']:assert any(n.startswith(prefix) for n in equipment),prefix
def bounds(document,data,select):
    def read(index):
        a=document['accessors'][index];v=document['bufferViews'][a['bufferView']]
        count={'SCALAR':1,'VEC3':3}[a['type']]
        fmt='<'+{5121:'B',5123:'H',5125:'I',5126:'f'}[a['componentType']]*count
        stride=v.get('byteStride',struct.calcsize(fmt));offset=v.get('byteOffset',0)+a.get('byteOffset',0)
        return [struct.unpack_from(fmt,data,offset+i*stride) for i in range(a['count'])]
    boxes=[]
    for node in document['nodes']:
        if 'mesh' not in node:continue
        for primitive in document['meshes'][node['mesh']]['primitives']:
            material=document.get('materials',[])[primitive['material']]['name'] if 'material' in primitive else ''
            if select(node.get('name',''),material):
                positions=read(primitive['attributes']['POSITION'])
                ids={row[0] for row in read(primitive['indices'])} if 'indices' in primitive else range(len(positions))
                boxes.append(([min(positions[i][axis] for i in ids) for axis in range(3)],[max(positions[i][axis] for i in ids) for axis in range(3)]))
    assert boxes
    return [[min(a[i] for a,b in boxes),max(b[i] for a,b in boxes)] for i in range(3)]
old_blob=(ROOT/'assets/models/senu_quaternius_v2/senu.glb').read_bytes()
old_size=struct.unpack_from('<I',old_blob,12)[0];old_doc=json.loads(old_blob[20:20+old_size])
old_hair=bounds(old_doc,old_blob[28+old_size:],lambda name,mat:name.startswith('Senu_Hair_Band_Scarf_Cape') and mat.startswith('Senu2D_hair'))
new_hair=bounds(doc,binary,lambda name,mat:name.startswith('Senu_Hair_v3_'))
head=bounds(doc,binary,lambda name,mat:name.startswith('Ranger_Head_SuperHero_Male'))
cape_bounds=bounds(doc,binary,lambda name,mat:name.startswith('Senu_Left_Shoulder_Cape'))
assert cape_bounds[0][0]>.05,cape_bounds
cape_vertices=set()
for node in doc['nodes']:
    if node.get('name','').startswith('Senu_Left_Shoulder_Cape'):
        assert 'skin' not in node,'Sparse skin must not drive the cloth'
        for primitive in doc['meshes'][node['mesh']]['primitives']:
            attr=primitive['attributes']
            assert 'TEXCOORD_1' in attr
            cape_vertices.update(round(x[0]*425-.5) for x in accessor(attr['TEXCOORD_1']))
assert cape_vertices==set(range(425)),len(cape_vertices)
spec=json.loads((ROOT/'assets/models/senu_quaternius_v5/motion_spec.json').read_text())
for name in ['cloth_positions.bin','cloth_normals.bin']:
    assert (ROOT/'assets/models/senu_quaternius_v5'/name).stat().st_size==spec['cloth']['width']*spec['cloth']['height']*16
assert set(spec['clips'])==set(spec['cloth']['frames'])
old_width=old_hair[0][1]-old_hair[0][0];new_width=new_hair[0][1]-new_hair[0][0];head_width=head[0][1]-head[0][0]
assert new_width<old_width*.75 and new_width<head_width*1.4,(old_width,new_width,head_width)
manifest=json.loads((QA/'package_manifest.json').read_text());stage=Path(manifest['source_stage'])
for name,s in manifest['files'].items():
    assert sha(ROOT/name)==s,name
    settings=ROOT/(name+'.import')
    if settings.is_file():assert sha(settings)==sha(stage/(name+'.import')),name
assert not any('/save/' in p for p in manifest['files'])
exe=ROOT/'build/senu_quaternius_v5/Senu_Quaternius.exe';assert sha(exe)==manifest['exe_sha256']
with zipfile.ZipFile(exe.with_name('Senu_Quaternius_portatil.zip')) as z:
    assert z.testzip() is None
    assert hashlib.sha256(z.read('Senu_Quaternius/Senu_Quaternius.exe')).hexdigest()==sha(exe)
    assert z.read('Senu_Quaternius/CREDITOS.txt')==(ROOT/'assets/models/senu_quaternius_v5/CREDITOS.txt').read_bytes()
    for part in ['base','ranger','animations']:assert z.read(f'Senu_Quaternius/Quaternius-{part}-LICENSE.txt')==(ROOT/f'art/third_party/quaternius_fantasy_standard/{part}/LICENSE_QUATERNIUS.txt').read_bytes()
report={'preserved_baseline':preserved,'weighted_vertices':vertices,'equipment_hand_binding':equipment,'animations':len(doc.get('animations',[])),'hair_width_before':old_width,'hair_width_after':new_width,'head_width':head_width,'package_files':len(manifest['files']),'import_settings_match':True,'exe_zip_licenses_verified':True,'save_dependencies':False}
report.update({'left_cape_bounds':cape_bounds,'cape_vertex_ids':len(cape_vertices),'cloth_cache_frames':sum(v['count'] for v in spec['cloth']['frames'].values())})
(QA/'validation.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print('VALIDATION_SENU_OK',len(preserved),'protected sources',vertices,'vertices',len(equipment),'weapon meshes',len(doc.get('animations',[])),'clips; EXE/ZIP/licenses verified')
