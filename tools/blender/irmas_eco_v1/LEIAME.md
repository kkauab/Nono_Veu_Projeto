# Irmãs do Eco v1 (3D+2D) — laboratório

Piloto da chefe da Tumba. **Não está na campanha; depende da aprovação do Kauã.**

Usa só o esqueleto de `assets/models/senu_quaternius_v12/senu.glb`. Corpo, roupa, cabelo, fitas e clipes são feitos por script nesta pasta.

| Arquivo | Para quê |
|---|---|
| `clips_irmas.py` | poses e clipes; o formato está explicado no topo |
| `figurino_irmas.py` | corpo, vestido, cabelo, fitas |
| `panos.py` | física do cabelo e das fitas |
| `paleta.py` | cores das duas irmãs |
| `render_irmas.py` | teste, folha, manifesto e prévia |

Saída: `assets/sprites/irmas_eco_v1/` (folha, manifesto, paleta, shader) e `qa/irmas_eco_v1/` (prévias).
Célula 256×256, pivô nos pés em 128,160, 24 tiques por segundo, 8 direções na ordem do manifesto.

## Comandos

Na raiz do projeto, com `B` = caminho do Blender 5.2:

```
B --background --factory-startup --python tools/blender/irmas_eco_v1/render_irmas.py -- <opções>
```

- Testar poses: `--debug lash:15:1,lash:20:1 --zoom 3 --saida <arquivo.png>` (clipe:tique:direção)
- Refazer a folha: `--atlas --so idle,walk`, depois `--acrescentar lament`, depois `--acrescentar lash` (cada parte leva até cerca de 1 minuto). **`--atlas` recomeça a folha**: os clipes que não estiverem em `--so` saem dela até serem acrescentados de novo.
- Prévias: `--previa`
- Repintar sem renderizar: `--paleta` (escrito, ainda não executado)

## Acrescentar um clipe

1. Em `clips_irmas.py`, crie as poses com `pose(LUTO, ...)`, ponha o clipe em `CLIPES` e o nome no fim de `ORDEM`.
2. Num golpe, comece em `_respira(0)` e termine em `pose(_respira(0), fita_r=REPOUSO)`; sem isso a fita salta na volta ao repouso.
3. Marque em `eventos` ao menos `antecipacao`, `contato` e `recuperacao`, em tiques.
4. Veja com `--debug` em várias direções, inclusive 0 e 4 (perfil).
5. `--acrescentar nome`: os clipes que já estão na folha ficam iguais pixel a pixel. Um nome que já está na folha é recusado; para mudar um clipe pronto, refaça a folha.
6. Importe no Godot (`--headless --path . --import`).

Laço de fita: `ca=360` em `g(...)` fecha a curva. Está previsto, mas nenhum clipe o usa e não foi testado.

## Usar no jogo

- Leitura: `scripts/art/personagens_3d2d/manifest_sheet.gd` com o `.png` e o `.json`; filtragem Nearest.
- Cor: `ShaderMaterial` com `irmas_eco_v1_paleta.gdshader`, `paleta` = `irmas_eco_v1_paleta.png`, `linha` = 0 (ouro velho) ou 1 (violeta).
- Irmã espelhada: desenhe a direção `posmod(4 - dir, 8)` com escala x = -1. A luz dela passa a vir da direita.
- Lamento: para sustentar, repita de `laco_inicio` a `laco_fim`; essa repetição não foi conferida no jogo.
- `alcance_px` do `lash` é a distância no chão entre o pivô e a ponta da fita.

## Limites

- Sem clipes de dano, queda, morte ou laço.
- A saia é feita de anéis e não aceita corpo deitado. Para a morte, a sugestão é ajoelhar e afundar no linho (não testado).
- De perfil, no lamento, os dois braços se sobrepõem.

# v2: todos os clipes da luta

**Laboratório; depende da aprovação do Kauã.** A v1 continua como estava. Mesmo modelo, mesmas paletas, mesma célula (256×256, pés em 128,160).

| Arquivo | Para quê |
|---|---|
| `clips_irmas_v2.py` | os 15 clipes do contrato; o topo explica as chaves novas (`giro`, `toca_r/l`, `g2`, `piso`, `po`, `rastro`...) |
| `render_irmas_v2.py` | render por partes, montagem, folha de poses e GIFs |

Saída: `assets/sprites/irmas_eco_v2/` e `qa/irmas_eco_v2/`. A luz vem da esquerda nas duas irmãs: **não espelhe a violeta**, troque só a `linha` da paleta.

```
B --background --factory-startup --python tools/blender/irmas_eco_v1/render_irmas_v2.py -- <opções> --cache <pasta>
```

1. Testar: `--ver linho:19:1,po:25:2 --zoom 3 --saida <arquivo.png>` (clipe:tique:direção)
2. Renderizar: `--render linho`; o `coro` em duas partes (`coro:0-3`, `coro:4-7`) e o `nome` em quatro (`nome:0-1` ...), para cada execução ficar perto de 1 minuto
3. Juntar: `--montar` lê a pasta de `--cache` e refaz a folha inteira; precisa das partes de **todos** os clipes nela
4. Prévias: `--poses` e `--gifs [clipe,clipe]`; depois, importar no Godot

Para mudar um clipe, renderize só ele e monte de novo. Se a pasta de partes se perdeu, renderize todos.

- `coro`: o corpo gira 120° entre as batidas, e em `contato_2` e `contato_3` o desenho volta ao zero. Quem toca o clipe precisa virar a mira 120° (sentido horário na tela) nesses instantes.
- `nome`: os sinais ficam sempre da esquerda para a direita da tela, por isso a pose muda com a direção.
- `intro`, `transition`, `defeat`, `dead`: uma direção só; as 8 chaves do manifesto apontam para os mesmos quadros. Para ter as 8, tire `"direcoes": 1` do clipe.
- `dead` continua o último quadro de `defeat`.

## v2b: retoque das poses fracas (aguarda aprovação)

`clips_irmas_v2b.py` traz só as poses refeitas (`REFEITOS` diz clipe e direção) e `render_irmas_v2b.py` usa a v2 para o resto. Mesmos nomes, tempos, contatos, célula e pivô.

1. Testar: `render_irmas_v2b.py -- --ver po:25:0 --saida <arquivo.png> --cache <pasta>` (tique `todos` mostra todos os desenhos)
2. Renderizar: `--render po:0-2`, em partes de cerca de 1 minuto
3. Juntar: `--montar --fora <pasta>` copia da folha v2 os quadros fora da lista, compara e imprime `mudou fora da lista`. A v2 precisa estar em `assets/`: guarde-a antes de pôr a v2b no lugar.

- `intro`, `transition`, `defeat` e `dead` passam a ter 8 direções e `uma_direcao` fica vazia.
- `nome` de perfil: os cinco sinais vêm de `LEQUE`.
