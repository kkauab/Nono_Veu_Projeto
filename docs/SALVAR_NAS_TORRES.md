# Progresso ancorado nas torres

O arquivo da jornada só é gravado quando Senu interage com uma torre de salvamento. Essa interação continua restaurando vida e cargas de bálsamo e renovando os inimigos comuns. Chefes já vencidos permanecem vencidos no estado ancorado.

Coletar objetos, XP ou óbolos, aceitar ou concluir missões, comprar itens, aprender habilidades, resolver mecanismos e terminar a abertura atualizam a sessão em memória. Esses eventos não escrevem o arquivo de progresso. Para conservar as mudanças entre sessões, medite numa torre.

**Sair** e fechar a janela encerram a partida sem salvar. O próximo carregamento usa a última torre. A função legada `save_and_quit()` foi mantida para compatibilidade, mas segue o mesmo caminho de saída sem gravação.

Ao começar uma nova jornada, o último progresso ancorado é arquivado e o novo mundo começa em memória. O slot anterior continua intacto até a primeira torre da nova jornada. O arquivo de segurança copia os dados que estavam no disco, sem transformar mudanças não salvas da sessão anterior em um salvamento.

Se uma torre não puder gravar o arquivo, não há cura, recarga nem renovação de inimigos, e o ponto anterior é preservado.

## Meditar: o menu da torre (fase 2, 15/12/2026)

Meditar grava, cura e renova como antes; depois Senu põe a mão no totem e abre o menu translúcido: **Árvore**, **Forja**, **Banho de Maria** e **Levantar**. Aprender emanações, temperar a arma e o banho só funcionam assim; fora da torre a árvore só deixa olhar ("Aprenda meditando numa torre"). Ao levantar (Esc, Levantar ou fechar o caderno aberto pela torre), se algo mudou desde a gravação da meditação, a torre grava de novo pela mesma transação.

- Forja: +1 a +4 por arma (`forge`, por ID), +10% do dano base por nível somado só à arma na mão; custa 60/120/200/300 óbolos.
- Banho de Maria: devolve todos os Nous gastos e limpa a árvore; custa 50 × (banhos + 1) óbolos, no máximo 300 (`respecs`).

## A sombra de Senu — a única exceção

Morrer põe os Nous e óbolos não gastos numa sombra no último chão firme (dentro de casa, na porta; no mar, no píer de onde o barco saiu). Tocá-la devolve tudo; morrer de novo antes apaga a sombra antiga. XP e nível não mudam.

A morte e a coleta gravam no disco **só** `fragments`, `coins` e `shade`, calculados a partir do registro ancorado no disco, nunca dos ganhos não salvos da sessão: pegar um Nous, morrer e recarregar não duplica nada. A sessão faz a mesma conta com os seus valores. A escrita é atômica (`.tmp` + `.bak`) e só acontece quando a jornada da sessão é a do disco (carregada de lá ou já ancorada numa torre).

## Implementação

- `world._save()` sincroniza a arma equipada e o estado da sessão; não realiza entrada ou saída de arquivo.
- `world._persist_progress()` grava o estado e só é chamado pela transação de descanso da torre.
- `world.has_unsaved_progress()` informa se a sessão difere da última ancoragem.
- `world.quit_without_save()` encerra a partida. O fechamento da janela usa essa mesma função.
- `DemoSaveStore.save_progress()` continua disponível como API de serialização e nos testes isolados; nenhum outro evento do jogo a chama diretamente.
- `DemoSaveStore.rewrite_shade_fields(change)` lê o registro gravado, deixa `change` alterar só os três campos da sombra e grava; `death_shade.gd` a usa na morte e na coleta e atualiza `_last_anchored_data`.
- `world.tower_overlay_closed()` (chamado pelo HUD ao fechar o menu) regrava pela transação da torre se `has_unsaved_progress()`.
- Campos novos do save (VERSION continua 1): `forge` `{}`, `respecs` `0`, `shade` `null` ou `{x, y, room, fragments, coins}`; saves antigos recebem os padrões ao carregar.

Os testes `tests/tower_only_save_test.gd` e `tests/tower_phase2_test.gd` (este confere os bytes da escrita da sombra e o cenário de duplicação) verificam os bytes do arquivo antes e depois de compras, habilidades, coletas, saídas e novas jornadas, além do descanso, do menu e da renovação dos inimigos. Todos os arquivos de teste ficam em uma pasta exclusiva de `user://qa`.
