# Porto natural: estudo (22/12/2026)

Pedido do Kauã: tratar o Porto como a Ilha do Bennu, com ruas de cidade de verdade, beira da água sem paredão e outra solução para a parede entre os bairros. Este arquivo é o plano. **No jogo, só a amostra dos dois lugares dos prints está ligada (seção 8); o resto do mapa espera o Kauã ver.** Mapa do plano: `qa/porto_natural/ruas_plano.png`. Coordenadas em tiles do desenho (`port_layout.gd`); 1 tile = losango de 96 × 48 px.

## 1. O que existe hoje

- **a) Desenho.** Chão, mureta e paredão são desenhados tile a tile em `scripts/world/port_layout.gd`: `_draw_tile` (piso e a face de tijolo de 20 px na água, a "parede" do print 1), `_draw_wall` (mureta de 18 px, um tile inteiro de largura, a "divisória" do print 2) e `_draw_land` (terra e margem). Muros soltos, arcos e enfeites vêm de `port_dressing.gd`. Mudança pendente em `port_layout.gd`: só o gancho da Ilha do Bennu. Em `port_dressing.gd`: nenhuma.
- **b) Divisórias.** Todas bloqueiam e nenhuma marca desnível: o mapa é plano. O bloqueio vem da borda do chão (`_build_boundaries`), não do desenho, então trocar o desenho não abre passagem. Só cinco pontos têm função em missão ou chefe, os portões `shortcut`, `aqueduct`, `boss`, `boss_entry` e `echo`; esses ficam como estão.
- **c) Água.** O mar aberto é usado por barco, nado, mergulho, crocodilos e navios. As três bacias internas não se ligam a ele, pela conta de tiles: x 3 a 19, x 22 a 30 e x 32 a 62. O barco e o nado não chegam lá; servem à vista, aos navios de cenário, ao pescador Djedi e à abertura. Canais de 1 tile: 57 tiles que só separam pedaços de cidade.
- **d) Rotas.** As ruas do mapa nascem da rota principal, das ligações entre bairros, das nove portas e do caminho calculado de cada morador. Resultado, em tiles: 129 de rua principal, 358 de rua de bairro e 99 de ruela.
- **e) Tamanho.** 7.536 × 4.388 px. Em blocos de 1.024 px, 30 têm chão: cerca de 120 MB de vídeo em cor cheia, fora a espuma. O jogo inteiro usa hoje cerca de 317 MB. Gravar cada pixel como número de uma paleta deve baixar para cerca de 30 MB; falta testar.

## 2. Regras do desenho

1. Colisão, passagens, portões, posições e linha da água iguais.
2. Entre dois bairros só entra coisa baixa, até 24 px: a divisória fica na frente de quem está no bairro de cima. Coisa alta (casa, portal) só com terra atrás.
3. No mar aberto, a areia pintada para na linha de colisão, senão o Senu nada sobre ela. Nas três bacias internas ninguém nada, e a margem pode avançar de 20 a 40 px.
4. Luz da esquerda. As duas direções de cada peça são desenhos próprios, sem espelhar.

## 3. Divisórias (716 tiles de mureta e 57 de canal)

| Tipo (cor no mapa) | Tiles | Onde |
|---|---|---|
| Fundo de casas (vermelho) | 109 | beira de cima de Cais dos Esquecidos, Armazém, Caravanas, Fornos, Farol, Sinos e Escribas |
| Muro baixo de quintal, com plantas (verde) | 194 | Mercado/Peregrinos, Caravanas/Fornos, Fornos/Sal, Sal/Farol, Guarita/Comportas e beiras de baixo |
| Canteiro comprido (verde-claro) | 82 | Sinos/Peregrinos, Escribas/Peregrinos, Santuário/Escribas, Santuário/Claustro, Sal/Reservatório, Cisterna/Comportas |
| Muro antigo em ruína (roxo) | 331 | Arquivo, Galeria e Descida do Eco, Catacumbas, arena, Santuário Soterrado, Observatório |
| Canal com ponte (azul-claro) | 57 | Pátio/Embarcadouro, Jardim/Pátio, Jardim/Cisterna, Cobre/Alcova, Cobre/Reservatório, Armazém/Caravanas, Caravanas/Fornos, Fornos/Sal |

## 4. Os 85 muros soltos

São 83 no Porto e 2 na Ilha do Íbis; os 2 do Íbis ficam.

- **Saem (33).** Estão na terra, sem colisão, e ninguém chega neles: (-2; -38,92), (-7,92; -38), (17,84; -38,16), (30; -37,92), (35,16; -33,08), (36,16; -16,08), (36,08; -14), (-6,84; -13,08), (-6,92; -11), (-6,08; -8,84), (-8; -6,92), (65,08; -7), (76,84; -7,16), (47,92; -5,84), (60,08; -6), (83,08; -6), (76,16; -3,08), (82; -1,92), (76,08; -1), (75; 3,08), (87,16; 2,92), (80,84; 3,84), (87,08; 5), (-20,84; 6,92), (80,16; 7,92), (-23,16; 8,84), (-23,84; 12,92), (-23,92; 15), (-26,92; 31), (-13,92; 33), (-15,84; 34,92), (-14; 35,08), (69,08; 43).
- **Mudam de desenho, com a mesma base e colisão (42).** Repetem a mureta logo atrás. Viram a peça da divisória em que estão; os três do Cais do Cobre, (43; 31,35), (47; 31,35) e (51; 31,35), viram borda de canal. Lista: (-1,1; -4,95), (-6; 16,1), (-22,5; 20,1), (-16; -3,65), (-10; -3,65), (19; -19,65), (23; -19,65), (31; -19,65), (19; -35,65), (23; -35,65), (27; -35,65), (31; -35,65), (-1; -35,65), (3; -35,65), (7; -35,65), (11; -35,65), (-1; -19,65), (3; -19,65), (11; -19,65), (43; -3,65), (47; -3,65), (51; -3,65), (60; -3,65), (64; -3,65), (68; -3,65), (68; 11,35), (77; 11,35), (81; 11,35), (85; 11,35), (77; 27,35), (85; 27,35), (60; 27,35), (64; 27,35), (68; 27,35), (43; 31,35), (47; 31,35), (51; 31,35), (15; 31,35), (3; 31,35), (7; 31,35), (-9; 32,35), (-5; 32,35).
- **Ficam (8).** Ruína ou guarda-corpo: (11; 22), (27; 19,1), (42; 22,1), (66,6; -1,6), (-24,6; 23,6), (-13,4; 10,4), (0,1; 8), (2,5; 13).

## 5. Os 14 arcos

| Nº no mapa | Posição | Liga | Rua corre em |
|---|---|---|---|
| 1 | (4,25; 0,79) | Santuário e Cais dos Esquecidos | x |
| 2 | (27,25; 1,29) | Mercado e Armazém | x |
| 3 | (32,79; 19,25) | Ponte e Pátio das Memórias | y |
| 4 | (39,25; 25,29) | Pátio e Alcova do Escriba | x |
| 5 | (12,25; 25,29) | Jardim e Guarita | x |
| 6 | (1,25; 23,29) | Guarita e arena do Porteiro | x |
| 7 | (-13,75; 25,29) | Arena e Catacumbas | x |

Soltos (7), sem rua embaixo: (22,79; -18,75), (25,29; -34,75), (8,29; -34,75), (8,29; -18,75), (81,29; 12,25), (83,79; 28,25), (-6,21; 33,25). Ficam como ruína.

Hoje os dois pés de cada arco ficam no meio da rua, com vão de só 0,42 tile (cerca de 22 px).

**Plano para os 7 que viram portal: pés nas beiras da rua.** A passagem só alarga. Condições: nenhum caminho hoje fechado pode abrir; o portal não encosta em porta, item ou encontro; os testes de percurso, navegação e save têm de passar. O modelo é da outra conversa; lugar, colisão e chão são acertados quando ele chegar.

## 6. Peças para a outra conversa modelar

Senu em pé tem 44 px. "Módulo" é 1 tile de borda: 48 px na horizontal por 24 na vertical. "2 direções" quer dizer borda que desce para a esquerda e borda que desce para a direita, cada uma com seu desenho.

| Peça | Medida na tela | Desenhos | Quantidade |
|---|---|---|---|
| Borda de cais e de canal, blocos irregulares, limo na linha da água | módulo de 48 × 24 px, face de 20 px | 3 variações × 2 direções, mais canto de fora e de dentro | 73 módulos (9 de cais, 64 de canal) |
| Escada de cais, de pedra | 40 a 48 px de largura, desce 20 px | 2 direções | 3: (23; 25,1), (18,1; 30), (22,1; 42) |
| Ponte curta sobre canal | vão de 1 tile; largura de 3 tiles (4 pontes) ou 4 tiles (4 pontes) | pedra e madeira | 8 |
| Portal de bairro, com restos de muro e soleira | 130 a 150 px de altura, vão livre de 70 px ou mais de altura; largura da rua, com os pés nas beiras | 6 na direção x, 1 na direção y | 7 |
| Poste de amarração com argola e corda | 10 × 22 px | 2 | 9, no lugar dos cabeços |
| Muro baixo de quintal | módulo de 48 × 24 px, 20 a 24 px de altura | 3 variações × 2 direções, mais canto e ponta | até 194 módulos |
| Muro antigo em ruína | módulo de 48 × 24 px, 8 a 24 px de altura | 4 variações × 2 direções, mais canto e ponta | até 331 módulos |
| Meio-fio de canteiro | módulo de 48 × 24 px, 6 a 8 px de altura | 2 variações × 2 direções, mais canto | até 82 módulos |
| Fundo de casa | base de 2 tiles, porta de 50 a 56 px | 4 | cerca de 30, com quintal nos intervalos |

Rampa: nenhuma, porque o mapa é plano. As seis escadas de madeira do mar ficam. O navio atraca de lado, com 6 a 12 px de água até as estacas; vagas em (29,5; 39,6) e (47,5; 45,2).

Até as peças ficarem prontas, a amostra usa versões simples pintadas pelo gerador do chão.

## Margem desenhada: dado para os navios

`land_tiles` não inclui areia, degraus e pedras pintados além da borda. Para saber o contorno final:

- `scripts/world/margem.gd`: `Margem.sobre_margem(tile: Vector2) -> bool`, com o ponto em tiles (aceita fração), ou `Margem.tipo(ponto: Vector2) -> int`, com o ponto em px do mundo (`NADA` 0, `AGUA_RASA` 1, `MARGEM` 2). Água rasa transparente não conta como margem.
- O dado é `margem.json` em cada pasta de arte (`ilha_bennu_v1`, `ilha_ibis_v1`, `ilha_recife_v1`, `porto_natural_v2`): células de 4 × 2 px do mundo, com `origem` no canto de cima, em zlib + base64. Os geradores gravam junto com `chao.png` (`tools/blender/ilha_natural/margem.py`).
- Com a chave da arte desligada, a resposta é "não".
- Regra para pintar: nas vagas, 6 a 12 px de água livre até o casco. `qa/ilhas_naturais/vagas.gd -- --qa` mede todos os navios parados e de rota.

## 7. Refazer

`node qa/porto_natural/ruas.js` traça ruas e tipos em `ruas.json`; `qa/porto_natural/plano.gd -- --qa` desenha o mapa (`--mapa` refaz o fundo a partir do jogo). O tipo de cada divisória entre bairros está na tabela `par`, no `ruas.js`.

## Porto inteiro no jogo (22/12/2026)

Comparações: `qa/porto_natural/bairros_r1.png` e `qa/porto_natural/porto_inteiro.png`. É só desenho: temas dos tiles, colisões, passagens, linha da água, missões e saves não mudam.

- **Arte:** `assets/world/porto_natural_v2/`, em blocos de até 1024 px. **Pintar:** `D:\blender.exe --background --factory-startup --python tools/blender/porto_natural/porto.py` (cerca de 9 min; `--blocos "3,2;4,2"` serve só para prévia, porque regrava `porto.json` com esses blocos). A cara de cada bairro fica em `tools/blender/porto_natural/bairros.py`.
- **Depois de pintar, nesta ordem:** `node qa/porto_natural/pecas.js`, importar no Godot, `tools/blender/arvores_3d/distribuir.gd -- --qa` e, se `margem.json` mudou, `tools/objetos_3d/gravar_vagas.gd -- --qa`.
- **Código:** `scripts/world/porto_natural.gd`, com gancho em `port_layout.gd`. A madeira dos píeres continua no `port_layout.gd`.
- **Muros soltos:** 33 da terra saem da vista; 39 junto da mureta foram redesenhados no mesmo lugar, com a colisão antiga; os três do Cais do Cobre em (43; 31,35), (47; 31,35) e (51; 31,35) ficam com o desenho antigo, porque estão sobre madeira.
- **Teste:** `tests/porto_natural_test.gd` compara colisões (forma, lugar, camada, ligada ou não), passagens, escadas e interativos com a chave ligada e desligada. `qa/porto_natural/sabotagem/` tem três cópias que mexem na colisão de um muro de propósito e têm de falhar.
- **Desligar:** `arte_3d2d/porto_natural=false` em `project.godot`, seção `[nono_veu]`, ou `-- --porto-antigo`. Volta completa: `qa/porto_natural/antes_inteiro_2026-12-22/VOLTAR.txt`.
- **Portal do Mercado:** pivô (27,25; 1,58), pés nas duas beiras da rua, vão de 1,88 tile. Simulação: `qa/porto_natural/portal_mercado.gd -- --qa`.

## Primeira amostra (substituída pelo Porto inteiro)

Comparação: `qa/porto_natural/amostra_r1.png`. Cobre só os dois lugares dos prints e a rua entre eles, 106 tiles. É só desenho.

- **Lugar 1, cais:** muro baixo de quintal com casas e horta atrás; beira de blocos com degraus, estacas e limo; praia com papiros na bacia fechada.
- **Lugar 2, alto do Mercado:** canteiro comprido com restos do muro velho; rua principal reta, de lajes, e a rua dos Peregrinos mais estreita.
- **Desligar:** `arte_3d2d/porto_natural=false` em `project.godot`, seção `[nono_veu]`, ou `-- --porto-antigo`. Cópias e volta completa: `qa/porto_natural/antes_2026-12-22/VOLTAR.txt`.
- **Código:** `scripts/world/porto_natural.gd`, com gancho em `port_layout.gd`. **Teste:** `tests/porto_natural_test.gd`, que compara colisões, passagens, escadas e interativos com a chave ligada e desligada.
- **Refazer:** `D:\blender.exe --background --factory-startup --python tools/blender/porto_natural/chao.py` grava `assets/world/porto_natural_v1/`; depois importar no Godot. `qa/porto_natural/captura.gd` e `montar_amostra.ps1` refazem a comparação.
- **Falta:** emenda com o chão antigo nas bordas da amostra; muros e canteiros são versões simples até as peças da seção 6 chegarem; a casa atrás do muro é o desenho atual, de frente, e não um fundo de casa.

## 8. Fichas dos bairros

Cada bairro se reconhece só pelo chão. As cores de piso e as plantas saem daqui; casas, peças-marco, objetos de rua e portais são da outra conversa (`docs/BAIRROS_3D.md`), com a mesma história e as mesmas cores. Marcas de uso ficam em grupo e com motivo: porta, banca, oficina, esquina. Nada no chão imita água, buraco, item ou passagem. Marca de banca ou de carga é só furo de estaca, poeira e desgaste, sem contorno: retângulo com linha parece objeto transparente.

Entre bairros, a cor de um entra no outro: forte pela rua, menor pelas aberturas, leve por cima do muro. No pé da parede há uma faixa de largura desigual com terra, plantas, entulho e lajes soltas. A terra de fora varia em cor e em largura de areia; a linha da água não muda.

Medidas em tiles (1 tile = 96 × 48 px na tela). "Marco" é o lugar reservado para a peça grande do bairro: ou troca uma peça sólida que já existe, na mesma base, ou fica fora do chão pisável e sem colisão.

### 8.1 Mercado das Cinzas (`market`) — pronto para a outra conversa usar

- **História:** "Antes havia festa neste mercado. Agora só há o barulho das caixas" (Velho das cinzas). O carregador leva sacos entre o depósito e a banca sem saber quem paga. Banca de peixe a oeste, banca de tâmaras ao sul, Depósito das Cargas e Casa de Pesagem ao norte.
- **Piso:** terra pisada coberta por cinza clara, sem calçamento; só a rua principal tem laje. Desgaste maior diante das duas portas e das duas bancas.
- **Cores:** cinza do chão `#857A68` `#928673` `#9F937E` `#AB9F89` `#B6AB95`; terra pisada `#7D6644` `#8F7853`; carvão `#4B443B`; restos de tinta da festa, ocre `#B08A4E`, azul gasto `#5F7F86` e barro `#A0623F`. Dominante: **cinza quente claro**, com ocre.
- **Planta:** pouca; capim seco `#8F8A59` só ao pé dos muros, arbusto florido nos quintais.
- **Sujeira e uso:** fuligem sob as duas tochas; escamas e sal junto da banca de peixe; caroços e folhas de tâmara junto da outra; furos de estaca, poeira e chão batido onde havia bancas, sem contorno; passos do carregador entre o depósito e a rua.
- **Divisória:** muro baixo de adobe com quintal, ao norte e a leste.
- **Só ele tem:** a **roda da festa**, um círculo de cinza de fogueira com pó ocre e azul pisado em volta, em (23; -1,1), raio 1,15, entre a rua e a porta da Casa de Pesagem, inteira à vista na frente do portal. É o lugar de destaque.
- **Marco:** (23,4; -6), com o pé sobre a divisória, ao lado da passagem para os Peregrinos (piso em x de 20 a 22), sem colisão. Base de 0,6 × 0,5 tile, 118 px de altura, com guirlanda por cima da passagem. A roda da festa fica livre.

### 8.2 Fornos do Bronze Esquecido (`kilns`) — pronto para a outra conversa usar

- **História:** "O bronze lembra a forma que lhe dão"; "O fogo nunca apaga. Eu é que apago" (Ajudante dos fornos). Nakht funde na forja ao norte; o carvão sai da pilha do sul para o forno do leste.
- **Piso:** pedra queimada: laje escura e partida sobre cinza grossa. Negro em volta dos três fornos, mais limpo na rua.
- **Cores:** cinza grossa `#5F5444` `#6B5E4B` `#786A54` `#84755C`; pedra queimada `#4A4038` `#3E362F`; escória `#5B4133` `#7A5138`; limalha de bronze `#B08A4A` `#C9A35C`; cobre oxidado, em pontos, `#5F8574`. Dominante: **marrom quase preto**, com ferrugem.
- **Planta:** nenhuma no pátio; só moita baixa e escura nos quintais.
- **Sujeira e uso:** escória em leque na boca dos fornos; limalha em volta das três bigornas; lascas e carvão junto das pilhas de lenha; trilho preto do carvão entre (60,6; 6,4) e (67,4; 2,4).
- **Divisória:** muro de adobe sujo de fuligem na face de dentro.
- **Só ele tem:** o **pátio dos moldes**, fileiras de lingotes e lâminas marcadas na areia de fundição, em (64,5; 4,25), 4 × 2,4 tiles. É o lugar de destaque.
- **Marco:** no lugar do forno de (68; 1,1), mesma base e mesma colisão, altura até 130 px. O pátio dos moldes fica livre.

### 8.3 Jardim Inundado (`garden`) — pronto para a outra conversa usar

- **História:** "O jardim inundou no dia em que todos esqueceram" (Moça do jardim). Dois tanques, um shaduf parado e o sicômoro que tomou o piso.
- **Piso:** laje esverdeada, solta, engolida pela grama. Lama escura e úmida, nunca com brilho de água.
- **Cores:** grama `#56603F` `#6C764E` `#858C62`; laje `#7F8B58`; lama `#4F5033` `#666442`; raiz `#74603F` `#9A8358`; junco colhido `#B0AA70`. Dominante: **verde-oliva**.
- **Planta:** grama alta, papiro só na beira dos tanques.
- **Sujeira e uso:** lama junto dos tanques; junco cortado em três pontos.
- **Divisória:** canteiro comprido de pedra.
- **Só ele tem:** as **raízes do sicômoro** atravessando as lajes, em (18; 28), raio 3. É o lugar de destaque.
- **Marco:** no lugar do poço de (13,24; 21), mesma base (0,76 × 0,78) e mesma colisão, altura até 90 px.

### 8.4 Demais bairros

Todo marco troca uma peça que já existe, com a mesma base e a mesma colisão, salvo onde diz outra coisa. Posições conferidas contra rotas, portas, itens e encontros em 22/12/2026. O destaque é sempre desenho no chão e fica livre.

| Bairro | História no chão | Cores (dominante primeiro) | Destaque (só ele tem) | Marco: lugar e base |
|---|---|---|---|---|
| Armazém das Vozes `p2` | carga arrastada da rua à ponte, grão que ninguém varre | `#B0935C` `#C9A75A` `#4F3D27` | trilhos de arrasto e grão, em (35,6; 3,3) | carroça de (31,87; 5,72), 0,38 × 0,67 |
| Portão das Caravanas `caravan` | chegada de caravana, areia trazida de fora | `#AF8E5F` `#92724A` `#7D5A30` | volta dos camelos em torno da fogueira, em (48,75; 3,75), raio 2,3 | carroça de (45,22; 0,4), 0,38 × 0,67 |
| Estrada das Cargas de Sal `salt_road` | sal secando ao sol, crosta nas juntas | `#DDD6C3` `#CFC6AE` `#A08F69` | nove eiras rasteladas, em (70; 19,5) | monte de sal de (68,68; 15,5), 0,76 × 0,99 |
| Terraço do Farol `beacon` | pedra lavada pelo vento | `#A69B84` `#A99D85` `#E6DCB8` | leque de luz no piso, a oeste do farol | o próprio farol, (83; 23), 2,3 × 2,3 |
| Pátio dos Escribas `scriptorium` | lições escritas e pisadas | `#CDBD95` `#A09378` `#39404A` | linhas de escrita, em (5,5; -16,9), 5,4 × 2,6 | estela de (9,87; -16,1), 0,38 × 0,25 |
| Arquivo dos Nomes Velados `archive` | nomes raspados | `#83838A` `#B7A06A` `#A9ADAE` | sete cartuchos, cinco com o nome riscado, em (9; -25,8) | o templo, (6,8; -32,4), 3,39 × 2,97. O objeto de missão a 1,3 tile continua visível |
| Praça dos Três Sinos `bellcourt` | um som para cada sino | `#A3A8B4` `#C4A258` `#B27A58` | piso em roda, um setor por sino, em (25; -28), raio 5 | (25; -37), sobre o muro do norte, fora do piso, sem colisão. Os sinos não mudam |
| Escadaria dos Peregrinos `pilgrim` | rastro de quem sobe para rezar | `#C4AB80` `#A58B61` `#A4533F` | trilha de pegadas até a escada e roda de pétalas, em (24,2; -13,2) | o obelisco, (31,5; -17,5), 0,61 × 0,61 |
| Observatório `oracle` | céu que ninguém lê mais | `#8F989C` `#3A4661` `#CBB676` | roda do céu em azul-noite gasto sobre pedra fria, em (80,5; 35,4), raio 4,9 | esfera de (84,22; 31,9), 0,21 × 0,20 |
| Catacumbas do Eco `a02` | laje fria, salitre nas paredes | `#7D7486` `#4A4B4C` `#9D99A6` | lajes de sepultura em fila, em (-20; 25,8) | sarcófago de (-20,04; 21,24), 0,82 × 0,32 |
| Galeria e Descida do Eco | som que ficou preso na pedra | `#76857F` `#A9B7AE` `#3D4A47` | sulcos partidos, em ondas de som, em (-10,5; -0,25), raio 4,4 | sarcófago de (-15,96; -3), 0,82 × 0,32 |
| Santuário Soterrado `buried` | maré que subia e parou | `#AB9B72` `#7F8D8B` `#C2B58F` | linhas da maré e conchas | cabeça de (-8,13; 36,1), 0,81 × 0,74 |
| Claustro dos Iniciados `cloister` | volta feita em silêncio | `#8F9C6C` `#56603F` `#B0A07A` | caminho gasto em volta do tanque, em (-7; 8) | templo de (-12,3; 5,7), 0,71 × 0,76 |
| Cisterna das Duas Fontes `cistern` | ânforas pousadas sempre no mesmo lugar | `#7F9F96` `#B9BFA8` | calcário e marcas de ânfora, em (18; 33) | poço de (12,64; 42,44), 0,78 × 0,76 |
| Reservatório `reservoir` | uma margem viva, a outra seca | `#8D9C84` `#A37D5D` `#5F432E` | barro rachado ao sul, em (65; 39) | poço de (67,24; 28), 0,76 × 0,78 |
| Galeria das Comportas `sluice` | água desviada há muito tempo | `#8A7F63` `#A3946F` | valetas secas cheias de barro, em (5,6; 38,5) | shaduf de (2,97; 41,08), 0,13 × 0,30 |
| Pátio das Memórias `p3` | o que foi levado dali | `#B3A2A0` `#D6C8BD` `#6E605C` | contornos claros de estátuas ausentes, em (30; 27,7) | estátua de (34; 23), 0,35 × 0,35 |
| Cais do Cobre `copper_dock` | cobre descarregado, ânfora quebrada | madeira do cais, `#5F8574` `#A9683F` | fica na madeira: verdete e cacos nas peças da outra conversa | carroça de (50,12; 33,56), 0,38 × 0,67 |

Menores, só com chão: **Santuário** (joelhos e cinza de incenso, em (-0,75; 0,5)), **Guarita do Retorno** (`p4`, marcas de treino e fogo da ronda, em (9; 26)), **arena do Porteiro** (`b1`, talhos longos e círculo queimado; o centro fica livre para a luta), **Alcova** (cera, tinta e penas), **Aqueduto** (risco de musgo onde a água corria).
