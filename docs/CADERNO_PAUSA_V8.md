# Caderno de pausa — v8

O menu de pausa da versão principal agora é o caderno inteiro. Esc abre na página de Senu; as abas laterais acessam personagem, missões, mapa, inventário, configurações e saída (desde 16/12 a Árvore das Emanações tem tela própria, `scripts/ui/emanations_screen.gd`; T ou o totem a abrem). Esc fecha o caderno; na página Controles, retorna primeiro às configurações. Preferências abertas pela capa retornam à capa. N abre Missões diretamente e as abas continuam acessíveis por mouse; N fecha essa página. Missões separa a jornada principal dos pedidos secundários dos moradores.

## Senu

A página principal utiliza as texturas e o renderizador de sprites da partida (`senu_supplied_view.gd`), com a arma equipada. Não usa a ilustração de personagem gerada durante a proposta. A prévia é um ator visual sem corpo físico, grupo de jogador, dano ou acesso à gravação. Ataque, esquiva e aparo demonstram os clipes reais sem mover ou ferir o personagem no mundo.

Atributos são números reais da sessão: vida máxima, dano da arma com os bônus atuais, velocidade e proteção de Pele de Alabastro quando aprendida. O equipamento exibido corresponde ao que Senu está usando; não há escudos ou acessórios fictícios para preencher o esboço.

## Inventário

Slots selecionáveis e filtros para Todos, Armas, Itens, Fragmentos e Chaves. A página lista armas descobertas, compras reais, cargas, objetos de missão ainda não entregues, selos e Nous disponíveis. Selecionar mostra imagem, descrição, estatísticas e situação do item. Armas podem ser equipadas; melhorias passivas são identificadas como ativas. Slots vazios não representam itens não encontrados.

Imagens de armas vêm dos cels de equipamento do próprio Senu (`senu_shared_v6.png`); objetos reutilizam os sprites do cenário. Não foram criados novos desenhos de equipamentos. A página não adiciona armas ou funções de descarte inexistentes no jogo.

## Emanações

> Histórico: desde 16/12/2026 a árvore não é mais página do caderno; veja a tela própria em `scripts/ui/emanations_screen.gd` e `docs/DECISIONS.md`.

Selecionar um dos 13 nós mostra seu efeito, custo e requisitos. Para aprender, é necessário manter o botão pressionado por **1,5 segundo**, com mouse ou Enter/Espaço. Soltar, mudar de nó ou sair da página cancela. Requisitos e saldo são verificados durante a confirmação; uma pressão longa conclui no máximo uma compra. O efeito entra em vigor na sessão imediatamente.

## Configurações e progresso

Controles é uma página dentro de Configurações. A pausa não tem opção Salvar nem Salvar e sair. Sair e fechar a janela não gravam a jornada. Coletas, compras, melhorias e missões continuam em memória; **somente a interação com uma torre de salvamento grava progresso**. Preferências de janela e taxa de quadros são independentes do save da jornada.

Regras e compatibilidade de gravação estão em [SALVAR_NAS_TORRES.md](SALVAR_NAS_TORRES.md). O último arquivo ancorado e os backups existentes são preservados ao criar uma jornada nova até que sua primeira torre seja usada.

## Conferência

- `pause_notebook_test.gd`: navegação das páginas, prévia isolada e retorno à capa/jogo.
- `inventory_book_test.gd`: conteúdo real, bônus, filtros e sprites.
- `skill_book_test.gd` e `skill_book_integration_test.gd`: duração, cancelamento, débito único, efeitos e eventos reais de mouse/teclado.
- `tower_only_save_test.gd` e `enemy_respawn_test.gd`: bytes do arquivo e descanso nas torres.
- `pause_notebook_preview.gd`: capturas das páginas em 1280×720 e do inventário em 960×540, somente com dados de QA.

O mapa usa os contornos reais das áreas visitadas e conexões abertas, com miniaturas do atlas como marcos. As abas não revelam segredos ou concedem progresso por leitura.

Os textos respeitam a área interna do papel, com margens livres dos ornamentos e palavras inteiras. Lista e detalhes de Missões usam rolagem independente; as abas e o fechamento ficam acima das páginas incorporadas.

## Revisão visual "tinta e lacre" (13/12/2026)

Tudo o que fica sobre o papel passou a ser tinta, em `scripts/ui/notebook_style.gd`. Os blocos escuros de interface saíram do papiro.

- **Botões:** moldura de tinta sobre o papiro (`ink`). A ação principal de cada página é um lacre ocre (`seal`): Continuar jornada, Mantenha pressionado e Equipar. A opção escolhida, como o filtro ativo, usa `quiet`.
- **Abas:** fitas de linho tingido presas sob a capa, uma cor por seção. A aba ativa sai mais para fora, e o mouse puxa a fita um pouco. Nomes dos nós (`NotebookTab_*`) e áreas de clique foram mantidos.
- **Fundo:** o mundo pausado aparece escurecido, com vinheta, no lugar do azul chapado com cantoneiras.
- **Senu:** a figura do Senu e os botões Ataque/Esquiva/Aparar saíram da página do personagem (pedido do Kauã); a citação e os atributos ocupam a folha, com pontilhado até o valor. `senu_notebook_preview.gd` ficou sem uso.
- **Árvore:** a Emanação aprendida aparece como medalha de ouro; a disponível, como anel de lacre; a bloqueada fica apagada. Corrigido o plural "1 Fragmento de Nous".
- **Inventário e mapa:** as casas do inventário viraram papel mais fundo com moldura de tinta, e os símbolos dourados foram tingidos de tinta. O mapa ficou com aguada sobre o papiro, números em tinta e lugar escolhido em lacre.
- **Missões:** linhas mais baixas. A recompensa da missão aberta cabe sem rolar.

Capturas de antes e depois estão em `qa/caderno_tinta/`. Testes aprovados: layout 8252, pausa 21, navegação 16, inventário 26, árvore 13, árvore integrada 16, missões 39 e HUD 20. A árvore integrada falhou uma vez em 5 de 16 sob carga e passou em duas execuções seguidas; com o arquivo antigo, também passou.

**Virada de folha (13/12/2026):** ao trocar de aba, a folha antiga dobra sobre a lombada e pousa do outro lado em 0,46 s, com sombra e um farfalhar de papel gerado em código (`scripts/ui/notebook_page_turn.gd`). A direção segue a ordem das fitas: para baixo, a folha vira para a esquerda; para cima, volta. A animação só desenha, sem bloquear cliques, e não roda sem janela (testes headless).

**Carta do mapa (13/12/2026):** a carta mostra só o Porto, maior. As ilhas viram setas com nome na borda de baixo e só entram na carta quando Senu está numa delas, no mar, ou quando uma ilha é escolhida. O mar ganhou ondas de tinta, e os lugares viraram aguadas com número simples. O lugar escolhido aparece em lacre, com o nome numa faixa de papel, e há uma rosa dos ventos. Lugares sabidos e ainda não visitados aparecem tracejados. As miniaturas e os discos pretos de número saíram. Nas capturas de QA, `hud.page_turn_enabled = false` desliga a virada de folha.

**Carta em tela cheia (13/12/2026):** a tecla M desdobra a Carta das Margens fora do caderno (`scripts/ui/port_chart.gd`, modo `chart` do HUD). A aba Mapa também abre a carta pelo botão "Desdobrar a carta", e Esc devolve para onde o jogador estava. O pergaminho abre em três painéis com vincos. A roda do mouse e +/− aproximam, arrastar ou WASD movem, e Espaço volta a Senu. Os lugares visitados têm hachura de pena e o nome escrito quando cabe; senão, mostram o número. A carta mostra só o que Senu pisou e, com o mapa da loja, contornos tracejados. Por decisão do Kauã, não há porcentagem de completude nem marcação de segredos: a descoberta fica com o jogador.

**Fitas em pixel art (15/12/2026):** os ícones das fitas trocaram o traço vetorial por glifos de linho claro no mesmo estilo dos ícones v1 (ankh, papiro, mapa, árvore, bolsa, roda e porta), em múltiplo inteiro de 24 px. O custo das Emanações mostra o cristal de Nous e a Chave-Lança ganhou ícone v1 no inventário e na página do Senu. Detalhes em `docs/ICONES_V1.md`.
