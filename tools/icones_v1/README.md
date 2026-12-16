# Gerador dos ícones v1

`python gerar_icones_v1.py [pasta]` desenha os ícones do inventário, as armas, os medalhões da árvore, os ícones do HUD (`hud/`) e as fitas do caderno (`caderno/`). Sem argumento, escreve em `assets/ui/icones_v1/`.

- `px.py`: tela por material, com relevo pela distância à borda (armas e medalhões).
- `kit.py`: tela com sombreamento por normal (itens).
- Fitas do caderno: glifos à mão em texto (`TAB_GLYPHS`), com contorno e luz automáticos (`bevel_glyph`).
- `gerar_estagios_armas.py` (Gustavo, fase 3): grava os estágios II e III do Khopesh e das Adagas em 32 e 48 px (`armas/<arma>_<estágio>_32.png` e `_48.png`). Reaproveita os desenhos de `gerar_icones_v1.py`, sem alterá-lo. Uso nas famílias de armas: `docs/FAMILIAS_DE_ARMAS.md`.
- `gerar_glifos.py` (Gustavo, fase 4): ícone de Inscrição da torre e os quatro glifos, desenhados à mão em 16 px (mais `_32` para o inventário). Não usa PIL. Ver `docs/INSCRICOES_E_DANO.md`.

Detalhes e uso no jogo em `docs/ICONES_V1.md`.
