"""Verify the actual exported cels and original Senu source preservation."""
from pathlib import Path
from zipfile import ZipFile
import json,hashlib
from PIL import Image,ImageChops
ROOT=Path(__file__).resolve().parents[2];ART=ROOT/'art/pixelorama/senu_key_spear_v1';QA=ROOT/'qa/chave_lanca'
def sha(blob):return hashlib.sha256(blob).hexdigest()
def run():
    checks=[]
    def check(ok,label):
        checks.append({'ok':bool(ok),'label':label})
        if not ok:print('FAIL',label)
    plan=json.loads((ART/'export_plan.json').read_text());live=json.loads((ROOT/'assets/sprites/senu_key_spear_v1_manifest.json').read_text())
    source_manifest=ROOT/'assets/sprites/senu_shared_v6_manifest.json';body=json.loads(source_manifest.read_text())
    original=Image.open(ROOT/body['texture'].removeprefix('res://')).convert('RGBA');atlas=Image.open(ROOT/live['texture'].removeprefix('res://')).convert('RGBA')
    check(sha(source_manifest.read_bytes())==plan['source_body_sha256'],'Original body manifest unchanged')
    check(sha((ROOT/body['texture'].removeprefix('res://')).read_bytes())==plan['source_texture_sha256'],'Original Senu atlas unchanged')
    check(live['source_project_sha256']==sha((ART/'senu_key_spear_v1.pxo').read_bytes()),'Runtime comes from the current editable native project')
    with ZipFile(ART/'senu_key_spear_v1.pxo') as source:
        for i,meta in enumerate(plan['frame_metadata']):
            layers=[Image.frombytes('RGBA',tuple(plan['canvas']),source.read(f'image_data/frames/{i+1}/layer_{layer+1}')) for layer in range(3)]
            native=Image.new('RGBA',tuple(plan['canvas']))
            for layer in layers:native.alpha_composite(layer)
            x,y,w,h=live['frame_regions'][i];ox,oy=live['frame_offsets'][i]
            runtime=Image.new('RGBA',tuple(plan['canvas']));runtime.alpha_composite(atlas.crop((x,y,x+w,y+h)),(ox+256,oy+400))
            # Pixelorama's 8-bit compositor rounds RGB by at most 2/255 when
            # blending the original semi-transparent body; alpha is identical.
            delta=ImageChops.difference(runtime,native).getextrema()
            check(delta[3][1]==0 and max(channel[1] for channel in delta[:3])<=2,f'{i}: exact alpha/pivot, RGB compositor rounding at most 2/255')
            bounds=native.getbbox();check(bounds and bounds[0]>0 and bounds[1]>0 and bounds[2]<512 and bounds[3]<576,f'{i}: pole/head/feet stay within margins')
            x,y,w,h=body['frame_regions'][meta['source_frame']];expected=Image.new('RGBA',tuple(plan['canvas']));expected.alpha_composite(original.crop((x,y,x+w,y+h)),(64,120))
            if meta['state'] not in ['attack_light','attack_heavy','power'] or meta['pose'] in [0,8]:
                check(layers[1].tobytes()==expected.tobytes(),f'{i}: existing body cel reused without repainting')
            else:
                check(layers[1].crop((0,0,512,281)).tobytes()==expected.crop((0,0,512,281)).tobytes(),f'{i}: original head/hair pixels preserved')
                check(layers[1].crop((0,360,512,576)).tobytes()==expected.crop((0,360,512,576)).tobytes(),f'{i}: original legs/feet and ground anchor preserved')
    moves=json.loads((ROOT/'resources/weapons/key_spear_moves.json').read_text())
    for direction in live['directions']:
        for move in moves['moves'].values():
            seq=live['clips'][move['state']][direction]
            check(len(seq)==9 and [live['durations'][i] for i in seq]==move['seconds'],direction+': attack cels follow the exact combat JSON')
    report={'checks':len(checks),'passed':sum(c['ok'] for c in checks),'failures':[c for c in checks if not c['ok']],'atlas':atlas.size,'details':checks}
    (QA/'pixels.json').write_text(json.dumps(report,indent=2)+'\n')
    print('KEY SPEAR PIXELS',report['passed'],'/',report['checks'],'atlas=',atlas.size)
    raise SystemExit(bool(report['failures']))
if __name__=='__main__':run()
