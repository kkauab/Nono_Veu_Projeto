# Senu 3D+2D v1

Laboratório isolado: os quadros do Senu são renderizados no Blender, um por um, a partir do rig v12, e uma camada 2D de efeitos fica por cima. Nenhum sprite é escalado, girado ou deformado em tempo real. Campanha, saves, atlas do jogo e laboratórios anteriores não foram alterados.

## Testar

Abra `TESTAR_SENU_3D2D_V1.cmd`. O nome é parecido com o `TESTAR_SENU_3D_2D_V1.cmd`, que é o laboratório antigo `senu_hibrido_v1`. À esquerda fica o Senu atual do jogo, com o mesmo script e os mesmos sprites. À direita fica o Senu novo. Os dois recebem as mesmas teclas.

- WASD: mover (partida, corrida e parada)
- J ou clique: golpe, com combo de 3 na janela de combo
- F: golpe pesado
- Espaço: esquiva. Depois do contato, ela cancela a recuperação do golpe.
- V: alterna entre lado a lado, só o novo e só o atual. 1, 2 e 3 escolhem o modo direto.
- Z: lupa 2× · R: reposicionar · Esc: sair

## Como funciona

- **Render:** `tools/blender/senu_3d2d_v1/`. `senu_rig.py` monta a cena: toon de 3 tons, luz fixa da esquerda (mesmo vetor da v12), câmera ortográfica a 45°, 1 amostra (sem antialiasing), alfa binário e contorno externo de 1 px. `clips.py` define as poses-chave no rig e a duração de cada quadro em ticks de 1/24 s. `pose_ops.py` faz inclinação, torção, queda de pélvis com IK das pernas e esticar/achatar da coluna, tudo no rig. O Senu tem cerca de 44 px de altura em pé.
- **Clipes:** repouso (10 quadros, respiração), corrida, partida, parada, golpe_1 (corte de frente), golpe_2 (revés), golpe_3 (golpe descendente com aterrissagem), pesado e esquiva. São 8 direções, 664 quadros no total, em `assets/sprites/senu_3d2d_v1/`.
- **Manifesto:** `senu_3d2d_v1.json` traz os ticks e os eventos de cada clipe (`antecipacao`, `corte`, `contato`, `janela_cancelar`, `janela_combo`, `poeira`, `fim`). O gameplay (`scripts/art/senu_3d2d_v1/senu_3d2d.gd`) usa esses eventos como única fonte de tempo.
- **Combate do laboratório:** a entrada fica guardada por 140 ms e não vence durante o hitstop. O hitstop só para o Senu e o alvo, por 4 quadros a 60 Hz no leve, 5 no golpe 3 e 7 no pesado. `Engine.time_scale` não muda.
- **Efeitos 2D:** gerados por `tools/senu_3d2d_v1/gerar_efeitos.py` em `assets/sprites/senu_3d2d_v1/efeitos/`. São arcos de corte desenhados por golpe e por direção (4 quadros), poeira de passo e de parada, faíscas e o boneco-alvo com 3 quadros. O clarão branco do alvo vem do shader `flash.gdshader` e dura 2 ticks.

## Regenerar

```powershell
& 'D:\blender.exe' --background --factory-startup --python 'D:\Nono_Veu\tools\blender\senu_3d2d_v1\render_senu_3d2d.py'
python tools/senu_3d2d_v1/gerar_efeitos.py
```

A prévia de clipes vai para `qa/senu_3d2d_v1/previa_*.png`:

```powershell
& 'D:\blender.exe' --background --factory-startup --python 'D:\Nono_Veu\tools\blender\senu_3d2d_v1\render_senu_3d2d.py' -- --preview golpe_1,golpe_2 --dirs 0,1,2
```

Captura e GIF: rode o laboratório com `--fixed-fps 30 ... -- --qa --capturar` e depois `python tools/senu_3d2d_v1/montar_gif.py`.

## Verificado

- Render completo: 9 clipes × 8 direções, nenhum quadro vazio ou encostado na borda.
- `tests/senu_3d2d_v1_test.gd`: 1574 verificações aprovadas. Cobrem o manifesto (regiões, pivô, soma dos ticks, ordem dos eventos, corte em 1 tick e contato segurando), o combo 1→2→3, o buffer que expira, a esquiva que só cancela depois do contato e o hitstop local leve e pesado.
- Captura roteirizada de 8,4 s com os dois Senus: 4 contatos e 39 eventos. Resultados em `qa/senu_3d2d_v1/`: `lado_a_lado_*.png`, `senu_3d2d_v1_lado_a_lado.gif` e `senu_3d2d_v1_novo_3x.gif`.

## Limitações

- A base dos movimentos vem dos clipes Quaternius da v12, ajustados por poses-chave. Golpe 2, golpe pesado e parada são composições novas que ainda precisam de avaliação humana.
- O arco de corte é desenhado por geometria e não segue exatamente a lâmina em todas as direções.
- O Senu atual do jogo, à esquerda, usa o combate real. O hitstop global dele fica desligado no laboratório.

## Visual "Guerreiro do Nilo" (aguardando aprovação)

Este figurino usa o mesmo esqueleto da v12, então as animações valem para ele. Fica em `tools/blender/senu_3d2d_v1/figurino_nilo.py`:

- capa verde-petróleo longa, presa no ombro esquerdo e pesada nos ossos `cape_*`
- ombreira de bronze
- duas pontas de faixa vinho com ossos próprios, que arrastam no movimento
- cabeça 13% maior e ombros mais abertos, feitos no rig
- pele mais quente, linho mais claro e calça mais escura, para dar contraste

As folhas para aprovar estão em `qa/senu_3d2d_v1/design/`: turnaround v1 × Nilo, poses de ação e ampliação. Para gerar de novo:

```powershell
& 'D:\blender.exe' --background --factory-startup --python 'D:\Nono_Veu\tools\blender\senu_3d2d_v1\render_senu_3d2d.py' -- --design
```

O atlas do laboratório ainda usa o figurino v1. Depois da aprovação, o atlas deve ser gerado com `-- --figurino nilo`, mas o arrasto da faixa por quadro ainda precisa ser ligado ao render completo.

## Prévia 3 — "Senu clássico" (aguardando aprovação)
Pedido de Kauã: mais marcante, mas simples e parecido com o Senu antigo. `tools/blender/senu_3d2d_v1/figurino_classico.py` reproduz as folhas originais (`art/pixelorama/senu/sources/`): manto verde-petróleo nos dois ombros com barra dourada, ombreiras pequenas de bronze, faixa de cabeça de linho com pontas, túnica/calça claras, cinto de couro; cabeça maior, coluna ereta e base mais fechada (`narrow` na guarda, usado só por esse figurino). Folhas em `qa/senu_3d2d_v1/design/previa_3/` (em cima o Senu atual do jogo, embaixo a prévia); prévias 1 e 2 preservadas em `previa_1/` e `previa_2/`. Gerar: `blender --background --factory-startup --python tools/blender/senu_3d2d_v1/render_senu_3d2d.py -- --design`. O atlas ainda usa o figurino v1.

## Figurino em uso: Senu clássico com capa corrigida (prévia 4, aprovada por Kauã em 11/12/2026)
A capa atravessava o corpo. `tools/blender/senu_3d2d_v1/figurino_capa.py`: capa em malha simples presa a uma cadeia própria de 4 ossos (`manto_0..3`, ombros → panturrilha); balanço por molas amortecidas calculado quadro a quadro e assado na pose (`simular`), com limites que a mantêm atrás da linha do tronco. A capa (objetos `Senu_Manto*`) é renderizada em camada separada e composta por direção: atrás do corpo nas vistas de frente/lado, na frente nas de costas (5, 6, 7). A gola verde é peça rígida do tronco. Verificação automática: `render_layers(check=True)` conta pixels fora da regra (`erros`, deve ser 0) e pixels em que a capa 3D atravessaria o corpo e a ordem de camadas escondeu (`corrigidos`).
- Prévia: `blender ... render_senu_3d2d.py -- --capa` → `qa/senu_3d2d_v1/design/previa_4/` (GIF frente/lado/costas, quadros-chave, turnaround, `verificacao_capa.json`: 77 quadros × 3 vistas, 0 erros).
- Todas as animações × 8 direções: `-- --verificar-capa`. Atlas atual gerado com `-- --figurino capa` (664 quadros, 1024×1480; verificação da capa em todos: 0 erros, 7989 pixels de atravessamento escondidos pela ordem de camadas, também gravada no manifesto em `verificacao_capa`). O atlas do figurino v1 está guardado em `qa/senu_3d2d_v1/atlas_figurino_v1/`.

## Revisão de 12/12/2026 — postura curvada, capa com volume, fluidez, poder (Q) e arcos pela lâmina
Pedido de Kauã: mais curvado como antes, capa ajustada, mais fluidez e o poder do Q animado. Cópia do atlas e dos efeitos anteriores em `qa/senu_3d2d_v1/atlas_classico_capa_2026-12-11/`.
- **Postura:** `figurino_capa.pose` não endireita mais a coluna (só abre um pouco os ombros); guarda com base menos fechada (`narrow` 0,15).
- **Capa:** seção que envolve costas e os dois ombros (15 colunas em arco de ±118°), dobras alternadas que viram 3 tons na rampa toon, camada própria (0 atravessamentos). Pontas da faixa mais finas, apontadas pela gravidade para trás (não espetam mais para cima).
- **Capa sem salto:** cada clipe começa a mola da capa na média dos estados finais dos clipes que costumam vir antes (`PRED`); medição em `qa/senu_3d2d_v1/capa_transicoes.json` (salto da barra: máximo 43→23 px, médio 11→7 px).
- **Fluidez:** mais intermediários em partida, parada, entrada/saída dos golpes, recuperação do golpe 3/pesado e volta da esquiva; tempos de contato/janelas/fim iguais.
- **Poder (Q, `weapon_power`):** clipe `poder` (8 direções): carga com o Khopesh erguido, salto e golpe cravado no chão; eventos `carga`, `antecipacao`, `corte`, `contato`, `onda`, `poeira`, `janela_cancelar`, `fim`; acerta em volta (alcance 48), hitstop 8, dano 34; efeitos `poder_carga.png` e `poder_onda.png` (gerar_efeitos.py).
- **Arcos:** `smear_lamina.py` projeta a ponta e o meio do Khopesh pela câmera dos quadros em passos de u=0,025 e desenha a faixa varrida (4 quadros, ticks 1,2,2,2, paleta marfim/ouro/bronze, pontilhado ordenado). `efeitos.json` → `smear` com `fonte: lamina`; o smear geométrico antigo ficou como `smear_geometrico`. Comando: `-- --smears`.
- **Verificado:** 920 quadros, capa 0 erros; testes 2144 verificações, 0 falhas; captura 307 quadros; GIFs em `qa/senu_3d2d_v1/` + `diagonal_frente_direita_4x.gif` (`-- --diagonal`).
- **Capa mais solta (aprovada por Kauã em 13/12/2026, em uso no atlas):** `figurino_capa2.py` — 3 cadeias (esquerda, centro, direita) × 6 ossos, molas progressivas (cada osso mais macio que o de cima, onda descendo pela capa, 1-2 rebotes ao parar), vento com ruído (suave parado, forte correndo), infla na esquiva/poder/golpe 3/pesado. Atlas: `-- --figurino capa2`; arcos: `-- --figurino capa2 --smears`; diagonal: `-- --figurino capa2 --diagonal`. Comparação com a capa anterior em `qa/senu_3d2d_v1/design/previa_5/`. Cópia do atlas anterior em `qa/senu_3d2d_v1/atlas_capa_volume_2026-12-12/`.
- **Arcos com profundidade:** cada amostra compara a profundidade da ponta do Khopesh com a do tronco (`spine_03`); os trechos atrás viram `smear_lamina_atras.png` (`efeitos.json` → `smear_atras`), desenhados sob o Senu, e os da frente ficam sobre ele.
- **Vista de costas:** braço, ombreira e Khopesh (camada `bracos`) aparecem por cima da capa quando, no render com profundidade real, estão na frente dela (contados em `bracos`).
- **Verificado (capa2):** 920 quadros, capa 0 erros (21.563 px de braço/arma revelados de costas); testes 2144 verificações, 0 falhas; captura 307 quadros; GIFs refeitos. Salto da capa entre clipes: máximo 56→27 px, médio 15→12 px (a capa mais solta balança mais, então sobra mais diferença entre clipes do que na capa de 1 cadeia).
- **Limites:** o arco é dividido só por trecho (frente/atrás do tronco), sem recorte fino pela silhueta; a herança da capa usa a média dos clipes anteriores, então um caminho raro ainda pode dar um pequeno salto.

## Capa v4 (30/12/2026, em uso em 11 atlas)
Pedido do Kauã: a capa ainda entrava no corpo em golpes e na corrida.
- **Causa:** a capa3 atravessava o tronco de verdade e a ordem de camadas por direção escondia isso, deixando buracos no tronco e cortes secos na perna.
- **`figurino_capa4.py`:** a capa3 vira guia e um pano (distâncias fixas, limite de esticamento, colisão com tronco, quadril, braços, pernas, pés e bolsa) é simulado por cima; no fim cada ponto é encostado para fora da malha real.
- **Composição (`compor_real`):** quem fica na frente vem da profundidade real, pixel a pixel, nas 8 direções. Se a bolsa cruza a capa, a capa é desenhada por cima.
- **Medição (faces da capa cruzando a malha do corpo, por quadro):** Khopesh 107 de 115 quadros na capa3, 6 de 115 na capa4 (mesma medida). Adagas 11/126, Chave-Lança 9/115, comum 12/55, lança comum 0/55, passos 2/168, totem 9/36 na capa4 (não medidos na capa3 com este critério). Os que sobram são poucas faces. Contagem em `verificacao_capa` de cada JSON (`cruza_bolsa` é contada à parte).
- **Regenerar:** `render_senu_3d2d.py -- --paleta v2 --figurino capa4 --golpes` (+ `--conjunto adagas` ou `--lanca`); `--conjunto comum|lanca_comum|totem_*`; `--passos comum|adagas|lanca`. `--rapido` usa Cycles com 1 amostra, para máquina sem placa de vídeo (foi o usado).
- **Verificado:** ticks, eventos, duração, pivô e número de quadros iguais aos anteriores; `senu_3d2d_v1_test` 2144 verificações, 0 falhas. `senu_3d2d_campanha_test` 372 e `senu_remo_3d2d_test` 615, 0 falhas. Falta avaliação jogando.
- **Limites:** nado/embarque (`_mar`) e remo seguem com a capa3.
- Voltar: `qa/senu_3d2d_v1/atlas_capa3_2026-12-30/VOLTAR.txt`. Comparação: `qa/senu_campanha/capa_v4/`.

## Capa v3 (14/12/2026, ainda em uso só em `_mar` e no remo)
Pedido do Kauã: a capa ainda entrava no personagem em algumas direções e parecia dura nas costas.
- **Diagnóstico:** a verificação antiga (`erros`) só conferia se a ordem das camadas foi aplicada e por isso dava sempre 0. O critério novo mede (1) vértices da capa dentro de coxas/canelas/braços (cápsulas medidas na malha, `figurino_capa3.penetracao`) e (2) pixels em que a regra por direção contradiz a profundidade real. Na capa2: 124 de 131 quadros com atravessamento (843 vértices nas pernas, 642 nos braços, até 10 cm), pior na corrida/golpes vistos de lado (perna cortando a capa) e de costas (braço/arma pela metade); a capa não puxava no andar e travava no limite do tronco.
- **`figurino_capa3.py`:** cada osso testa as pernas e abre até ficar fora (o piso entra também como meta da mola: a perna chuta e a capa volta com atraso); balanço lateral e quique pela pélvis e pelo giro real dos ombros; andar puxa a capa; piso suave; topo de cada lado segue o ombro/respiração; dobras verticais pelo passo; vento no corpo; molas com mais atraso e rebote; herança entre clipes (`PRED`).
- **Composição (`compor_profundidade`):** tronco e cabeça seguem a regra por direção; braços, armas e (de frente/lado) pernas e pontas da faixa seguem a profundidade real. De costas, as pernas ficam sob a capa.
- **Resultado (131 quadros):** pernas 843→269 vértices, braços 642→325. Sobram atravessamentos pequenos, sobretudo braços junto às laterais da capa no repouso, escondidos pela ordem de profundidade.
- Comparação: `-- --paleta v2 --comparar-capa-v3 capa2|capa3` e `-- --montar-capa-v3` → `qa/senu_campanha/capa_v3/` (GIFs atual × nova, `diagnostico_capa.json`). Atlas: `--figurino capa3` (+ `--conjunto comum|adagas|lanca_comum|mar`, `--lanca`). Atlas da capa2 guardados em `qa/senu_3d2d_v1/atlas_capa2_paleta_v2_2026-12-14/`.

## Golpes dos presets CC0 (21/12/2026, em uso nos atlas de Khopesh, Adagas e Chave-Lança)
- `golpes_presets.py`, ligado por `-- --golpes` (somar aos argumentos de sempre: `--paleta v2 --figurino capa3`, `--conjunto adagas`, `--lanca`, `--smears`). Sem `--golpes`, saem os golpes antigos.
- Khopesh golpe_1, golpe_2, golpe_3 e pesado: Universal Animation Library 2 (Quaternius). Adagas golpe_1, golpe_2 e pesado, e Chave-Lança golpe_1, golpe_2 e pesado: KayKit Character Animations 1.1. Fontes e licenças CC0 em `art/third_party/golpes_presets_cc0/`.
- Ticks, eventos e duração são iguais aos anteriores; o giro do quadril é limitado a cerca de 55 graus e o corpo é recentrado no pivô.
- Os atlas em uso juntam os golpes novos com os outros quadros antigos, pixel a pixel. Uma renderização completa muda também as dobras da capa nos demais clipes (a simulação depende dos clipes vizinhos).
- Voltar: `qa/senu_3d2d_v1/atlas_antes_golpes_ual2_2026-12-21/VOLTAR.txt`.
## Remo (14/12/2026)
`remo_3d2d.py` (`-- --paleta v2 --remo [--dirs ...] [--previa]`): Senu sentado de costas para a proa, remos 3D presos aos toletes do casco `boat_v4`, 16 direções do barco, clipes parado (4), remar (8), virar_estibordo e virar_bombordo (8). As âncoras do casco (assento, toletes) são convertidas por direção para o mundo do Blender (o casco projeta o chão com y·0,5). Camadas: fundo do casco, base (Senu + remos, corpo recortado pelo fundo do casco), borda, remo próximo por fora. Atlas `senu_3d2d_v1_remo`; no jogo `scripts/world/senu_remo_view.gd`. Captura em jogo: `tests/senu_remo_captura.gd -- --qa` (com janela).

## Passos de lado e de costas (28/12/2026)
Sete clipes `passo_*` (8 quadros × 8 vistas) nos atlas `senu_3d2d_v1_passos_{comum,adagas,lanca}`, feitos a partir da caminhada em `tools/blender/senu_3d2d_v1/passos_3d2d.py`: o tronco fica na mira e o caminho dos pés gira. A passada de cada clipe vem no JSON (`passada`). Regenerar: `render_senu_3d2d.py -- --passos comum` (ou `adagas`, `lanca`). Só são usados quando o mouse está em uso e o corpo segue a mira.
