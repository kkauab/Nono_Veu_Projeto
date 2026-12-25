# Tela inicial "o véu" (25/12/2026)

## Como abre
1. `scenes/boot/inicio.tscn` (`scripts/world/boot.gd`) é a cena principal: mostra o carregamento e lê o porto por partes.
2. `scenes/boot/main.tscn` (`port_demo.gd`) monta o mundo de uma vez, como antes. `LoadingVeil.step()` marca o avanço e a tela se redesenha a cada peça que entra na árvore, no máximo a cada 60 ms.
3. A tela inicial aparece quando o porto está pronto.

Retomar: o pano se abre e a noite se desfaz sobre o porto. Primeira jornada: o pano se abre, escurece e começa a cena de abertura. Recomeçar: o pano se abre e o carregamento acende os nove véus sobre a noite enquanto o porto é refeito. Qualquer tecla ou clique adianta o pano.

## Peças
| Arquivo | O que faz |
|---|---|
| `scripts/ui/title_veil.gd` | pintura (16 quadros em laço, 10 da abertura, 150 ms cada), letreiro e frase |
| `scripts/ui/title_menu_button.gd` | opção do menu e seus sons |
| `scripts/ui/new_journey_popup.gd` | "Começar de novo?", no lugar do menu |
| `scripts/ui/loading_veil.gd` | tela de carregamento |
| `assets/ui/titulo_veu/` | imagens; feitas por `tools/titulo_veu/` |
| `assets/audio/ui/titulo_*.wav` | sons; feitos por `tools/audio/build_title_ui.py` |

## Sons
Passar toca lá, sol, fá sustenido e mi bemol, uma nota por linha. Escolher é a corda aberta com a oitava grave; voltar desce duas notas; abrir o véu é pano e um grave que cresce. O ré, a nona nota do tema, não toca (`docs/MUSICAS.md`). Volumes nas constantes `*_DB`.

## Testes
Com `--qa` o jogo vai direto ao porto, sem carregamento nem transição. `tests/title_menu_test.gd` liga os dois com a marca `nono_com_veu`.
