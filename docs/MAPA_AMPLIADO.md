# Porto ampliado 1,5× e monumentos 3D+2D (13–14/12/2026)

Pedido do Kauã: um mapa grande o bastante para o jogador gastar tempo procurando e
resolvendo puzzles, com construções na escala dos personagens 3D+2D. Decisões
marcadas por ele na análise do mapa: fator 1,5× por eixo, esticar o que existe
(em vez de só acrescentar salas) e tempo-alvo de 60–90 min no Porto.

## Como a escala funciona
- Todos os arquivos continuam com as coordenadas do desenho original (tiles de
  `port_layout.gd`, `port_dressing.gd`, NPCs, inimigos, marcadores, ilhas).
- `PortLayout.WORLD_SCALE = 1.5`: `iso()` multiplica o tile do desenho antes de
  projetar e `unproject()` divide. Cada tile do desenho vira um losango de 96 × 48 px
  (`PortLayout.TX`/`TY`) no chão, nos paredões, na colisão das bordas e no fundo do
  mergulho (`sea_dive.gd`).
- Construções, atores, texturas do chão e velocidades não mudam: crescem só as
  distâncias. Os sinais de chão (`_draw_seal`) acompanham a escala.
- A água usa `tile_scale` nos shaders `harbor_pixel_water` e `harbor_pixel_underwater`
  (posto por `sea_depth.gd`/`sea_dive.gd`).
- Os interiores das casas (x ≥ `INTERIOR_X` = 140) mantêm a escala antiga, para os
  móveis não ficarem espaçados. `SEA_RECT` cresceu para baixo até cobrir o recife.
- `WORLD_SCALE = 1.0` devolve o mapa antigo sem outra mudança.

## Monumentos 3D+2D
- Fonte: `tools/blender/monumentos_3d2d/monumentos.py` (Blender 5.2, `D:\blender.exe`),
  com o material toon e o pós-processo do Senu (`senu_rig.py`). Câmera isométrica 2:1;
  escala calibrada pela altura do glb do Senu (44 px). Pedra envelhecida, areia
  acumulada, lascas e entulho; cores trocadas pela paleta do atlas v7.
- Instalação: `python tools/blender/monumentos_3d2d/instalar.py` copia os PNG para
  `assets/world/monumentos_3d2d_v1/` com o manifesto (pivô, tamanho e polígonos de
  colisão medidos no Blender). Depois, `--import` no Godot.
- `port_art.gd` lê o manifesto; `world_prop.gd` usa os polígonos do manifesto como
  colisão. Chave `nono_veu/arte_3d2d/monumentos` ou `--monumentos-antigos` volta ao v7.
- Tipos: `lighthouse` (substitui o farol v7), `grand_temple`, `grand_warehouse`,
  `grand_arch` (uma colisão por pilar, a passagem fica livre) e `grand_obelisk`.
  Colunas, estátuas, templos e armazéns genéricos continuam do atlas v7.
- Posições (`port_dressing._populate_districts`, com alternativas se não couber):
  Farol no Terraço do Farol, Templo no Arquivo dos Nomes Velados, Armazém no Armazém
  das Vozes (no lugar de um armazém v7), Arco no Portão das Caravanas, obeliscos na
  Escadaria dos Peregrinos e na Estrada do Sal.

## Terra firme (14/12/2026)
Pedido do Kauã: o mar não fica embaixo de um piso. O Porto agora está numa faixa de
terra (`PortLayout.COAST`); o mar fica só fora da costa, na bacia do porto interno e
no canal que a liga ao mar (`HARBOR_WATER`: passa sob a Ponte dos Barqueiros e pelo
Cais do Cobre).
- `land_tiles()`: dentro da costa, fora do chão, das poças (`WATER_HOLES`) e da água
  do porto. Bolsões de até `POOL_MAX` tiles cercados de chão continuam tanques.
- `wall_tiles()`: a terra que encosta no chão (também na diagonal) é um muro baixo de
  cantaria (`WALL_H`); os conectores são os portões. Sobre a água, o muro desce até a
  linha d'água. O resto é areia batida com manchas de mato (`_draw_land`).
- Calçada que encontra terra tem meio-fio (`CURB`), não paredão. A margem da terra
  tem colisão para o nado e o barco; a profundidade do mar, as escadas do cais e a vida
  na água tratam a terra como chão.
- `port_dressing._populate_land`: casas (armazém v7), palmeiras, muros caídos e
  entulho na terra, só de enfeite, sem colisão própria; nunca sobre o muro.

## Caráter de cada distrito (14/12/2026)
Pedido do Kauã: cada parte com identidade própria e mais coisas que façam sentido.
- `tools/blender/monumentos_3d2d/kit.py`: 24 peças de ofício no mesmo processo dos
  monumentos (ânforas, rede, cestos, corda, sacos, monte de sal, carroça, estela,
  mesa de oferendas, esfinge, estante de papiros, mesa de escriba, sarcófago, forno
  de bronze, bigorna, tenda, poço, shaduf, esfera armilar, moita de papiro, armas,
  lenha, cabeça soterrada, tapete). `instalar.py` as põe no manifesto como `kit_<nome>`.
- `port_dressing.CHARACTER`: o tema de cada sala (mercado: tapetes, cestos, sacos;
  fornos: fornos, bigornas, lenha; arquivo: estantes, sarcófagos; observatório:
  esferas; Estrada do Sal: montes de sal e tendas…). `CHARACTER_MAX` limita as peças
  de destaque. Faixa junto às bordas mais ilhas de três peças nos quartos das salas
  grandes; as ruas em cruz pelo centro, portas, peças de missão e paradas dos
  moradores ficam livres. Tapete, papiro e sal não bloqueiam.
- Na terra: moitas de papiro e shaduf na margem; cabeças soterradas, poços e
  carroças longe dos muros.

## Próximos passos
- Encher os espaços que ficaram vazios com conteúdo de exploração (fase 2–4 da análise):
  ruas nos conectores, camada de baixo (esgotos) e de cima, puzzles refeitos.
- Avisar o Gustavo: os dados dele não mudaram, mas o mundo agora é 1,5× maior.
