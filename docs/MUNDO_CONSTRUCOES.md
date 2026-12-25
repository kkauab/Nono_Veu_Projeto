# Construções do Porto: mapa (14/12/2026)

Levantamento feito por Gustavo sobre a versão do Kauã (`a19847e`, Porto 1,5×), como ponto de partida para detalhar os interiores. A lista vem do mundo carregado em modo QA, com cada peça realmente colocada, e não só do que o gerador pretende pôr. Tiles em coordenadas de desenho (`port_layout.gd`). Fotos de referência em `qa/construcoes/` (fora do Git).

## Resumo

| O quê | Quantas | Observação |
|---|---|---|
| Interiores que abrem | **9** | Um em cada armazém v7 de distrito; os cinco últimos desde 15/12 |
| Armazéns v7 (`warehouse`) | 48 | 10 dentro dos distritos; 38 na terra, fora dos muros (só enfeite) |
| Construções com porta desenhada que não abre | 3 | Os grandes templos e o farol; ver "Candidatos a novo interior" |
| Templos | 3 | Grande templo 3D+2D no Arquivo; templos v7 no Claustro e na Ilha do Íbis |
| Farol 3D+2D | 1 | Terraço do Farol Partido |
| Barracas (`stall`) e tendas (`kit_tenda`) | 8 + 6 | Abertas, sem interior |
| Arcos | 14 + 1 grande | Passagens, não construções |

O grande armazém 3D+2D (`grand_warehouse`), previsto em `MAPA_AMPLIADO.md` para o Armazém das Vozes (30,6; 8,6), **não aparece no jogo**: não coube em nenhuma das quatro posições que `port_dressing._populate_districts` tenta.

## Os interiores

Ficam no mesmo mundo, à direita de x = 4400 px, na escala antiga (1×). A porta de fora leva para dentro com um escurecimento, e a câmera fica parada no centro da sala.

| Casa | Porta (distrito, armazém) | Sala | Piso / parede | Móveis | Interações |
|---|---|---|---|---|---|
| **Casa da Guarda** | Guarita do Retorno (`p4`), armazém em (9; 18,5) | 6×5 | `stone` / pedra | catre, mesa, caixote, barril, braseiro, tapete; Tarek | baú (30 óbolos), bilhete na parede, missão *O último turno* |
| **Empório de Merit** | Armazém das Vozes (`p2`), armazém em (30; −0,25) | 7×6 | `mosaic` / pedra | 3 estantes (frascos e rolos), balcão, braseiro, 3 ânforas, caixote, tapete; Merit | loja: jarro de bálsamo, mirra; missão *O perfume que ficou* |
| **Forja de Nakht** | Fornos do Bronze (`kilns`), armazém em (65; −2,75) | 8×6 | `stone` / pedra | forno (3 quadros de fogo), armeiro, bigorna, tina, carvão, barril, tapete; Nakht | loja: pedra de amolar, têmperas do Khopesh e das Adagas; missão *Bronze que canta* |
| **Tenda de Adiam** | Portão das Caravanas (`caravan`), armazém em (48; −2,75) | 7×5 | `sand` / lona listrada | cavalete com mapa, baú de troca, cordões de nós, sela, caixote, braseiro, tapete; Adiam | loja: mapa das rotas, amuleto, sandálias; missão *Cartografia das margens* |
| **Depósito das Cargas** | Mercado das Cinzas (`market`), armazém em (20; −3,5) | 8×6 | `wood` / pedra | prateleira de ânforas, pilhas de caixotes, jarros lacrados, fardos, cevada, cordas, lingotes, sal, mesa, braseiro; Huy | conversa com Huy, lista das cargas na parede, baú (25 óbolos) |
| **Casa de Pesagem** | Mercado das Cinzas (`market`), armazém em (25; −3,5) | 7×6 | `arena` / pedra | grande balança, mesa dos pesos, mesa do escriba, estante, cevada, lingotes, ânforas, fardos, braseiro; Paser | conversa com Paser, tabela dos pesos na parede |
| **Sacristia das Oferendas** | Santuário da Primeira Palavra (`hub`), armazém em (−3; −3,9) | 7×6 | `crypt` / pedra | naos de Ptah, dois lampadários, mesa de oferendas, estante, incenso, tanque de lótus, zir, fardos, ânforas, tapete; Iuny | conversa com Iuny, hino de Ptah na parede |
| **Salgadeira da Estrada** | Estrada do Sal (`salt_road`), armazém em (60; 12,3) | 8×6 | `aqueduct` / pedra | dois tanques de salga, varal de peixe, monte de sal, placas de sal, cestos de peixe, jarros lacrados, barril, fardos, cevada; Nebet | conversa com Nebet, baú (20 óbolos) |
| **Armazém do Cobre** | Cais do Cobre (`copper_dock`), armazém em (48; 32,3) | 8×6 | `stone` / pedra | cavalete de remos, prateleira de ânforas, lingotes, cesto de minério, âncoras de pedra, caldeirões de cobre, caixotes, cordas, barril, mesa, braseiro, tapete; Wenamun | conversa com Wenamun, registro do navio na parede |

### Como um interior é montado

- `scripts/world/house_catalog.gd`: os dados de cada casa (porta de fora, origem e tamanho da sala, tema do piso, cores, tapetes, móveis e objetos de interação).
- `scripts/world/house_interior.gd`: desenha piso por tema, penumbra, tapetes, as duas paredes do fundo (62 px, fiadas de pedra, painel azul com ankh a cada 3 tiles ou lona listrada), o rebordo baixo da frente (7 px) e a soleira com luz do dia. Também faz a colisão das bordas e a classe `Furniture` (base sólida, sombra de contato e fatias de profundidade nos móveis longos).
- `scripts/world/interior_art.gd` com `assets/world/interiors_v4.png`: 24 peças de Pixelorama em células de 128×144 (fonte em `art/pixelorama/interiors_v4/`). Os seis lojistas e NPCs nomeados usam a arte 3D+2D dos moradores por padrão.
- `scripts/world/houses.gd`: portas, entrada, saída e câmera.
- Testes: `house_interior_test`, `interiors_art_test`, `interior_grounding_test`, `shop_merit_test`, `shop_forge_tent_test`.

### O que as fotos mostram (pontos para o detalhamento)

1. **Paredes repetidas:** as três salas de pedra têm o mesmo painel azul com ankh a cada 3 tiles. Não há janelas, nichos, prateleiras de parede nem objetos pendurados.
2. **Piso vazio:** a metade da frente e o lado direito ficam quase sem nada, principalmente na Forja e na Casa da Guarda. Peças pequenas ficam soltas no meio da sala, como o barril da Guarda e o carvão da Forja.
3. **Luz chapada:** só um degradê de penumbra e o brilho do braseiro. Não há luz de janela nem reflexo do forno nas paredes; o forno só clareia o chão.
4. **Tenda de Adiam:** por fora é um armazém de pedra; por dentro, uma tenda de lona.
5. **Dois estilos:** os móveis são pixel art do Pixelorama (v4), enquanto lojistas e Senu são 3D+2D. O kit 3D+2D de 24 peças do Kauã (ânforas, cestos, estante de papiros, mesa de escriba, bigorna, forno, lenha, armas, tapete…) tem o mesmo acabamento dos personagens.
6. **Uma sala só:** todas são um retângulo, sem segundo cômodo, escada, teto ou porta interna.

### Detalhamento dos quatro interiores (14/12/2026)

Piloto na Forja de Nakht, aprovado pelo Gustavo; depois o mesmo sistema nas outras três salas.

- **Peças novas** em pixel art, no estilo dos móveis v4: `tools/pixelorama/build_interiors_decor_v1.gd` gera `art/pixelorama/interiors_decor_v1/interiors_decor_v1.pxo` (editável no Pixelorama), `assets/world/interiors_decor_v1.png` e o manifesto, com a mesma célula, pivô, base e colunas da v4 (75 peças e 80 quadros, contando as do giro e dos armazéns abaixo). Reconstruir pelo script substitui os cels; peças novas entram no fim, para não mudar os índices.
  - **Forja:** fole de potes egípcio (animado), cadinho com metal derretido (pisca), bancada de fundição, lingotes em "pele de boi", cesto de minério de cobre, sacos de carvão; na parede, quadro de ferramentas, prateleira com moldes e Ptah, janela treliçada e relevo do djed.
  - **Casa da Guarda:** cavalete de lanças com escudos de couro de vaca, zir (jarra d'água no tripé), senet largado no meio da partida, esteiras com apoio de cabeça; na parede, janela, cabideiro (lenço, corselete de escamas, odre), riscos de turnos (uma fileira riscada e recomeçada) e o mapa da ronda com um posto circulado várias vezes. Friso *kheker*.
  - **Empório de Merit:** queimador de kyphi com fumaça (animado, no raio da janela), almofariz de ervas, cestos de mirra, natrão e lótus, tanque de lótus azuis; na parede, janela, vara de ervas secando e nicho de Nefertem (deus do perfume). Friso de lótus.
  - **Tenda de Adiam:** fardos lacrados, odres no cavalete, almofadas com bandeja de tâmaras, placas de sal da Estrada do Sal; na lona, aba enrolada mostrando céu e dunas (a "janela" da tenda), arreios de camelo com borlas e sininhos, e um kilim pendurado atrás de Adiam.
- **Catálogo** (`house_catalog.gd`), chaves opcionais lidas por `scripts/world/interior_decor.gd`: `panels` (false tira os painéis de ankh repetidos), `frieze` (`kheker` ou `lotus`), `wall_decor`, `soot`, `floor_marks` (cinza, carvão, rebarbas, rachaduras, areia, palha, pétalas) e `lights`. Uma casa sem as chaves fica como antes.
- **Luz** (`scripts/world/interior_light.gd`): raio de sol das janelas com sombra da treliça e poeira, clarão do forno (`hearth`) e dos braseiros (`glow`, que também aquece a parede ao lado). Fica entre o piso e os móveis.
- **Nada no chão parece item:** as rebarbas de bronze são foscas e raras, as pétalas não usam dourado e as placas de sal não têm lasca solta.
- Móveis longos novos (lanças, esteiras, cestos, almofadas, fardos) entram em `BOXES` e são desenhados em fatias de profundidade.
- Antes e depois: `qa/construcoes/forja_antes_depois.png` e `qa/construcoes/interiores_antes_depois.png`.

### Móveis e enfeites em 3D+2D (24/12/2026)

Pedido do Kauã: refazer os objetos de dentro das casas. A `interiors_decor_v1` do Gustavo fica intacta e volta com `-- --objetos-antigos`.

- **Modelos:** `tools/blender/objetos_3d/moveis_decor.py` (36 peças de chão, a caixa e o barril, nas 4 vistas) e `moveis_parede.py` (peças de parede, nos dois lados em que a parede aparece, sem espelhar). `moveis_folha.py` junta tudo em `assets/world/moveis_3d_v1.png`, trocando só as peças pedidas.
- **No jogo:** `scripts/world/moveis_3d.gd`; os móveis entram por `house_interior.gd`, as paredes por `interior_decor.gd` e os baús por `houses.gd`. Bases, colisões, profundidade e IDs são os mesmos. `tally_r` (riscos na parede) continua com o desenho antigo.
- **Enfeites que só se viam girando a sala** foram para as paredes do fundo: khopesh e arco (Guarda), nicho dos perfumes (Merit), tábua das lâminas (Forja), couro das rotas e amuletos (Adiam), mantos (Depósito), rolos (Pesagem), ervas (Sacristia), rede (Salgadeira) e etiquetas (Armazém do Cobre).
- **Teste:** `tests/moveis_casas_test.gd` confere a arte de cada peça e se alguma cobre outra na parede.

### Giro da câmera nas salas (14/12/2026, fora do jogo desde 24/12/2026)

**Kauã tirou o giro do jogador em 24/12/2026:** Z e X não fazem mais nada, o aviso da entrada e a linha dos controles saíram, e a sala fica sempre no lado 0. A conta das vistas e `turn()` ficaram no código, usadas pelos testes e pelas capturas. As peças das paredes `x1` e `y1` não aparecem mais no jogo. O texto abaixo é o registro de como o giro funcionava.

Pedido do Gustavo: girar a câmera 360° dentro dos cômodos. Escolha dele: **giro animado que para nos quatro lados isométricos**.

- **Controle:** dentro de uma casa, **Z** gira a sala 90° para um lado e **X** para o outro; quatro toques dão a volta. O giro dura 0,42 s; um toque durante o giro fica guardado. Enquanto gira, Senu não anda e a porta não abre (`house_busy`). Fora das casas, com o caderno aberto ou sem controle, nada acontece. Na primeira entrada aparece o aviso "Z / X · girar a sala"; a página de controles do caderno lista a tecla.
- **A vista não é salva:** ao entrar e ao sair a sala volta ao lado 0 (o da porta na frente). Nada muda no save.
- **Conta** (`scripts/world/room_view.gd`): a sala gira em torno de um tile perto do centro (`pivot`), para que todo tile caia num tile inteiro mesmo nas salas 6×5 e 7×6. Paredes físicas `x0`, `y0`, `x1`, `y1` (`left`/`right` do catálogo valem como `x0`/`y0`); em cada lado duas ficam no fundo, inteiras, e duas viram rebordo. Durante o giro o piso é desenhado parado e levado ao ângulo por uma transformação afim, e as peças de parede acompanham a inclinação; no meio do giro (45°) a arte troca de lado.
- **Giro** (`scripts/world/house_view.gd`, criado por `houses.gd`): move móveis, objetos, Senu (mesmo lugar da sala, olhando para o mesmo lado) e câmera; a colisão das bordas é refeita parada, e a física dos móveis é atualizada na hora (sem isso Senu era empurrado pelo móvel ainda na posição antiga).
- **Móveis:** nos lados ímpares a arte é espelhada (a base troca de eixo), com sombra, colisão e fatias de profundidade espelhadas. Estantes, forno, armeiro, balcão e cavalete têm a frente decorada voltada para a porta; nos lados 1 e 2 mostram as **costas** (`*_back` em `interiors_decor_v1`, mesma base da v4): tábuas e pontas de rolos, alvenaria com fuligem e chaminé, montantes com as lâminas por trás, o lado de dentro do balcão com nichos e balança, o verso da prancha. Os seis lojistas 3D+2D giram a direção em vez de espelhar. Peças altas encostadas numa parede que virou frente ficam translúcidas quando escondem Senu ou o lojista.
- **Paredes que não apareciam:** a porta de saída vira um vão iluminado quando a parede dela vai para o fundo (na Tenda, a entrada com as abas amarradas). Peças novas: par de khopesh e arco com aljava (Guarda), tábua das lâminas prontas (Forja), nicho dos perfumes e escaninhos das receitas (Merit), couro com o mapa das rotas e cordões de amuletos (Adiam), mais janelas com luz. O bilhete da Guarda passou a ser pintado na parede (peça `note`). Nenhuma peça se repete em duas paredes vistas juntas.
- **Luz:** o raio de sol só sai das janelas do fundo; nas da frente fica a mancha no chão. O clarão no chão é recortado pelo piso da sala.
- **Teste:** `tests/room_view_test.gd` (com `-- --qa`; `--capture-views` com janela grava `qa/construcoes/giro_<casa>_k<n>.png`). Folha das quatro vistas: `qa/construcoes/giro_quatro_vistas.png`.

### Mercado das Cinzas: Depósito das Cargas e Casa de Pesagem (15/12/2026)

Os dois armazéns do Mercado passaram a abrir, no mesmo sistema das outras casas (com o giro e as quatro paredes detalhadas). O tema vem do que o jogo já contava ali: o *registro do mercador*, diante da porta, diz que as cargas chegaram e ninguém lembrava quem as vendera.

- **Depósito das Cargas** (armazém da esquerda, junto à estela): tudo lacrado, etiquetado e sem dono. Prateleira de ânforas com selos, pilhas de caixotes com a marca raspada, jarros com tampão selado (um partido), fardos, sacos de cevada com o *heqat*, rolos de corda, lingotes e placas de sal. Na parede, as etiquetas de barro dos remetentes esquecidos e a lista das cargas com as que ninguém buscou em vermelho. Huy, um estivador, conversa; a lista abre um texto, e o baú do canto paga 25 óbolos.
- **Casa de Pesagem** (armazém da direita, junto ao santuário): a grande balança no centro (coluna de cedro, pratos de bronze, prumo e o babuíno de Thoth no topo), a mesa dos pesos (patos de pedra, cúpulas de hematita, cabeça de boi, anéis de cobre) e a mesa do escriba. Na parede, o relevo de Thoth, a pesagem do coração diante da pena de Maat, a estela da tabela de pesos e as varas de côvado com a corda de nós. Paser, um escriba, conversa; a estela abre um texto.
- **Moradores que só conversam:** objeto `talker` (`houses.gd`), uma fala por vez em ordem, voltando ao começo (`talk`, `keeper_title` no catálogo). `keeper_kind` diz qual móvel é o morador; `Catalog.keeper_kind` vale para lojistas, Tarek e os novos. Huy e Paser são sempre 3D+2D (aparências `estivador` e `escriba`; `InteriorArt.KEEPERS`), olham para a porta e gesticulam a cada 7 s.
- **Bilhetes com legenda:** o terceiro item de `NOTES` troca o "Ler o bilhete" (lista das cargas, tabela dos pesos).
- **14 peças novas** em `interiors_decor_v1`: `amphora_rack`, `crate_stack`, `sealed_jars`, `rope_coils`, `grain_sacks`, `great_balance`, `weights_table`, `scribe_desk`; na parede, `seal_tags_l`, `manifest_board_r`, `thoth_relief_l`, `weighing_scene_r`, `tariff_tablet_l`, `cubit_rods_r` (os relevos são pintados pixel a pixel no plano da parede).
- **Portas livres:** o santuário de descanso (`market_rest`) e a estela do mercador (`memory_market`) ficavam a ~26 px das portas e disputariam a tecla de interação. Foram afastados menos de um tile (`port_layout.gd`): de (24; −3) para (23; −3) e de (19; −3) para (18,3; −3,1). Os IDs não mudam; quem descansa ali volta no ponto novo.
- **Teste:** `tests/warehouse_houses_test.gd` (com `-- --qa`; era `mercado_houses_test.gd`, hoje cobre os cinco armazéns). Fotos: `qa/construcoes/giro_deposito_cargas_k*.png`, `giro_casa_pesagem_k*.png`, `fora_deposito_cargas.png`, `fora_casa_pesagem.png`.

### Os três últimos armazéns: Sacristia, Salgadeira e Armazém do Cobre (15/12/2026)

Com eles, todo armazém de distrito abre. Cada um tem um morador 3D+2D que só conversa (como Huy e Paser), as quatro paredes detalhadas para o giro e um tema tirado do próprio distrito.

- **Sacristia das Oferendas** (Santuário da Primeira Palavra): onde se guarda o que vai ao santuário. Ao fundo, a naos de cedro aberta com Ptah sentado (pele verde, gorro azul, cetro), entre dois lampadários de bronze que piscam, e a mesa de oferendas com pães, pato, figos, lótus e cerveja. Na parede, o relevo de Ptah com os sinais da boca, da água, do sol e da colina do começo (ele criou o mundo dizendo o nome das coisas, o que conversa com o tema do esquecimento), o cabide com a túnica de linho, a pele de leopardo e o sistro, o djed, Nefertem e as ervas. Iuny, um velho, conversa; o relevo abre o hino. A naos tem costas próprias (`naos_back`) para o giro.
- **Salgadeira da Estrada** (Estrada do Sal): o sal da estrada encontra o peixe do porto. Dois tanques de salga com peixe em camadas e a pá atravessada, varal de peixe aberto, monte de sal grosso com a pá, placas de sal, cestos de peixe, jarros e barril. Na parede, cordões de peixe seco, as ferramentas do sal (pá, rodo, peneira), as contas e a rede. Piso verde-água do tema `aqueduct`, com sal pisado e manchas de salmoura. Nebet, uma peixeira, conversa; o baú paga 20 óbolos.
- **Armazém do Cobre** (Cais do Cobre): o que os navios descarregam. Cavalete de remos, prateleira de ânforas, lingotes em pele de boi, cesto de malaquita, âncoras de pedra furadas, caldeirões e jarros de cobre batido, caixotes e cordas, braseiro aceso. Na parede, o relevo pintado de um navio de carga com remadores, a rede com boias e pesos, as etiquetas da carga e as contas do cais. Wenamun, um marinheiro, conversa; o registro do navio abre um texto. Friso *kheker*.
- **17 peças novas** (75 peças e 80 quadros): `offering_table`, `naos` e `naos_back`, `lamp_stand` (2 quadros), `salting_vat`, `fish_rack`, `salt_heap`, `fish_baskets`, `anchor_stones`, `oars_rack`, `copper_vessels`; na parede, `ptah_relief_r`, `vestment_pegs_l`, `dried_fish_l`, `salt_tools_r`, `ship_relief_r`, `net_hooks_l`. Marcas de chão novas em `interior_decor.gd`: `salt`, `wet`, `ore` (foscas, para não parecer item).
- **Porta livre no Santuário:** a pedra de meditação da partida (`hub`, `hub_shrine`) ficava em (−3; −3), a ~25 px da porta. Passou para (−2; −3), ao lado da porta, alinhada à grade de quarto de tile: com o totem 3D+2D da torre (fase 2 do Kauã), fora da grade o ponto de toque deixava de ser alcançável no `map_ground_test`. O renascimento continua em `hub_spawn` (−1; −1), que não mudou; os IDs também não. Na Estrada do Sal e no Cais do Cobre nada disputava a porta.
- **Fotos:** `qa/construcoes/giro_sacristia_santuario_k*.png`, `giro_salgadeira_estrada_k*.png`, `giro_armazem_cobre_k*.png`, `fora_sacristia_santuario.png`, `fora_salgadeira_estrada.png`, `fora_armazem_cobre.png`, `santuario_pedra.png`.

## Construções por distrito

| Distrito | Construções (tile) |
|---|---|
| Santuário da Primeira Palavra (`hub`) | armazém (−3; −3,9) → **Sacristia das Oferendas**, com a pedra de meditação ao lado da porta |
| Mercado das Cinzas (`market`) | armazém (20; −3,5) → **Depósito das Cargas**, armazém (25; −3,5) → **Casa de Pesagem**, com a estela e o santuário ao lado das portas; barracas (18; −1) e (24; 3,5) |
| Armazém das Vozes (`p2`) | armazém (30; −0,25) → **Empório de Merit**; grande armazém previsto não aparece |
| Guarita do Retorno (`p4`) | armazém (9; 18,5) → **Casa da Guarda** |
| Portão das Caravanas (`caravan`) | armazém (48; −2,75) → **Tenda de Adiam**; grande arco (42,5; 3,2); barracas (43; 1) e (53; 1); 3 tendas |
| Fornos do Bronze (`kilns`) | armazém (65; −2,75) → **Forja de Nakht** |
| Estrada do Sal (`salt_road`) | armazém (60; 12,3) → **Salgadeira da Estrada**; barraca (61,6; 14); 3 tendas |
| Cais do Cobre (`copper_dock`) | armazém (48; 32,3) → **Armazém do Cobre** |
| Arquivo dos Nomes Velados (`archive`) | grande templo 3D+2D (6,8; −32,4) |
| Terraço do Farol Partido (`beacon`) | farol 3D+2D (83; 23) |
| Claustro dos Iniciados (`cloister`) | templo (−12,3; 5,7) |
| Ilha do Íbis Afogado (`ibis`) | templo (7,2; 73,6) |
| Peregrinos, Escribas, Recife do Navio | uma barraca cada |
| Terra fora dos muros | 38 armazéns de enfeite, sem colisão própria; Senu não chega até eles |

Sem nenhuma construção: Aqueduto, Arena da Guarita (`b1`), Ponte dos Barqueiros, Cisterna, Descida e Galeria do Eco, Ilha do Bennu, Embarcadouro Velho, Reservatório e Comportas. Os 14 arcos ficam espalhados como passagens.

## Candidatos a novo interior

Construções de distrito que já têm porta desenhada e ainda não abrem (todos os armazéns já abrem):

| Construção | Onde | Tema que o distrito sugere |
|---|---|---|
| Grande templo 3D+2D | Arquivo dos Nomes Velados | sala de rolos e sarcófagos |
| Farol 3D+2D | Terraço do Farol Partido | escada e sala do fogo |
| Templo | Ilha do Íbis Afogado | santuário alagado |
