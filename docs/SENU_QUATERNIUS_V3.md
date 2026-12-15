# Senu/Quaternius v3 — capa e cabelo

02/11/2026. Refinamento pedido por Kauã após gostar da versão com o arsenal: a capa ainda parecia dura e o cabelo precisava melhorar. Esta revisão altera a capa, o cabelo/faixa e a cor das sobrancelhas. A geometria do corpo, os 65 ossos humanos, as três armas e suas ações foram preservados.

## Testar

`TESTAR_SENU_QUATERNIUS.cmd` abre a revisão mais recente. A versão anterior fica em `TESTAR_SENU_QUATERNIUS_V2.cmd`. O executável independente e o ZIP estão em `build/senu_quaternius_v3/`; não precisam de Godot/Blender instalados.

WASD/setas movem; Shift corre; Espaço esquiva; Tab troca arma; J/F/Q são leve/forte/especial. V faz o percurso e 1/2/3 comparam o Senu 2D, o novo 3D e os sprites renderizados. X liga/desliga efeitos. As oito direções, a Khopesh, as Adagas e a Chave-Lança permanecem disponíveis.

## Capa

- A malha pintada original foi preservada e subdividida para dobrar suavemente. A parte junto aos ombros acompanha o tórax; a barra pode se mover separadamente.
- Duas articulações rígidas foram substituídas por três faixas com quatro segmentos cada, total de doze articulações para o tecido e 77 ossos no modelo completo.
- Movimento produzido por simulação offline com gravidade, arrasto, inércia, restrições de comprimento/largura e colisões aproximadas com tronco, quadril e chão. O corpo mantém suas curvas originais.
- A corrida levanta e desloca a barra com atraso em relação aos ombros. Cada faixa responde de forma diferente, formando dobras. As paradas partem da fase correspondente da marcha e acomodam o tecido sem alterar a resposta dos comandos.
- Ciclos fechados para não saltar ao repetir; os movimentos ficam gravados nos clipes e também nos sprites. Não há simulação de tecido pesada durante a execução. Não inclui autocolisão física completa do pano; poses extremas continuam sujeitas à revisão visual.

## Cabelo

- Os volumes grandes e arredondados foram substituídos por uma base ajustada ao crânio, com mechas baixas e uma franja assimétrica integrada à raiz.
- Laterais e nuca com contorno mais compacto. A testa, o rosto e a faixa ficam legíveis; os olhos mantêm a mesma geometria.
- Faixa de linho mais fina e ajustada, com pontas mais curtas. Sobrancelhas receberam o mesmo tom escuro do cabelo, preservando suas formas.

## Verificação e fontes

Comparações em `qa/senu_quaternius_v3/`: `cabelo_antes_depois.png` (v2 acima/v3 abaixo, quatro vistas), `studio.png`, `arsenal_oito_direcoes.png` e `comparison_enlarged.png`. O movimento no mapa tem prioridade sobre a ampliação.

Os dados finais ficam em `motion_checks.json`, `cloth_simulation.json`, `input_and_atlas.json`, `package_manifest.json` e `validation.json`. A comparação dos 65 ossos humanos inclui os 52 clipes e protege as poses/empunhaduras; a capa é avaliada separadamente. A validação também compara o tamanho real do cabelo com a cabeça e o modelo anterior.

Fonte nova: `blender/personagens/senu_quaternius_v3/senu.blend`; produtor `tools/blender/senu_quaternius_v3/refine.py`; export em `assets/models/senu_quaternius_v3/`. O produtor abre a v2 somente para leitura. As versões anteriores ficam protegidas por hashes. Modelo/base e animações Quaternius mantêm as licenças Standard gratuitas CC0; o cabelo, o figurino e a adaptação do tecido são próprios do projeto. Créditos e licenças acompanham a distribuição.

O laboratório continua sem SaveStore ou campanha e usa diretório próprio `nono_veu_senu_quaternius_v3`. Testes de cena usam `-- --qa`, e capturas do executável ficam em `user://qa/`. A campanha e o progresso real não foram alterados. Mecânicas/limites do arsenal em [SENU_QUATERNIUS_V2.md](SENU_QUATERNIUS_V2.md). Nenhum commit/push/merge feito.


## Resultados desta revisão

- Movimento/modelo: 655/655 verificações aprovadas; 65 ossos humanos comparados nos 52 clipes, seiscentas amostras de ações sem cortes e flexão independente do tecido.
- Controles e sprites: 1291/1291 aprovadas, incluindo oito rumos, andar/correr, J/F/Q e A/B/C. Atlas regenerados: 5.488 quadros, com as mesmas dimensões da v2.
- Flexão relativa entre os segmentos superior e inferior: 7.67° andando e 55.55° correndo. São medidas do modelo importado, separadas do giro do corpo.
- Largura do cabelo no arquivo exportado: 0.367 → 0.220 unidade, redução de 40.1%. Medida feita nos vértices realmente usados pelos materiais, comparada também à largura da cabeça.
- Integridade: quinze fontes/arquivos anteriores preservados por SHA-256, 31,807 vértices com pesos normalizados, 34 peças de equipamento vinculadas às mãos corretas, 105 dependências/configurações de importação iguais às empacotadas; EXE/ZIP/licenças e abertura A/B/C com as três armas conferidos.
- Vídeo antes/depois: antes_depois_capa_cabelo.avi, 722 quadros a 60 FPS, cerca de 12 segundos; mesmo jogador, piso e velocidades, caminhada/corrida/mudança de direção/parada, sem efeitos. Capturas antes/depois na mesma pasta.
- O desempenho geral desta revisão não foi medido novamente; a medição histórica de 355 FPS pertence à v2. O vídeo usa tempo fixo e não serve como benchmark.

A capa lateral e os cortes de adagas pedidos depois desta revisão estão em [SENU_QUATERNIUS_V4.md](SENU_QUATERNIUS_V4.md). Esta versão continua preservada em TESTAR_SENU_QUATERNIUS_V3.cmd.
