"""Own polearm cels composed from Senu's real unarmed body, never replacing it."""
from pathlib import Path
from zipfile import ZipFile,ZIP_DEFLATED
import math,json,hashlib,io
from PIL import Image,ImageDraw,ImageFont,ImageChops
import build_pixelorama_project as native

ROOT=Path(__file__).resolve().parents[2];ART=ROOT/'art/pixelorama/senu_key_spear_v1';QA=ROOT/'qa/chave_lanca'
CELL=(512,576);PIVOT=(256,400);SCALE=.26
DIRS={'down':math.pi/2,'down_right':math.pi/4,'right':0,'up_right':-math.pi/4,'up':-math.pi/2,'up_left':-math.pi*.75,'left':math.pi,'down_left':math.pi*.75}
MANIFEST=ROOT/'assets/sprites/senu_shared_v6_manifest.json'
DATA=json.loads(MANIFEST.read_text(encoding='utf8'))
MOVES=json.loads((ROOT/'resources/weapons/key_spear_moves.json').read_text())
ATLAS=Image.open(ROOT/DATA['texture'].removeprefix('res://')).convert('RGBA')

def sha(blob):return hashlib.sha256(blob).hexdigest()
def point(p):return (round(PIVOT[0]+p[0]/SCALE),round(PIVOT[1]+p[1]/SCALE))
def world(p):return ((p[0]-192)*SCALE,(p[1]-280)*SCALE)
def add(a,b):return (a[0]+b[0],a[1]+b[1])
def mul(a,n):return (a[0]*n,a[1]*n)
def normalized(a):
    length=math.hypot(*a)
    return (a[0]/length,a[1]/length) if length else (1,0)
def body_frame(index):
    x,y,w,h=DATA['frame_regions'][index]
    image=Image.new('RGBA',CELL);image.alpha_composite(ATLAS.crop((x,y,x+w,y+h)),(64,120))
    return image
def axis(theta,angle):return (math.cos(theta)*math.cos(angle),math.sin(angle)+math.sin(theta)*.7*math.cos(angle))

def weapon(grip,direction,death=False):
    out=Image.new('RGBA',CELL);d=ImageDraw.Draw(out)
    normal=normalized((-direction[1],direction[0]))
    def at(u,v=0):return point(add(grip,add(mul(direction,u),mul(normal,v))))
    # Bronze/wood planes of the same key-halberd, at Senu's source density.
    d.line([at(-21),at(34)],fill='#211c1b',width=10)
    d.line([at(-21,-.6),at(34,-.6)],fill='#a89673',width=3)
    d.line([at(-21),at(34)],fill='#604336',width=5)
    for u in [-18,-10,-2,9,20,29]:d.line([at(u,-.9),at(u,.9)],fill='#8b693c',width=3)
    profile=[(33,-1),(34,-5),(38,-7),(43,-6),(47,-2),(48,2),(46,6),(42,9),(38,9),(42,6),(44,3),(44,0),(42,-3),(38,-4),(36,-2),(36,0)]
    d.polygon([at(u,v) for u,v in profile],fill='#534027')
    d.line([at(u,v) for u,v in [(34,-4),(38,-6),(43,-5),(47,-1),(47,3),(44,7),(40,9)]],fill='#c9a461',width=4)
    d.line([at(34,0),at(34,8)],fill='#8b693c',width=8)
    for v in [2,5,8]:d.line([at(30,v),at(38,v)],fill='#ac844a',width=5)
    for u,length in [(12,4),(27,5)]:
        anchor=at(u,1)
        end=(anchor[0],anchor[1]+round(length/SCALE))
        d.line([anchor,end],fill='#8b693c',width=3)
        x,y=end;d.polygon([(x-4,y),(x+3,y),(x+6,y+7),(x-6,y+7)],fill='#705335');d.line([(x-6,y+7),(x+6,y+7)],fill='#c9a461',width=3)
    return out

def elbow(a,b,sign):
    dx,dy=b[0]-a[0],b[1]-a[1];length=max(.01,math.hypot(dx,dy))
    bend=min(3.3,max(.4,math.sqrt(max(0,8*8-length*length*.25))))
    return ((a[0]+b[0])*.5-dy/length*bend*sign,(a[1]+b[1])*.5+dx/length*bend*sign)

def arms(body,index,direction,rear,lead):
    info=DATA['frame_hands'][index];idle=DATA['frame_hands'][DATA['clips']['idle']['directions'][direction][0]]
    theta=DIRS[direction];forward=(math.cos(theta),math.sin(theta)*.7)
    old=[world(info[side]) for side in ['right','left']]
    rest=[world(idle[side]) for side in ['right','left']]
    shoulders=[add(rest[0],add(mul(forward,-4),(0,-6))),add(rest[1],add(mul(forward,-3),(0,-5)))]
    mask=Image.new('L',CELL);md=ImageDraw.Draw(mask)
    for hand,shoulder in zip(old,shoulders):
        joint=elbow(shoulder,hand,-1)
        md.line([point(joint),point(hand)],fill=255,width=round(3.7/SCALE))
        x,y=point(hand);md.ellipse((x-8,y-8,x+8,y+8),fill=255)
    # Preserve the central cloth and every face/foot pixel. Only exposed old
    # forearms are cleared; new arm clusters cover the original glove contact.
    center=(shoulders[0][0]+shoulders[1][0])*.5
    md.rectangle((point((center-2.5,-32))[0],0,point((center+2.5,-32))[0],point((0,-17))[1]),fill=0)
    md.rectangle((0,0,512,point((0,-31))[1]),fill=0)
    body.putalpha(ImageChops.multiply(body.getchannel('A'),ImageChops.invert(mask)))
    out=Image.new('RGBA',CELL);d=ImageDraw.Draw(out)
    for shoulder,hand,side in [(shoulders[1],lead,1),(shoulders[0],rear,-1)]:
        joint=elbow(shoulder,hand,side)
        path=[point(shoulder),point(joint),point(hand)]
        d.line(path,fill='#29251f',width=round(3.8/SCALE))
        d.line(path,fill='#715335',width=round(2.7/SCALE))
        d.line([point(joint),point(hand)],fill='#99734d',width=round(1.6/SCALE))
        x,y=point(hand);d.ellipse((x-5,y-5,x+5,y+5),fill='#765335');d.line([(x-4,y-3),(x+3,y-3)],fill='#b18a59',width=2)
    return out

def render(state,direction,source_index,pose=None):
    body=body_frame(source_index);info=DATA['frame_hands'][source_index]
    rear=world(info['right']);lead=world(info['left']);direction_axis=normalized((lead[0]-rear[0],lead[1]-rear[1]))
    # During this late roll recovery the original wrist is far to the side.
    # Keep the full-size pole tucked diagonally rather than clipping its head.
    if state=='dodge' and direction=='up_right' and source_index==DATA['clips']['dodge']['directions'][direction][6]:direction_axis=axis(DIRS[direction],-.65)
    hands=Image.new('RGBA',CELL)
    if pose is not None and pose not in [0,8]:
        rest=DATA['frame_hands'][DATA['clips']['idle']['directions'][direction][0]]
        origin=world(rest['right']);theta=DIRS[direction]
        if state=='attack_light':
            angles=[0,-.2,-.1,-.05,0,0,.04,.2,0];reach=[0,0,-2,-3,-1,4,5,1,0]
            direction_axis=axis(theta,angles[pose]);rear=add(origin,mul(axis(theta,0),reach[pose]))
        else:
            angles=[0,-.65,-1.15,-1.35,-.6,.45,.6,.3,0];lift=[0,-2,-6,-8,-5,-3,-1,0,0]
            direction_axis=axis(theta,angles[pose]);rear=add(origin,(0,lift[pose]))
        lead=add(rear,mul(direction_axis,6))
        hands=arms(body,source_index,direction,rear,lead)
    pole=weapon(rear,direction_axis)
    if state=='death':pole=weapon((-3,0),(1,.08),True)
    behind=Image.new('RGBA',CELL);front=Image.new('RGBA',CELL)
    if direction in ['up','up_left','up_right']:behind=pole
    else:front=pole
    front.alpha_composite(hands)
    return [behind,body,front]

def build():
    ART.mkdir(parents=True,exist_ok=True);QA.mkdir(parents=True,exist_ok=True)
    frames=[];times=[];meta=[];clips={};tags=[]
    for direction in DIRS:
        for state,clip in DATA['clips'].items():
            start=len(frames);source=clip['directions'][direction]
            if state in ['attack_light','attack_heavy','power']:
                key={'attack_light':'light','attack_heavy':'heavy','power':'power'}[state]
                sequence=[DATA['clips']['idle']['directions'][direction][0]]+[source[min(len(source)-1,p)] for p in [0,0,1,1,2,2,3]]+[DATA['clips']['idle']['directions'][direction][0]]
                seconds=MOVES['moves'][key]['seconds']
            else:
                sequence=source;seconds=[DATA['frame_durations'][i] for i in source]
            for pose,index in enumerate(sequence):
                frames.append(render(state,direction,index,pose if state in ['attack_light','attack_heavy','power'] else None))
                times.append(seconds[pose]);meta.append({'state':state,'direction':direction,'source_frame':index,'pose':pose})
            clips.setdefault(state,{})[direction]=list(range(start,len(frames)))
            tags.append({'name':state+'_'+direction,'from':start+1,'to':len(frames),'color':'ac844aff'})
    data=native.project_data(len(frames),[t*10 for t in times],tags,False);data.update(size_x=CELL[0],size_y=CELL[1],fps=10.,current_layer=1)
    template=data['layers'][0];import copy
    data['layers']=[dict(copy.deepcopy(template),name=name) for name in ['Arma posterior','Senu - corpo existente','Arma e novas empunhaduras']]
    for frame in data['frames']:frame['cels']=[{'opacity':1.,'z_index':0} for _ in range(3)]
    data['export_profile']['lines_count']='10'
    blob=io.BytesIO()
    with ZipFile(blob,'w',ZIP_DEFLATED) as target:
        target.writestr('mimetype','application/x-pixelorama');target.writestr('data.json',json.dumps(data,ensure_ascii=False))
        for i,layers in enumerate(frames):
            for layer,image in enumerate(layers):target.writestr(f'image_data/frames/{i+1}/layer_{layer+1}',image.tobytes())
    plan={'version':1,'canvas':list(CELL),'pivot':list(PIVOT),'game_scale':SCALE,'frames':len(frames),'directions':list(DIRS),'clips':clips,'durations':times,'frame_metadata':meta,'texture':'res://assets/sprites/senu_key_spear_v1.png','source_body_sha256':sha(MANIFEST.read_bytes()),'source_texture_sha256':sha((ROOT/DATA['texture'].removeprefix('res://')).read_bytes())}
    products={'senu_key_spear_v1.pxo':blob.getvalue(),'export_plan.json':(json.dumps(plan,indent=2)+'\n').encode()}
    lock=ART/'generated_hashes.json';previous=json.loads(lock.read_text()) if lock.exists() else {}
    for name,payload in products.items():
        path=ART/name
        if path.exists() and sha(path.read_bytes())!=previous.get(name):raise SystemExit('Manual source protected: '+str(path))
        path.write_bytes(payload)
    lock.write_text(json.dumps({name:sha(payload) for name,payload in products.items()},indent=2)+'\n')
    board=Image.new('RGB',(1920,810),'#142026');draw=ImageDraw.Draw(board);font=ImageFont.truetype('C:/Windows/Fonts/georgia.ttf',15)
    for row,state in enumerate(['idle','attack_light','attack_heavy']):
        for col,direction in enumerate(DIRS):
            seq=clips[state][direction];idx=seq[min(5,len(seq)-1)]
            image=Image.new('RGBA',CELL)
            for layer in frames[idx]:image.alpha_composite(layer)
            preview=image.crop((0,70,512,560)).resize((240,230),Image.Resampling.NEAREST)
            board.paste(preview,(col*240,row*270+28),preview);draw.text((col*240+3,row*270+5),state+'/'+direction,font=font,fill='#dfc38c')
    board.save(QA/'senu_chave_lanca_prova.png')
    print('SENU KEY SPEAR frames=',len(frames),'source=',ART/'senu_key_spear_v1.pxo')

if __name__=='__main__':build()
