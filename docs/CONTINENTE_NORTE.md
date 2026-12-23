# Terra ao norte do Porto

Pedido do Kauã (22/12/2026): a terra e os caminhos que o mapa do caderno mostra ao norte aparecem no jogo, só para ver; não se vai até lá.

- **Módulo:** `scripts/world/continente_norte.gd` (chave `arte_3d2d/continente_norte`; desliga com `-- --norte-antigo`). Ligado por `port_layout.gd`, logo depois do Porto natural.
- **Arte:** `assets/world/continente_norte_v1/` (43 blocos de 512 px, espuma, `norte.json`, `margem.json`), gerada por `tools/blender/continente_norte/norte.py` em cerca de 3 min. Costa, estradas e rio saem de `esboco_mapa.json`; a emenda lê os blocos do Porto natural. **Mudou a costa norte do Porto ou o mapa do caderno: rodar `qa/continente_norte/levantar.gd` e depois o gerador.**
- **Peças:** `assets/world/terra_norte_v1/` (portão, camelos, tendas, marcos, muro partido). O módulo só lê, sempre com o pivô do JSON; peça que falta deixa o lugar vazio. Posições em `PLACES`.
- **Saídas (tiles):** Alexandria (-2; -37), portão fechado no muro do Arquivo; caravanas (28; -37), caravana parada no muro dos Três Sinos; deserto do oeste (-20; 10), muro partido e duna sobre a estrada.
- **Limite:** a pé, nada mudou: o chão do Porto acaba nos muros de sempre. A costa oeste tem uma colisão nova no pé do barranco (`Margem`), que para barco e nado. Saiu da navegação só mar vazio ao norte dela.
- **Água:** `layout.far_land` guarda os tiles da terra nova. Peixes, ondas, profundidade e mergulho os tratam como seco; `margem.gd` também lê a margem nova. Não é `layout.land`: as regras do Porto não passam por ela.
- **Vida:** poeira, fumaça da tenda azul e quatro milhafres num só nó, 12 desenhos por segundo, parado longe do norte.
- **Câmera** (Kauã, 22/12: "Sim, só perto das saídas"): `scripts/world/camera_norte.gd` sobe até 120 px perto das três saídas, aos poucos, e volta em combate, diálogo, cena, com os sinos do puzzle tocando ou no mar. Só soma a própria parte em `camera.offset`, em pixels inteiros, como o tremor. Nasce em `continente_norte.gd`: nada mudou em `port_demo.gd` nem em `player.gd`. Desligar: `-- --camera-fixa` ou `arte_3d2d/camera_norte=false`. O jogo ainda não tem opção de reduzir movimento; quando tiver, `on()` deve respeitá-la. Teste: `tests/camera_norte_test.gd`.
- **Fotos do mapa:** `qa/continente_norte/mapa.gd` usa uma luz só. Sem isso, a luz de cada bairro muda entre as partes e parece uma emenda na areia. As bordas de bloco se conferem com `bordas.py` (nos arquivos) e `anda.gd` (no jogo).
- **Teste:** `tests/continente_norte_test.gd`. Fotos: `qa/continente_norte/captura.gd` e `mapa.gd`; tempo do quadro: `quadro_norte.gd`. Voltar: `qa/continente_norte/antes_2026-12-22/VOLTAR.txt`.
