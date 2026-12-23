# Personagens 3D+2D (laboratório)

Mesmo pipeline do Senu 3D+2D v1 (docs/SENU_3D2D_V1.md): rig do Senu no Blender, toon de 3 tons, contorno de 1 px, luz da esquerda, mesma densidade de pixels, 8 direções reais, tempos por quadro e camada própria da capa. Nada entra na campanha sem aprovação de Kauã.

## Porteiro Sem Nome + Chave-Lança (aprovado e animado, 13/12/2026)
- Abrir: `TESTAR_PORTEIRO_3D2D.cmd` (duelo Senu 3D+2D × Porteiro 3D+2D, isolado: sem jornada/save). WASD/J/F/Q/Espaço como no Senu; 1-9 forçam o próximo golpe; F2 fase 2; G Senu invulnerável; Tab Khopesh/Chave-Lança; Z lupa; R recomeça.
- Código Blender: `tools/blender/personagens_3d2d/` — `figurino_porteiro.py` (corpo, manto vinho de 3 cadeias, túnica, estola, cinto, cabelo/barba, Chave-Lança), `clips_porteiro.py` (19 clipes), `render_porteiro.py` (`--debug clipe:u:dir,...`, `--atlas`, `--efeitos`, `--previa`), `efeitos_porteiro.py`, `gif_porteiro.py`, `reempacotar.py` (muda a largura do atlas sem renderizar), `sprite_antigo.py`.
- Atlas `assets/sprites/porteiro_3d2d_v1/` (4096×4808, 2576 quadros, célula 256² com pés em 128,160, 24 qps): idle, idle_desperate, walk, settle, os 9 golpes do JSON (charge, sweep, register, bell, warning, echo_charge, names, chains, last_name), hurt, stagger, transition, intro, defeat, dead. Cada golpe segue as 9 poses e os segundos de `resources/bosses/gatekeeper_attacks.json`; `contato` cai no tempo do jogo (±1 tick). Manto verificado: 0 erros de camada; braços e Chave-Lança por cima do manto nas costas.
- Efeitos 2D (`efeitos/`): rastro dourado/turquesa pela trajetória real da ponta (faixas de 32 linhas para caber no GL), brilho de aviso na antecipação, onda do Sino, círculos dos Nomes, corrente, impacto pequeno/grande.
- Ator `scripts/art/personagens_3d2d/porteiro_3d2d.gd` (laboratório; a campanha segue com o Porteiro v9): escolhe golpes por distância/fase/uso (`gatekeeper_combat.json`), dano no evento `contato` com as formas do jogo, esquiva do Senu evita, troca de fase em 50%, pesado/poder na antecipação da Última Advertência causa stagger.
- Senu com a Chave-Lança: `tools/blender/senu_3d2d_v1/clips_lanca.py` + `render_senu_3d2d.py -- --figurino capa2 --lanca` → `senu_3d2d_v1_lanca.png/.json` (920 quadros, mesmos clipes e eventos do Khopesh: estocada, segunda estocada, varredura, pesado de cima, Último Chamado) e `efeitos/smear_lanca.png`. O ator do Senu troca de atlas com `equip("lanca")`.
- Testes: `tests/porteiro_3d2d_test.gd` (manifesto, tempos de contato, efeitos, golpe/esquiva, fase, stagger, derrota). QA em `qa/personagens_3d2d/porteiro/` (`duelo_2x.gif`, `golpes_contato.png`, `turnaround_final_3x.png`; captura com `-- --qa --capturar`).
- Próximos: inimigos comuns do porto (guarda, corredor, lanceiro, guardião) e NPCs, cada um com prévia e aprovação antes de animar tudo.

### Dois golpes dos presets CC0 no Porteiro (21/12/2026)

- `warning` (Última Advertência) e `last_name` (Último Nome, agora com giro completo) vêm do KayKit; os outros 17 clipes continuam pixel a pixel. Investida e Varredura do preset foram testadas e tinham menos movimento que as atuais.
- Mesmos segundos e eventos de `gatekeeper_attacks.json`. Poses em `golpes_porteiro.py`; gerar com `render_porteiro.py -- --atlas --golpes`, depois `dividir_atlas.py` e `--efeitos --golpes` (rastro). `--so a,b` renderiza só alguns clipes e grava um atlas parcial: use numa cópia e junte, nunca direto no jogo.
- Voltar: `qa/personagens_3d2d/porteiro/antes_golpes_presets_2026-12-21/VOLTAR.txt`.

## Inimigos comuns do porto (aprovados e animados, 13/12/2026)
- Código: `tools/blender/personagens_3d2d/figurino_porto.py` (guarda: couraça, turbante, khopesh; corredor: capuz e capa roxa, duas adagas; lanceiro: capuz e capa verde-petróleo, lança de bronze; guardião: túnica longa, capuz, cajado com gancho e incensário em brasa), `clips_porto.py` (idle, walk, attack, hurt, stagger, death; `contato` no fim da preparação do jogo: 0,76/0,60/0,98/1,08 s, golpe 0,22 s, recuperação 0,78 s), `render_porto.py` (`--debug tipo:clipe:u:dir,...`, `--previa`).
- `senu_rig.KEEP_WEAPONS` deixa um figurino manter armas do glb (adagas do corredor); padrão inalterado para o Senu.
- Prévia em `qa/personagens_3d2d/porto/`: `turnaround_antigo_x_novo_3x.png` (antigo e espelhado + 8 direções novas) e `inimigos_previa_2x.gif`. Campanha segue com `port_enemies_v12`.
- Atlas em `assets/sprites/porto_3d2d_v1/<guard|runner|lancer|keeper>.png/.json`: 6 clipes × 8 direções (408/392/424/432 quadros, célula 224², pivô 112,140; capa 0 erros). `render_porto.py --atlas guard,runner,lancer,keeper`.
- Laboratório: `scripts/art/personagens_3d2d/inimigo_porto_3d2d.gd` (stats e tempos de `enemy.gd`, dano no evento `contato`, esquiva do Senu, atordoamento por golpe pesado/poder, morte) e `duelo_porto.gd`/`duelo_porto.tscn`; `TESTAR_INIMIGOS_PORTO_3D2D.cmd` (1-4 atacar já, H segurar, G invencível, Tab arma, Z zoom, R reiniciar).
- Verificação: `tests/inimigos_porto_3d2d_test.gd` (3636 verificações). QA em `qa/personagens_3d2d/inimigos/` (`duelo.gif` < 5 MB, `golpes_contato.png`); `gif_inimigos.py` refaz. Campanha ainda usa `port_enemies_v12`.

### Golpes dos presets CC0 nos inimigos (21/12/2026)

- Clipes novos por tipo: `attack` (refeito), `attack_b`, `hurt_b` e `idle_b`. Repouso, passo, dano, atordoamento e morte de antes continuam pixel a pixel.
- Fontes CC0 em `art/third_party/golpes_presets_cc0/` (Quaternius para o Guarda; KayKit para Corredor, Lanceiro e Guardião). Poses em `tools/blender/personagens_3d2d/golpes_porto.py`; gerar com `render_porto.py -- --atlas <tipo> --golpes`.
- Contato, recuperação e fim no mesmo tick de antes. `enemy.gd` só escolhe a variante do desenho (`_art_variant`); dano, alcance, IA e tempos não mudam.
- Lança e báculo giram no próprio eixo durante os golpes (`golpes_presets.mostrar_arma`) para a face larga da ponta olhar para a câmera; antes sumia de frente e de costas.
- Renderizar no máximo dois Blenders por vez: com quatro, o driver de vídeo travou (21/12/2026).
- Voltar: `qa/personagens_3d2d/porto/antes_golpes_presets_2026-12-21/VOLTAR.txt`.

## Moradores e NPCs nomeados (aprovados e animados, 13/12/2026)
- `figurino_morador.py` (16 moradores + Hori, Sabu, Merit, Nakht, Adiam, Tarek, Ankhet com roupas/cores dos sprites atuais) e `clips_morador.py` (idle, walk, talk em laço; repouso com braços junto ao corpo e corpo levemente à frente para manter a altura nas vistas de costas; vestido com `follow=0.55`).
- Atlas em `assets/sprites/moradores_3d2d_v1/<nome>.png/.json`: 3 clipes × 8 direções (176 quadros cada, célula 224², pivô 112,140; roupa/capa 0 erros). `render_porto.py --atlas <nomes>`; `--previa-moradores` refaz o turnaround antigo × novo.
- Laboratório: `scripts/art/personagens_3d2d/morador_3d2d.gd` (passeia, para, conversa com o par, vira e conversa quando o Senu chega a 44 px) e `praca_moradores.gd`/`.tscn`; `TESTAR_MORADORES_3D2D.cmd` (WASD Senu, N nomes, H parar, T todos conversam, Z lupa, R reiniciar).
- Verificação: `tests/moradores_3d2d_test.gd` (13091 verificações). QA em `qa/personagens_3d2d/moradores/` (`praca.gif` < 5 MB; `gif_inimigos.py --moradores`). Campanha ainda usa `townsfolk_v3`, `interiors_v4` e `ankhet_v3`.

### Vida dos moradores com presets CC0 (21/12/2026)

- `clips_vida.py` (KayKit): `sit_down`/`sit`/`sit_up`, `wave`, `work` e `hammer`. Gerar com `render_porto.py -- --atlas <nomes> --vida` -> `<nome>_vida.png/.json`.
- No jogo (`townsfolk.gd`, `_life_clip`): senta em parada `idle` de 5 s ou mais; acena ao começar um `chat`; o vendedor trabalha 5 s a cada 8 s. `interior_art.gd`: Nakht martela 6,25 s a cada 10 s. Só desenho: rotas, tempos e colisão iguais.
- Só senta quem usa saiote ou capa: em vestido comprido a perna atravessa o pano. A pesca atual ficou, porque a do preset não tem vara nem linha.
- Voltar: `qa/personagens_3d2d/moradores/antes_vida_2026-12-21/VOLTAR.txt`.
