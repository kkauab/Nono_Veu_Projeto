# Ícones v1 — inventário, árvore, HUD e caderno

Fase 1 do plano de expansão (15/12/2026). Pixel art desenhada para a interface, aprovada por Kauã no canvas de design.

## Arquivos
- `assets/ui/icones_v1/itens/`: 19 ícones de 32 px. Bálsamo, mirra, jarro de mirra, pedra de amolar, têmpera (com as variantes do Khopesh e das Adagas, a lâmina em brasa sob o martelo), tenaz, amuleto, sandálias, mapa, pena do Bennu, escala da guarda, cordão, rede, fragmento de Nous e os três selos (voz, maré, céu).
- `assets/ui/icones_v1/armas/`: Khopesh e Adagas do Reverso em 32 px (casa do inventário) e 64 px (prévia). Os três estágios de cada arma (`khopesh_discipulo/bronze/lendaria`, `adagas_discipulo/lapis/nono_veu`) são usados pelas famílias de armas (fase 3, `docs/FAMILIAS_DE_ARMAS.md`). Os estágios II e III em 32 e 48 px saem de `tools/icones_v1/gerar_estagios_armas.py`, que reaproveita os desenhos deste gerador sem alterá-lo.
- `assets/ui/icones_v1/arvore/`: medalhões de 40 px por ramo (`vontade`, `materia`, `intelecto`, `hibrido`, `convergencia`) e estado (`aprendida`, `disponivel`, `bloqueada`).
- `assets/ui/icones_v1/armas/` (HUD, 15/12): Khopesh, Adagas e Chave-Lança em 48 px, recortadas e centradas pelo contorno, para a casa da arma do HUD e as casas do inventário e da página do Senu; Chave-Lança também em 32 e 64 px.
- `assets/ui/icones_v1/hud/` (15/12): `sol` (64 px, face do sol com o trilho do XP) e `sol_xp` (o anel aceso, recortado conforme o XP), `moldura_arma` (62 px) e `moldura_selo` (46 px) em bronze, `tecla` (20 px), `selo_mercurio` (32 px, medalha do ramo do Intelecto), `obolo` (14 px), `nous` (12×16) e `balsamo_cheio`/`balsamo_vazio` (14×18).
- `assets/ui/icones_v1/caderno/` (15/12): fitas do caderno em 24 px, glifos de linho claro: `aba_senu` (ankh), `aba_missoes` (papiro), `aba_mapa`, `aba_emanacoes`, `aba_inventario` (bolsa), `aba_configuracoes` (roda) e `aba_sair` (porta).
- `assets/ui/icones_v1/glifos/` e `torre/torre_inscricao.png` (fase 4, Gustavo): os quatro glifos de inscrição (`glifo_sekhmet`, `glifo_hapi`, `glifo_thoth`, `glifo_apep`) em 16 px, no estilo dos ícones da torre, mais a versão `_32` ampliada para o inventário. Saem de `tools/icones_v1/gerar_glifos.py`; uso em `docs/INSCRICOES_E_DANO.md`.

## Uso no jogo
- `scripts/economy/inventory_catalog.gd` dá a cada objeto o próprio ícone (`ITEM_ICONS`, quarto campo de `QUEST_OBJECTS`, selos e fragmentos).
- `scripts/ui/inventory_book_page.gd` resolve o arquivo em `ICON_FILES`; os nomes antigos (`jar`, `tool`, `map`...) continuam válidos. `fit_pixel_icon` mostra o ícone em múltiplo inteiro e centrado; `icon_for_side` escolhe 64 px na prévia, 48 px nas casas das armas e 32 px no resto; a prévia usa a versão de 64 px das armas, Chave-Lança incluída. O PNG herdado da Chave-Lança continua no projeto como reserva.
- `scripts/ui/skill_book_page.gd` desenha o medalhão do ramo e do estado de cada nó, em pixels de tela e escala inteira (`medal_scale`). Sem o arquivo importado, volta ao desenho em tinta.
- `scripts/ui/pause_notebook.gd`: o ícone da arma equipada na página do Senu segue a mesma regra de escala. As fitas usam `aba_*.png` (`TAB_ICONS`, `tab_icon_width` em múltiplo inteiro); sem o arquivo, voltam ao SVG anterior.
- `scripts/ui/game_hud_v6.gd`: `_pixel_icon`/`_pixel_texture` desenham em pixels de tela, centrados e na escala inteira mais próxima do tamanho pedido (`pixel_scale`). O sol, as molduras, o Selo, óbolos, Nous, bálsamos e as teclas Q, C e R usam os ícones v1; recarga em cinza e varredura só no fundo da moldura. Cada desenho antigo continua como reserva se o PNG faltar.
- `scripts/ui/shop_panel.gd`: cada linha da loja mostra o ícone do item (`item_icon`, mesmo mapa do inventário) e o saldo leva o óbolo.
- `scripts/ui/skill_book_page.gd`: o custo da Emanação leva o cristal de Nous.

## Gerar de novo
`python tools/icones_v1/gerar_icones_v1.py` escreve em `assets/ui/icones_v1/` (Python 3 com Pillow). Tudo é desenhado por pixel a partir de formas; não redimensione os PNGs. Depois, abra o Godot (ou rode `JOGAR.cmd`) para importar.

## Verificação
`tests/inventory_book_test.gd` e `tests/skill_book_test.gd` conferem arquivos, tamanhos, o ícone de cada objeto do catálogo e a escala inteira. `tests/hud_v6_test.gd` confere os ícones do HUD, das armas, da loja e das fitas, e a escala inteira do HUD e das fitas.
