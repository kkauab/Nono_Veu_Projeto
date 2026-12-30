# Estado detalhado — Moradores, NPCs e inimigos 3D+2D

Texto movido sem alteração do `docs/STATUS.md` em 30/12/2026. O resumo atual fica em [STATUS.md](../STATUS.md). Ao mudar algo desta área, atualize o trecho aqui, sem criar diário.

- Moradores v3: 12 aparências do Kauã e quatro em `townsfolk_v3_extra.png`; nomeados/Ankhet preservados; aves, cães e gatos com fuga e colisão.
- Carregador com roupa própria, turbante claro, pano branco no ombro e saiote ocre (volta em `qa/personagens_3d2d/moradores/roupa_carregador_antes_2026-12-22/`; retrato do diálogo igual, `tools/retratos/carregador_v2.py`, volta em `qa/retrato_carregador_antes_2026-12-22/`).
- Caminhada NPC v4 local: 192 cels, oito fases por aparência/modo, ciclo por 24 px; fontes e edições manuais preservadas. Atlas/manifesto existem aqui; os quatro novos moradores usam a folha extra. QA atual: caminhada64, atlas1453, rotinas367, v32468 e extra302, todos aprovados com a expansão.
- Inimigos do porto (guarda/corredor/lanceiro/guardião) aprovados e animados em 6 clipes × 8 direções, duelo em TESTAR_INIMIGOS_PORTO_3D2D.cmd (3636 verificações); 23 moradores/NPCs animados (repouso/andar/conversa × 8) na praça TESTAR_MORADORES_3D2D.cmd (13091 verificações).
- Na campanha, inimigos do porto, moradores e Senu usam o 3D+2D com chave para voltar ao antigo (`--arte-antiga`, `--senu-antigo`, `--porteiro-antigo`; docs/INTEGRACAO_3D2D.md).
- Poses extras dos moradores (carga, curvar/rezar, pescar, alaúde) e os 6 lojistas dos interiores em 3D+2D, aprovados e ligados (volta com `--moradores-antigos`; docs/INTEGRACAO_3D2D.md, GIF em qa/moradores_poses/).
- Vida (21/12): sentar no descanso (marinheiro, velho), acenar ao começar a conversa, bancada (padeira, peixeira) e Nakht martelando, presets CC0 em `<nome>_vida`, sem mudar rotas nem tempos (voltar: `qa/personagens_3d2d/moradores/antes_vida_2026-12-21/VOLTAR.txt`).
- Carga com as duas mãos (22/12): amostra de andar, pegar e colocar para marinheiro e carregador, fora do jogo, em `qa/personagens_3d2d/moradores/carga_v1/` (`tools/blender/personagens_3d2d/carga_v1.py`).
