# Mira

Aprovada por Kauã em 28/12/2026. Voltar à mira antiga: abrir o jogo com `-- --mira-antiga`.

## Regras
- O mouse move uma marca no chão. Ataque leve, forte, poder, selo e aparo saem para onde ela está quando o golpe acontece, inclusive o clique guardado durante outro golpe (a mira antiga perdia o mouse nesse caso e batia para o lado do passo).
- Correndo, o corpo vai para onde corre; ao atacar, vira para a marca.
- Ajuda: corrige até 20° para o inimigo debaixo da marca ou logo ao lado dela, até 75 px. Dano, alcance e tempos não mudam.
- Só teclado: com o mouse parado há 3 s, J e K seguem o passo e a marca some até o mouse mexer.
- Ponteiro: escondido e preso à janela durante o jogo; pena de junco nos menus; escondido nas cenas e na viagem entre torres. Pausa e Alt+Tab soltam o mouse.

## Ajustes (seção `[aim]` das preferências)
- `body`: `mira` (padrão) ou `passo`.
- `mark`: `selo` (padrão), `graos` ou `pes`.
- `assist`: ligada (padrão) ou desligada.

## Onde está
- `scripts/actors/player_aim.gd`: posição da marca, inimigo debaixo dela e ajuda. `player.gd` pergunta a direção.
- `scripts/world/aim_mark.gd`: desenho da marca. `scripts/ui/game_cursor.gd`: ponteiro.
- `scripts/core/aim_prefs.gd`: escolhas. `scripts/ui/pause_notebook.gd`: página de Ajustes.
- Passos de lado e de costas: [SENU_3D2D_V1.md](SENU_3D2D_V1.md). Teste: `tests/aim_test.gd`.
