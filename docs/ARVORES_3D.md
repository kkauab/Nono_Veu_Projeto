# Árvores 3D+2D do Porto e das ilhas (22/12/2026)

- Decisão do Kauã (22/12): nenhuma árvore antiga fica no jogo. São 133: 115 palmeiras no Porto e na terra em volta; Ilha do Bennu 7 palmeiras, 3 acácias e 1 sicômoro; Íbis 2 palmeiras e 1 acácia; Recife 3 palmeiras e 1 acácia.
- 14 desenhos: tamareira comum, dupla, alta, jovem, inclinada e com folhas secas (duas versões de cada, sem espelhar, para a luz vir sempre da esquerda), sicômoro e acácia (8 pontos: Jardim e ilhas).
- Bases: canteiro de pedra (pisos `garden` e `mosaic`), lajes quebradas (`aqueduct`, terra calçada e onde o desenho da areia mostra laje sob o tronco) e monte de areia (só areia e terra sem laje). Na Ilha do Bennu, que tem chão natural (`docs/ILHA_NATURAL.md`), o pé é de terra com capim na grama e de areia na praia, sem canteiro. Nenhuma árvore fica em madeira. Losango do mosaico fica inteiro à mostra ou inteiro sob o canteiro.
- `scripts/world/arvores_3d.gd` lê `assets/world/arvores_3d_v1/arvores.json`, tabela fixa por posição. O tipo da peça não muda: colisão, rotas, IDs e saves são os mesmos. Ganchos em `world_prop.gd`, `isle.gd` e `bird_life.gd` (altura do pouso).
- Regra de lugar: a copa nova não cobre peça que a palmeira antiga deixava ver. Exceções escolhidas à mão ficam em `FIXAS`, no `distribuir.gd`.
- Árvore nova ou mudada de lugar aparece como tamareira comum, sem base, até rodar o `distribuir.gd` de novo; o `tests/arvores_3d_test.gd` acusa.
- Fora desta troca: a ilustração da tela de título e as silhuetas da abertura reserva.
- Plantas das três ilhas (escolha do Kauã, 22/12): 13 arbustos, 11 moitas de junco e 6 troncos caídos trocados por 14 desenhos (`plantas.py`, folha `plantas.png`), com o mesmo mecanismo de tabela e bases menores. Posição e colisão iguais.

## Gerar de novo

1. `D:\blender.exe --background --factory-startup --python tools/blender/arvores_3d/arvores.py` e depois `plantas.py` e `bases.py` (saída em `qa/arvores_3d/saida_v3/`).
2. O mesmo com `instalar.py` (monta `arvores.png`, copia `bases.png` e `variantes.json`); reimporte no Godot.
3. `godot --headless --path . -s res://tools/blender/arvores_3d/distribuir.gd -- --qa`

Voltar: `arte_3d2d/arvores=false` em `project.godot` ou `qa/arvores_3d/antes_arvores_2026-12-22/VOLTAR.txt`. Só as plantas: `qa/arvores_3d/antes_vegetacao_2026-12-22/VOLTAR.txt`. A primeira leva (metade trocada) está em `qa/arvores_3d/antes_v3_2026-12-22/`.
