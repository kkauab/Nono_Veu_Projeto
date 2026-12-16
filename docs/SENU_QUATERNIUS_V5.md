# Senu/Quaternius v5 — capa e golpes com o corpo inteiro

O encaixe visual da capa desta versão foi rejeitado por Kauã após o teste. A v6 o substitui; os resultados abaixo registram a v5 e não aprovam sua leitura artística.

Refinamento solicitado por Kauã em 02/11/2026: a capa atravessava o braço e os cortes das adagas moviam principalmente as mãos. Trabalho isolado no laboratório 3D; o sprite original, a campanha e as versões anteriores são preservados.

## Mudanças

A capa continua presa ao ombro esquerdo, com a borda superior posicionada atrás do braço. Os doze segmentos antigos foram substituídos na apresentação por uma superfície de 425 vértices, organizada em faixas flexíveis com comprimento limitado. Colisões consideram tronco, quadril, os dois braços/mãos e as superfícies animadas dos braceletes e da ombreira. O mesmo cache de posições/normais alimenta o 3D ao vivo e a exportação em sprites. As paradas levam em conta a fase correspondente da caminhada/corrida; os ciclos têm fechamento explícito.

Nas adagas, os cortes aprovados das mãos passam a receber impulso do corpo: quadril desloca e gira, a torção se distribui pela coluna, a cabeça compensa parte do giro, os joelhos comprimem e os calcanhares pivotam sobre os dedos apoiados. O pesado acrescenta preparação mais baixa e avanço controlado do pé de trás. O retorno termina na guarda original.

Um J mantém a sequência direita/esquerda de 0,29 s, com contatos em 0,075/0,17 s e dano 10+10. F mantém um contato em 0,24 s; duração de 0,5075 s e dano 17. A apresentação não aplica dano. Os outros cinquenta clipes de corpo continuam sendo os movimentos já aprovados.

## Como testar

Abra `TESTAR_SENU_QUATERNIUS.cmd` ou `TESTAR_SENU_QUATERNIUS_V5.cmd`. Tab escolhe Adagas; J golpe comum, F pesado, Q Passo de Sombra. WASD/setas escolhem oito rumos, Shift corre, Espaço esquiva. 2 mostra o 3D e 3 os sprites. X desliga efeitos para observar o corpo; V percorre o arsenal. O executável/ZIP independente fica em `build/senu_quaternius_v5/`.

A versão 4 permanece no seu atalho próprio. O laboratório usa diretório separado, sem carregar ou gravar a jornada.

## Fontes e validação

Fonte: `blender/personagens/senu_quaternius_v5/senu.blend`; produtores: `tools/blender/senu_quaternius_v5/build.py` e `refine_cache.py`; modelo/tecido/folhas: `assets/models/senu_quaternius_v5/`. Créditos e licenças Quaternius Standard CC0 acompanham o pacote. Figurino e armas próprios conservam a autoria do projeto.

Registros em `qa/senu_quaternius_v5/`: poses antes/depois, oito vistas, movimento, contatos reais, comandos, equivalência 3D/sprites, verificação do tecido e integridade do pacote. A verificação geométrica usa a superfície dos braços animados, incluindo amostras intermediárias; não se limita aos ossos de controle.

## Resultados finais

- Movimento: 670/670, com cinquenta clipes anteriores preservados, dois golpes de corpo inteiro e seiscentas vistas/amostras sem corte nas bordas. O tronco gira cerca de 27 graus no comum e 36 no pesado; os joelhos flexionam cerca de 12/18 graus. O dedo do pé de apoio deriva menos de 2 mm.
- Comandos/contatos: 218/218; controles/folhas: 1291/1291. Um J mantém exatamente dois contatos de 10; F mantém um contato de 17.
- Tecido: 4.852 poses e posições intermediárias dos 52 clipes, verificando interseção entre triângulos da capa/tira livre e as malhas reais animadas dos braços/braceletes/ombreira. Nenhum atravessamento detectado na rodada final. A fixação inicial da tira fica sob a ombreira; essa área de contato não é tratada como tecido livre.
- Rolamento/Passo de Sombra usam amostragem de tecido mais densa; uma chave adicional de afastamento cobre a passagem mais apertada do braço. A etapa route_ribbon.py calcula trajetórias próprias para a tira contornar os braços nas poses mais baixas.
- 3D/sprites: 360 comparações aprovadas, incluindo golpes fortes e especiais. Os 5.584 quadros e os 52 clipes usados foram mantidos; duplicatas de animações que o exportador carregou foram removidas sem alterar os dados binários dos clipes, malhas ou materiais.
- Integridade: 27 fontes/arquivos anteriores preservados, 34 peças nas mãos corretas, 108 dependências e executável/ZIP/licenças conferidos. Pacote Windows independente em build/senu_quaternius_v5/, 171,7 MiB de executável.
- Comparação adagas_v4_v5.avi: 722 quadros a 60 FPS, cerca de 12 s; antes/depois em quatro rumos, golpes comuns e fortes, oito ações aceitas e doze contatos reais. Captura sem efeitos e sem entrada externa.
- Importação, execução independente A/B/C e conferência dos 70 critérios de corpo após limpeza do export aprovadas. Benchmark geral de desempenho não foi repetido.

O caimento e a leitura artística continuam sujeitos à avaliação do jogador. O cache é uma deformação previamente calculada para estes clipes; não é tecido físico que reage livremente a qualquer cenário. A fonte Blender guarda o corpo/rig e a superfície de repouso; o movimento final do tecido depende do cache e da apresentação do laboratório. O palco não lê nem grava a jornada.
