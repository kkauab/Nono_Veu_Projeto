# Objetos ainda no modelo antigo — inventário (22/12/2026)

Conferido no código e no mundo carregado (`-- --qa`), não pelos documentos. A contagem vem
de `world.actors` numa jornada nova: Porto, ilhas, mar, interiores e Galeria. "v7" é o atlas
2D `assets/world/port_pixel_v7.png` (células de 192 px pintadas); "código" é `draw_*` em
GDScript; "3D+2D" é o processo de `tools/blender/monumentos_3d2d` (já em uso pelos 24
`kit_*`, o Farol, os `grand_*` e o totem das torres).

Colisão: "pegada" = polígono de `footprint()` (StaticBody + grupo `world_obstacles`).
Interação: tecla E (grupo `interactables`, raio 43 px).

## 1. Barcos e embarcações — 12 peças

| Tipo | Onde é desenhado | No mapa | Estados / animação | Colisão | Interage |
|---|---|---|---|---|---|
| Barco do Senu (casco) | `sea_boat.gd:154` → `sea_art.gd` folha `boat_v4` (Pixelorama, 16 direções × 10 quadros) | 1 | 16 direções, remar, balanço de 1 px, tremor da mordida, barra do casco | corpo próprio (mar) | sim (embarcar, remar) |
| Senu remando | `senu_remo_view.gd:78` (atlas 3D+2D `senu_3d2d_v1_remo`, já novo) sobre o casco em camadas do `boat_v4` | — | parado/remar/virar × 16 | — | — |
| Navio mercante | `trade_ship.gd:143` → `port_art.draw_prop("boat")` (v7) | 2 | navega, espelha, esteira em código (`trade_ship.gd:44`) | não | não |
| Barcos atracados (cais) | `world_prop.gd:306` (v7 `boat`, reserva em código) | 5 | parado, linha d'água por shader | pegada | não |
| Barcos das ilhas | `isle.gd:66` → `sea_art` folha `isle_v1` (`boat_moor`) | 4 | parado | pegada | não |
| Escadas de subida do mar | `sea_ladders.gd:32/52` (código) | 26 | — | não | sim (subir) |
| Naufrágio do Recife (fundo) | `sea_dive.gd:385` folha `seabed_v1/props.png` | 1 casco + 5 ânforas + 1 estela | mergulho | não | ânforas e estela |

Píeres: chão `ground_v8` (texturas), fora deste inventário.

## 2. Mecanismos — 19 peças

| Tipo | Onde | No mapa | Estados | Colisão | Interage |
|---|---|---|---|---|---|
| Sinos (sol, lua, estrela) | `interactable.gd:181` (arco v7 encolhido + sino em código) | 3 | tocado (fica verde-água), símbolo por `item_id` | pegada | sim |
| Sino do pescador | `interactable.gd:126` (código) | 1 | tocado | pegada | sim |
| Alavancas | `interactable.gd:149` (código: caixa + traço) | 3 | só a cor muda ao abrir; não vira | pegada | sim |
| Válvulas / comportas | `interactable.gd:198` (muro v7 + roda em código) | 4 | 0–6 marcas de nível (`puzzle_value`) | pegada | sim |
| Altar da água | mesmo ramo | 1 | nível de água | pegada | sim |
| Portões | `port_gate.gd:56` (fatias em código + pilares v7) | 5 | aberto/fechado | segmento | não (abre por puzzle) |
| Portão do selo / cadeado do chefe | `interactable.gd:178` / `:210` | 1 + 1 | aberto | pegada | sim |

## 3. Pedras dos puzzles e relicários — 39 peças

| Tipo | Onde | No mapa | Estados | Colisão | Interage |
|---|---|---|---|---|---|
| Obeliscos giratórios (dial) | `interactable.gd:210` (pilar v7 + ponteiro em código) | 3 | 4 posições (`puzzle_value` × 90°) | pegada | sim |
| Altar das estrelas | mesmo ramo | 1 | aceso | pegada | sim |
| Estela de Thoth (glyph) | `interactable.gd:153` | 1 | brilho | pegada | sim |
| Inscrições / lembranças / pistas | `interactable.gd:164` (pilar v7 + linhas) | 1 + 2 + 5 | lida | pegada | sim |
| Marcas de Iri | `interactable.gd:222` (código) | 4 | achada | pegada | sim |
| Relicário de Iri | `interactable.gd:232` (código) | 1 | 0–4 encaixes, aberto | pegada | sim |
| Esconderijo (cache) | `interactable.gd:170` (caixa v7 + tampa em código) | 1 | aberto | pegada | sim |
| Peças das ilhas e do Claustro (estela, lição, placa, baú, nicho, caixa, tora, tábua) | `extra_fixture.gd:52` (pilar/caixa v7 + código) | 16 | lida/aberta | pegada | sim |
| Registros do Porteiro | `gatekeeper_record.gd:3` (código) | 4 + 1 restos | lido | pegada | sim |

Totens das torres (6) já são 3D+2D e ficam fora daqui. A Porta das Três Lembranças é feita
por `clue`/`memory` + `gate`, já contados acima.

## 4. Caixas e carga — 92 peças no Porto + itens das ilhas

| Tipo | Onde | No mapa | Estados | Colisão | Interage |
|---|---|---|---|---|---|
| Caixas | `world_prop.gd:254` (v7 `cargo`) | 25 | — | pegada | não |
| Barris | `world_prop.gd:236` (célula de carga v7 encolhida ×0,72) | 14 | — | pegada | não |
| Cabeços de amarração | `world_prop.gd:331` (código) | 10 | — | pegada | não |
| Bancas de feira | `world_prop.gd:287` (v7 `stall`) | 8 | — | pegada | não |
| Braseiros / tochas | `world_prop.gd:324` (v7 `brazier` + chama em código) | 68 | chama tremendo | pegada | não |
| Objetos de missão (ânfora, baú, cavalete) | `interactable.gd:121` → `interior_art` (2D) ×0,7 | 3 | — | pegada | sim |
| Carga das ilhas (fardos, barris, caixas, ânforas, redes, braseiros…) | `isle.gd:66` folha `isle_v1` | ~40 | — | algumas | não |
| Lanterna de teste (gostou) | `qa/teste_image_to_3d/` (fora do jogo) | 0 | — | — | — |

## 5. Construções — 339 peças

| Tipo | Onde | No mapa | Colisão |
|---|---|---|---|
| Armazéns / casas (com porta) | `world_prop.gd:266` (v7 `warehouse`) | 48 | pegada medida |
| Muros | `world_prop.gd:339` (v7 `wall`) | 85 | pegada |
| Arcos | `world_prop.gd:280` (v7 `arch`) | 14 | dois pés |
| Pilares / colunas | `world_prop.gd:247` (v7 `obelisk`) | 79 | pegada |
| Estátuas | `world_prop.gd:317` (v7 `obelisk`) | 32 | pegada |
| Templos pequenos | `world_prop.gd` (v7 `temple`) | 2 | pegada |
| Escadaria | v7 `stairs` | 1 | — |
| Entulho / ruínas | `world_prop.gd:347` (código) | 81 | pegada |
| Soleiras de porta | `houses.gd:48` (código) | 18 | não |

Palmeiras (120 + 7 nas ilhas), juncos e árvores: **sessão das árvores**, fora deste trabalho.

## 6. Animais — 9 + mar

| Tipo | Onde | No mapa | Poses | Colisão |
|---|---|---|---|---|
| Cães (tesem, guarda) | `animal_life.gd` folha `animals_v1.png` (32 px, de lado, espelhada) | 4 | sentar, dormir, andar 4 quadros, reagir/fugir | círculo 4,5 px |
| Gatos (preto, mau) | mesma folha | 5 | idem | idem |
| Aves | `bird_life.gd` (**reservado** à sessão das árvores) | — | — | — |
| Crocodilos e Sobek | `sea_beasts.gd:215` folha `sea_beasts_v1` | 5 + 1 | nadar, morder | corpo |
| Garça das ilhas | `isle.gd:116` folha `isle_v1` | — | — | — |

## 7. Móveis dos interiores e itens soltos — ~170 peças

Móveis e enfeites dos nove interiores e das casas: `house_interior.gd:484` → `interior_art.gd`
(`interiors_v4.png` + `interiors_decor_v1.png`, 75 peças com `.pxo`), mais de 60 tipos
(mesa, prateleira, cama, forja, balança, naos, ânforas, baús…). Os lojistas já são 3D+2D.
Itens soltos no chão (`nous`, adagas, saque) são ícones em código e continuam assim: são
leitura de jogo, não objetos.

## Totais por grupo

| Grupo | Peças no mapa |
|---|---|
| 1. Barcos e embarcações | 12 (+ 26 escadas, + naufrágio) |
| 2. Mecanismos | 19 |
| 3. Pedras dos puzzles e relicários | 39 |
| 4. Caixas e carga | 128 no Porto (com 68 braseiros) + ~40 nas ilhas |
| 5. Construções | 339 (sem palmeiras) |
| 6. Animais | 9 cães/gatos + 6 feras do mar |
| 7. Interiores e itens | ~170 móveis |

## 8. Estudo de espaço para a escala nova (22/12, só leitura)

Pedido do Kauã (22/12): casas e armazéns ~1,5x, navios ~2x, medidos pelo Senu em pé (44 px).
Script `tools/objetos_3d/estudo_escala.gd -- --qa` (mundo real, nada salvo; dados em
`qa/objetos_3d/estudo_escala.json`). Para cada peça a pegada de hoje cresce em volta do pivô
(1,1 … 2,0) até encostar, com 10 px de folga de um corpo, em: rota principal (14 px), porta,
marcador/transição, portão, NPC e o caminho e as paradas de cada morador, item, mecanismo, totem,
escada do mar, cabeço, ou na pegada de outra peça. Árvores, palmeiras e canteiros contam como ocupados.
Conflitos que já existiam no fator 1 não contam.

Resumo das 48 casas/armazéns:

| Cabe hoje | Casas |
|---|---|
| 2x ou mais | 7 |
| 1,5x a 1,75x | 26 |
| 1,25x a 1,4x | 4 |
| 1,0x a 1,1x | 11 |

Na escala 1,5x, **33 casas cabem**; **15 precisam crescer só em altura, com a mesma base**,
ou que algo ande. O que trava antes de 2x, nas 41 que não chegam lá: árvore/palmeira 21, casa vizinha 12, entulho 4, muro 3, braseiro 1.

| Tile | Cabe | O que impede | Para 1,5x |
|---|---|---|---|
| (48,00; -2,75) | 1,00x | muro | crescer em altura, ou a peça vizinha andar ~0,50 tile |
| (48,00; 32,25) | 1,00x | muro | crescer em altura, ou a peça vizinha andar ~0,50 tile |
| (65,00; -2,75) | 1,00x | muro | crescer em altura, ou a peça vizinha andar ~0,50 tile |
| (31,25; -5,00) | 1,10x | casa vizinha | crescer em altura, ou a peça vizinha andar ~0,40 tile |
| (37,25; -8,00) | 1,10x | casa vizinha | crescer em altura, ou a peça vizinha andar ~0,40 tile |
| (55,25; -7,00) | 1,10x | casa vizinha | crescer em altura, ou a peça vizinha andar ~0,40 tile |
| (73,25; -6,00) | 1,10x | entulho | crescer em altura, ou a peça vizinha andar ~0,40 tile |
| (77,25; 5,00) | 1,10x | casa vizinha | crescer em altura, ou a peça vizinha andar ~0,40 tile |
| (78,25; 3,00) | 1,10x | casa vizinha | crescer em altura, ou a peça vizinha andar ~0,40 tile |
| (84,25; 0,00) | 1,10x | casa vizinha | crescer em altura, ou a peça vizinha andar ~0,40 tile |
| (85,25; -2,00) | 1,10x | casa vizinha | crescer em altura, ou a peça vizinha andar ~0,40 tile |
| (-19,75; 34,00) | 1,25x | árvore/palmeira | crescer em altura, ou a árvore andar ~0,25 tile |
| (36,25; -6,00) | 1,25x | árvore/palmeira | crescer em altura, ou a árvore andar ~0,25 tile |
| (76,25; 7,00) | 1,25x | árvore/palmeira | crescer em altura, ou a árvore andar ~0,25 tile |
| (83,25; 2,00) | 1,25x | árvore/palmeira | crescer em altura, ou a árvore andar ~0,25 tile |
| (-22,25; 16,75) | 1,60x | árvore/palmeira | cabe |
| (-7,25; -34,25) | 1,60x | árvore/palmeira | cabe |
| (-6,75; -32,00) | 1,60x | árvore/palmeira | cabe |
| (-6,25; -7,25) | 1,60x | árvore/palmeira | cabe |
| (25,00; -3,50) | 1,60x | braseiro | cabe |
| (35,75; -8,25) | 1,60x | árvore/palmeira | cabe |
| (75,75; 4,75) | 1,60x | árvore/palmeira | cabe |
| (76,75; 2,75) | 1,60x | árvore/palmeira | cabe |
| (77,75; 0,75) | 1,60x | árvore/palmeira | cabe |
| (78,75; -1,25) | 1,60x | casa vizinha | cabe |
| (82,75; -0,25) | 1,60x | árvore/palmeira | cabe |
| (83,75; -2,25) | 1,60x | árvore/palmeira | cabe |
| (84,75; -4,25) | 1,60x | árvore/palmeira | cabe |
| (85,75; -6,25) | 1,60x | árvore/palmeira | cabe |
| (87,75; 8,75) | 1,60x | árvore/palmeira | cabe |
| (-5,25; -38,25) | 1,75x | entulho | cabe |
| (6,75; -5,25) | 1,75x | entulho | cabe |
| (29,75; -5,25) | 1,75x | casa vizinha | cabe |
| (43,00; -7,00) | 1,75x | entulho | cabe |
| (53,75; -7,25) | 1,75x | casa vizinha | cabe |
| (67,75; -7,25) | 1,75x | árvore/palmeira | cabe |
| (79,00; -5,00) | 1,75x | árvore/palmeira | cabe |
| (79,00; -2,75) | 1,75x | árvore/palmeira | cabe |
| (83,00; 6,00) | 1,75x | casa vizinha | cabe |
| (83,00; 8,25) | 1,75x | árvore/palmeira | cabe |
| (84,00; 4,00) | 1,75x | casa vizinha | cabe |
| (-25,25; 32,75) | 2,00x | nada até 2x | cabe |
| (-3,00; -4,00) | 2,00x | nada até 2x | cabe |
| (1,25; -39,00) | 2,00x | nada até 2x | cabe |
| (9,00; 18,50) | 2,00x | nada até 2x | cabe |
| (20,00; -3,50) | 2,00x | nada até 2x | cabe |
| (30,00; -0,25) | 2,00x | nada até 2x | cabe |
| (60,00; 12,25) | 2,00x | nada até 2x | cabe |

Casas que só chegam a 1,5x tomando o lugar de uma árvore ou palmeira (sessão das árvores decide):
(36,25; -6,00), (83,25; 2,00), (76,25; 7,00), (-19,75; 34,00)
; com 1,6–1,75x encostam em árvore outras 17.

As casas coladas em fileira (distritos de 77 a 88 e de 29 a 37 em x) travam umas nas outras: ali a casa
cresce em altura e a fachada ganha detalhe, sem mexer na base nem em `port_layout.gd`/`port_dressing.gd`.

Barcos de cenário (5): todos cabem 2x na água sem encostar em terra, em outro barco ou em ponto de jogo
(o casco 2x encosta no pilar do píer em (15; 5,5), ver imagem). Navios mercantes: as vagas (29,5; 39,6) e
(47,5; 45,2) comportam o casco 2x sem tocar terra nem ponto de jogo; os estivadores esperam a ~4 tiles,
no píer, então a prancha precisa de ~2 tiles com o casco 2x. Nenhum navio mercante ou barco grande chega
às ilhas: na Ilha do Bennu só o barco de Sabu/Senu; o navio do Recife é um casco encalhado (cenário).

Barcos pequenos (23/12): nas três bacias sem saída para o mar (8;5, 15;5,5 e 37;13) o navio de mastro dá
lugar a `barco_canoa`, `barco_canoa2` (casco azul, segunda vaga no mesmo tablado), `barco_pesca` e
`barco_balsa`, 4 proas cada, em `tools/blender/objetos_3d/pecas_tex.py`. A vaga é procurada perto de um alvo
(`PEQUENOS` em `objetos_3d.gd`): toda a pegada em água funda (sem chão nem água rasa, 3 px de folga), 6 px
de água até o cais, e o cais encostando no costado da proa à popa de um lado só (ou na ponta, para a balsa);
gravada em `vagas.json`. Ficam desligados até a aprovação (`nono_veu/arte_3d2d/barcos_pequenos`).

Casa mais alta esconde mais o Senu: hoje `world_prop.gd` deixa a peça a 45% de opacidade quando o Senu
está atrás, pela linha do chão e pela arte medida coluna a coluna (`_hides`, `_ground_line`,
`_art_bottom`); a altura vem de `Art.prop_extent`. Falta, na troca: medir essas colunas na arte nova
(mais alta) e testar o fade com a casa 1,5x; o tamanho do fade não muda, só a área.

Imagem: `qa/objetos_3d/escala_no_porto_r1.png` (`tools/objetos_3d/escala_no_porto.gd -- --qa`): o
mesmo trecho do mercado em tamanho de jogo (1:1, 1200 × 560), em cima hoje, embaixo casa 1,5x, navio 2x,
caixas e barril novos nos mesmos pivôs.
