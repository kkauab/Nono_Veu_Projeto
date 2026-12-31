# Peças da Casa da Vida (entregas 2 e 4)

Arte dos enigmas de `docs/CASA_DA_VIDA.md`. Saída: `assets/world/casa_vida_v1/` (um PNG por peça e `pecas.json`).
O script só importa `objetos_3d/bairros.py` e `textura.py`; não altera nada deles.

## Gerar de novo
```
blender --background --factory-startup --python tools/blender/casa_vida_v1/pecas_casa_vida.py -- --montar <nomes>
```
- Sem nomes e sem `--montar`: renderiza todas (cerca de 1 s cada) em `qa/casa_vida_v1/`. Depois rode só com `--montar`
  para recortar. `--montar` só mexe nas peças com render na pasta (quadros da mesma família, todos juntos); as
  outras, no disco e em `pecas.json`, ficam como estão.
- `--saida=PASTA` troca a pasta dos renders.

## Uso no jogo
- `pivo` = pixel que cai no centro da base (centro do tile ou do grupo de tiles). Sem escala, filtro Nearest.
- Os quatro quadros do espelho e o `pano` têm a mesma folha e o mesmo pivô; `olho_*` e `alavanca_*` também.
- `pano` vai por cima do espelho; `pano_caido` usa o mesmo pivô do espelho e vai no chão.
- `fresta_*`: pivô no centro do tile de parede; a moldura fica na face da parede, a meio tile.
- Centro do disco do espelho: 28 px acima do pivô. É a altura do feixe.
- `trilho_h` e `trilho_v` emendam de tile em tile; no cruzamento, desenhe os dois. `trilho_ponta` serve a
  qualquer lado. Extras: `trilho_h_ini/_fim` e `trilho_v_ini/_fim`, com batente no lado de menor/maior coordenada.
- Estantes de 2 e 3 tiles: um único y de ordenação erra quando Senu está perto das pontas. Corte em faixas
  verticais de 8 px e ordene cada uma por `pivô.y ± dx/2` (+ em `h`, - em `v`; dx = centro da faixa - pivô.x).

## Entrega 4: Nomes, Registro e Nicho
- `lugares` em `pecas.json`: onde pousar uma plaquinha. Pivô dela = pivô da peça de baixo + [x, y], em pixels.
  `mesa_nomes` tem cinco, da ponta de trás à da frente; `encaixe_nome`, um. Ordene a plaquinha pelo y da peça de
  baixo, mais um pouco; na mesa, a de `lugares` com y maior vai por cima.
- As plaquinhas `nome_*` trazem só o nome: `CARTUCHO` (15 × 11 px) e, dentro, `SINAIS` (10 × 7). O ofício não
  aparece nelas, para não entregar o enigma. `EMBLEMAS` (15 × 11) fica só nos marcos. Traço diagonal de
  1 px some no acabamento (vira a cor dos vizinhos): use degraus de 2 px.
- `mesa_nomes`: pivô no meio dos dois tiles, (8,5; 22). `marco_*` e `marco_*_aceso` têm a mesma folha e o mesmo
  pivô, assim como `registro_*` e `cofre_nicho*`. O disco do marco fica 26 px acima do pivô, junto do feixe (28).
- `objeto_*` são de chão: sem colisão e abaixo dos atores. Contorno marrom e esteira, para não parecerem itens.
