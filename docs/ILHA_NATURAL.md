# Ilhas com chão natural (22/12/2026)

## Ilha do Bennu

- Pedido do Kauã (22/12): grama no meio, areia em volta e piso só onde faz sentido (santuário, altares, obelisco, desembarque e um caminho gasto). Aprovada; no mesmo dia pediu as outras ilhas, cada uma com as suas particularidades.
- Só desenho. Temas dos tiles, colisão, linha da água, rotas, minimapa e saves continuam os de `isle_layout.gd` e `port_layout.gd`; por isso `map_ground_test` não mudou.
- `tools/blender/ilha_natural/chao.py` pinta a ilha inteira em `assets/world/ilha_bennu_v1/`: `chao.png` (2060×1060), `espuma.png` (distância até a areia e ruído) e `superficie.png` (água, areia, grama, terra ou laje, 1 px a cada 4, lida pelo `distribuir.gd`).
- `scripts/world/isle_ground.gd` desenha a imagem e a espuma (`isle_beach_foam.gdshader`). Ganchos: `port_layout.gd` pula os tiles cobertos e `sea_ladders.gd` não desenha escada na praia.
- Saída da água: os cinco pontos são os mesmos, com uma língua de areia em cada um e o nome "Sair pela areia"; Senu sai andando (`beach_exit.gd`, chamado por `Sea.climb`), sem o pulo da escada. O píer continua de madeira, com a escada dele.
- Refazer: `D:\blender.exe --background --factory-startup --python tools/blender/ilha_natural/chao.py`, reimportar no Godot e rodar o `distribuir.gd` (`docs/ARVORES_3D.md`). Teste: `isle_ground_test`.
- Voltar: `arte_3d2d/ilha_natural=false` ou `qa/ilha_benu_natural/antes_2026-12-22/VOLTAR.txt`.

## Íbis Afogado e Recife do Navio Esquecido

- **Íbis:** o templo dos escribas afunda. Lama escura e musgo frio, poças rasas cor de barro, beira cinzenta e estreita, pátio de pedra coberto aos poucos, trilha de lajes quase enterrada, papiros densos no leste. O lago sagrado tem borda e parede de pedra; as poças nunca usam o azul do mar.
- **Recife:** ninguém morou ali, então não há calçamento. Placas de rocha e coral gasto na beira, areia clara, conchas, poças de maré na rocha, tábuas, cordas e cacos entre o casco e o acampamento. Aberturas de areia nos cinco pontos de saída da água.
- Só desenho, como na do Bennu: temas, colisão, linha da água, missões, itens e saves não mudaram.
- `tools/blender/ilha_natural/ilhas.py -- ibis|wreck` pinta `assets/world/ilha_ibis_v1/` e `ilha_recife_v1/`. Lê `qa/ilhas_naturais/pecas.json` (refeito por `captura.gd -- --qa --lado antes`) para não pôr poça nem papiro sobre peça, inimigo ou saída. `plantas.json`: papiros sem colisão, que ficam transparentes quando alguém passa atrás.
- `isle_ground.gd` serve às três ilhas (`ISLES`); `IsleGround.paints(tile)` diz se o chão é o da imagem.
- Voltar: `arte_3d2d/ilha_ibis=false`, `arte_3d2d/ilha_recife=false` ou `qa/ilhas_naturais/antes_2026-12-22/VOLTAR.txt`.
- Medida (22/12): +25 MB de vídeo com as duas ligadas; de 371–563 para 66–116 desenhos por quadro.
