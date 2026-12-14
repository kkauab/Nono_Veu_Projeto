# HUD minimalista e caderno de missões

Aplicado na versão principal `D:\Nono_Veu`.

## Interface durante a partida

O símbolo solar, as letras serifadas, o ouro envelhecido e o fundo escuro preservam a identidade de O Nono Véu. Os painéis grandes e as molduras duplas saíram da interface de exploração. Vida usa uma faixa vermelha; a linha fina abaixo continua mostrando XP, sem criar uma barra de energia inexistente no jogo. Vida numérica, nível, óbolos, Nous, arma, poderes e bálsamos permanecem disponíveis.

Somente o nome da área fica no alto à direita, com um pequeno marcador vertical. O objetivo da jornada e os selos ficam em Missões no caderno, sem acompanhamento fixo no HUD. Avisos de interação e mensagens temporárias têm borda simples. A faixa de comandos de movimento foi removida, inclusive a antiga opção que poderia reativá-la. Os comandos podem ser consultados no menu de pausa.

## Caderno

**N** abre e fecha o caderno; ele também está na pausa. As páginas ficam sobre couro escuro e papiro claro. À esquerda, a seção Principais registra a travessia pelo Porto e a seção Secundárias reúne os pedidos conhecidos dos moradores. À direita, o conteúdo da missão selecionada flui com rolagem: nome, morador, próximo passo, anotação, objetivos e recompensa quando houver. Mouse, setas e rolagem permitem consultar páginas longas. Os marcadores refletem os itens, lugares visitados e conclusões reais do save.

As abas abrem Missões, Mapa, Inventário e Emanações. **Esc / Voltar** segue a navegação do HUD. Ler ou trocar uma página não conclui missões nem concede recompensas. Uma partida sem pedidos conhecidos mostra orientação em páginas vazias.

Textos são controles nativos do Godot e usam o tamanho final da janela, sem ampliar letras rasterizadas em baixa resolução. Fundo ilustrado e texto são separados. As capturas de conferência incluem 960×540 e 1280×720.

## Arquivos

- `scripts/ui/game_hud_v6.gd`: HUD e integração do menu existente.
- `scripts/ui/quest_journal_book.gd`: páginas, seleção e visualização do progresso.
- `assets/ui/quest_journal_v1.png`: fundo de couro e papiro criado com ImageGen.
- `assets/ui/hud_journal.svg`: ícone do caderno no estilo dos demais ícones.
- `tests/journal_book_test.gd`: navegação, estados e legibilidade por tamanho.
- `tests/hud_minimal_preview.gd`: capturas do jogo usando somente progresso de QA.

Testes de referência: HUD, caderno, missões dos NPCs e árvore de habilidades. A conferência visual é necessária além dos testes de funcionamento.

## Conversas na exploração

Conversas comuns usam balões junto ao personagem que fala, com até quatro linhas por trecho. E, Espaço, Enter ou o botão Continuar avançam; Esc fecha. O nome fica separado da fala; ações narradas e anotações usam cartões sem apontar para um falante. A abertura mantém sua encenação e inscrições continuam no leitor de textos.

## HUD hermético compacto (13/12/2026)

Durante a exploração, só dois grupos ficam fixos na tela; o resto aparece quando muda (`scripts/ui/game_hud_v6.gd`, `_tick_hud`).

- **Alto à esquerda:** o sol hermético mostra o nível no centro, e o anel em volta é o XP. Ao lado fica a barra de vida, com contorno escuro e rastro claro que escorre 0,45 s depois do golpe. O nome e o título do Senu saíram do HUD e ficam no caderno.
- **Números:** vida em números, óbolos e Nous aparecem por cerca de 3 s quando mudam. Com vida abaixo de 35%, os números ficam sempre visíveis.
- **Lugar:** um letreiro centralizado aparece por 4 s ao entrar numa área ou casa. Não há mais rótulo fixo no canto.
- **Embaixo à esquerda:** a arma é um ícone com tecla Q e recarga em varredura com segundos. O Selo de Mercúrio (C) ganha o próprio ícone. O nome da arma aparece por 3 s ao trocar, e um brilho avisa quando a recarga termina. Os bálsamos continuam acima.
- **Perigo:** abaixo de 25% de vida, as bordas da tela pulsam em vermelho.
- As cantoneiras douradas dos quatro cantos foram removidas.
