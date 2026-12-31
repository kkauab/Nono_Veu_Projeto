# Catacumbas do Eco (A02) — desenho e entregas

Segundo mapa da jornada, sob o véu de Mercúrio. Começa em 25/12/2026 (Gustavo), sobre a cena do limiar de Kauã (`gatekeeper_shadow.gd`: “Eu não disse isso.” / “Ainda não.”). Inspirado nas catacumbas de Kom el-Shoqafa, em Alexandria: um poço por onde desciam os corpos, rotunda de seis pilares, sala de banquete fúnebre, nichos fechados com lajes e um nível alagado.

## A ideia do lugar

Aqui o eco não vem depois. Ele **vem antes**: as vozes repetem o que ainda pode acontecer. Todo texto e toda mecânica do mapa seguem essa frase.

## As nove salas

```
 a02 (limiar, Kauã)
   │ escada
 Galeria dos Nichos ── Rotunda do Poço ── Sala do Banquete ── Câmara da Sombra
   ┊ (Ren)              torre 1 ▲                                   │
 Nicho Velado                   ┊ atalho (abre por baixo)           │
                        Capela do Lamento ── Nível Alagado ── Salão das Duas Vozes
                        torre 2
                           │
                     Tumba das Irmãs ── Porta das Inscrições (fechada; leva ao A03)
```

| Sala | Papel | Inimigos | Nous |
|---|---|---|---|
| Rotunda do Poço | chegada, torre 1, centro do mapa | — | — |
| Sala do Banquete | primeira luta, espaço aberto com três leitos | 3 | `nous_cata_banquete` |
| Câmara da Sombra | Senu ganha o Sheut (entrega 2) | — | — |
| Salão das Duas Vozes | enigma principal (entrega 2) | 2 | `nous_cata_vozes` |
| Nível Alagado | água rasa, fossas fundas, caminho em curva | 3 | `nous_cata_alagado` |
| Capela do Lamento | torre 2, alavanca do atalho | — | — |
| Tumba das Irmãs | chefe (entrega 3) | — | o do chefe (entrega 3) |
| Galeria dos Nichos | labirinto opcional, corredores estreitos | 3 | `nous_cata_nichos` |
| Nicho Velado | segredo do mapa, abre com o Ren (G) | — | `nous_cata_velado` |

Cinco Nous no caminho e nos desvios, mais um secreto atrás de uma habilidade de alma, como manda o plano dos oito mapas. O Ren é opcional, então só o segredo depende dele.

**Volta à torre:** depois de abrir o atalho da Capela, Rotunda e Capela ficam a poucos passos. Da torre 2 ao chefe são menos de dez segundos, sem inimigo no meio.

## A mecânica: a promessa da sombra (Sheut, entrega 2)

Uma tecla solta a sombra de Senu. **A sombra faz primeiro; o corpo cumpre depois.**

1. O corpo fica parado. O jogador conduz a sombra por até 5 s. Ela atravessa grades (não paredes) e pode mexer em alavancas, placas e sinos.
2. O que ela fez **já vale**: a porta abre na hora.
3. Um fio dourado marca o que foi prometido. Senu tem cerca de 12 s para fazer a mesma coisa com o corpo. Na primeira promessa da jornada, a tela diz a regra: “A sombra prometeu. O corpo cumpre.”
4. Cumpriu: o efeito fica para sempre. Não cumpriu: aquele futuro não aconteceu, Senu volta para onde o corpo estava e só então o efeito se desfaz. **Falhar não tira vida** (29/12): o custo é o tempo e a recarga.

Voltar ao ponto de partida é a regra que impede ficar preso atrás de uma porta que se fechou. Tecla V; regras finas em `scripts/progression/soul_sheut.gd`.

**Em combate** (na luta das Irmãs e, depois de vencê-las, perto de qualquer inimigo acordado): V lança a sombra em linha reta, para a marca da mira (sem mouse, ou com `--mira-antiga`, para onde Senu olha), como J e K. Ela não fere; prende a sombra do alvo por 3 s, e o próximo golpe do corpo nele rende +50% e gasta a marca. Recarga de 6 s, acertando ou não.

## Os três enigmas (entrega 2, 29/12/2026)

Peças em `scripts/world/catacombs_puzzles.gd`; coordenadas e textos em `PUZZLE`/`PUZZLE_TEXTS` de `catacombs_layout.gd`.

1. **Câmara da Sombra (aprende).** E no pedestal: o texto, depois 2,5 s de rito (a lâmpada acende, a sombra vai até a pintura e volta) e a alma entra (`cata_sheut`). Uma grade baixa cruza o corredor sul em y = 12,5 (um tile mais fundo que no desenho, para o corpo ficar no corredor e não atrás do pilar; pilares e barras ficam translúcidos com alguém atrás). A alavanca `cata_grade_sombra` fica do outro lado: a sombra passa as barras e puxa; o corpo entra e puxa de novo. Pelo sul a alavanca abre à mão.
2. **Nível Alagado (curto).** A ilha (17,19) no meio da primeira fossa tem uma placa com o sinal da água. Do raso, a sombra anda sobre a água funda e pisa a placa: a pedra afundada ao sul da ilha sobe (só desliga dois trechos de beira; o chão não é refeito). O corpo atravessa e pisa a placa (`cata_ponte_afogado`); a laje afunda e mostra a oferenda (`cata_oferenda_afogado`: 40 óbolos, 30 XP, lore).
3. **Salão das Duas Vozes (assinatura).** Placa F (o que foi) e placa S (o que seria, num nicho com grade atrás da segunda cabeça) são lajes irmãs do tamanho de um tile, com a mesma boca; cada uma tem um sulco nos eixos do piso até a sua metade do desenho. F fica na linha reta entre a porta norte e a oeste: quem entra pelo centro ou pela direita da porta e só aperta para a esquerda pisa nela, ouve o clique e vê a metade oeste acender. Pela faixa esquerda da porta (x = 38) passa-se ao lado, sem pisar. Cada placa acende a sua metade enquanto tem peso. Só a sombra em S não basta: F e a metade oeste piscam em ouro, a luz corre do desenho até F e a cabeça A sussurra; só na terceira tentativa vem a frase "Uma boca lembra o que foi; a outra espera o que seria. Nenhuma fala sozinha." (vaga de propósito: não diz quem fica e quem vai) A virada: soltar a sombra **de cima de F**; o corpo é o peso. As duas metades acendem, o nicho abre, um traço aponta o caminho; o corpo vai até S (`cata_duas_vozes`, 30 XP) e o lacre da Tumba se rompe.

**Lacre da Tumba:** na passagem da Capela, três cordas de linho, do joelho ao ombro, entre dois marcos de pedra; no centro, um disco de barro com duas bocas costuradas. Fecha a Tumba até as Duas Vozes; saves de antes do lacre que já tinham o atalho (ou paravam na Torre do Lamento) recebem `cata_tumba_livre` ao carregar (`cata_e2` marca a migração).

**Ordem na prática:** Câmara → Vozes (ainda sem saber) → Alagado → Capela → lacre → volta às Vozes, a duas salas.

**Ninguém fica preso:** a Câmara abre à mão pelo sul; o nicho e a ilha são becos sem item antes de cumprir; a sombra da morte que ficou na ilha, no nicho ou atrás do lacre espera do lado de fora ao carregar. `tests/catacombs_puzzles_test.gd` percorre o chão real (colisão de verdade, meio em meio tile) para as 64 combinações dos IDs, partindo das duas torres e da chegada.

**Por que esta e não a sombra que repete:** clones que repetem gravações já existem em muitos jogos (Braid, The Talos Principle, Causal Loop). O efeito antes da causa é raro; o mais próximo que achamos é um jogo pequeno de enigmas, Paradox Agency, sem combate nem exploração.

**Plano B, combinado com Gustavo:** se a promessa não ficar boa na mão, vira a sombra que repete. As duas usam a mesma gravação de posição e ação, então a troca não joga trabalho fora.

O Sheut vem no caminho principal (Câmara da Sombra). Nenhum enigma obrigatório pede compra ou alma opcional.

## O chefe: as Irmãs do Eco (entrega 3)

Duas carpideiras, pagas para chorar por quem não tinha família; por isso sabiam o nome de todos. Uma diz o que foi, a outra o que poderia ter sido. **Lutam juntas e dividem uma barra de vida.** Só a verdadeira sente os golpes.

- **Primeira metade:** a verdadeira ataca; o eco repete o golpe logo depois, de outro lado. Lição: esquivar duas vezes.
- **Na metade da vida, trocam de papel:** o eco passa a vir *antes*. O golpe falso anuncia onde o verdadeiro vai cair. Lição: ler o aviso.
- **O eco sai de cena.** Na segunda metade ele dá o aviso, escorre e só volta depois do golpe; o contorno no chão continua marcando o lugar.
- **A cor do sinal diz a defesa:** dourado se apara (`linho`, `cortejo`, `coro`); violeta com traço duplo só se desvia (`po`, `pranto`, `nome`). Na primeira metade os dois sinais têm a mesma cor: o da verdadeira, que fere antes, tem borda grossa e fundo cheio; o do eco, traço fino e fundo ralo. Um brilho curto na mesma cor acende acima da cabeça de quem começa o preparo.
- **`cortejo`:** a linha acaba depois de Senu (72 a 110 além dele, encurtada até caber no chão). Pega quem fica parado ou recua reto. A mira prevê o passo de Senu: quem anda ou corre em volta sem esquivar leva de 25 a 60%; a esquiva para o lado da linha escapa. Na segunda metade, recuar correndo desde o aviso ainda escapa. O golpe conta como vindo do começo da linha: quem a encara e apara a tempo apara, mesmo que ela já tenha passado.
- **Meio eco:** enquanto prepara o golpe, a verdadeira perde um pouco do corpo (86%, contra 45% do eco), com contorno da cor dela, sombra no chão e som próprio, e recebe metade do dano. Do contato em diante, e desequilibrada, recebe tudo. Presa pela sombra (V), fica sólida por 1,4 s também no preparo. Depois de 6 s de luta, "V · Prender a sombra" aparece junto dela (`scripts/ui/sheut_hint.gd`) sempre que a tecla responde, até a primeira vez que a sombra a prende.
- **Vida 2700, 1350 por metade.** Medida com o que Senu junta até ali matando cada inimigo uma vez (787 XP, 402 óbolos): nível 8, 135 de vida, Khopesh no estágio II com têmpera +2 e 3 bálsamos de 55 (com a mirra). Cinco lutas por lutador automático:
  - "pessoa" (reage em 0,25 s, perde um aviso em cinco, não bate no preparo, usa metade das janelas): vence 3, em 164 a 166 s, com 2 ou 3 bálsamos;
  - quem espera a hora de punir: vence 5, em 95 a 100 s; com a sombra, 74 a 90 s (18% menos);
  - colado com esquiva: vence 5, em 70 a 77 s;
  - colado sem esquiva e dando voltas sem bater: perdem sempre, mesmo com os 3 bálsamos.
- **Dano:** na primeira metade, três golpes seguidos, cada um com o do eco, somam no máximo 129; quem está inteiro no nível 8 sobrevive.
- **A segunda metade abre devagar:** 1,2 s de pausa e um `linho` com aviso de 1,2 s que não mata. Morrer mostra uma linha sobre a lição da metade.
- **Nenhum canto cala as Irmãs:** em qualquer ponto da sala há golpe que acerta em até 8 s. Nenhum golpe passa de 35% da luta, salvo contra quem fica o tempo todo fora da área delas.
- **Paga e lacre:** Nous e óbolos vêm depois da última fala, ou na hora se Senu sai; o XP, e o nível, 4 s depois, quando o aviso deles acaba (na hora se Senu cai ou medita). A luta só abre as portas que ela fechou; o lacre é das Duas Vozes ou da vitória.
- **Arte:** `assets/sprites/irmas_eco_v2/`. `sister_echo.gd` estica cada clipe para o quadro do contato cair no contato da tabela.
- **Missão:** fecha pela vitória (`irmas_do_eco` em `defeated`), nunca só pelo Nous.
- **Testes:** `sisters_test` e `sisters_fixes_test`, um caso por defeito corrigido (três e quatro processos; `--parte=` roda um trecho), `sisters_path_test` (a luta real num processo; entrada e queda em outro; Capela, torre e volta do save num terceiro) e `sisters_world_test`. A semente é fixa.
- Janela de punição depois de cada par de golpes. A sombra de Senu pode prometer um golpe na verdadeira durante o eco.

A participação de Iri continua ambígua: nada aqui confirma quem escreveu o nome de Senu.

**Antes.** Com o lacre rompido, o choro passa da grade para dentro da Tumba e segue à frente de Senu. Em y 33,5 ele para no meio. Em y 34,5, só na primeira visita, duas trilhas de pegadas vêm dos sarcófagos e param onde os corpos vão subir. Na luta as chamas baixam, o Selo do chão acende aos poucos e o nome da sala sai da tela.

**Depois.** O choro volta uma vez, baixo, quando elas se calam, e nunca mais. Na Tumba: os nomes nas tampas, as cordas no chão, duas linhas paradas na Porta das Inscrições, a música da área e as pegadas de Senu, que agora vêm atrás dele e ficam até ele subir a escada. Na Capela: as duas raspadas repintadas, de mãos dadas. Três textos e a missão mudam junto.

## Entregas

1. **Mapa jogável, sem chefe** — nove salas, duas torres, atalho, inimigos, Nous, som e as peças de cripta que Kauã já fez. *(aplicada em 25/12/2026)*
2. **Sheut e enigmas** — Câmara da Sombra, Salão das Duas Vozes, um uso no Nível Alagado. *(montada em 29/12/2026; falta jogar com pessoas)*
3. **As Irmãs do Eco** — chefe, 2 Nous e a marca do Sheut fora da Tumba. *(montada em 29/12/2026; falta jogar com pessoas)*
4. **Arte própria, som e página do mapa no caderno.**

## Como está montado

- `scripts/world/catacombs_layout.gd`: só dados. Salas, passagens, labirinto, água, inimigos e textos de lugar, em coordenadas locais somadas a `ORIGIN` (660, 0), longe do Porto e dos interiores.
- `scripts/world/catacombs_ground.gd`: desenha piso, paredes com nichos, água e poço, e monta a colisão. Parede do fundo baixa sozinha, em degraus, onde esconderia um chão.
- `scripts/world/catacombs.gd`: monta tudo, viagens pela escada, alavanca, parede velada, textos e renovação dos inimigos.
- `scripts/actors/crypt_enemy.gd`: os inimigos de sempre, com navegação própria deste chão; só acordam se enxergarem Senu. Todo golpe deles se apara, e por isso o leque, o traço sobre a cabeça e o contorno do eco são dourados em todos.
- `scripts/world/catacombs_life.gd`: a vida, toda num módulo (catacombs.gd só chama `build`). O eco vem antes: pegadas e anéis à frente de Senu, o passo do poço antes do dele, o anel antes da gota. Só roda com Senu aqui dentro e para na pausa; nada tem colisão nem vai ao save. Tumba e Câmara da Sombra calam a música (`place_music.gd`). Teste `catacombs_life_test`.
- **As Irmãs, do lado do mundo:** `scripts/world/sisters_link.gd` responde se há luta, quem é a verdadeira e se foram vencidas. `catacombs_life.gd` percebe sozinho a luta começar e acabar (choro, trilhas, chamas, Selo) e se refaz em qualquer saída; o encontro também pode pedir, por `CatacombsLife.of(game)`: `start_trails`, `end_trails`, `clear_trails`, `trail_ends`, `hush_lament`, `last_lament`, `dim_flames`, `glow_seal`. Teste `sisters_world_test`.
- **Apoio no chão:** a peça desce até o ponto mais baixo dela tocar o canto da frente da base, e a lâmina da água cobre os últimos pixels de quem está no Nível Alagado.
- Quando Senu sobe a escada, quem o perseguia volta ao posto com a vida que tinha.
- Dentro das Catacumbas `current_room` continua `a02`; a sala exata vem de `CatacombsLayout.room_at`. Assim o caderno e os avisos do mapa seguem funcionando até a entrega 4.
- **Save:** VERSION 1. Dois checkpoints novos (`well_rest`, `lament_rest`). Atalho e parede velada são IDs em `collected`, como na Galeria dos Nomes.
- `scripts/world/catacombs_puzzles.gd`: os três enigmas, o lacre, a migração e a sombra da morte atrás das peças.
- Testes: `tests/catacombs_test.gd`, `tests/catacombs_puzzles_test.gd` e `tests/sheut_test.gd`, todos com `-- --qa`.

Para jogar direto: `TESTAR_CATACUMBAS.cmd` abre no limiar, com o Porteiro vencido, o Ren e as três armas, em progresso separado.
Só o chefe: `TESTAR_IRMAS.cmd` (`tests/sisters_playtest.gd`) abre na torre da Capela do Lamento, com os três enigmas resolvidos, nível 8, Khopesh II +2 e 3 bálsamos; as Irmãs nunca vistas, save próprio recriado a cada abertura.
