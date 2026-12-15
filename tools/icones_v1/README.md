# Gerador dos ícones v1

`python gerar_icones_v1.py [pasta]` desenha os ícones do inventário, as armas, os medalhões da árvore, os ícones do HUD (`hud/`) e as fitas do caderno (`caderno/`). Sem argumento, escreve em `assets/ui/icones_v1/`.

- `px.py`: tela por material, com relevo pela distância à borda (armas e medalhões).
- `kit.py`: tela com sombreamento por normal (itens).
- Fitas do caderno: glifos à mão em texto (`TAB_GLYPHS`), com contorno e luz automáticos (`bevel_glyph`).

Detalhes e uso no jogo em `docs/ICONES_V1.md`.
