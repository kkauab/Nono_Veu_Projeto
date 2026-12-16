"""Export a dependency-only standalone lab without editing project.godot/presets."""
from pathlib import Path
from datetime import datetime, timezone
import subprocess, re, shutil, json, hashlib, zipfile, os
ROOT=Path(__file__).resolve().parents[3]
QA=ROOT/'qa/senu_quaternius_v12'
STAMP=datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')
STAGE=ROOT/'build/senu_quaternius_v12_source'/STAMP
OUT=ROOT/'build/senu_quaternius_v12'
GODOT=Path(os.environ['USERPROFILE'])/'Downloads/Godot_v4.7.2-stable_win64_console.exe'
TEMPLATE=ROOT/'build/dependencies/templates/windows_release_x86_64.exe'
classes={}
for path in (ROOT/'scripts').rglob('*.gd'):
    text=path.read_text(encoding='utf-8-sig')
    found=re.search(r'^class_name\s+(\w+)',text,re.M)
    if found:classes[found[1]]=path.relative_to(ROOT).as_posix()
files=set();pending=['scenes/art/senu_quaternius_v12/demo.tscn']
ignored={'assets/sprites/senu_v3_manifest.json','assets/sprites/senu_v4_manifest.json','assets/sprites/senu_motion_v5_manifest.json'}
while pending:
    name=pending.pop()
    if name in files or name in ignored or name.startswith(('assets/sprites/senu_v3','assets/sprites/senu_v4','assets/sprites/senu_motion_v5')):continue
    path=ROOT/name
    if not path.is_file() or not name.startswith(('scripts/','scenes/','resources/','assets/')):continue
    files.add(name)
    if path.suffix in ['.gd','.tscn','.tres','.json','.gdshader']:
        text=path.read_text(encoding='utf-8-sig')
        for match in re.findall(r'res://([^"\s\)]+)',text):
            pending.append(match)
        if path.suffix=='.gd':
            pending.extend(source for cls,source in classes.items() if re.search(r'\b'+cls+r'\b',text))
if any('/save/' in f for f in files):raise RuntimeError('Save dependency is forbidden in the lab')
STAGE.mkdir(parents=True)
OUT.mkdir(parents=True,exist_ok=True)
for name in sorted(files):
    dest=STAGE/name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(ROOT/name,dest)
    if Path(str(ROOT/name)+'.import').is_file():shutil.copy2(str(ROOT/name)+'.import',str(dest)+'.import')
(STAGE/'project.godot').write_text('''config_version=5
[application]
config/name="O Nono Véu - Senu v12 / luz do cenário"
run/main_scene="res://scenes/art/senu_quaternius_v12/demo.tscn"
config/features=PackedStringArray("4.7", "GL Compatibility")
config/use_custom_user_dir=true
config/custom_user_dir_name="nono_veu_senu_quaternius_v12"
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/size/window_width_override=1280
window/size/window_height_override=720
window/stretch/mode="canvas_items"
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/canvas_textures/default_texture_filter=0
2d/snap/snap_2d_transforms_to_pixel=true
[physics]
common/physics_ticks_per_second=60
''',encoding='utf-8')
(STAGE/'export_presets.cfg').write_text('''[preset.0]
name="Senu Lab"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter="*.json,*.bin"
exclude_filter=""
script_export_mode=2
[preset.0.options]
custom_template/release="'''+TEMPLATE.as_posix()+'''"
binary_format/architecture="x86_64"
binary_format/embed_pck=true
debug/export_console_wrapper=0
application/modify_resources=false
''',encoding='utf-8')
def run(cmd,log,timeout=180):
    with (QA/log).open('w',encoding='utf-8') as stream:
        subprocess.run([str(x) for x in cmd],stdout=stream,stderr=subprocess.STDOUT,cwd=ROOT,timeout=timeout,check=True)
    content=(QA/log).read_text(encoding='utf-8',errors='replace')
    if re.search(r'SCRIPT ERROR|Parse Error|^ERROR:',content,re.M):raise RuntimeError(content[-4000:])
run([GODOT,'--headless','--editor','--path',STAGE,'--import','--quit'],'package_import.log')
exe=OUT/'Senu_Quaternius.exe'
run([GODOT,'--headless','--path',STAGE,'--export-release','Senu Lab',exe],'package_export.log')
smoke=QA/'export_smoke.log'
run([exe,'--log-file',smoke,'--','--senu-smoke'],'export_stdout.log',60)
if 'SENU_EXPORT_SMOKE_OK A B C' not in smoke.read_text(encoding='utf-8',errors='replace'):raise RuntimeError('Release smoke did not finish')
shutil.copy2(ROOT/'tools/distribution/legal/Godot-LICENSE.txt',OUT/'Godot-LICENSE.txt')
shutil.copy2(ROOT/'tools/distribution/legal/Godot-COPYRIGHT.txt',OUT/'Godot-COPYRIGHT.txt')
shutil.copy2(ROOT/'assets/models/senu_quaternius_v12/CREDITOS.txt',OUT/'CREDITOS.txt')
shutil.copy2(ROOT/'assets/models/senu_quaternius_v12/provenance.json',OUT/'FONTES.json')
for part in ['ranger','base','animations']:
    shutil.copy2(ROOT/f'art/third_party/quaternius_fantasy_standard/{part}/LICENSE_QUATERNIUS.txt',OUT/f'Quaternius-{part}-LICENSE.txt')
(OUT/'LEIA-ME.txt').write_text('''SENU / QUATERNIUS — ARSENAL E OITO DIREÇÕES
Abra Senu_Quaternius.exe. Não precisa instalar Godot ou Blender.
WASD/setas: andar e mirar | Shift: correr | Espaço: esquivar.
J: golpe leve | F: golpe forte | Q: especial da arma | K: aparar.
Tab: trocar Khopesh / Adagas / Chave-Lança do Porteiro.
1: Senu 2D atual | 2: Senu 3D ao vivo | 3: Senu exportado em sprites.
V: percurso automático com as três armas e oito direções; novamente: parar.
X: efeitos/som | R: posição inicial | Esc: fechar.
Mova na direção desejada, solte e ataque. O golpe conserva essa direção.
As três armas estão liberadas somente neste laboratório.
Khopesh: Riposta hermética; Adagas: Passo de sombra; Chave: Último Chamado.
A esquiva da arma pesada é um passo evasivo; as curtas usam rolamento.
Figurino Senu: cabelo e faixa de linho, couro e bronze.
Gola verde-petróleo, faixa vinho e amuleto gravado. Luz por planos de cor e sombra de contato nos pés.
Adagas: J faz dois cortes com apoio dos pés, quadril e giro do tronco.
Caminhada/corrida, esquiva e regras do arsenal preservadas.
Golpe comum das adagas mantém 10+10 de dano; pesado mantém um contato.
O laboratório não lê nem grava a jornada. A campanha não foi substituída.
Base/modelos/animações Quaternius Standard gratuitos CC0. Figurino e armas
próprios de O Nono Véu, Kauã/Gustavo. Créditos/fontes/licenças anexos.
Prévia artística para avaliação, sem commit/push/merge.
''',encoding='utf-8')
manifest={'created_utc':STAMP,'source_stage':str(STAGE),'files':{f:hashlib.sha256((ROOT/f).read_bytes()).hexdigest() for f in sorted(files)},'exe_sha256':hashlib.sha256(exe.read_bytes()).hexdigest(),'save_dependencies':False}
(QA/'package_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
with zipfile.ZipFile(OUT/'Senu_Quaternius_portatil.zip','w',zipfile.ZIP_DEFLATED) as z:
    for name in ['Senu_Quaternius.exe','LEIA-ME.txt','Godot-LICENSE.txt','Godot-COPYRIGHT.txt','CREDITOS.txt','FONTES.json','Quaternius-ranger-LICENSE.txt','Quaternius-base-LICENSE.txt','Quaternius-animations-LICENSE.txt']:z.write(OUT/name,arcname='Senu_Quaternius/'+name)
print('PACKAGE_OK',exe,'files',len(files),'MiB',round(exe.stat().st_size/1024**2,1),flush=True)
