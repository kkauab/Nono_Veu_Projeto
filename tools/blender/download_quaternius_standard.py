"""Download only the public, zero-price Standard files selected by the author.
No account, purchase, paid file or personal API key is used. Temporary download
keys/CSRF values stay in memory and are never included in the provenance log.
"""
from pathlib import Path
from urllib.request import build_opener,HTTPCookieProcessor,Request
from urllib.parse import urlencode
from http.cookiejar import CookieJar
from html.parser import HTMLParser
import json,hashlib,zipfile,re
ROOT=Path(__file__).resolve().parents[2]
DEST=ROOT/'build/dependencies/quaternius'
HEADERS={'User-Agent':'Mozilla/5.0'}
class Page(HTMLParser):
    def __init__(self):super().__init__();self.token=None;self.ids=[]
    def handle_starttag(self,tag,attrs):
        a=dict(attrs)
        if a.get('name')=='csrf_token':self.token=a.get('value') or a.get('content')
        if 'data-upload_id' in a:self.ids.append(a['data-upload_id'])
def get(op,url):return op.open(Request(url,headers=HEADERS),timeout=60)
def post(op,url,values,referer):
    return json.load(op.open(Request(url,data=urlencode(values).encode(),headers={**HEADERS,'Referer':referer,'X-Requested-With':'XMLHttpRequest'}),timeout=60))
def download(slug):
    folder=DEST/slug;folder.mkdir(parents=True,exist_ok=True)
    target=folder/'standard.zip';meta=folder/'provenance.json'
    if target.exists() and meta.exists():print('CACHED',slug,flush=True);return
    origin='https://quaternius.itch.io/'+slug
    op=build_opener(HTTPCookieProcessor(CookieJar()))
    page=Page();page.feed(get(op,origin).read().decode())
    if not page.token:raise RuntimeError('Public download form unavailable: '+slug)
    landing=post(op,origin+'/download_url',{'csrf_token':page.token},origin)['url']
    html=get(op,landing).read().decode();page=Page();page.feed(html)
    if len(page.ids)!=1 or '[Standard].zip' not in html:raise RuntimeError('Expected exactly one free Standard file: '+slug)
    # This is the same public file action used by the download button.
    keys=re.findall(r'"key"\s*:\s*"([^\"]+)"',html)
    # The publisher's button sends the anonymous download key in the query,
    # while the public CSRF token is submitted in the POST form.
    params={'source':'game_download'}
    if keys:params['key']=keys[-1]
    query=urlencode(params)
    answer=post(op,origin+'/file/'+page.ids[0]+'?'+query,{'csrf_token':page.token},landing)
    if 'url' not in answer:raise RuntimeError('Free file unavailable: '+str(answer.get('errors',list(answer))))
    part=target.with_suffix('.part');digest=hashlib.sha256();count=0;last=0
    with get(op,answer['url']) as response,part.open('wb') as stream:
        while True:
            data=response.read(1024*1024)
            if not data:break
            stream.write(data);digest.update(data);count+=len(data)
            if count-last>=32*1024*1024:print(slug,round(count/1024**2),'MiB',flush=True);last=count
    with zipfile.ZipFile(part) as archive:
        if archive.testzip():raise RuntimeError('Archive integrity failed')
        names=archive.namelist()
    part.replace(target)
    meta.write_text(json.dumps({'author':'Quaternius','official_page':origin,'edition':'Standard, public zero-price download','upload_id':page.ids[0],'bytes':count,'sha256':digest.hexdigest()},indent=2),encoding='utf-8')
    (folder/'file_list.txt').write_text('\n'.join(names),encoding='utf-8')
    print('DOWNLOADED',slug,round(count/1024**2,1),'MiB',flush=True)
for slug in ['modular-character-outfits-fantasy','universal-base-characters','universal-animation-library']:download(slug)
