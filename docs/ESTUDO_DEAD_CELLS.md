# Dead Cells — referência de animação e resposta

Estudo de 01/11/2026 para Kauã. Pesquisa documental; nenhuma alteração no jogo ou demonstração produzida nesta tarefa.

## Método confirmado pelos criadores

Thomas Vasseur descreve personagens construídos e animados em 3D, depois exportados quadro a quadro para PNG, com mapas de normais para iluminação. A renderização pequena, sem antialiasing e com sombreamento estilizado produz a aparência pixelada. Os ataques partem de poucas poses essenciais e tempos deliberados; efeitos completam o movimento. O fluxo permite revisar poses, equipamentos e tempos rapidamente. O autor também relata tremulação de pixels: a conversão não garante acabamento automático. [Relato do artista, 2018](https://www.gamedeveloper.com/production/art-design-deep-dive-using-a-3d-pipeline-for-2d-animation-in-i-dead-cells-i-).

Na apresentação de Sébastien Bénard, os controles procuram interpretar a intenção do jogador: tolerância nos saltos, auxílio ao alcançar plataformas, liberdade para virar e assistência de mira. São soluções documentadas para a perspectiva lateral; os slides não fornecem durações exatas de todas as tolerâncias. [Slides da GDC, 2019](https://media.gdcvault.com/gdc2019/presentations/Benard-Sebastian-DeepCells.pdf).

Em entrevista, a equipe explica o peso dos impactos pela combinação de pausas muito breves, desaceleração, partículas e som, com referências em jogos de luta. As armas são revistas repetidamente até terem sensações distintas. Os exemplos numéricos publicados em 2017 descrevem aquela fase de desenvolvimento, não um contrato de todas as versões. [Entrevista com Motion Twin, 2017](https://www.gamedeveloper.com/design/designing-each-of-the-50-weapons-in-i-dead-cells-i-to-feel-distinctive).

Bénard também disponibiliza uma demonstração didática em que efeitos podem ser ligados e desligados individualmente. Ela ajuda a estudar a contribuição de cada detalhe; não é o código de Dead Cells. [Game feel demo](https://deepnight.net/games/game-feel/).

## Interpretação para O Nono Véu

As propostas abaixo são adaptações nossas, ainda sem protótipo ou validação artística.

O método de produção pode beneficiar Senu: um corpo articulado permite coordenar mão, Khopesh, tronco e apoio dos pés, e gerar vistas consistentes. Entretanto, o nosso jogo precisa de oito direções isométricas, enquanto a referência é lateral. Cada vista terá de preservar rosto, roupa, silhueta e legibilidade da arma em tamanho real.

Há duas opções diferentes de apresentação:

| Opção | Como chega à tela | O que avaliar |
|---|---|---|
| 3D exportado para sprites | Modelo usado na produção; jogo apresenta quadros 2D, seguindo o princípio documentado de Dead Cells. | Qualidade dos pixels, espaço dos atlas, quantidade de vistas e facilidade de retocar. |
| 3D renderizado durante o jogo | Modelo animado em câmera ortográfica, apresentado no mundo 2D por uma textura. | Misturas de movimento, tremulação, iluminação, custo no GL Compatibility e encaixe no cenário. |

O plano existente em `docs/PLANO_TESTE_SENU_3D_2D.md` começa pela segunda opção. Esta pesquisa não altera aquele plano nem constitui escolha de tecnologia. Para investigar especificamente o método de Dead Cells, vale incluir uma amostra exportada em sprites na comparação antes de ampliar a produção.

## O que a primeira amostra deve provar

1. **Identidade:** o mesmo Senu, com suas proporções, roupa e paleta, reconhecível no mapa.
2. **Corrida:** contato, compressão, impulso e passagem dos pés; passada compatível com a distância percorrida; viradas sem troca arbitrária da fase do ciclo.
3. **Golpe:** apoio, preparação, giro de quadril/tronco, contato e recuperação; cabo preso à mão; dano alinhado ao contato visual.
4. **Ritmo:** poses essenciais legíveis e passagens rápidas onde convém. Mais quadros, isoladamente, não são um critério de qualidade.
5. **Resposta:** medir comando até reação visível e distinguir espera de regra do combate de atraso introduzido pela apresentação.
6. **Impacto:** comparar o mesmo ataque com e sem efeitos e som. Ajustar pausa, rastro e reação do alvo para reforçar o acerto sem encobrir a ação.
7. **Integração:** pixels nítidos, pivô nos pés, sombra, oclusão e contraste com o piso; avaliar à escala real e em velocidade normal.

Primeiro perfil e diagonal frontal, repouso/corrida e um golpe com Khopesh. Após a qualidade dessas amostras, avaliar oito direções e outras armas. Para uma comparação de apresentação, manter os mesmos tempos e alcances de combate; mudanças de controle e balanceamento devem ser avaliadas separadamente.

## Limites deste estudo

Foram lidos relatos do artista, entrevista com os desenvolvedores e slides do designer. Não houve medição de uma versão instalada de Dead Cells, inspeção de seu código, produção de modelo ou teste no Godot. A descrição de luz e conversão refere-se ao método publicado, não a uma auditoria de todas as atualizações do jogo. Arte e código locais existentes foram preservados.
