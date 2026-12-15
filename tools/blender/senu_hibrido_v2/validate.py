"""Validate preservation, exported grip weights, and portable package integrity."""
from pathlib import Path
import hashlib,json,struct,zipfile
ROOT=Path(__file__).resolve().parents[3];QA=ROOT/'qa/senu_hibrido_v2'
digest=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
base=json.loads((QA/'baseline.json').read_text())
preserved={name:digest(ROOT/name)==sha for name,sha in base['hashes'].items()}
assert all(preserved.values()),preserved
data=(ROOT/'assets/models/senu_hibrido_v2/senu.glb').read_bytes()
size,kind=struct.unpack_from('<II',data,12);doc=json.loads(data[20:20+size]);start=20+size
length,kind=struct.unpack_from('<II',data,start);binary=data[start+8:start+8+length]
def accessor(index):
    a=doc['accessors'][index];v=doc['bufferViews'][a['bufferView']]
    formats={5121:'B',5123:'H',5125:'I',5126:'f'};counts={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
    fmt='<'+formats[a['componentType']]*counts[a['type']];stride=v.get('byteStride',struct.calcsize(fmt));offset=v.get('byteOffset',0)+a.get('byteOffset',0)
    return [struct.unpack_from(fmt,binary,offset+i*stride) for i in range(a['count'])]
grip={};weighted_vertices=0
for node in doc['nodes']:
    if 'mesh' not in node or 'skin' not in node:continue
    joint_names=[doc['nodes'][idx]['name'] for idx in doc['skins'][node['skin']]['joints']]
    for primitive in doc['meshes'][node['mesh']]['primitives']:
        a=primitive['attributes'];weights=accessor(a['WEIGHTS_0']);joints=accessor(a['JOINTS_0'])
        assert all(abs(sum(w)-1)<.0001 for w in weights)
        weighted_vertices+=len(weights)
        if node.get('name','').startswith(('Khopesh','Palm_R','Curled_finger_R','Thumb_R')):
            used={joint_names[j] for js,ws in zip(joints,weights) for j,w in zip(js,ws) if w>.0001}
            assert used=={'hand.R'},(node['name'],used)
            grip[node['name']]=list(used)
assert len(grip)>=8,grip
package=json.loads((QA/'package_manifest.json').read_text())
assert all(digest(ROOT/name)==sha for name,sha in package['files'].items())
assert not any('/save/' in name for name in package['files'])
exe=ROOT/'build/senu_hibrido_v2/Senu_Laboratorio.exe'
assert digest(exe)==package['exe_sha256']
with zipfile.ZipFile(exe.with_name('Senu_Laboratorio_portatil.zip')) as archive:
    assert archive.testzip() is None
    assert hashlib.sha256(archive.read('Senu_Laboratorio/Senu_Laboratorio.exe')).hexdigest()==digest(exe)
report={'preserved_baseline':preserved,'vertices_with_normalized_weights':weighted_vertices,'rigid_grip_meshes':grip,'skinned_mesh_nodes':sum('mesh' in n and 'skin' in n for n in doc['nodes']),'material_surfaces':sum(len(m['primitives']) for m in doc['meshes']),'package_sources_unchanged':len(package['files']),'exe_and_zip_verified':True,'save_store_in_package':False}
(QA/'validation.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print('VALIDATION_OK',len(preserved),'preserved sources;',weighted_vertices,'weighted vertices;',len(grip),'hand-bound meshes; ZIP/exe verified')
