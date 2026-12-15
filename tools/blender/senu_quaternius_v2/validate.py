from pathlib import Path
import json,hashlib,struct,zipfile
ROOT=Path(__file__).resolve().parents[3];QA=ROOT/'qa/senu_quaternius_v2'
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
baseline=json.loads((QA/'baseline.json').read_text())
preserved={p:sha(ROOT/p)==s for p,s in baseline['hashes'].items()};assert all(preserved.values()),preserved
blob=(ROOT/'assets/models/senu_quaternius_v2/senu.glb').read_bytes()
size=struct.unpack_from('<I',blob,12)[0];doc=json.loads(blob[20:20+size]);binary=blob[28+size:]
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
manifest=json.loads((QA/'package_manifest.json').read_text());stage=Path(manifest['source_stage'])
for name,s in manifest['files'].items():
    assert sha(ROOT/name)==s,name
    settings=ROOT/(name+'.import')
    if settings.is_file():assert sha(settings)==sha(stage/(name+'.import')),name
assert not any('/save/' in p for p in manifest['files'])
exe=ROOT/'build/senu_quaternius_v2/Senu_Quaternius.exe';assert sha(exe)==manifest['exe_sha256']
with zipfile.ZipFile(exe.with_name('Senu_Quaternius_portatil.zip')) as z:
    assert z.testzip() is None
    assert hashlib.sha256(z.read('Senu_Quaternius/Senu_Quaternius.exe')).hexdigest()==sha(exe)
    assert z.read('Senu_Quaternius/CREDITOS.txt')==(ROOT/'assets/models/senu_quaternius_v2/CREDITOS.txt').read_bytes()
    for part in ['base','ranger','animations']:assert z.read(f'Senu_Quaternius/Quaternius-{part}-LICENSE.txt')==(ROOT/f'art/third_party/quaternius_fantasy_standard/{part}/LICENSE_QUATERNIUS.txt').read_bytes()
report={'preserved_baseline':preserved,'weighted_vertices':vertices,'equipment_hand_binding':equipment,'animations':len(doc.get('animations',[])),'package_files':len(manifest['files']),'import_settings_match':True,'exe_zip_licenses_verified':True,'save_dependencies':False}
(QA/'validation.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print('VALIDATION_SENU_OK',len(preserved),'protected sources',vertices,'vertices',len(equipment),'weapon meshes',len(doc.get('animations',[])),'clips; EXE/ZIP/licenses verified')
