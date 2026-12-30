# Estado atual — O Nono Véu
Atualizado em 2026-12-30; base principal neste computador: `D:\Nono_Veu`; Gustavo usa `A:\nono veu`.
Este arquivo é só o resumo: até 40 linhas de no máximo 300 caracteres. Os detalhes ficam em `docs/estado/`; abra apenas o da área em que for mexer e registre o detalhe novo lá.

## Onde está cada detalhe
- [Interface](estado/interface.md): tela inicial, abertura, caderno, HUD, ícones, avisos e letra.
- [Senu e combate](estado/senu_combate.md): armas, inscrições, mira, capa, remo, Porteiro e ritmo dos inimigos.
- [Personagens](estado/personagens.md): moradores, retratos, poses e inimigos do porto.
- [Mundo](estado/mundo.md): Porto, Catacumbas, ilhas, mar, interiores, músicas, dia e noite.
- [Torres e progressão](estado/torres_progressao.md): save, viagem, Forja, árvore e Ren.
- [Objetos 3D](estado/objetos_3d.md): barcos, bairros, puzzles, animais, portões e móveis.
- [Entrega e testes](estado/entrega_testes.md): instalador, integração, agentes, resultados e falhas conhecidas.

## Funciona hoje
- Tela inicial "o véu", abertura em teatro de sombras, HUD compacto e caderno com inventário, mapa, missões e ficha do Senu.
- Porto com 33 setores, três puzzles de selos, nove interiores, missões, comércio, barco e ilhas; terra firme ao norte só visual.
- Catacumbas do Eco, entrega 1 (Gustavo): segundo mapa jogável, sem chefe.
- Senu com Khopesh, Adagas e Chave-Lança; famílias de armas, inscrições e mira nova.
- Porteiro com luta nova em duas fases (28/12).
- Só torres gravam a jornada; a morte grava apenas `fragments`, `coins` e `shade`. Viagem entre torres já meditadas e árvore de 73 nós em tela própria.
- Dia e noite, rotina dos moradores, criaturas noturnas e músicas por bairro.
- Arte 3D+2D ligada em Senu, moradores, inimigos, 14 bairros, barcos, animais e móveis; as chaves para voltar ao antigo estão no documento de cada área.
- Entrega Windows 0.2.0-demo (30/12): caminho em `build/ULTIMA_ENTREGA.txt`, processo em `docs/DISTRIBUICAO_WINDOWS.md`. A cada mudança do jogo na `main`, o GitHub gera e publica outra em Releases.

## Pendências e cuidados
- Falta avaliar jogando: luta do Porteiro, toque e menu da torre, sombra da morte, Galeria dos Nomes e leitura do caderno e dos balões. Falta testar o instalador em outro PC.
- Catacumbas: faltam o Sheut, os enigmas, as Irmãs do Eco, a arte própria e a página do mapa.
- Faltam campanha e arsenal completos, relíquias, gamepad, vozes finais e exploração e puzzles nos espaços novos do Porto.
- Falhas de teste conhecidas: `portrait_dialogue_integration_test`, `tower_phase2_test`, `enemy_v9_balance_test` (38 de 85) e `title_menu_test` sob carga. Motivos em [Entrega e testes](estado/entrega_testes.md) e [Senu e combate](estado/senu_combate.md).
- Retratos dos moradores divergem da v3; o Caravaneiro usa o do cervejeiro. Moradores não enxergam fixtures e estelas das ilhas.
- Aviso ao Gustavo: `interior_light.gd` mudou em 22/12, a pedido do Kauã; detalhe em [Mundo](estado/mundo.md).
- Depois de copiar arte para `assets/`, rode `--import`. README e históricos ainda citam regras antigas de autosave.

## Próximos passos
1. Jogar pelo instalador, ZIP ou `JOGAR.cmd`, passando por Claustro, ilhas, píeres, casco e nado; meditar numa torre para gravar.
2. Avaliar a luz do cenário em `TESTAR_SENU_QUATERNIUS_V12.cmd`; Porteiro e Chave-Lança têm atalhos próprios de QA.
