"""Package captured Godot frames at their actual 30 fps, without painted FX."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import json,re
ROOT=Path(__file__).resolve().parents[2];QA=ROOT/'qa/chave_lanca/runtime'
MOVES=json.loads((ROOT/'resources/weapons/key_spear_moves.json').read_text())
def run():
    font=ImageFont.truetype('C:/Windows/Fonts/georgia.ttf',17)
    board=Image.new('RGB',(1040,720),'#142026');draw=ImageDraw.Draw(board)
    combined=[];combined_times=[]
    for row,(key,title) in enumerate([('light','Estocada'),('heavy','Golpe pesado'),('power','Último Chamado')]):
        paths=sorted(p for p in QA.glob(key+'_*.png') if re.fullmatch(key+r'_\d{3}\.png',p.name))
        if not paths:raise SystemExit('Missing real capture: '+key)
        frames=[Image.open(p).convert('RGB') for p in paths];times=[40 if i%3==1 else 30 for i in range(len(frames))]
        frames[0].save(QA/(key+'.gif'),save_all=True,append_images=frames[1:],duration=times,loop=0,optimize=False)
        for frame in frames:
            page=Image.new('RGB',(520,456),'#142026');page.paste(frame,(0,36));ImageDraw.Draw(page).text((12,8),title,font=font,fill='#dfc38c');combined.append(page)
        combined_times.extend(times)
        contact=round(sum(MOVES['moves'][key]['seconds'][:5])*30)
        for col,at in enumerate([max(0,contact-4),min(len(frames)-1,contact+(7 if key=='power' else 3))]):
            picture=frames[at].resize((520,210),Image.Resampling.NEAREST)
            board.paste(picture,(col*520,row*240+30))
        draw.text((12,row*240+6),title,font=font,fill='#dfc38c')
    combined[0].save(QA/'chave_lanca_no_jogo.gif',save_all=True,append_images=combined[1:],duration=combined_times,loop=0,optimize=False)
    board.save(QA/'tres_movimentos.png')
    print('Packaged actual spear attacks and Last Call.')
if __name__=='__main__':run()
