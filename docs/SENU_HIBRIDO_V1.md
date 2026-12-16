# Laboratório Senu A/B/C — primeira amostra

Registro da primeira versão, preservada. O atalho principal agora abre o modelo redesenhado: [SENU_HIBRIDO_V2.md](SENU_HIBRIDO_V2.md). Para executar esta v1, use `TESTAR_SENU_3D_2D_V1.cmd`.

Entrega de 02/11/2026 em `D:\Nono_Veu`, aplicada a partir de `PLANO_TESTE_SENU_3D_2D.md` e `ESTUDO_DEAD_CELLS.md`. Demonstração independente para avaliação de Kauã; o personagem da partida normal não foi substituído.

## Abrir e comparar

Abra `TESTAR_SENU_3D_2D_V1.cmd` na raiz para esta versão histórica. Ele prefere `build/senu_hibrido_v1/Senu_Laboratorio.exe`, que roda sem instalar Godot ou Blender. O ZIP portátil está na mesma pasta; o EXE tem o pacote de recursos embutido.

| Tecla | Ação |
|---|---|
| 1 | A: Senu atual, com os sprites reais e apresentação vigente |
| 2 | B: modelo articulado renderizado ao vivo em câmera ortográfica |
| 3 | C: as mesmas poses do modelo exportadas em sprites |
| V | Ligar/desligar percurso automático, corrida e dois golpes nas duas vistas |
| WASD / setas | Mover livremente para conferir piso e parede |
| Shift | Correr |
| J / F | Ataque leve / forte do Khopesh |
| X | Alternar efeitos de impacto, pausa breve e som |
| R | Voltar à posição inicial junto do alvo |
| Esc | Encerrar o laboratório |

Comece com **V**, alternando **1/2/3 durante o percurso**. Depois desligue V e experimente os comandos. Use X para conferir o quanto os efeitos contribuem para a leitura. Observe primeiro no mapa, na escala normal; a lupa é apenas um diagnóstico.

A amostra experimental contém **perfil para a direita e diagonal frontal direita**. Movimentar para as outras direções ainda usa uma dessas aproximações. Não há oito vistas novas, outras armas, combos novos, parry, esquiva, nado ou integração com a campanha nesta entrega.

## O que foi produzido

- Auditoria dos estudos antigos: `senu_blockout.blend` tinha 30 objetos; `senu_v2.blend`, 72. Ambos sem armatures ou ações salvas. Relatório em `qa/senu_hibrido_v1/model_audit.json`.
- Fonte nova em `blender/personagens/senu_hibrido_v1/senu_hibrido_v1.blend`, reaproveitando o figurino v2 em cópia e reconstruindo os membros, articulações e Khopesh. Fontes antigas preservadas.
- Rig de 16 ossos: quadril, tronco, cabeça, capa, ombros, cotovelos, mãos, joelhos e pés. Palma, polegar, quatro dedos curvados, cabo, guarda e lâmina direita compartilham o osso da mão; a arma não é uma sobreposição solta.
- Repouso, corrida, golpe leve e forte; 16 transições de parada de 0,12 s, escolhidas pela fase da passada. A/B/C observam o mesmo relógio e a mesma fase, inclusive quando uma apresentação está oculta.
- B usa `SubViewport` transparente de 128×128, câmera ortográfica, sem antialiasing e filtragem nearest. C usa 330 quadros de 128×128, renderizados pelo próprio Godot com os mesmos materiais/câmera. É uma amostra do princípio de produção do estudo de Dead Cells; não reproduz seu pipeline completo de normais e retoque manual.
- Cena 2D independente, piso real `ground_v8/stone.png`, parede e objetos reais do Porto, ordenação por pés, sombra, alvo e lupa. Janela 1280×720 e mundo 640×360, como o jogo.
- O jogador do laboratório herda o movimento e combate atuais. O módulo experimental observa os estados e desenha; não calcula nem aplica dano. Colisão de 6 px, alcance, arco, velocidades e regras do Khopesh permanecem os da base.
- Efeitos/som podem ser desligados. A gravação não é uma medição de desempenho: usa o modo de vídeo do Godot, com tempo de simulação fixo e reprodução a 60 quadros/s.

## Evidências executadas

Todos os testes de jogo foram invocados com `-- --qa`. A cena não instancia o sistema de saves nem carrega o mundo da campanha. O pacote independente usa diretório próprio `nono_veu_senu_lab`, não contém `scripts/save/` e só o modo explícito de smoke grava capturas em `user://qa/`.

| Verificação | Resultado |
|---|---|
| `tests/senu_hibrido_test.gd` | **64/64**: animações, teclado real no SubViewport, dano/contato iguais, ausência de acertos produzidos pelo desenho, conservação da fase e colisão/deslizamento iguais em A/B/C |
| `tests/combat_test.gd` | **26/26** |
| `tests/senu_v6_standardization_test.gd` | **58/58** |
| Contato leve / forte | 0,1333 s / 0,2500 s observados a 60 passos/s, iguais nas três apresentações; janelas lógicas de 0,12 / 0,24 s preservadas |
| Dano inicial leve / forte | 22 / 37 em A/B/C; cada ataque aplica um contato |
| Apoio dos pés | 20 amostras por pé/vista; deslocamento residual projetado do tornozelo entre **0,534 e 0,562 px nativos** durante apoio, antes da quantização; critério do ensaio de até 1 px. Não equivale a ausência absoluta de deslizamento na imagem |
| Malha/empunhadura | 9 malhas direitas vinculadas a `hand.R`; pesos normalizados nos 9.064 vértices exportados. Isso prova o vínculo estrutural; interseções e aparência ainda exigem revisão visual |
| Preservação | SHA-256 dos 7 arquivos registrados inicialmente conferidos: jogador/apresentação atuais, recurso Khopesh, corpo/manifesto v6 e dois `.blend` antigos |
| Pacote | 102 fontes conferidas por hash, EXE e ZIP íntegros; runtime release abriu A/B/C e registrou `SENU_EXPORT_SMOKE_OK A B C` |
| Imagens | Capturas de A/B/C, quadros de contatos e Senu à frente/atrás da parede inspecionados |

Logs e medições ficam em `qa/senu_hibrido_v1/`. Máquina: Windows 10 Home, i5-7400, aproximadamente 16 GB RAM, GTX 1060 6 GB, Godot 4.7.2, GL Compatibility. `performance.json` registra 360 quadros por modo após 90 de aquecimento, média, mediana, p95 e quadros acima de 16,67 ms; medição da janela 1280×720, separada da gravação. Não extrapolar para outro PC ou para o Porto inteiro.

| Apresentação | FPS médios | Tempo médio | p95 | Quadros acima de 16,67 ms |
|---|---:|---:|---:|---:|
| A — atual | 137,44 | 7,28 ms | 9,49 ms | 2/360 |
| B — 3D ao vivo | 140,99 | 7,09 ms | 9,46 ms | 6/360 |
| C — sprites exportados | 143,98 | 6,95 ms | 8,97 ms | 0/360 |

A amostra ficou acima de 60 FPS em média, com alguns quadros mais demorados. As diferenças pequenas entre médias, nesta amostra curta e com sincronização vertical, não estabelecem vantagem geral de B sobre A nem garantem 60 FPS sem picos.

Arquivos úteis para avaliação:

- `qa/senu_hibrido_v1/comparacao_abc.avi`: 24 segundos, A/B/C com 8 segundos por modo e 12 contatos registrados.
- `qa/senu_hibrido_v1/pose_sheet.png`: poses de corrida, preparação, contato e recuperação nas duas vistas.
- `qa/senu_hibrido_v1/demo_0.png`, `demo_1.png`, `demo_2.png`: apresentações no mapa.
- `qa/senu_hibrido_v1/wall_behind.png` e `wall_front.png`: oclusão da apresentação B pela parede real.
- `qa/senu_hibrido_v1/baseline.json`, `validation.json`, `combat_results.json`, `foot_contacts.json`, `performance.json` e `package_manifest.json`: medidas e preservação.

## Limites e avaliação seguinte

O modelo novo é uma amostra artística baseada no figurino do estudo v2; não reconstrói o rosto v3 pixel a pixel. Rosto, cabelo, contraste, volume dos membros, naturalidade da corrida, apoio durante as viradas, interseções da lâmina e peso do forte precisam da avaliação de Kauã em velocidade normal. A verificação automática não aprova identidade nem qualidade artística. A primeira inspeção confirmou pivô/oclusão e pixels nítidos, mas os materiais e a silhueta ainda diferem dos sprites atuais.

A versão C não recebeu retoque manual; mistura menos poses que B e permite avaliar a tremulação e a leitura de quadros essenciais. A interface não mede latência física de monitor ou teclado: o número de resposta observado não é uma medição de input-to-photon. Áudio não foi aprovado por audição humana nesta execução.

Após Kauã comparar: decidir se o figurino e os movimentos combinam com o jogo, ajustar esta amostra e só então planejar oito direções/demais ações. A escolha entre 3D ao vivo e sprites permanece aberta. Nenhum commit, push ou merge foi feito.

## Reproduzir a produção

Scripts em `tools/blender/senu_hibrido_v1/`:

1. `audit.py` no Blender: leitura dos estudos antigos.
2. `build.py` no Blender em segundo plano: fonte nova, rig/animações e GLB.
3. Importar o projeto no Godot; executar `bake.gd` com renderização gráfica; reimportar `poses.png`.
4. Executar a suíte `tests/senu_hibrido_test.gd -- --qa` e os auxiliares `foot_contacts.gd`, `capture.gd` e `performance.gd` com `-- --qa`.
5. `record.gd` com `--write-movie qa/senu_hibrido_v1/comparacao_abc.avi --fixed-fps 60 --disable-vsync -- --qa`.
6. `python tools/blender/senu_hibrido_v1/package.py`: cria uma cópia de dependências em subpasta nova de `build/senu_hibrido_v1_source/`, exporta e abre o runtime release para smoke. Não altera `project.godot`/presets principais.
7. `python tools/blender/senu_hibrido_v1/validate.py`: preservação, pesos da empunhadura, hashes das fontes exportadas e ZIP/EXE.
