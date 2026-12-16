# Senu 3D v3 — caminhada e corrida com o corpo inteiro

02/11/2026. Refinamento solicitado por Kauã após avaliar a rigidez do corpo na v2. A versão v2 e seus assets foram preservados; a v3 parte do mesmo figurino e altera a locomoção.

## Testar

`TESTAR_SENU_3D_2D_V3.cmd` abre `build/senu_hibrido_v3/Senu_Laboratorio.exe`, sem editor. WASD/setas andam; Shift corre. V faz um trecho andando e outro correndo. As teclas 1/2/3 comparam o sprite atual, o 3D refinado e seus quadros exportados. J/F e os parâmetros reais de combate foram mantidos.

## Mudanças

- Ciclos distintos para caminhar e correr; antes ambos usavam `run`.
- Transferência lateral de peso, compressão e elevação do quadril; rotação contrária do tórax, com os ombros acompanhando.
- Balanço dos braços contrário à perna do mesmo lado. O braço do Khopesh tem amplitude menor; mão e arma seguem vinculadas.
- Cabeça compensando parte da rotação do tronco para manter a leitura do rosto.
- Capa com atraso em relação ao corpo e duas articulações novas na barra, com pesos suaves; 18 ossos no total. A forma neutra do figurino foi conservada.
- Parada de 0,20 s em dois apoios: um pé sustenta enquanto o outro se recoloca; depois o segundo pé acomoda. Há 16 variantes por fase para cada marcha.
- Passadas de 35,2 px andando e 52,8 px correndo, guiadas pela distância real após colisão. A fase é conservada ao mudar Shift ou direção; velocidades físicas continuam 80/136 px/s de referência antes da projeção isométrica.
- B/C compartilham essa nova cadência. A apresentação A mantém a cadência original para comparação. Atlas C com 682 quadros de 128×128.

## Verificações desta versão

| Verificação | Resultado |
|---|---|
| Laboratório `senu_hibrido_v3_test.gd -- --qa` | 70/70: andar/correr com Shift, conservação de fase, parada, controles, combate e colisão |
| `motion_check.gd` | 16/16: movimento do tronco/quadril/braços/capa, cabeça estável, pixels superiores realmente alterados e poses dos ataques preservadas |
| Tórax / quadril, caminhada | Variação angular medida no ciclo: 15,99° / 13,24° |
| Tórax / quadril, corrida | 25,13° / 19,60°; cabeça com variação de 3,03° |
| Braços na corrida | Excursão dianteira/traseira das mãos: 0,81 / 0,63 unidades de modelo |
| Apoio dos pés | 24 amostras por pé/vista/marcha: desvio residual projetado de 0,018–0,105 px nativos, antes da quantização |
| Ataques comparados à v2 | Posição dos ossos originais com diferença inferior a 0,000001; diferença angular inferior a 0,001 rad por arredondamento da importação |
| Preservação e distribuição | Oito hashes de referência, pesos normalizados, vínculo da mão/arma, 102 fontes exportadas, ZIP/EXE e abertura A/B/C conferidos |
| Desempenho B | 142,78 FPS médios; média 7,00 ms, p95 9,64 ms, 3/360 quadros acima de 16,67 ms |

Medições gráficas em GL Compatibility, GTX 1060 6 GB/i5-7400, janela 1280×720 e mundo 640×360, após 90 quadros de aquecimento. Não garantem equivalência em outro computador ou no Porto completo. O laboratório não lê a campanha nem instancia saves; o pacote usa `nono_veu_senu_lab_v3`, com capturas explícitas apenas em `user://qa/`.

## Fontes e evidências

- `blender/personagens/senu_hibrido_v3/senu_hibrido_v3.blend`: nova fonte animada; a v2 é aberta somente para leitura pelo produtor.
- `tools/blender/senu_hibrido_v3/build_motion.py`: autor dos ciclos, apoios e capeamento. `bake.gd` gera o atlas; `package.py` e `validate.py` exportam/conferem a distribuição.
- `qa/senu_hibrido_v3/antes_depois_movimento.avi`: comparação v2/v3 andando e correndo, cerca de 10 s a 60 quadros/s, sem efeitos de combate; usa o mesmo jogador, controles e piso.
- `gait_old_walk.png`, `gait_new_walk.png`, `gait_old_run.png`, `gait_new_run.png`: quadros da comparação na mesma pasta.
- `motion_checks.json`, `foot_contacts.json`, `combat_results.json`, `performance.json`, `validation.json` e `package_manifest.json`: dados das verificações.

Continua sendo uma amostra em perfil direito e diagonal frontal direita. A qualidade artística e a naturalidade devem ser avaliadas no mapa em velocidade normal. As versões anteriores e o jogador da campanha não foram substituídos. Nenhum commit/push/merge foi feito.

Após este refinamento, Kauã pediu experimentar outro visual e escolheu **Quaternius — Modular Character Outfits: Fantasy**. A amostra separada do Ranger está disponível por `TESTAR_QUATERNIUS.cmd`, com edições gratuitas CC0, créditos e limites em [QUATERNIUS_FANTASY_TESTE.md](QUATERNIUS_FANTASY_TESTE.md). A escolha do pacote não constitui adoção definitiva na campanha.
