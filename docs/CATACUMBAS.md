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
3. Um fio dourado marca o que foi prometido. Senu tem cerca de 12 s para fazer a mesma coisa com o corpo.
4. Cumpriu: o efeito fica para sempre. Não cumpriu: aquele futuro não aconteceu, o efeito se desfaz, Senu volta para onde o corpo estava e perde um pouco de vida.

Voltar ao ponto de partida é a regra que impede ficar preso atrás de uma porta que se fechou.

**Enigma-assinatura:** a alavanca que fica atrás da própria porta. A sombra passa pela grade e puxa; a porta abre; Senu entra e puxa a mesma alavanca, e só então ela conta.

**Em combate:** o golpe da sombra acerta antes, e o golpe do corpo no mesmo alvo confirma o dano. Sem confirmar, a vida do inimigo volta.

**Por que esta e não a sombra que repete:** clones que repetem gravações já existem em muitos jogos (Braid, The Talos Principle, Causal Loop). O efeito antes da causa é raro; o mais próximo que achamos é um jogo pequeno de enigmas, Paradox Agency, sem combate nem exploração.

**Plano B, combinado com Gustavo:** se a promessa não ficar boa na mão, vira a sombra que repete. As duas usam a mesma gravação de posição e ação, então a troca não joga trabalho fora.

O Sheut vem no caminho principal (Câmara da Sombra). Nenhum enigma obrigatório pede compra ou alma opcional.

## O chefe: as Irmãs do Eco (entrega 3)

Duas carpideiras, pagas para chorar por quem não tinha família; por isso sabiam o nome de todos. Uma diz o que foi, a outra o que poderia ter sido. **Lutam juntas e dividem uma barra de vida.** Só a verdadeira sente os golpes.

- **Primeira metade:** a verdadeira ataca; o eco repete o golpe logo depois, de outro lado. Lição: esquivar duas vezes.
- **Na metade da vida, trocam de papel:** o eco passa a vir *antes*. O golpe falso anuncia onde o verdadeiro vai cair. Lição: ler o aviso.
- Janela de punição depois de cada par de golpes. A sombra de Senu pode prometer um golpe na verdadeira durante o eco.

A participação de Iri continua ambígua: nada aqui confirma quem escreveu o nome de Senu.

## Entregas

1. **Mapa jogável, sem chefe** — nove salas, duas torres, atalho, inimigos, Nous, som e as peças de cripta que Kauã já fez. *(aplicada em 25/12/2026)*
2. **Sheut e enigmas** — Câmara da Sombra, Salão das Duas Vozes, um uso no Nível Alagado.
3. **As Irmãs do Eco** — chefe, Nous da Tumba, glifo ou relíquia de recompensa.
4. **Arte própria, som e página do mapa no caderno.** *(chão e paredes pintados em 31/12/2026; faltam som próprio e página do mapa)*

## Como está montado

- `scripts/world/catacombs_layout.gd`: só dados. Salas, passagens, labirinto, água, inimigos e textos de lugar, em coordenadas locais somadas a `ORIGIN` (660, 0), longe do Porto e dos interiores.
- `scripts/world/catacombs_ground.gd`: desenha piso, paredes com nichos, água e poço, e monta a colisão. Parede do fundo baixa sozinha, em degraus, onde esconderia um chão.
- `scripts/world/catacumbas_pintadas.gd`: chão e paredes pintados, em blocos de 1024 px de `assets/world/catacumbas_v1`, feitos por `tools/catacumbas_pintadas/pintar.py` a partir do layout. O Nicho Velado tem blocos próprios, que só entram com a laje aberta. `--catacumbas-antigas` volta ao desenho em código. Teste: `tests/catacumbas_pintadas_test.gd`.
- `scripts/world/catacombs.gd`: monta tudo, viagens pela escada, alavanca, parede velada, textos e renovação dos inimigos.
- `scripts/actors/crypt_enemy.gd`: os inimigos de sempre, com navegação própria deste chão; só acordam se enxergarem Senu.
- **Apoio no chão:** a peça desce até o ponto mais baixo dela tocar o canto da frente da base, e a lâmina da água cobre os últimos pixels de quem está no Nível Alagado.
- Quando Senu sobe a escada, quem o perseguia volta ao posto com a vida que tinha.
- Dentro das Catacumbas `current_room` continua `a02`; a sala exata vem de `CatacombsLayout.room_at`. Assim o caderno e os avisos do mapa seguem funcionando até a entrega 4.
- **Save:** VERSION 1. Dois checkpoints novos (`well_rest`, `lament_rest`). Atalho e parede velada são IDs em `collected`, como na Galeria dos Nomes.
- Teste: `tests/catacombs_test.gd -- --qa`.

Para jogar direto: `TESTAR_CATACUMBAS.cmd` abre no limiar, com o Porteiro vencido, o Ren e as três armas, em progresso separado.
