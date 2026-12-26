# Integração da arte 3D+2D na campanha

Etapa 1 (13/12/2026): **inimigos comuns do porto** e **moradores/NPCs** passam a usar os atlas 3D+2D no jogo.
Só o desenho muda: IDs, saves, colisões, IA, tempos, dano e rotinas são os mesmos com a chave ligada ou desligada.
Etapa 2 (13/12/2026): **Senu** e **Porteiro Sem Nome** também (seções no fim).

## Chave (ligada por padrão)
- `scripts/core/arte_3d2d.gd`: `Arte3D2D.on("inimigos")` / `on("moradores")` / `on("senu")` / `on("porteiro")`.
- Desligar no `project.godot`: seção `[nono_veu]`, `arte_3d2d/inimigos=false` e/ou `arte_3d2d/moradores=false`.
- Desligar numa execução: depois de `--`, `--arte-antiga` (tudo), `--inimigos-antigos`, `--moradores-antigos`, `--senu-antigo` ou `--porteiro-antigo`.
- Desligada (ou se um atlas faltar), cada desenho volta ao caminho antigo sem outra mudança.

## Inimigos (`scripts/actors/enemy_3d2d_view.gd`)
- Lê `assets/sprites/porto_3d2d_v1/<guard|runner|lancer|keeper>` com `scripts/art/personagens_3d2d/manifest_sheet.gd`.
- Estados de `enemy.gd`: espera/perseguição → idle/walk (passo pela distância andada, 40 px por ciclo); preparação → `attack` até o evento `contato`; golpe → `contato`..`recuperacao`; recuperação → resto do clipe; atordoamento → `stagger`; morte → `death` (com o mesmo esmaecer de 0,45 s); dano → `hurt`.
- Direção: `_visual_facing` (espaço métrico) em 8 direções. O chefe que usava o sprite do guardião segue usando o guardião, na escala 1,35. O tom por tipo continuava só no corpo de reserva; o clarão de dano segue igual.
- `enemy.gd` ganhou progresso para atordoamento/morte e, com a chave ligada, redesenha o repouso parado só quando o quadro muda (~5 vezes/s), mantendo a economia de CPU das sentinelas.
- O pivô do render fica no centro dos pés; o desenho sobe 2 px (`SOLE_LIFT`) para a sola cair na sombra. Até 26/12/2026 subia pela mediana da sola no repouso (6 a 8 px) e os inimigos pareciam flutuar parados de frente e correndo de lado.

## Moradores (`scripts/world/townsfolk_3d2d_art.gd`)
- `townsfolk.gd`: os 16 `look` do `port_life_catalog.LOOKS` usam `assets/sprites/moradores_3d2d_v1/<nome>`: repouso (respirar/piscar), passo (8 direções pelo último deslocamento; 34 px por ciclo) e conversa (pose 5: falar, comprar, vendedor gesticulando).
- Ficam com a arte antiga (fallback automático): carregar carga (`npc_walk_v4` carry e poses 6–10/14/15), curvar-se (11: rezar, pegar/soltar carga), pescar (vara presa à mão da pose antiga), tocar alaúde, e `look` além de 15 (`townsfolk_v1`).
- `npc_art.gd`: Ankhet na ilha usa o repouso 3D+2D de frente.
- Interiores (`interior_art.gd`, `interiors_v4`: Hori, Sabu, Merit, Nakht, Adiam, Tarek) **continuam com a arte antiga**: a cena dos interiores usa células 128×144 em outra escala e poses sentadas/de balcão que não existem em 3D+2D. Os atlas desses seis já existem para quando a escala for decidida.
- Retratos de diálogo não mudam.

## Verificação (Godot 4.7.2, `-- --qa`)
- Passaram: movimento dos inimigos 28/28, equilíbrio 56/56, desempenho 7/7, renascimento 59/59, combate 26/26, vida do porto 367/367, passo dos NPCs 64/64 e 1453/1453, missões 72/72, fala 57/57, ilha 59/59, profundidade 293/293, mundo 134/134, cenário 711/711, progressão 125/125, migração 34/34, inimigos 3D+2D 3636/3636, moradores 3D+2D 13091/13091.
- `route_test.gd`: 108/109; a falha "Subida pela Galeria do Eco" ocorre igual com `--arte-antiga` (não vem desta troca).
- Desempenho (`tests/arte_3d2d_desempenho_probe.gd`, 45 inimigos perseguindo na tela, sem vsync): 3D+2D 2,14 ms/quadro médio (p95 9,6) × antigo 2,12 (p95 9,5).
- Captura em jogo: `tests/arte_3d2d_porto_preview.gd` (com/sem `--arte-antiga`) → `qa/integracao_3d2d/`; `gif_integracao.py` monta `porto_antes_x_depois.gif` (antigo à esquerda).

## Ritmo ágil dos inimigos comuns (13/12/2026)
Fonte única: `scripts/actors/enemy_tempo.gd` (lido por `enemy.gd`, pelo duelo de laboratório e, como cópia, por `tools/blender/personagens_3d2d/clips_porto.py`; mudou lá, re-renderize os atlas com `render_porto.py -- --atlas guard,runner,lancer,keeper`).

| Tipo | Preparação antes → agora | Golpe | Recuperação | Velocidade | Extra |
|---|---|---|---|---|---|
| Guarda | .76 → .38 s | .22 → .16 | .78 → .40 | 52 → 74 | combo de 2 golpes (2ª preparação .22) |
| Corredor | .60 → .28 | .22 → .14 | .78 → .32 | 70 → 98 | investida 150 px/s nos últimos .12 s |
| Lanceiro | .98 → .48 | .22 → .18 | .78 → .42 | 46 → 64 | recua 46 px/s se Senu cola |
| Guardião | 1.08 → .55 | .22 → .22 | .78 → .48 | 38 → 52 | — |

Atordoamento .92 → .70 s (recuperação depois .40 → .30). Na preparação o inimigo ainda gira para Senu na fração `track`. O chefe não mudou.
Comparar: `-- --ritmo-antigo` (tests/ritmo_combate_preview.gd grava qa/ritmo_combate/antes e depois; 6 s com os 4 tipos: 21 golpes antes, 46 agora).

## Poses extras dos moradores e lojistas dos interiores (13/12/2026, aprovado por Kauã)
- Atlas `assets/sprites/moradores_3d2d_v1/<nome>_extra.png/.json` (`render_porto.py -- --atlas <nomes> --extras`): `carry_idle`, `carry_walk`, `bend` (pegar/soltar carga e rezar), `fish` (remador) e `play` (velho, alaúde). 11 moradores: carregador, estivador, aguadeira, alquimista, marinheiro, caravaneiro, remador, peregrina, escriba, sacerdote, velho.
- `townsfolk.gd::_draw_3d2d` escolhe o clipe pela ação; sem o clipe, volta à arte antiga. Pescar e tocar usam a direção 1 espelhada (vara/alaúde sempre à vista); a linha de pesca sai de `ROD_TIP_3D2D`.
- Interiores: Hori, Sabu, Merit, Nakht, Adiam e Tarek em 3D+2D (`interior_art.gd`, `INTERIORS_DEFAULT`); repouso e o gesto antigo vira conversa. Figurinos refeitos pela arte antiga: Tarek guarda (elmo, couraça), Merit e Adiam mulheres, Hori de turbante. Ankhet gesticula quando Senu está ao lado.
- Volta ao antigo: `--moradores-antigos` ou `--arte-antiga`. Comparação: `tests/moradores_poses_preview.gd` → `qa/moradores_poses/`.

## Senu 3D+2D na campanha (13/12/2026)
- Adaptador `scripts/actors/senu_3d2d_view.gd`: lê o estado de `player.gd` e escolhe clipe/quadro/direção. Atlas por arma em `assets/sprites/senu_3d2d_v1/`: Khopesh = `senu_3d2d_v1` + `_comum`; Adagas = `_adagas`; Chave-Lança = `_lanca` + `_lanca_comum`; sem arma (água/barco) = `_mar`.
- Clipes novos (`tools/blender/senu_3d2d_v1/clips_extra.py`, `render_senu_3d2d.py --conjunto comum|adagas|lanca_comum|mar --figurino capa2`): andar, aparo, dano, morte, pegar, interagir, meditar (nas três armas); adagas repouso/andar/corrida/golpe_1/golpe_2 (dois cortes, `contato_2`)/pesado/Passo de Sombra/esquiva; nado, boiar, mergulho, embarcar, desembarcar. 2.192 quadros novos, capa 0 erros. Corpos deitados usam célula 176² (pivô 88,112).
- Tempo: o golpe é reamostrado para o `contato` do manifesto cair no quadro do dano do jogo (`_hit_delay`; nas adagas também `contato_2` no segundo dano) e o `fim` no fim do `attack_timer`. Dano, alcance e arcos continuam os de `player.gd`/`key_spear_moves.json`.
- Mapa de estados: morte > dano > esquiva (Passo de Sombra nas adagas) > aparo > golpe (leve 1/2/3, pesado, poder/riposta; Chave-Lança pelos movimentos JSON) > gesto > andar/corrida (passada pela distância) > repouso. Selo de Mercúrio usa `interagir`.
- Gestos: `port_demo._senu_gesture` toca `meditar` na torre, `pegar` em coletas/baús/relíquias e `interagir` em alavancas, sinos e altares (conversas e portas sem gesto). Cai ao andar/agir.
- Água/barco: `sea_swim.gd` (nado/boiar cortados na linha d'água), `sea_dive.gd` (mergulho deitado) e `senu_boat_view.gd` (embarcar/desembarcar). Remar (14/12): `senu_remo_view.gd` desenha, por direção do barco (16), o fundo e a borda do casco `boat_v4` (camadas 1 e 4 do .pxo) com o Senu 3D+2D remando e os remos 3D entre eles; atlas `senu_3d2d_v1_remo` (`render_senu_3d2d.py -- --paleta v2 --remo`, `remo_3d2d.py`). Clipes parado/remar/virar_estibordo/virar_bombordo; `sea_boat.turn` (giro da proa) escolhe a remada de um lado só. `--remo-antigo` (ou `--senu-antigo`) volta aos quadros antigos do casco.
- Mecânica, só com a chave ligada: buffer de comando de 140 ms (`INPUT_BUFFER`); esquiva cancela a recuperação depois do contato (Khopesh e Adagas; a Chave-Lança segue comprometida, contrato de `key_spear_test`); hitstop local (`combat_fx.hitstop(segundos, envolvidos)` congela só Senu e o alvo via `freeze`, o tempo do jogo segue). `--senu-antigo` volta tudo isso ao comportamento antigo.
- Verificação: `tests/senu_3d2d_campanha_test.gd` 372/372 (atlas × 8 direções, estados → clipe sem fallback nas 3 armas, contato do clipe = dano, buffer, cancelamento, hitstop local). GIF em jogo: `tests/senu_3d2d_preview.gd` (com/sem `--senu-antigo`) → `qa/senu_campanha/senu_antes_x_depois.gif`.

## Porteiro Sem Nome 3D+2D na campanha (13/12/2026)
- `scripts/actors/nameless_gatekeeper_view.gd`: com a chave `porteiro`, `sample_live`/`draw_live` devolvem o quadro 3D+2D (`sample_3d2d`); o encontro, a IA, `gatekeeper_attack_player.gd` (locomoção, eco da investida) e o chefe continuam chamando as mesmas funções. Sem a chave (ou sem atlas) volta ao live v9.
- Atlas dividido sem cortar quadros (`tools/blender/personagens_3d2d/dividir_atlas.py`): `porteiro_3d2d_v1_parte0.png` 4096×2365 e `_parte1.png` 4096×2443 + `porteiro_3d2d_v1_partes.json` (cada quadro com o índice da parte). O atlas único original fica preservado, mas o jogo só carrega as partes.
- Tempos: os 9 golpes usam `gatekeeper_attack_data` (JSON); o `contato` do clipe cai no contato do JSON e o `fim` no fim do golpe (fase 2 acelera junto, pelo mesmo relógio). Narrativa: ajoelhado → 1º quadro de `intro`; levantar → `intro`; desespero (fase) → metade de `transition`; derrota/morte/dano/atordoado/repouso desesperado/caminhada/parada pelos clipes de mesmo nome. Repouso exausto usa `idle` (sem clipe próprio).
- Colisão, alcance, zonas, registro (pedestais/placas) e restos são os mesmos: só o desenho muda.
- Verificação: `tests/porteiro_3d2d_campanha_test.gd` 329/329 (partes ≤4096 com os mesmos pixels/pivôs do original, todos os clipes do encontro em 8 direções, contato = contato do JSON, chave). GIF: `tests/porteiro_3d2d_preview.gd` (com/sem `--porteiro-antigo`) → `qa/porteiro_campanha/porteiro_antes_x_depois.gif`.
