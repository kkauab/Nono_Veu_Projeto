"""Split editable source by direction, then pack only real Pixelorama exports."""
from pathlib import Path
from zipfile import ZipFile,ZIP_DEFLATED
import copy,json,hashlib,io,sys
from PIL import Image
ROOT=Path(__file__).resolve().parents[2];ART=ROOT/'art/pixelorama/senu_key_spear_v1'
def sha(blob):return hashlib.sha256(blob).hexdigest()
def split():
    plan=json.loads((ART/'export_plan.json').read_text());lock=ART/'direction_hashes.json';old=json.loads(lock.read_text()) if lock.exists() else {};outputs={}
    with ZipFile(ART/'senu_key_spear_v1.pxo') as source:
        master=json.loads(source.read('data.json'))
        for direction in plan['directions']:
            indices=[i for i,m in enumerate(plan['frame_metadata']) if m['direction']==direction];start=indices[0];end=indices[-1]+1
            data=copy.deepcopy(master);data['frames']=data['frames'][start:end];data['current_frame']=0
            data['export_profile']['lines_count']='10'
            data['tags']=[dict(tag,**{'from':tag['from']-start,'to':tag['to']-start}) for tag in master['tags'] if tag['from']>=start+1 and tag['to']<=end]
            out=io.BytesIO()
            with ZipFile(out,'w',ZIP_DEFLATED) as target:
                target.writestr('mimetype','application/x-pixelorama');target.writestr('data.json',json.dumps(data,ensure_ascii=False))
                for local,index in enumerate(indices):
                    for layer in range(3):target.writestr(f'image_data/frames/{local+1}/layer_{layer+1}',source.read(f'image_data/frames/{index+1}/layer_{layer+1}'))
            outputs['directions/'+direction+'.pxo']=out.getvalue()
    for name,payload in outputs.items():
        path=ART/name
        if path.exists() and sha(path.read_bytes())!=old.get(name):raise SystemExit('Manual direction protected: '+str(path))
        path.parent.mkdir(exist_ok=True);path.write_bytes(payload)
    lock.write_text(json.dumps({k:sha(v) for k,v in outputs.items()},indent=2)+'\n')
    print('Eight editable direction sources prepared.')
def pack(folder):
    plan=json.loads((ART/'export_plan.json').read_text());tiles=[];offsets=[];counts={}
    raws={d:Image.open(Path(folder)/(d+'.png')).convert('RGBA') for d in plan['directions']}
    cw,ch=plan['canvas'];px,py=plan['pivot']
    for i,meta in enumerate(plan['frame_metadata']):
        direction=meta['direction'];local=counts.get(direction,0);counts[direction]=local+1
        x,y=local%10*cw,local//10*ch;image=raws[direction].crop((x,y,x+cw,y+ch));box=image.getbbox()
        if not box:raise SystemExit('Empty cel '+str(i))
        tiles.append((i,image.crop(box)));offsets.append([box[0]-px,box[1]-py])
    width=4096;x=2;y=2;row=0;places={}
    for i,tile in sorted(tiles,key=lambda t:(-t[1].height,-t[1].width,t[0])):
        if x+tile.width+2>width:x=2;y+=row+2;row=0
        places[i]=(x,y);x+=tile.width+2;row=max(row,tile.height)
    height=(y+row+33)//32*32
    if height>8192:raise SystemExit('Atlas exceeds 4096 x 8192 budget')
    atlas=Image.new('RGBA',(width,height));regions=[None]*len(tiles)
    for i,tile in tiles:
        x,y=places[i];atlas.alpha_composite(tile,(x,y));regions[i]=[x,y,tile.width,tile.height]
    data=copy.deepcopy(plan);del data['frame_metadata'];data.update(frame_regions=regions,frame_offsets=offsets,source_project_sha256=sha((ART/'senu_key_spear_v1.pxo').read_bytes()))
    png=ROOT/'assets/sprites/senu_key_spear_v1.png';manifest=ROOT/'assets/sprites/senu_key_spear_v1_manifest.json'
    lock=ART/'exported_hashes.json';old=json.loads(lock.read_text()) if lock.exists() else {}
    for path in [png,manifest]:
        if path.exists() and sha(path.read_bytes())!=old.get(path.name):raise SystemExit('Manual export protected: '+str(path))
    atlas.save(png);manifest.write_text(json.dumps(data,indent=2)+'\n');lock.write_text(json.dumps({p.name:sha(p.read_bytes()) for p in [png,manifest]},indent=2)+'\n')
    print('Packed real exports:',len(tiles),'cels, atlas',atlas.size)
if __name__=='__main__':
    if sys.argv[1]=='split':split()
    elif sys.argv[1]=='pack':pack(sys.argv[2])
