# Inscrições e tipos de dano (fase 4)

Gustavo, 15/12/2026. Fase 4 do plano de expansão (`DECISIONS.md`), feita depois das famílias de armas (fase 3). Os quatro tipos de dano vêm do plano do Kauã: fogo de Sekhmet, sombra de Apep, água de Hapi e mente de Thoth.

## Regras

- **Inscrição = um glifo gravado na arma.** Ele dá à arma um tipo de dano. Cada arma tem uma inscrição, que pode ser trocada. Sem glifo, o dano é comum e igual contra todos.
- **Onde se grava:** no menu **Inscrição** da torre (Árvore, Forja, Banho de Maria, Inscrição, Levantar). Primeiro se escolhe a arma, depois o glifo. Gravar ou trocar custa 80 óbolos. Fora da torre nada muda, e só a torre grava no disco.
- **Onde se aprende:**

| Glifo | Onde | Como |
|---|---|---|
| Fogo de Sekhmet | Forja de Nakht, página **Glifos de inscrição ▸** | 90 óbolos ("o forno que nunca apaga") |
| Água de Hapi | Forja de Nakht, mesma página | 90 óbolos |
| Mente de Thoth | Estela de Thoth, no Arquivo dos Nomes Velados (tile 9, −33) | ler a estela (flag `glyph_thoth`) |
| Sombra de Apep | Vitória sobre o Porteiro Sem Nome | aprendido junto com a flag `boss` |

- **Fraqueza e resistência:** acertar a fraqueza dá ×1,5 de dano; acertar a resistência dá ×0,65. Cada glifo é a fraqueza de um tipo comum e a resistência de outro. Na primeira vez em cada combinação, Senu avisa "Fraqueza · fogo" ou "Resiste · fogo".

| Inimigo | Fraco a | Resiste a |
|---|---|---|
| Guardiões (`keeper`) | fogo de Sekhmet | mente de Thoth |
| Errantes (`runner`) | água de Hapi | fogo de Sekhmet |
| Lanceiros (`lancer`) | mente de Thoth | sombra de Apep |
| Guardas (`guard`) | sombra de Apep | água de Hapi |
| Porteiro Sem Nome | mente de Thoth | fogo de Sekhmet |

- **Efeitos de cada glifo:**
  - **Fogo:** queima por 3 tiques de meio segundo, cada um com 12% do golpe (mínimo 1). Um acerto novo renova a queimadura, sem somar.
  - **Água:** o alvo anda a 60% da velocidade por 1,5 s.
  - **Mente:** o terceiro acerto no mesmo alvo o desequilibra. O Porteiro mantém a resistência própria a desequilíbrio.
  - **Sombra:** cada acerto devolve a Senu 6% do dano causado (mínimo 1), sem passar da vida máxima.
- **Cores:** os acertos ganham a cor do glifo, que tem prioridade sobre a cor do estágio da fase 3. O HUD mostra o selo do glifo no canto do ícone da arma.

## Save

- `inscriptions` guarda `{weapon_id: "sekhmet" | "hapi" | "thoth" | "apep"}`. É opcional (VERSION 1), e um save antigo carrega com ele vazio.
- `flags.glyph_thoth` entrou em `OPTIONAL_FLAGS`.
- Os glifos do Nakht são compras comuns, guardadas em `purchases`.
- Um glifo desconhecido, uma arma desconhecida ou um valor que não seja texto fazem o save ser recusado.

## Arquivos

- `scripts/progression/weapon_inscriptions.gd`: glifos, afinidades, aprender e gravar, dano por tipo de inimigo, efeitos e validação do save.
- `scripts/actors/glyph_status.gd`: queimadura e lentidão no inimigo. É um filho temporário que desenha as chamas ou o anel de água e devolve a velocidade original quando acaba.
- `scripts/actors/player.gd`: `weapon_glyph`. Em `_damage_enemy`, o glifo da arma escala o dano, conta os acertos de mente e aplica o efeito.
- `scripts/actors/combat_fx.gd`: `glyph_accent`.
- `scripts/ui/tower_panel.gd`: menu Inscrição, com a lista de armas e depois a de glifos. Os glifos ainda não aprendidos aparecem apagados, com a dica de onde aprender.
- `scripts/world/port_demo.gd`:
  - `tower_inscribe`;
  - a estela (tipo `glyph`);
  - o aviso do glifo comprado;
  - o aviso da sombra de Apep depois da vitória.
- `scripts/world/interactable.gd`: desenho da estela de Thoth.
- `scripts/world/port_layout.gd`: o marcador `glifo_thoth`.
- `scripts/economy/shop_catalog.gd`: itens `glifo_sekhmet` e `glifo_hapi`, a loja `nakht_glifos` e as páginas (`PAGES`, `PAGE_OWNER`).
- `scripts/ui/shop_panel.gd`: botão de página. A tela da loja comporta 3 itens, e a lista de têmperas do Nakht não mudou.
- `scripts/progression/senu_sheet.gd`: linha Inscrição, com quem é fraco e quem resiste. Os campos futuros "Inscrição" e "Tipo de dano" saíram.
- `scripts/economy/inventory_catalog.gd` e `scripts/ui/inventory_book_page.gd`: os glifos aprendidos aparecem no inventário, com a arma em que estão gravados, e a inscrição aparece na arma.
- `scripts/ui/game_hud_v6.gd`: selo do glifo na arma.
- `scripts/save/save_store.gd`: campo e flag novos.
- **Ícones:**
  - `tools/icones_v1/gerar_glifos.py` gera `torre/torre_inscricao.png` e `glifos/glifo_<id>.png` em 16 px, mais `_32` para o inventário.
  - Foram desenhados à mão no estilo dos ícones da torre.
  - O gerador não usa PIL.

## Teste

- **`tests/weapon_inscriptions_test.gd`**, com `-- --qa`, cobre:
  - as regras e afinidades;
  - os ícones;
  - a loja em páginas e o inventário;
  - os campos do save, incluindo os casos recusados e o save antigo;
  - no mundo: dano contra os quatro tipos, a queimadura, a lentidão, o desequilíbrio, a vida devolvida, a estela, a página do Nakht, o menu Inscrição da torre, a ficha, o HUD e a gravação ao levantar.
- **`tests/tower_phase2_test.gd`:** a lista do menu da torre passou a incluir `inscricao`. As outras posições não mudaram, porque a nova opção entra depois do Banho.
