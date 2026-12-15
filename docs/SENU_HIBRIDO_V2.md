# Senu 3D v2 — figurino aproximado dos sprites atuais

Versão preservada. A locomoção refinada está em [SENU_HIBRIDO_V3.md](SENU_HIBRIDO_V3.md); este figurino e teste continuam disponíveis por `TESTAR_SENU_3D_2D_V2.cmd`.

02/11/2026. Nova versão independente produzida a pedido de Kauã para aproximar o modelo 3D do Senu 2D utilizado no jogo. A primeira demonstração permanece em `senu_hibrido_v1`; o jogo principal continua usando os sprites atuais.

## Testar

Abra **`TESTAR_SENU_3D_2D.cmd`** ou `TESTAR_SENU_3D_2D_V2.cmd`. O laboratório começa em **2 — novo 3D ao vivo**.

| Comando | Resultado |
|---|---|
| 1 / 2 / 3 | Sprite atual / novo 3D / novo 3D exportado em sprites |
| V | Percurso automático com corrida, parada e golpes |
| WASD / setas + Shift | Movimento e corrida livres |
| J / F | Khopesh leve / forte |
| X | Alternar efeitos e som |
| R / Esc | Voltar junto do alvo / sair |

Executável sem editor: `build/senu_hibrido_v2/Senu_Laboratorio.exe` (**120,1 MiB**); ZIP portátil na mesma pasta. Para voltar à primeira demonstração, use `TESTAR_SENU_3D_2D_V1.cmd`.

## Referência e mudanças

A referência desta vez é a aparência das folhas reais `art/pixelorama/senu/sources/movement.png` e `combat.png`, conferida também contra a apresentação atual `senu_shared_v6` no Godot. O figurino antigo do estudo Blender deixou de ser a base geométrica desta versão.

- Cabelo escuro com mechas e franja, rosto aberto, faixa estreita e pontas de linho soltas.
- Cabeça mais compacta e altura ajustada à escala do sprite; corpo com silhueta mais robusta.
- Lenço largo azul-petróleo, dobras sobre o peito e capa longa assimétrica com borda irregular, ornamentos dourados e pintura própria em textura.
- Ombreiras de bronze, túnica curta de linho, faixas cruzadas, cinto, fivela e bolsas laterais.
- Calças folgadas, botas maiores com canos de couro e amarrações; braçadeiras longas.
- Khopesh levado baixo no repouso, curva e borda com contraste sobre o piso. Palma, dedos, cabo e lâmina continuam vinculados à mesma mão.
- Orientação das poses baseada na orientação original dos ossos, corrigindo a rotação que ocultava o rosto. Braços usam IK e limite de alcance; pernas respeitam o comprimento dos segmentos, com apoio mais consistente.
- Malha de roupa agrupada sem perder materiais/UVs: 17 nós de malha e 37 superfícies de material no GLB final. A mão direita/arma mantêm peças identificáveis para auditoria.

O esqueleto continua com 16 ossos; a amostra inclui repouso, corrida, 16 paradas por fase, golpe leve e forte. Tempos, dano, alcance, colisão e comandos de combate permanecem os atuais. A camada visual não aplica acertos.

## Verificação executada

| Evidência | Resultado |
|---|---|
| `tests/senu_hibrido_v2_test.gd -- --qa` | **64/64**, incluindo teclado, dano, tempos, alternância e colisão |
| Apoio, 20 amostras por pé e vista | Deslocamento residual do tornozelo projetado de **0,032 a 0,116 px nativos**, antes da quantização; dentro do limite de 1 px do ensaio |
| Pesos do GLB | 22.136 vértices com pesos normalizados; 16 peças da mão/arma direitas vinculadas a `hand.R` |
| Preservação | Hashes de oito referências iguais aos do início, incluindo jogador/apresentação/arte 2D atuais e modelo, fonte e EXE da primeira demonstração |
| Distribuição | 102 fontes conferidas; ZIP/EXE verificados; runtime release abriu A/B/C sem erros registrados |
| Desempenho de B | **143,20 FPS médios**, 6,98 ms médios, p95 de 9,47 ms; 2/360 quadros acima de 16,67 ms |

Desempenho medido após 90 quadros de aquecimento, janela 1280×720, mundo 640×360, personagem em viewport 128×128, GL Compatibility, GTX 1060 6 GB/i5-7400 nesta máquina. Não representa o custo de todo o Porto nem garante o mesmo resultado em outro PC. A gravação usa tempo fixo a 60 quadros/s, separada dessa medição.

O laboratório não carrega a campanha nem contém o sistema de saves. O EXE usa diretório próprio `nono_veu_senu_lab_v2`; o modo explícito de smoke só grava capturas em `user://qa/`. Nenhum commit, push ou merge foi feito.

## Arquivos para revisão

- `qa/senu_hibrido_v2/comparison_enlarged.png`: comparação no mesmo enquadramento; sprite atual à esquerda e novo 3D à direita; perfil acima e diagonal abaixo. Ampliação nearest para diagnóstico.
- `qa/senu_hibrido_v2/comparison_native.png`: a mesma comparação na resolução do mundo.
- `qa/senu_hibrido_v2/studio.png`: detalhe frontal, diagonal, perfil e costas em resolução maior; não substitui a leitura no mapa.
- `qa/senu_hibrido_v2/comparacao_abc.avi`: movimento A/B/C em velocidade normal, com os contatos registrados.
- `qa/senu_hibrido_v2/pose_sheet.png`: preparação, contato, recuperação e corrida.
- `qa/senu_hibrido_v2/validation.json`, `combat_results.json`, `foot_contacts.json`, `performance.json` e `package_manifest.json`: verificações e fontes do pacote.
- Fonte editável: `blender/personagens/senu_hibrido_v2/senu_hibrido_v2.blend`; exportação em `assets/models/senu_hibrido_v2/`.

## Limites

O modelo é uma aproximação tridimensional da silhueta e do figurino. O sprite ainda tem desenho e riqueza de textura próprios; rosto, acabamentos e leitura dos pixels continuam sujeitos à avaliação artística de Kauã. A malha é 3D de fato, com roupas e arma articuladas; não é uma imagem aplicada em uma placa.

O laboratório mantém o escopo inicial de **perfil direito e diagonal frontal direita**. Outras direções de movimento reutilizam uma dessas vistas. A prancha de estúdio mostra outros ângulos para inspecionar a geometria, mas não constitui aprovação de oito direções animadas. Outras armas, ações e adoção na campanha aguardam avaliação. O áudio não foi aprovado por audição humana nesta execução.

## Produção

`tools/blender/senu_hibrido_v2/design.py` contém a nova geometria e pinturas; `build.py` produz a fonte, rig, ações e GLB. `finish_materials.py` permite atualizar os materiais/agrupamento sem refazer as poses. Os auxiliares Godot `bake.gd`, `appearance.gd`, `studio.gd`, `record.gd`, `foot_contacts.gd` e `performance.gd` geram as evidências. `package.py` exporta uma cópia isolada; `validate.py` confere preservação, empunhadura e distribuição. As pastas v1 permanecem separadas.
