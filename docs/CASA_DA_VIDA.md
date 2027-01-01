# Casa da Vida: projeto para construir

> **Aprovada pelo Gustavo em 30/12/2026 (atalho pela mesma porta, Cálamo leve, página do Nicho de Iri). Entrega 1 pronta em 30/12; entregas 2 e 4 em 31/12; entrega 3 e a luta do Arquivista em 01/01/2027. Faltam o Cálamo e o atalho da Câmara (resto da 5).** Primeira das três dungeons opcionais do plano "Três dungeons para o Porto" (PDF do Gustavo).
> O Registro e a segunda parte das Estantes foram conferidos por duas contas independentes. Tempos de luta e equilíbrio são estimativa: nada foi jogado.

## Entrega 3 e a luta do Arquivista (01/01/2027, Kauã)

- **Código:** base em `life_house_enemy.gd` (grade própria, olhar tapado por coluna e estante, folha 3D+2D); um arquivo por inimigo: `life_house_scribe.gd`, `life_house_watcher.gd`, `life_house_sealer.gd` e `archivist.gd`. O que eles lançam: `ink_sign.gd`, `ground_seal.gd`, `falling_name.gd`, `ink_shroud.gd`. A luta do Salão é de `archivist_encounter.gd`. `enemy.gd` não mudou.
- **Arte:** `assets/sprites/casa_vida_personagens_v1/`, feita em `tools/blender/casa_vida_personagens_v1/` (ver o LEIAME de lá). Os tempos dos clipes são os de `enemy_tempo.gd` e, no Arquivista, os de `archivist.gd`; os testes conferem.
- **Save:** só `defeated`. Os comuns voltam quando Senu medita; `vida_arquivista` fica vencido para sempre. O Escriba que um nome errado acorda (`vida_escriba_nomes`) some ao meditar, morrer ou sair.
- **Sair da Casa:** os inimigos voltam ao posto com a vida que tinham.
- **Arquivista:** 600 de vida (com 420 o robô de teste vencia em 55 s; com 600, em 78 s). Fora da luz sai do grupo `enemies`, e o golpe passa por ele; o jogo diz isso uma vez. Golpe forte não o atordoa, só o sinal devolvido. A porta não se tranca: sair do Salão por 1,2 s, morrer ou recarregar refaz a luta inteira. Vencido, os três espelhos ficam acesos e a Câmara abre.
- **Falta (entrega 5):** Cálamo, Tinta viva e atalho. A Câmara abre, mas ainda está vazia.
- **Testes:** `life_house_scribe_test`, `life_house_guards_test`, `archivist_test`. Para ver ou medir uma luta jogada sozinha: `life_house_scribe_capture` e `life_house_foes_capture`.

## Entrega 4: Ala dos Nomes, estelas, Registro e Nicho (31/12/2026)

- **Código:** `life_house_names.gd` (estado das três salas, estelas e Nicho); dados e regras em `life_house_puzzle_rules.gd`; textos do caderno em `senu_notes.gd`.
- **Estados:** `flags` `vida_estela_1` a `5`, `vida_nomes`, `vida_khaemu`; `collected` `vida_placa_nomes`, `vida_registro`, `vida_nicho_diario`, `vida_nicho_obolos` (40 óbolos).
- **Provado no jogo** (`life_house_names_test`, `--parte=1` a `16`, cada uma em menos de um minuto): 125 combinações de nomes, uma certa; 64 estados do Registro, uma solução, mínimo 4, nenhum prende Senu.
- **Os Nomes pedem as estelas:** as plaquinhas mostram só o sinal do nome; os pertences dizem o ofício, a estela liga o ofício ao nome. Na mesa a ordem é Taheret, Iahmes, Khaemu, Neferu, Senbi, que não é a dos sarcófagos nem a das estelas. A inscrição da ala aponta o pátio. Quem leu tem tudo nas Anotações; quem não leu erra sem custo.
- **Mesa:** o E pega sempre a plaquinha mais próxima do corpo de Senu, olhe para onde olhar. Sair da ala com uma na mão a devolve. Nome certo fica no encaixe enquanto Senu estiver na Casa; morrer, sair dela ou recarregar antes do terceiro volta tudo à mesa.
- **Pista do Registro:** duas lâmpadas ladeiam a estela grande e uma marca maior mostra onde se lê, até a primeira leitura. Na primeira entrada a câmera se inclina até ela e a pedra clareia uma vez. Depois de um nome errado ela clareia devagar até ser lida de novo (branco: dourado é aviso de golpe). Nada disso é salvo.
- **Trilhos do Registro:** diante de uma estante, o destino dela se desenha no chão, e a estante ou o espelho que o tapa fica transparente.
- **Painel:** aceita o pedido com peça a caminho e termina quando tudo para. Com alguém no trilho, espera; se Senu toca noutra peça, o pedido se desfaz.
- **Convite do E:** a peça pode escolher o lugar dele (`prompt_place`, lido por `interaction_prompt.gd`). Aqui não tapa plaquinha, encaixe, espelho, marco, seta nem Senu.
- **Estelas do pátio:** ganham o E de um morador parado em cima delas (`PortInteractable.priority`).
- **Sheut (V):** a sombra encosta na porta do Registro e na do Salão e para; não as abre, e o corpo não sai do lugar.
- **Código comum:** quem está no caminho de uma estante (`in_way`) e a sombra da morte debaixo de uma peça (`free_shade`) têm uma versão só, em `life_house_puzzles.gd`.
- **Gancho da entrega 3:** `on_wrong_name(nome, sarcófago)`: o cálamo risca e um Escriba acorda na ala, um de cada vez.
- **Porta do Salão:** pede `vida_registro` e também `vida_arquivista` no mundo (um nó em `interactables` ou inimigo com esse id) ou em `defeated`. Quando ele existir, ela se abre sozinha em cerca de 1 s, inclusive em saves de hoje.
- **Ajuste ao desenho:** a leitura do canto do escriba, no Nicho, foi para (21.2, 20.7), para não disputar o E com a página de Iri.

## Entrega 2: Ala da Luz e Ala das Estantes (31/12/2026)

- **Código:** `life_house_puzzle_rules.gd` (dados e regras puras), `life_house_puzzles.gd` (estado, feixe, empurrões, placas), `life_house_pieces.gd` (arte e corpos). Arte em `assets/world/casa_vida_v1/pecas.json`; por código, só feixe, setas, grade e pedestal vazio. Sons: `tools/audio/build_life_house.py`.
- **Estados:** `flags` `vida_luz_1`, `vida_luz_2` e `vida_estantes_1`; `collected` `vida_placa_luz` e `vida_placa_estantes`. Sem `vida_luz_2`, a placa já pega vale por ela. O resto não é salvo e volta ao começo ao morrer, sair ou recarregar; a luz ou a estante que já ia a caminho termina enquanto Senu cai.
- **Provado no jogo** (`life_house_puzzles_test`, `--parte=1` a `11`): Luz 1, 4 estados e mínimo 2; Luz 2, 24 e 4; Estantes 2, 9 situações e 5. Nenhuma prende Senu.
- **Pano:** o E o estica até o cordão travar e ele volta, com som; da segunda puxada em diante, a fala: “O cordão não cede à mão. Só um corte o solta.” Corta tudo o que a arma faz de perto: golpe leve, forte e poder das três armas (Passo de Sombra e a onda do Último Chamado também). Não corta magia nem o que voa (Selo de Mercúrio, sombra do Sheut, voz do Ren).
- **Móveis da Ala da Luz:** mesas, potes, cestos e esteira. Nada redondo, dourado ou alto, e nenhum móvel atrás de espelho: só espelho, pano, fresta e Olho parecem mexer com a luz.
- **Estantes:** só se empurram pelos lados compridos. Num canto entre duas, vale a que Senu olha. Com alguém no caminho a estante não parte; se alguém entra depois, ela espera e volta. O contorno e as setas do destino passam por cima dos móveis e só aparecem se o empurrão vai mesmo acontecer. Na tampa, uma ponta de seta diz para onde a estante corre: clara, livre; escura, travada por outra; sem seta, fim do trilho.
- **Alavanca:** tombada e escura enquanto não há o que devolver; de pé e clara quando uma estante da parte 2 sai do lugar.
- **Ajustes ao desenho:** a estante recusa o empurrão que deixaria Senu preso do outro lado. Se a placa for pega com uma estante fora do lugar, elas abrem o caminho sozinhas; com alguém na frente, esperam caladas e andam quando ele sai. Senu, vindo da placa, nunca está no trilho que precisa andar (provado no teste). O aviso da porta interna das Estantes só aparece quando a primeira estante sai da frente.

## Entrega 1: o que já existe (30/12/2026)

- **Lugar:** porta do templo no Arquivo, aberta dia e noite; nove salas nas medidas abaixo; torre `vida_rest` ("Torre dos Escribas") na Sala das Colunas, com viagem; nomes, posição no mapa, objetivo e som próprios. Sem inimigos nem prêmios.
- **Código:** `scripts/world/life_house_layout.gd` (dados), `life_house_ground.gd` (piso, paredes, luz), `life_house_paint.gd` (pintura por código), `life_house.gd` (montagem), `life_house_gate.gd` (porta do templo), `life_house_life.gd` e `life_house_ibis.gd` (sinais de vida). Teste: `life_house_test`.
- **Portas:** cada uma lê a sua condição em `DOORS[].needs`. Para abrir: gravar a condição em `store.data` e chamar `LifeHouse.sync_doors(game)`. Não há outro caminho.

| Porta | Condição |
|---|---|
| Interna da Luz / das Estantes | `flags`: `vida_luz_1` / `vida_estantes_1` |
| Nicho | `flags`: `vida_ren` (o Ren já abre) |
| Registro | `collected`: `vida_placa_luz`, `vida_placa_estantes`, `vida_placa_nomes` |
| Salão | `collected`: `vida_registro`; e `vida_arquivista` no mundo ou vencido |
| Câmara | `defeated`: `vida_arquivista` |

- **Objetivo e falas:** o objetivo só pede o que já existe no mundo. Ele muda sozinho (`LifeHouse.awake`) quando houver item com `item_id`, ou inimigo com `enemy_id`, igual à condição da porta: as próximas entregas devem criar `vida_placa_nomes`, `vida_registro` e `vida_arquivista` com esses ids já ao abrir o mundo.
- **Porta do Registro:** três encaixes, sol (Luz), rolo (Estantes) e nome (Nomes), cheios conforme `collected`.
- **Porta do templo:** vão aceso, dois braseiros e dois estandartes. Uma peça vira luz da noite com o meta `night_lamp` = `[altura, raio, força, tem chama]`.
- **Travessia:** Senu não é ferido enquanto a tela escurece e clareia; depois só resta a invulnerabilidade que ele já tinha.
- **Sinais de vida (quatro):** poeira nas claridades, folhas que o passo levanta, um íbis na Sala das Colunas e um cálamo ao longe na Ala dos Nomes, que se cala de perto (`tools/audio/build_life_house.py`).
- **Janelas da Luz:** claridade curta e fraca, fora das linhas do feixe; uma janela passou de (−3,−7) para (−3,−9).
- **Ajustes:** `vida_estantes_1` é nova (o desenho não dava condição a essa porta). O Nicho abre, mas ainda não tem a página de Iri. Sarcófagos e mesa da Ala dos Nomes são só cenário por enquanto.
- **Reservado:** lugares dos inimigos em `ENEMY_PLACES`; o teste mantém livres os pontos de espelhos, placas, enigma e luta.

**A Casa da Vida cabe no jogo sem trocar nenhuma ideia do plano.** Os puzzles foram provados por busca em largura, e nada foi alterado no projeto.

- **Visto:** código, medições e resultados dos scripts.
- **Opinião:** tempos de luta, equilíbrio e textos. Nada disso foi jogado ainda.

**Ajustes ao plano**

| Plano | No jogo real | Ajuste |
|---|---|---|
| Atalho da Câmara ao pátio | O templo tem uma só porta desenhada | O atalho sai por essa mesma porta, com escurecimento de tela |
| Estantes | A estante atual tem 64 px e esconde 2 tiles atrás dela | Estante baixa nova, de 28 px |
| Estelas do pátio | Há 5 decorativas, mas (5.64,-35.76) fica atrás do templo | 4 no pátio e a quinta na Sala das Colunas |
| Três sinais em sequência | O aparo recarrega em 0,67 s | Um sinal a cada 0,70 s, para dar para aparar os três |

## 1. O que reaproveitar

**Área à parte, no modelo das Catacumbas.** Interiores têm câmera parada, salas de até 12×8 e nenhuma navegação de inimigos.

| Lugar medido | p95 do quadro | Desenhos por quadro |
|---|---|---|
| Rotunda / Duas Vozes / Tumba | 18,27 / 17,92 / 17,73 ms | 197 / 184 / 95 |
| Casa / Galeria (interiores) | 18,92 / 20,78 ms | 381 / 618 |

A média ficou presa em 60 Hz, então não sei quanta folga existe.

- **Origem:** `ORIGIN = (760,0)`, escala 1, `BOUNDS` x 725–835 e y −35–40.
- **Porta:** interação em **(5.0,-31.9)**; Senu volta em **(5.0,-31.4)**. Hoje há ali o `grand_temple`, com porta escura e degraus, sem interação. A fileira y=−32 está livre.
- **Acesso:** aberta desde o início, porque é opcional.
- **Atenção:** `guardiao_arquivo_01` fica a cerca de 160 px da porta e enxerga a 155.
- **Chão:** `catacombs_ground.gd` é preso ao plano das Catacumbas. Fazer um `life_house_ground.gd` menor, sem água.

## 2. Mapa

Coordenadas locais; somar (760,0). São 1.226 tiles, sem sobreposição.

| Sala | x | y | Tamanho | Ligação (3×3 tiles) |
|---|---|---|---|---|
| Entrada | −1..1 | 4..6 | 3×3 | porta em (−1,5) |
| Sala das Colunas | 2..16 | −1..11 | 15×13 | torre em (9,5) |
| Ala da Luz | −3..7 | −19..−5 | 11×15 | x 3..5, y −4..−2 |
| Ala das Estantes | 10..20 | −19..−5 | 11×15 | x 12..14, y −4..−2 |
| Ala dos Nomes | 3..15 | 15..25 | 13×11 | x 8..10, y 12..14 |
| Nicho selado | 19..23 | 17..22 | 5×6 | x 16..18, y 19..21 (parede do Ren) |
| Sala do Registro | 20..31 | 0..9 | 12×10 | x 17..19, y 4..6 (3 placas) |
| Salão do Arquivista | 35..51 | −2..12 | 17×15 | x 32..34, y 4..6 (nome certo) |
| Câmara | 55..63 | 1..9 | 9×9 | x 52..54, y 4..6 (chefe vencido) |

```
 y    x=-3                                                              x=63
-19   ,,,,,,,,,,,  ,,,,,,,P,,,
-17   ,,,,,m,,,m,  ###,#######      LUZ (esq.)   ESTANTES (dir.)
-14   ,,,,,,,,,,,  ###,###,###
-13   ,m,,,m,,,,,  ,,,,,,,,,,,      m espelho  O Olho  P placa
-12   ,,,,,,,P,O,  ,,,,,,,,,,,      e estante  o coluna  T torre
-10   #####,#####  #####,#####      s sarcófago  t mesa  c Cálamo
 -9   ,,,,,,,,,,,  ,,,,eee,,,,
 -8   ,O,,,,,,,m,  ,,,,,,,,,,,
 -6   ,,,,,,,,,m,  ,,,,,,,,,,,
 -4         ...      ...
 -1        ,,,,,,,,,,,,,,,                  ,,,,,,,,,,,,,,,,,
  0        ,,,,,,,,,,,,,,,   ,,,,,,,,,,,,   ,,,m,,,,,,,,,m,,,
  2        ,,,o,,,,,,,o,,,   ,,REGISTRO,,   ,,,,,,,,,,,,,,,,,   ,,,,,,,,,
  4     ...,,,,,,,,,,,,,,,...,,,,,,,,,,,,...,,,,o,,,,,,,o,,,,...,,,,c,,,,
  5     ...,,,,,,,T,,,,,,,...,,,,,,,,,,,,...,,,,,,,,,,,,,,,,,...,,,,,,,,,
  8        ,,,o,,,,,,,o,,,   ,,,,,,,,,,,,   ,,,,,,,,,,,,,,,,,   ,,,,,,,,,
  9        ,,,,,,,,,,,,,,,   ,,,,,,,,,,,,   ,,,,o,,,,,,,o,,,,   ,,,,,,,,,
 11        ,,,,,,,,,,,,,,,                  ,,,,,,,,m,,,,,,,,
 13              ...
 15         ,,,,,,,,,,,,,
 18         ,ss,,ss,,,ss,   ,,,,,
 20         ,,,,,,,,,,,,,...,,,,,   <- Nicho selado
 22         ,,,,,tt,,,,,,   ,,,,,
```

- **Paredes:** só ao fundo. Têm 60 px, menos de 2 tiles na diagonal, e os vãos de 3 tiles evitam que cubram corredores.
- **Regra sem texto:** na Sala das Colunas, um Escriba em (14,1) dispara através das colunas (5,2), (13,2), (5,8) e (13,8). O jogador vê o sinal quebrar nelas.
- **Atalho:** porta da Câmara em (62,1); sinal em (59,1), atrás de uma canaleta de 3 tiles.
    - O tiro ignora o grupo `crypt_brinks`, como o olhar dos inimigos já faz.
    - Um **tinteiro** em (57,7) enche a tinta, e a volta a pé fica aberta.

## 3. Puzzles

Provado por busca em largura, fora do projeto; a entrega 2 repete a busca como teste do jogo.

| Puzzle | Estados | Vencedores | Mínimo | Presos |
|---|---|---|---|---|
| Luz 1 | 4 | 1 | 2 | 0 |
| Luz 2 | 24 | 1 | 4 | 0 |
| Estantes 2 | 9 | 1 | 5 | 0 |
| Nomes | 8 | 1 | 3 | 0 |
| Registro | 64 | 1 | 4 | 0 |

A tecla E alcança 44 px e um tile mede 35,8: Senu só mexe na peça do tile vizinho.

### Ala da Luz

| Parte | Peça | Tile | Início | Solução |
|---|---|---|---|---|
| 1 | Fresta, luz para leste | (−4,−6) | | |
| 1 | M1 / M2 | (6,−6) / (6,−8) | `\` / `/` | `/` / `\` |
| 1 | Olho: abre a porta (2,−10) | (−2,−8) | | |
| 2 | Fresta, luz para sul | (−2,−20) | | |
| 2 | N1 / N2 | (−2,−13) / (2,−13) | `/` / `\` | `\` / `/` |
| 2 | N3, coberto por pano | (2,−17) | `/` (já certo) | `/` |
| 2 | N4 | (6,−17) | `/` | `\` |
| 2 | Olho: abre a grade da placa (4,−12) | (6,−12) | | |

- **Parte 1:** virar M1 e M2.
- **Parte 2:** virar N1, N2 e N4 e cortar o pano, em qualquer ordem. N3 já está certo debaixo dele: cortado, a luz segue sozinha até N4. Girar os quatro sem olhar não resolve.
- **Alternativas:** nenhuma outra posição final. Todo toque se desfaz.

### Ala das Estantes

**Regra:** E empurra a estante para longe da metade onde Senu está. Se esse lado estiver travado, ela vai para o outro. Só vale pelos lados compridos, e não anda se houver alguém no destino.

**Parte 1:** estante em x 14–16, y −9, trilho x 11–16. Um empurrão para oeste libera a porta (15,−10).

**Parte 2:** paredes em y=−17 (vão x=13) e y=−14 (vãos x=13 e x=17).

| Estante | Eixo | Início | Trilho |
|---|---|---|---|
| 1 | vertical, x=13 | y −16..−14 | y −16..−12 |
| 2 | horizontal, y=−13 | x 12..14 | x 12..18 |
| 3 | vertical, x=13 | y −12..−11 | y −13..−11 |

```
y=-19  .......P...
y=-17  ###.#######
y=-16  ...1.......
y=-15  ...1.......
y=-14  ###1###.###
y=-13  ..222----..
y=-12  ...3.......
y=-11  ...3.S.....
```

1. Estante 2 para leste: vai a x 16–18 e fecha o vão x=17.
2. Estante 3 para norte: vai a y −13..−12 e vira batente.
3. Estante 2 para oeste: para em x 14–16, e o vão x=17 abre.
4. Estante 3 para sul.
5. Entrar pelo vão x=17 e puxar a estante 1 para sul. O vão (13,−17) abre e a placa está em (17,−19).

- **Alternativas:** nenhuma outra sequência de 5; sequências mais longas só desfazem e refazem.
- **Alavanca:** (18,−7). Em 2 dos 9 estados Senu não a alcança, mas sai empurrando a estante ao lado.

### Ala dos Nomes

Mesa em (8–9,22), com 5 placas. Cada uma traz só o sinal do nome, nunca o do ofício.

| Sarcófago | Objetos | Nome |
|---|---|---|
| (4–5,18) | Pá de remo, corda gasta | Senbi |
| (8–9,18) | Martelo, lasca de cobre | Iahmes |
| (13–14,18) | Fôrma de pão, grãos | Neferu |

- **Sobram:** Taheret e Khaemu. A placa de Khaemu sem túmulo prepara o final.
- **Erro:** a placa volta à mesa e um Escriba acorda, no máximo um vivo por vez. A sala nunca fecha.
- **Os cinco nomes não existem no jogo;** as estelas precisam de texto e interação novos.

| Estela | Interação em | O que deixou |
|---|---|---|
| Neferu, padeira | (0.60,-32.3) | O pão do cais |
| Senbi, remador | (2.40,-32.3) | Um remo gasto |
| Iahmes, ferreiro | (2.03,-24.5) | Os cravos dos barcos |
| Taheret, tecelã | (0.83,-23.8) | Uma vela sem emenda |
| Raspada (Khaemu) | Sala das Colunas (9,−1) | Só o ofício |

No Porto o tile mede 53,7 px, por isso a interação fica meio tile à frente da pedra.

### Sala do Registro

Célula (c,l) da grade fica no tile (22+c, 2+l). O painel “Recomeçar” fica em (21,8).

```
     c0 c1 c2 c3 c4 c5 c6 c7
l0   .  .  .  Ne .  .  Kh .     Luz em (0,1), para leste
l1   L> .  .  A/ .  .  .  .
l2   .  .  .  .  .  E1 -  .     E1 trilho c5–6
l3   .  .  .  E2 -  |  .  .     E2 trilho c3–4
l4   Se .  .  B\ .  E3 C\ .     E3 trilho l3–4
l5   .  .  .  .  .  .  Ia .
```

**Solução (4 toques, 24 ordens possíveis):** A vira `\`, C vira `/`, E2 vai a (4,3), E3 vai a (5,3). E1 é distração e deve ficar onde começa.

- **Raio:** (0,1) → (3,1) → desce a (3,4) → (6,4) → sobe a (6,0), Khaemu.
- **Estados por nome aceso:** Neferu 32 (o inicial é um deles), Senbi 8, Iahmes 2, Khaemu 1, nenhum 21.
- **Alcance:** nos 64 estados, toda peça tem ao menos um lado livre a pé.
- **Crítica:** tentar sem pensar resolve, pois errar não custa nada. O plano quer assim.

## 4. Inimigos

**Base:** `LifeHouseEnemy extends VeilEnemy`, com grade de caminho própria. Substitui `_ready`, `_physics_process`, `_begin_windup`, `_apply_strike`, `_route_direction`, `receive_hit` e `_draw_warning`. Vida, morte, recuo e `freeze` vêm prontos.

| | Escriba | Estátua | Guardião dos selos |
|---|---|---|---|
| Vida / dano | 90 / 12 por sinal | 180 / 20 | 160 / 18 |
| Velocidade | 70 px/s | 46, só com Senu de costas | 52 |
| Alcance | 190 px; foge a menos de 60 | raio de 170×12 px | selo de 34 px de raio |
| Aviso | 0,40 s dourado | encarada 1,2 s + 0,55 s violeta | 0,80 s violeta |
| Ataque | 3 sinais, um a cada 0,70 s, 150 px/s | mira trava 0,30 s antes; raio 0,18 s | estoura, fere inimigos também |
| Abertura | 0,90 s; 1,6 s se devolvido | 1,1 s; 2,0 s se a coluna segurou | 0,90 s; repete a cada 3,2 s |
| Fraco / resiste | Hapi / Thoth | Apep / Sekhmet | Sekhmet / Thoth |

**Ritmo do Kauã:** Escriba rápido, com dano baixo; Estátua e Guardião, maiores, lentos e fortes.

**Lugares:** Escribas em (14,1) e (18,−6); Estátuas em (4,−15) e (13,24); Guardião em (6,21).

**“Encarar”:** `facing.dot(direção) > 0,25`. Com a mira nova, `facing` segue a marca se o corpo segue a mira e segue o passo se Senu corre: correr é dar as costas.

**Aparo de projétil**
- O sinal chama `receive_attack(12, posição, self, true)`.
- No aparo, `player.gd` já chama `attacker.on_parried(precise)`. Ali o sinal vira, volta a quem lançou 1,4 vez mais rápido e causa 24 (36 se preciso), sem glifo.
- O sinal precisa de `receive_hit` e `dead`, repassando ao lançador. Sem isso, o nó “Verdade” da árvore não devolve dano.
- Violeta usa `allow_parry=false`.

**Arquivista (600 de vida)**

| Golpe | Sinal | Números |
|---|---|---|
| Chuva de nomes | violeta, sombra no chão | 5 placas, aviso 0,90 s, raio 20 px, 18 |
| Apagar a luz | dourado, voa a um espelho aceso | 1,4 s de voo, 18 se atingir Senu; aparado, abre 2,0 s |
| Página em branco (≤300) | violeta | raio 80 px, aviso 1,1 s, 28, Q apagado 4 s |

- **Espelhos:** (38,0), (48,0) e (43,11), apagados no início. E acende.
- **Poças de luz:** centros (40,3), (46,3) e (43,8), raio de 2,5 tiles.
- **Fora da luz:** ele não leva dano e sai do grupo `enemies`, para a mira não o denunciar.
- **Colunas:** (39,4), (47,4), (39,9) e (47,9).
- **Vida:** era 420, com a regra de subir para 600 se a luta medida durasse menos de 60 s. Durou 55 s.

**Afinidades:** `weapon_inscriptions.gd` precisa de `escriba`, `vigia` e `arquivista`. Não marcar `is_boss` no Arquivista, pois ele herdaria a tabela “boss”.

## 5. Cálamo

ID `l_calamo_escriba`, categoria `leve`, um estágio, um só acerto por golpe leve (as Adagas dão dois).

| Golpe | Entrada | Efeito |
|---|---|---|
| Traço curto | J | 10 a cada 0,34 s, 34 px, +1 gota (máx. 5) |
| Tinta viva | F, soltar antes de 0,35 s | 1 gota, 3 sinais de 10, 190 px |
| Selo no chão | F segurado 0,35 s | 2 gotas, prende 1,0 s, estoura 28 |
| Chuva de nomes | Q, 9 s | 4 placas de 18 em volta de Senu |

- **Segurar F não existe hoje:** o forte sai no aperto. Só no Cálamo passa a sair ao soltar.
- **Aparar magia:** +2 gotas. **Sem tinta:** risco seco, som e gotas piscando.
- **HUD:** 5 gotas acima do espaço da arma, a partir de (34,462).
- **Glifos:** a cor segue o glifo, e o multiplicador vale nos três sinais. O **estado** conta uma vez por golpe; senão, Thoth desequilibraria a cada Tinta viva.
- **Dano:** usar `_damage_enemy`; o `MercuryProjectile` ignora glifo e domínio.
- **Armadilha:** `weapon_unlocked` tem 3 posições fixas. A quarta arma estoura o índice se ele não crescer.

**A conta:** 1 traço + 1 Tinta viva = 40 em 0,935 s, ou **43 de dano por segundo**, sem contar o Q.

| Arma | Dano/s ideal | Porteiro (720) | Irmãs (2700) |
|---|---|---|---|
| Adagas | 69 | 10 s | 39 s |
| Khopesh | 55 | 13 s | 49 s |
| **Cálamo** | **43** | **17 s** | **63 s** |
| Chave-Lança | 40 | 18 s | 68 s |

São tempos sem errar nem esquivar, e as Irmãs ainda levam metade do dano no preparo. O Cálamo perde de perto e ganha por bater de longe; confirmar com `luta.gd`.

## 6. Textos

| Onde | Texto |
|---|---|
| Marca de Iri | Fica como está |
| Porta | “Casa da Vida. Aqui se copia o que não pode morrer.” |
| Neferu | “Neferu, padeira. O cais acordava com o cheiro do seu forno.” |
| Senbi | “Senbi, remador. Levou todos à outra margem e voltou sozinho.” |
| Iahmes | “Iahmes, ferreiro. Nenhum barco seu perdeu um cravo.” |
| Taheret | “Taheret, tecelã. Fez uma vela inteira, sem emenda.” |
| Estela raspada | “…, das marés. Contou sete cheias antes de contar nomes.” |
| Ala dos Nomes, inscrição | Fileiras de nomes em ouro sobre azul. Alguns foram raspados com cuidado, um traço de cada vez. Embaixo, em letra menor: “Aqui ficam só os nomes. As pedras do pátio dizem o que cada um fazia.” |
| Placas | Luz: “O que é visto.” Estantes: “O que é guardado.” Nomes: “O que é chamado.” |
| Erro nos Nomes | A placa não reconhece este morto. Alguém parou de escrever. |
| Registro, pista | Um nome foi raspado desta pedra. Dele ficou só uma linha: “Antes de escrever, ele media a água.” |
| Registro, erro | Neferu ouve, mas não é o nome que falta. Nada se perde, tente outro caminho. |
| Registro, acerto | Khaemu, escriba das marés. A tinta volta a correr. |
| Arquivista, início | “Apaguei a mim primeiro. Assim ninguém perguntaria por esta sala.” |
| Arquivista, metade | “Uma página em branco não mente.” |
| Arquivista, vencido | “Khaemu… sim. Era assim que me chamavam. Escreve o que eu não pude.” |
| Rolo do Registro, “O outro registro” | O nome de Senu está inteiro, em tinta antiga. Ao lado, uma marca de correção, sem assinatura. |
| Porta do Salão, com o nome | O nome voltou à madeira, com a tinta ainda fresca: “Khaemu.” Senu o diz em voz alta. Do outro lado ninguém responde, e a porta continua fechada. |
| Diário (Nicho) | “O escriba me mostrou a sala de baixo. Disse que um nome guardado por uma só pessoa já está meio perdido. Perguntei como se guarda melhor. Ele riu e me deu água para a tinta.” |
| Anotação IX, “O outro registro” | “Achei meu nome inteiro. {“Escreve o que eu não pude.”} Se este registro é o verdadeiro, quem precisou do outro?” |

Aspas só no que está escrito no mundo ou é dito; o resto é narração.

A prova é o nome inteiro; a dúvida é a correção sem autor. Nada aponta para Iri nem para o Copista das ilhas.

## 7. Save

VERSION continua 1.

| Campo | IDs novos |
|---|---|
| `checkpoint` | `vida_rest` |
| `collected` | `vida_placa_luz`, `vida_placa_estantes`, `vida_placa_nomes`, `vida_registro`, `vida_nicho_obolos`, `vida_nicho_diario` |
| `defeated` | `vida_escriba_01`, `vida_escriba_02`, `vida_vigia_01`, `vida_vigia_02`, `vida_selos_01`, `vida_arquivista` |
| `weapons` | `l_calamo_escriba` |
| `flags` (opcionais) | `vida_luz_1`, `vida_luz_2`, `vida_porta`, `vida_final`, `vida_atalho`, `vida_ren`, `vida_estela_1` a `vida_estela_5`, `nota_casa_da_vida` |

Puzzles vão em `flags` porque `collected` recusa mais de 256 itens. Peças no meio do puzzle não são salvas.

| Momento | Morrer | Fechar o jogo e recarregar |
|---|---|---|
| Antes da torre | Volta à última torre; a sessão mantém o que foi feito | Volta ao último save; perde o resto |
| Puzzle pela metade | Peças voltam ao início | Peças voltam ao início |
| Placa ou nome resolvido | Mantém | Só se meditou depois |
| Durante o chefe | Volta à torre; chefe cheio, espelhos apagados, porta aberta | Volta ao último save |
| Chefe vencido, sem meditar | Mantém Cálamo e atalho | Luta de novo |

- **Sair pela porta:** não grava; peças do puzzle em curso voltam ao início.
- **Meditar:** grava e renova inimigos pela regra atual.
- **Sombra perdida no Salão:** espera em (33,5), fora da luta.
- **Ao pegar o Cálamo:** aviso “Medite para guardar”.
- **Versões antigas do jogo** recusam o save que tiver a torre ou a arma nova.

## 8. Arte e som

**Já servem:** `farol_espelho`, `arq_sarcofago(_b,_c)`, `escr_mesa`, `escr_estela`, `cata_coluna_quebrada`, `cata_pilar_djed`, `cata_lampada`, `escr_potes`, `arq_anubis`, `mec_alavanca`, `ped_parede_nomes`, `ped_nicho`, `totem_v3`.

**Blender, cenário:** espelho em 2 posições (partir de `farol_espelho()`, `bairros.py:4378`), pano inteiro e cortado, Olho apagado e aceso, estante baixa de 1, 2 e 3 tiles, trilho, 3 placas, porta de 3 encaixes, tinteiro.

**Blender, Cálamo:** ícones de 32, 48 e 64 px e folha na mão. Sem a folha, Senu aparece com as adagas.

| Personagem | Clipes (8 direções) |
|---|---|
| Escriba | parado, andar, recuar, escrever, interrompido, dano, morte |
| Estátua | parada, andar, olhos acesos, raio, aberta, quebra |
| Guardião dos selos | os do `keeper` + erguer selo |
| Arquivista | parado, andar, chuva, apagar, página, revelado, dano, entrega |

**Som pronto:** `enemy_windup`, `parry`, `hurt`, `death`, `door_open`, `chest_open`, `place_crypt_loop`. **Novo:** pena, espelho girando, estante arrastando, luz acertando o Olho, selo estourando.

## 9. Entregas

Tamanho em linhas de código + teste. As Catacumbas somam cerca de 7.100 de código; aqui são cerca de 4.100.

| # | Entrega jogável | Arquivos | Linhas | Teste |
|---|---|---|---|---|
| 1 | Porta, salas, torre, viagem, mapa | `life_house_layout.gd`, `life_house_ground.gd`, `life_house.gd` | 900 + 350 | Entrar, meditar, morrer, recarregar, fotos, p95 |
| 2 | Luz e Estantes, com 2 placas | `life_house_puzzles.gd` | 700 + 400 | Repetir a busca no jogo; Senu nunca preso |
| 3 | Escriba, Estátua, Guardião | `life_house_enemy.gd`, `ink_sign.gd` | 800 + 450 | Aparo, devolução, coluna, fogo amigo |
| 4 | Nomes, estelas, Registro, Nicho | `life_house_names.gd`, `senu_notes.gd` | 600 + 350 | 64 estados, erro, textos, save |
| 5 | Arquivista, Cálamo, atalho | `archivist.gd`, `archivist_encounter.gd`, `calamo_moves.gd` | 1.100 + 600 | Luta, 4 armas, save antigo, `luta.gd` |

**Ganchos fora dos módulos**
- **Mundo:** `port_demo.gd` (8 pontos), `save_store.gd`, `night_light.gd`, `tower_travel.gd`.
- **Interface e som:** `game_hud_v6.gd`, `quest_journal_book.gd`, `ambient_audio.gd`, `place_music.gd`.

**Combinar antes com Kauã:** clipes e ritmo dos inimigos, folha do Cálamo, e a vez em `port_demo.gd` e `save_store.gd`. `enemy.gd` não muda.

**Começa já:** os módulos da entrega 1, com peças existentes. Os ganchos esperam a entrega 3 das Catacumbas entrar no repositório, porque ela mexe em `port_demo.gd`, `player.gd` e no HUD e está sem commit.

## 10. Riscos, cortes e perguntas

**Riscos, do maior ao menor**
1. **Arte de três personagens novos:** é o que mais pode atrasar.
2. **Quarta arma:** mexe em `player.gd`, HUD, inventário e save ao mesmo tempo.
3. **Leitura do Registro:** 11 peças em cerca de 704×352 px. Validar com foto antes da arte final.
4. **Desempenho:** a área nova não foi medida. Meta: até 200 desenhos por quadro e p95 de até 18,5 ms.
5. **Sheut (V):** a checagem de chão só conhece as Catacumbas; aqui, só as paredes a seguram. Testar.

**Cortes, nesta ordem:** Selo no chão; segunda Estátua; Página em branco; Luz 1; Nicho selado. Não cortar o Registro, o Arquivista nem a Tinta viva, que abre o atalho.

**Perguntas**
1. **Gustavo:** o atalho pode sair pela mesma porta do templo? *Recomendo sim; evita arte nova no Porto.*
2. **Gustavo:** o Cálamo pode ser da classe Leve? *Recomendo sim; o GDD só tem três classes.*
3. **Kauã:** quem faz os clipes do Escriba, da Estátua e do Arquivista? *Recomendo você, com o Escriba primeiro.*
4. **Kauã:** o Escriba pode atirar três vezes seguidas, sendo de altura humana? *Recomendo sim, com 12 de dano e 0,70 s entre sinais.*
5. **Gustavo:** a página do Nicho pode ser de Iri? *Recomendo sim, com o texto acima, que não a acusa.*
