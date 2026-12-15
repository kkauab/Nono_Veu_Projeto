# Senu sobre a base Quaternius — arsenal e oito direções

02/11/2026. Kauã avaliou as animações do Ranger como muito boas e pediu aplicar as roupas/características de Senu, esquiva, especiais, adagas, Chave-Lança e movimentos/golpes nas demais direções. Esta versão amplia o laboratório; preserva a campanha, o Ranger aprovado e os modelos anteriores.

## Testar

`TESTAR_SENU_QUATERNIUS.cmd` abre o executável independente `build/senu_quaternius_v2/Senu_Quaternius.exe`. O ZIP portátil fica na mesma pasta. Não precisa instalar editor. O atalho do Ranger anterior continua disponível em `TESTAR_QUATERNIUS.cmd`.

| Comando | Ação |
|---|---|
| WASD/setas | Andar e apontar para uma das oito direções |
| Shift | Correr |
| Espaço | Esquivar na direção do movimento ou da orientação atual |
| J / F | Golpe leve / forte |
| Q | Especial da arma equipada |
| Tab | Khopesh → Adagas → Chave-Lança |
| K | Aparar, com as regras reais do jogador |
| 1 / 2 / 3 | Senu 2D atual / Senu 3D ao vivo / Senu em sprites |
| V | Percurso automático com oito rumos e todas as ações; novamente para parar |
| X / R / Esc | Efeitos e som / posição inicial / fechar |

Para atacar em outra direção, caminhe nessa direção e solte o movimento antes de golpear. O ataque conserva seu rumo até terminar. O percurso automático percorre 14 segundos por arma, total de 42 segundos. As três armas estão desbloqueadas somente nesta cena de teste.

## Aparência e animação

- Corpo/esqueleto Quaternius preservados; capuz removido para mostrar o rosto. Cabelo escuro, faixa de linho com pontas, lenço e capa azul-petróleo bordada derivados do figurino próprio de Senu v2. Traje adaptado para linho claro, couro e bronze; calças claras e botas conservadas.
- Repouso, caminhada e corrida mantêm as poses dos 65 ossos da amostra aprovada. A arma pesada recebe postura própria dos braços com duas mãos. Dois ossos adicionais articulam a capa; a barra compensa a inclinação do tórax para continuar pendendo para baixo, com oscilação moderada. Total: 67 ossos.
- Oito vistas 3D renderizadas, sem espelhar a arma ou a roupa assimétrica. A orientação é usada tanto ao correr como ao esquivar, golpear e usar Q. O desenho acompanha a direção real fixada pela lógica do golpe/esquiva.
- Armas independentes: Khopesh própria, duas adagas presas às mãos correspondentes e Chave-Lança com haste, cabeça de chave/halabarda, dentes, anéis e sinos, baseada na referência já usada no jogo.
- Esquiva com rolamento da biblioteca oficial para as armas curtas. A arma pesada usa passo evasivo com a haste em duas mãos, conservando o mesmo deslocamento, duração e invulnerabilidade reais.
- Khopesh: leve, forte e Riposta Hermética. Adagas: dois contatos no leve, forte e Passo de Sombra com rolamento/eco. Chave-Lança: estocada, pesado com impacto e Último Chamado com onda e som reais.
- Os golpes da Khopesh e parte das adagas reaproveitam/retimeiam Sword_Attack; a segunda mão das adagas usa pose refletida durante o segundo corte. Os movimentos da haste são ajustados por poses dos braços, com apoio das duas mãos. São adaptações para avaliação, sem declarar animações autorais finais.

O laboratório possui 52 clipes e três folhas de sprites, com 5.488 quadros no total: 1.760 Khopesh (4096×7040), 1.624 adagas (4096×6528) e 2.104 Chave-Lança (4096×8448). O modo C exige suporte a essas dimensões de textura, validado na GTX 1060 de referência. A fase da passada continua guiada pela distância física e conservada ao mudar apresentação ou orientação. Paradas seguem a aproximação por fase do Ranger; não usam o apoio por IK criado para o antigo Senu v3.

## Regras preservadas

A cena herda `SenuPlayer`: não duplica dano nem implementa outra física. A subclasse registra somente qual ação visual foi aceita e seu instante; contatos, combos, recargas, invulnerabilidade, colisão, cancelamento e ondas permanecem na lógica existente. O ator original, os recursos das armas e o JSON da Chave-Lança não foram editados.

| Arma | Leve | Forte | Especial |
|---|---|---|---|
| Khopesh | 22, contato 0,12 s | 37, contato 0,24 s | Riposta: 36 ou 62 após aparo perfeito; contato 0,15 s; recarga 5 s |
| Adagas | 10 + 10, contatos 0,075/0,17 s | 17, contato 0,24 s | Passo: 12 na saída, 24 no fim; recarga 4 s |
| Chave-Lança | 36, contato 0,34 s | 61, contato 0,62 s | Último Chamado: 24 por alvo na onda iniciada em 0,72 s; recarga 10 s |

Valores de referência sem bônus/habilidades/combo adicional; as regras originais continuam responsáveis por essas variações. A esquiva normal conserva 0,32 s, 0,28 s de invulnerabilidade e 60 px de deslocamento antes da projeção Y=0,70. Passo de Sombra conserva 0,448 s/84 px e 0,40 s de invulnerabilidade.

## Verificações

- `functional.log`/`functional.json`: 523 verificações aprovadas, com três armas × oito direções × leve/forte/especial, dano/contatos, esquiva, Tab/Espaço reais e cancelamento do Último Chamado por dano.
- `motion_checks.log`/`motion_checks.json`: 670 verificações aprovadas. Comparação dos 65 ossos com a amostra aprovada, oito rumos distintos, equipamento visível correto e 600 amostras de ações sem cortar o corpo/arma nas bordas de 128².
- `input_and_atlas.log`: 667 verificações aprovadas de WASD/Shift, J/F/Q reais e seleção de quadros em A/B/C. Conferência posterior das folhas finais em `atlas_final.log`.
- `grip.json`: 51 amostras por movimento da haste. Distância transversal máxima da mão de apoio à haste: cerca de 0,0004 em repouso, 0,0047 andando/correndo, 0,0058 no especial e 0,064 unidade no pesado. Há aproximação por limite de alcance dos braços nos golpes, a refinar após avaliação visual.
- Capturas `studio.png`, `arsenal_oito_direcoes.png`, `comparison_enlarged.png` e `wall_front/behind.png` em `qa/senu_quaternius_v2/`. Avaliação em tamanho real mantém prioridade sobre a lupa.

Modo B em GL Compatibility/GTX 1060 6 GB, janela 1280×720, mundo 640×360, rig 128², VSync e efeitos desligados: percurso completo de 42,10 s, três armas e todas as ações; 14.955 quadros, 355,20 FPS médios, média 2,82 ms, p95 5,02 ms e 22 quadros acima de 16,67 ms. É medição do laboratório, sem garantia para o Porto inteiro/outro PC ou com efeitos ligados. Dados em `performance.json`.

`senu_arsenal_oito_direcoes.avi`: 2.522 quadros a 60 FPS, cerca de 42 s em velocidade normal, com figurino final, as três armas, oito rumos, esquivas, leves/fortes/especiais e onze contatos reais no alvo. O vídeo inclui os efeitos. Registro em `record.log`/`record_contacts.json`.

Integridade aprovada: nove fontes de referência preservadas por SHA-256, 37.023 vértices com pesos normalizados, 34 peças de equipamento presas às mãos corretas e 52 clipes. As 105 dependências e suas configurações de importação correspondem ao pacote; EXE de 141,3 MiB e ZIP de 73,7 MiB, licenças e abertura A/B/C com as três armas conferidos. Fontes congeladas em package_manifest.json e dados em validation.json. Esses registros distinguem a verificação automatizada da avaliação artística de Kauã.

## Fontes e limites

Fontes novas em `blender/personagens/senu_quaternius_v2/`, `assets/models/senu_quaternius_v2/`, `tools/blender/senu_quaternius_v2/`, `scripts/art/senu_quaternius_v2/` e `scenes/art/senu_quaternius_v2/`. O modelo aprovado `quaternius_fantasy_v1` permanece intacto, incluindo seu executável, protegido por hash na referência desta versão.

As mesmas três edições Standard gratuitas Quaternius são CC0; incluem o traje, a cabeça derivada do Superhero Male e a biblioteca de animações. A roupa, capa, cabelo/faixa e armas próprios não passam automaticamente a CC0. Créditos, fontes e as três licenças originais acompanham o ZIP. Nenhum material Source pago foi usado. Origem detalhada em [QUATERNIUS_FANTASY_TESTE.md](QUATERNIUS_FANTASY_TESTE.md) e `CREDITOS.txt`/`provenance.json` dos assets novos.

O pacote tem diretório próprio `nono_veu_senu_quaternius_v2`, sem SaveStore, campanha ou concessão permanente de equipamentos. Testes de cena usam `-- --qa`; capturas do executável ficam em `user://qa/`. Barco, nado, campanha, NPCs e todas as habilidades adicionais não foram migrados para esta apresentação. Figurino, joelhos, capa, empunhadura e peso dos novos golpes ainda dependem da avaliação do jogador. Nenhum commit/push/merge feito.

A revisão de capa/cabelo pedida depois desta avaliação está em [SENU_QUATERNIUS_V3.md](SENU_QUATERNIUS_V3.md). Esta fonte e seu executável permanecem preservados; atalho próprio TESTAR_SENU_QUATERNIUS_V2.cmd.
