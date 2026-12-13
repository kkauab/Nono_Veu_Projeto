# Integração da arte 3D+2D na campanha

Etapa 1 (13/12/2026): **inimigos comuns do porto** e **moradores/NPCs** passam a usar os atlas 3D+2D no jogo.
Só o desenho muda: IDs, saves, colisões, IA, tempos, dano e rotinas são os mesmos com a chave ligada ou desligada.
Senu e Porteiro continuam com a arte da campanha (próximas etapas, ver `docs/PERSONAGENS_3D2D.md`).

## Chave (ligada por padrão)
- `scripts/core/arte_3d2d.gd`: `Arte3D2D.on("inimigos")` / `on("moradores")`.
- Desligar no `project.godot`: seção `[nono_veu]`, `arte_3d2d/inimigos=false` e/ou `arte_3d2d/moradores=false`.
- Desligar numa execução: depois de `--`, `--arte-antiga` (tudo), `--inimigos-antigos` ou `--moradores-antigos`.
- Desligada (ou se um atlas faltar), cada desenho volta ao caminho antigo sem outra mudança.

## Inimigos (`scripts/actors/enemy_3d2d_view.gd`)
- Lê `assets/sprites/porto_3d2d_v1/<guard|runner|lancer|keeper>` com `scripts/art/personagens_3d2d/manifest_sheet.gd`.
- Estados de `enemy.gd`: espera/perseguição → idle/walk (passo pela distância andada, 40 px por ciclo); preparação → `attack` até o evento `contato`; golpe → `contato`..`recuperacao`; recuperação → resto do clipe; atordoamento → `stagger`; morte → `death` (com o mesmo esmaecer de 0,45 s); dano → `hurt`.
- Direção: `_visual_facing` (espaço métrico) em 8 direções. O chefe que usava o sprite do guardião segue usando o guardião, na escala 1,35. O tom por tipo continuava só no corpo de reserva; o clarão de dano segue igual.
- `enemy.gd` ganhou progresso para atordoamento/morte e, com a chave ligada, redesenha o repouso parado só quando o quadro muda (~5 vezes/s), mantendo a economia de CPU das sentinelas.
- O pivô do render fica no centro dos pés; o desenho sobe pela mediana da sola no repouso para os pés caírem na linha da sombra, como na arte antiga.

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
