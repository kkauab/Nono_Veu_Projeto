# Senu/Quaternius v4 — capa lateral e cortes de adagas

02/11/2026. Kauã pediu a capa lateral sobre um dos ombros e relatou um golpe comum das adagas que parecia animar uma vez, apesar de registrar dois acertos. Confirmou que a mudança da capa deve ocorrer no modelo 3D do teste, usando o sprite enviado como referência. O sprite 2D original permanece preservado.

## Mudanças

- Capa reunida no ombro esquerdo, sob a ombreira, com a clavícula esquerda como ponto de fixação. O braço da Khopesh e a maior parte das costas ficam livres. Pintura/bordados e flexibilidade da v3 conservados; a simulação do tecido foi refeita para a posição lateral.
- O golpe comum das adagas foi refeito com dois movimentos próprios: corte direito em 0,075 s e corte esquerdo em 0,17 s. Preparação, passagem e recuperação têm trajetórias contínuas; o corpo não é espelhado bruscamente no meio do golpe.
- O pesado coordena as duas mãos em um único corte composto, mantendo seu contato em 0,24 s. A mão esquerda fecha para segurar a adaga durante a ação.
- Rastros discretos acompanham as posições reais das pontas das lâminas. São desenhados igualmente no 3D ao vivo e nos sprites, podem ser desligados com X e não aplicam dano. A lupa mostra as poses sem esses rastros para permitir conferir os braços.
- O alvo indica corte 1/2 ou 2/2 ao receber os contatos do ataque comum.

## O que causava a diferença

As regras das adagas já preveem dois contatos por comando J, com dano 10 + 10. A animação anterior comprimia duas amostras de Sword_Attack, refletindo a segunda pose inteira; isso dificultava enxergar os dois cortes e causava transições bruscas. A correção concentra-se na apresentação: mantém a duração de 0,29 s, os dois instantes reais de contato, dano, alcance e cadência. Um comando continua sendo uma sequência dupla, agora com os dois movimentos visíveis. O pesado permanece com um contato de 17 sem bônus/habilidades.

`SenuPlayer`, os recursos das armas e os tempos do jogo não foram editados. A subclasse de teste contabiliza ações aceitas somente para verificar que um J não dispara duas sequências. Trocar A/B/C ou avançar a animação não concede acertos.

## Testar

Abra `TESTAR_SENU_QUATERNIUS.cmd`. Tab seleciona as Adagas; J faz direita/esquerda, F é o pesado e Q mantém o Passo de Sombra. WASD/setas apontam para oito direções, Shift corre e Espaço esquiva. 1/2/3 alternam o Senu 2D original, o 3D atualizado e os sprites atualizados. X desliga os efeitos e deixa a animação corporal mais fácil de avaliar. V percorre as três armas.

O executável/ZIP independente fica em `build/senu_quaternius_v4/`. A v3 permanece em `TESTAR_SENU_QUATERNIUS_V3.cmd`. A campanha, o modelo anterior e o sprite fornecido não foram substituídos.

## Verificação e fontes

`qa/senu_quaternius_v4/` contém o sprite de referência, capturas das oito vistas, poses direita/esquerda, trajetórias das lâminas, contatos reais, comparação antes/depois e registros de integridade. Resultados finais em `motion_checks.json`, `dagger_contacts.json`, `input_and_atlas.json`, `package_manifest.json` e `validation.json`.

A comparação protege os 50 clipes de corpo anteriores que não são os dois golpes de adagas refeitos. Os novos golpes são verificados pela trajetória das duas mãos, ausência de saltos e correspondência dos dois contatos a um único J. A capa é conferida pela fixação e pelos vértices do arquivo realmente exportado. Pose/empunhadura e a leitura artística final seguem sujeitos à avaliação de Kauã.

Fonte nova em `blender/personagens/senu_quaternius_v4/senu.blend`; produtor `tools/blender/senu_quaternius_v4/build.py`; modelo/folhas em `assets/models/senu_quaternius_v4/`. O produtor reaproveita o solucionador de tecido da v3 com os parâmetros da clavícula esquerda. O cabelo e o restante do figurino da v3 foram conservados. Os 65 ossos humanos e 12 segmentos do tecido totalizam os mesmos 77 ossos; 52 clipes.

Testes de cena usam `-- --qa`; o pacote tem diretório próprio `nono_veu_senu_quaternius_v4`, sem SaveStore ou campanha. Créditos/fontes e as três licenças Standard gratuitas CC0 acompanham o ZIP. Modificações de figurino e armas próprias não alteram a licença do conteúdo próprio do jogo. Nenhum commit/push/merge feito.

## Resultados finais

- Movimento/modelo: 658/658 verificações aprovadas. Cinquenta clipes anteriores comparados nos 65 ossos humanos; os dois golpes de adagas refeitos avaliados separadamente. Seiscentas amostras de ações/vistas sem cortes nas bordas.
- Continuidade das mãos: maior deslocamento entre amostras de 0,01 s de 0.145 unidade, com movimentos dianteiros separados das lâminas direita/esquerda; sem a transição brusca de preparação detectada durante o refinamento.
- Teclado/contatos: 218/218 aprovadas; 24 casos (A/B/C × oito rumos), um J aceito uma vez, dois contatos distintos de 10, sem reiniciar a animação no segundo. Pesado com um contato de 17.
- Controles/folhas: 1291/1291 aprovadas. Atlas C com 5.584 quadros: 1.760 Khopesh, 1.720 Adagas e 2.104 Chave-Lança; os dois contatos e as poses de passagem têm quadros explícitos.
- Integridade: 21 arquivos/fontes anteriores protegidos, 31807 vértices com pesos normalizados, 34 peças de equipamento nas mãos corretas, 105 dependências/configurações congeladas e EXE/ZIP/licenças verificados. A capa exportada tem fixação clavicle_l e seus vértices de referência ficam do lado esquerdo.
- Vídeo antes_depois_adagas.avi: 722 quadros a 60 FPS, cerca de 12 s, quatro rumos antes/depois, sem efeitos e com entrada externa desativada durante a captura. Oito ações aceitas e dezesseis contatos reais.
- Não foi repetido o benchmark de desempenho geral. A avaliação artística final do caimento, empunhadura e legibilidade cabe ao jogador.
