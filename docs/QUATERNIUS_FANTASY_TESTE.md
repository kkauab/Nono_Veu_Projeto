# Quaternius Fantasy — teste de outro visual

02/11/2026. Kauã escolheu experimentar outro visual e selecionou Quaternius Fantasy. Esta amostra usa **Male Ranger**, com capuz verde, túnica, ombreira e botas. É um ensaio próprio; não constitui adoção na campanha. O Senu original e os laboratórios v1/v2/v3 foram preservados.

## Abrir e experimentar

Abra `TESTAR_QUATERNIUS.cmd`, que inicia `build/quaternius_fantasy_v1/Ranger_Laboratorio.exe`. Não precisa instalar Godot ou Blender. Para levar a outro computador Windows x64, extraia `Ranger_Laboratorio_portatil.zip` dessa pasta e abra o EXE.

- WASD/setas: andar; Shift: correr; J/F: golpes leve/forte.
- V: percurso automático andando, correndo, parando e golpeando o alvo; pressione novamente para controlar.
- 1: Senu 2D atual; 2: Ranger 3D ao vivo; 3: Ranger renderizado em sprites.
- X: efeitos/som; R: posição inicial; Esc: fechar.

A comparação usa o mesmo jogador, regras físicas, colisão, dano e relógio de combate. O desenho só acompanha os eventos. O laboratório não instancia SaveStore nem lê a campanha; o EXE possui diretório próprio `nono_veu_quaternius_ranger_v1`, com capturas de verificação somente em `user://qa/`.

## Material utilizado e origem

Somente edições **Standard gratuitas**, licença **CC0 1.0 Universal**, obtidas dos downloads públicos oficiais. Não foram usados arquivos Source pagos.

| Pacote | Uso |
|---|---|
| [Modular Character Outfits — Fantasy](https://quaternius.itch.io/modular-character-outfits-fantasy) | Male Ranger completo da edição gratuita |
| [Universal Base Characters](https://quaternius.itch.io/universal-base-characters) | Cabeça/pescoço derivados do Superhero Male FullBody gratuito, olhos e sobrancelhas |
| [Universal Animation Library](https://quaternius.itch.io/universal-animation-library) | Sword_Idle, Walk_Loop, Sprint_Loop, Sword_Attack, sem deslocamento da raiz |

As edições Standard possuem uma parte do catálogo; a página promocional também mostra material pago. O Ranger foi escolhido entre os quatro trajes gratuitos. A cabeça foi recortada da malha completa gratuita, sem usar o pacote pago de cabeças. A khopesh pertence ao projeto e não integra a declaração CC0 do Quaternius.

Arquivos originais selecionados em `art/third_party/quaternius_fantasy_standard/`, isolados da importação por `.gdignore`. ZIPs oficiais intactos e seus SHA-256 em `build/dependencies/quaternius/*/provenance.json`; lista de fontes selecionadas em `assets/models/quaternius_fantasy_v1/provenance.json`. O pacote portátil inclui créditos, três licenças originais, fontes/identificação e licenças do Godot.

## Adaptação

- Esqueleto humanoide de 65 ossos do traje; cabeça remapeada entre as poses de referência dos dois modelos oficiais.
- Animações oficiais retargetadas considerando as proporções do Ranger. Tórax, quadril, braços e cabeça realmente se movem; a arma possui pesos rígidos em `hand_r`.
- Caminhada e corrida separadas. Cadência por distância real, conservando fase ao trocar Shift, direção ou apresentação. Passadas aproximadas de 36,486/79,626 px, medidas pelo movimento dos pés perto do solo; velocidade física continua 80/136 px/s antes da projeção isométrica.
- Paradas interpoladas de 0,20 s, com 16 fases por marcha. Não possuem o ajuste de dois apoios por IK produzido para o Senu v3.
- Ataques leve/forte são duas retemporizações de Sword_Attack, com a mesma pose de contato nos instantes reais de 0,12/0,24 s. Não são dois golpes autorais diferentes. Importação a 100 amostras/s conserva esses instantes; a importação padrão a 30 introduzia diferença perceptível entre os contatos.
- Cabeça e texturas do corpo integradas; cópias derivadas dos mapas limitadas a 1024. O modelo original baixado permanece intacto.
- Mesmo SubViewport ortográfico transparente de 128², câmera/iluminação e filtro de pixels do laboratório. Atlas C de 682 quadros, perfil direito e diagonal frontal direita.

## Verificação e limites

`quaternius_ranger_test.gd -- --qa`: **70/70** verificações de comandos, marcha, conservação de fase, parada, tempos/dano, teclado e colisão A/B/C.

`motion_check.gd`: **12/12**, medindo o esqueleto importado e a imagem produzida. Variação do tórax: 15,46° andando e 63,72° correndo; quadril: 6,23°/10,54°. Excursão dianteira/traseira das mãos: aproximadamente 0,33–0,35 andando e 0,53 correndo. Houve alteração em 351/411 pixels na região superior. Diferença da mão entre contatos leve/forte menor que 0,001 unidade do modelo.

Capturas `demo_*.png`, `comparison_enlarged.png` e `wall_front/behind.png` conferidas visualmente: personagem na escala do cenário e oclusão pela base da parede. `ranger_em_jogo.avi` registra cerca de oito segundos a 60 quadros/s, com caminhada, corrida, parada e quatro acertos reais. Contatos e logs em `qa/quaternius_fantasy_v1/`.

Medição de 8,1 segundos por apresentação, após 90 quadros de aquecimento, com percurso completo e VSync desativado: GL Compatibility, GTX 1060 6 GB, janela 1280×720/mundo 640×360. A: 405,43 FPS médios; B: 378,08 FPS, média 2,64 ms e p95 4,77 ms, com 3/3.063 quadros acima de 16,67 ms; C: 511,08 FPS. Não é comparação direta com a medição antiga da v3 nem garantia para o Porto inteiro/outro computador. Dados completos em `performance.json`.

Integridade aprovada: sete fontes protegidas por SHA-256, 28.879 vértices com pesos normalizados, dez peças da arma vinculadas à mão, 103 dependências e configurações de importação iguais às empacotadas. EXE release e ZIP conferidos, inclusive abertura A/B/C no executável e presença das licenças. EXE com 131,0 MiB e ZIP com 63,7 MiB. Origens/arquivos selecionados também conferidos pelos hashes. Resultados em `validation.json` e `package_manifest.json`.

O exportador do Blender emitiu avisos de textura compartilhada entre nós de material, usando o primeiro sampler. Não houve erro de importação/runtime nos ensaios finais; materiais e capturas foram conferidos visualmente.

Esta amostra avalia o **visual e o movimento de um asset pronto**. O figurino é de fantasia medieval, sem adaptação final para a identidade egípcia/hermética. Mãos, arma, joelhos, transições e possível deslizamento dos pés ainda dependem da avaliação de Kauã no mapa. A cadência estimada não garante pé travado durante todo o apoio. Outras direções, esquiva, parry, morte, demais armas, barco e nado não foram produzidos para o Ranger. A câmera de diagnóstico não representa acabamento artístico aprovado.

Fonte derivada: `blender/personagens/quaternius_fantasy_v1/ranger.blend`; modelo exportado em `assets/models/quaternius_fantasy_v1/ranger.glb`. Produção/importação/exportação em `tools/blender/quaternius_fantasy_v1/`. Cena e apresentação ficam em pastas próprias `quaternius_fantasy_v1`. Nenhum commit/push/merge realizado.
