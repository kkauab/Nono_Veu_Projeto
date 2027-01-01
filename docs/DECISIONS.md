# Decisões vigentes — O Nono Véu
Consolidação em 2026-10-29. Registra escolhas duradouras; andamento fica em [STATUS.md](STATUS.md).

## Documentação e contexto
- AGENTS é o ponto de entrada curto; STATUS contém somente estado, pendências e próximos passos. Abrir documentos específicos conforme a tarefa, sem carregar todos os históricos.
- O [GDD completo](O_NONO_VEU_GDD.md) permanece intacto como referência de design/narrativa, com propostas e conteúdo futuro. Sua antiga exigência de leitura integral não faz parte do fluxo atual; consultar seções pertinentes.
- Instruções atuais do usuário orientam o trabalho. Código e verificações confirmam o que existe; não apresentar planos do GDD como funcionalidades prontas.
- `DECISOES.md` e `PROGRESSO.md` preservam o histórico inicial. Trechos antigos do README sobre autosave/“salvar e sair” foram superados pelas regras abaixo.

## Projeto e colaboração
- A entrega principal fica em `D:\Nono_Veu` na máquina do Kauã e em `A:\nono veu` na do Gustavo. Worktrees são áreas de trabalho distintas; integrar somente mudanças pertinentes após conferir a versão principal e preservar alterações de terceiros.
- Godot 4.7/GDScript, GL Compatibility e apresentação 2D isométrica. O mundo renderiza em 640×360; a interface usa a janela e fontes no tamanho final para manter legibilidade.
- `port_demo.gd` coordena; comportamento específico pertence aos módulos. Definições de armas são recursos; desbloqueios, equipamento e progressão pertencem ao estado da jornada.
- O fluxo de colaboração e as zonas de Kauã/Gustavo estão em [COLABORACAO.md](COLABORACAO.md); esta documentação não autoriza operações Git por si só.

## Direção visual e diálogo
- Preservar os modelos de sprites existentes, inclusive Senu nas duas armas e na prévia do caderno. Referências visuais orientam a composição, sem acrescentar equipamentos ou estatísticas fictícias.
- Fontes editáveis no Pixelorama e exports no Godot; nearest para sprites. No piso 2:1, base, sombra, colisão e profundidade devem representar o mesmo contato físico; interiores atuais usam o atlas v4.
- Abertura obrigatória ao iniciar nova jornada, com opção de pular segurando Espaço continuamente por 3 s. Retratos sem fundo, atrás da caixa; apenas o falante anima, com atuação independente da digitação. Ver [sistema de diálogo](SISTEMA_DIALOGO_RETRATOS.md).
- Reutilizar o padrão documentado de morte, fragmentos e moedas ao criar efeitos compatíveis: [guia](GUIA_ANIMACOES_REUTILIZAVEIS.md).
- O chão usa a mesma família de cores das construções (madeiras, arenito ocre/oliva, areia, dourado; cinzas frios só na cripta) e é uma textura contínua por tema, sem borda por tile: ver [chão v8](MUNDO_CHAO_V8.md).

## Interface e progressão
- A pausa inteira é um caderno; página inicial mostra Senu. Inventário usa slots selecionáveis e prévia com descrição/estatísticas reais. Controles ficam dentro de Configurações; saída não oferece salvar. Ver [caderno v8](CADERNO_PAUSA_V8.md).
- A árvore contém 13 nós; seleção mostra detalhes e aprender exige pressão contínua de 1,5 s. Cancelar não cobra; concluir compra uma única vez após validar saldo/requisitos.
- **Ícones v1 (15/12/2026, Kauã):** inventário e árvore usam pixel art desenhada para a interface (`assets/ui/icones_v1/`), não mais recortes do sprite da mão de Senu nem SVGs. Cada objeto tem ícone próprio; os ícones só crescem em múltiplos inteiros. Ver [ícones v1](ICONES_V1.md).
- Só a interação com torres grava a jornada. Coletas, compras, missões, habilidades e puzzles atualizam a sessão; sair/fechar não salva. Descanso bem-sucedido restaura vida/cargas e renova inimigos comuns, preservando chefes vencidos no estado ancorado.
- Nova jornada arquiva o último progresso em disco e mantém o slot anterior até sua primeira torre. Preservar IDs e migração de saves; nunca converter alterações não salvas em backup persistente. Ver [persistência](SALVAR_NAS_TORRES.md).

## Áudio e Música
- Sons ambientes e instrumentais são sintetizados em Python puro determinístico (sem dependências externas), com loops contínuos marcados por blocos `smpl` no cabeçalho WAV.
- O sistema `VeilAmbient` orquestra o vento do porto e a aproximação de templos no bus `Ambiente`. Músicos de rua usam `AudioStreamPlayer2D` com atenuação espacial no bus `Musica`.
- Cada setor tem um perfil em `ambient_profiles.gd` (leito sonoro, vento, zumbido sagrado e luz por `CanvasModulate` no mundo, sem afetar o HUD). O zumbido toca só nos lugares sagrados; no barco valem os perfis de mar.

## Mundo, fauna e moradores
- Áreas novas (Claustro, Ilha do Íbis, Recife) vivem em módulos próprios (`cloister*.gd`, `far_isles*.gd`). Suas interações reaproveitam o tipo `isle_altar`, sem tocar `port_demo.gd`. O progresso vai em `collected` com ids próprios, sem campo novo no save. Recompensas não dão Nous.
- Poleiros de aves ficam presos a uma peça real do cenário, com a altura medida na arte; sem a peça, o poleiro é desligado. Aves e animais usam escala 1 e pivô nos pés. A leitura de ameaça de Senu fica em `fauna_threat.gd`.
- Moradores usam a folha v3 do Kauã. Aparências além das 12 dela ficam numa folha nossa (`townsfolk_v3_extra.png`), sem editar o binário do Kauã.
- Perigos do mar (crocodilos) não são inimigos do porto: módulo próprio (`sea_beasts.gd`), fora do grupo "enemies" e sem tocar `enemy.gd`. A água em volta dos píeres é segura para embarcar e atracar.
- Senu na água: controles de combate desligados e corpo movido pelo módulo do mar, preso pelas mesmas bordas que seguram o barco; `player.gd` não muda. Escadas só em chão alcançável com todos os portões fechados (santuário e píeres), para o mar não pular puzzle, atalho nem chefe. Subindo num chão com píer, o barco vai para esse píer (ninguém fica preso numa ilha).

## Verificação
- Separar QA do progresso real: mundo com `-- --qa`, dados exclusivos em `user://qa/`. Verificar somente o escopo alterado e distinguir execução automatizada de conferência visual/humana.
- Novos resultados substituem conclusões antigas; não supor que uma suíte inteira passa por haver registros históricos. Comandos e limites: [TESTES.md](TESTES.md).

## Porteiro Sem Nome — escopo solicitado em 2026-10-30
- O Porteiro é o primeiro grande chefe de A01, na Guarita do Retorno, e não encerra o Capítulo I. Sua aparência permanece humana nas duas fases; a mudança é de comportamento e atuação. Concepts fornecidos pelo jogador orientam o visual; o pedido escrito determina narrativa/escopo.
- Preservar as quatro marcas de Iri, o relicário, os diálogos existentes e as duas rotas de memória parcial de Hori/Sabu (sino ou vitória, com cordão e conversas). A vitória não cura a Inversão nem desbloqueia habilidades avançadas do Reverso.
- Produção local com ferramentas gratuitas e recursos originais, sem APIs pagas. O jogador autorizou continuar até a integração completa e depois tornar a chave-lança jogável. Fontes/animações anteriores de Senu preservadas; a arma pesada usa fonte própria com corpo reutilizado e novas empunhaduras. Implementação e limites em [PORTEIRO_SEM_NOME.md](PORTEIRO_SEM_NOME.md).
- Direção de atuação solicitada para a estocada do Porteiro: seguir o lanceiro comum — empunhar, preparar o corpo, estocar e recuperar. Caminhada e perfil ainda exigem avaliação visual; os estudos locais v1/v2 não são arte aprovada.
- Presença do Porteiro: priorizar a qualidade da silhueta, volumes e materiais no mapa, usando os concepts do jogador. Na revisão v4, preservar o rosto/cabelo da v3, preferido explicitamente pelo jogador, junto aos refinamentos do manto e bronze.
- Golpes do Porteiro: cada um possui clipe corporal próprio e contato definido no JSON; avisos, efeitos e alcances compartilham esses dados. Reutilizar CombatFx e o pool de áudio; o ator aplica dano pelos contatos, o desenho nunca concede progresso. Caminhada usa deslocamento real e navegação existente. Oito vistas nativas têm atlas compacto e offsets que preservam os pivôs; revisão ativa v9, com fontes e ensaios anteriores separados.
- Ataques longos identificam explicitamente o agressor e o resultado da defesa. A janela base de parry permanece 0,25 s; os primeiros 0,10 s dão o desequilíbrio maior do Último Nome. Cancelar um golpe remove seus contatos, ecos, partículas e vozes próprias, sem apagar efeitos de Senu.
- Silhueta do Porteiro: ombros/cintura/pernas legíveis, túnica em abas e manto assimétrico; evitar coluna vermelha uniforme. Costas devem distinguir cabelo/nuca/gola e mostrar manto sobre o dorso, com braços/arma em profundidades separadas. Placas pendem ao longo do cinto, sem barra lateral. Preservar rosto v3 e densidade/pivô; fontes anteriores ficam separadas para comparação. Exports antigos só são reutilizados após comprovar igualdade dos pixels nativos.
- Porteiro só confirma `porteiro`/`flags.boss` após a morte narrativa; `gatekeeper_reward` e `gatekeeper_key_spear` são marcadores únicos em `collected`. Vitória/recompensa/equipamento são ancorados pela próxima torre. O marcador antigo permanece; ao carregar, passa a conceder a arma `p01_chave_lanca_porteiro` em memória, sem novo pagamento. `weapon_catalog.gd` fixa os três IDs/ordem; os dois primeiros não mudam. Chave-lança usa as regras do jogador e relógio JSON para animação/contato; Último Chamado tem onda expansiva com um contato por inimigo, oclusão por cenário e cancelamento por dano/morte/cena.

## Chão, mar e mergulho — 2026-10-30
- O chão recua atrás das figuras: tons vizinhos de valor parecido, variação por manchas e juntas longe do escuro dos contornos (faixa p5–p95 de cada tema perto de 50). Madeira não se mistura em pontilhado com outro chão: termina numa viga. Detalhes em [MUNDO_CHAO_V8.md](MUNDO_CHAO_V8.md).
- No mar, **Espaço** salta do barco parado, mergulha e volta à tona; **E** sobe no barco pela água. Mergulhado, Senu não é alvo dos crocodilos. Fôlego acabando devolve Senu à tona com dano, sem morte instantânea.
- Tesouros do fundo usam IDs `dive_*` em `collected` e pagam só óbolos (nada de Nous). A camada do fundo vive em `world_stage`, a SubViewport de pixel do mundo, como os atores. Detalhes em [MUNDO_BARCO_ILHA.md](MUNDO_BARCO_ILHA.md).

## Senu — base de animação aprovada em 02/11/2026

- Kauã aprovou a qualidade das animações do Ranger Quaternius. Preservar essa amostra versionada como referência ao adaptar o personagem para o figurino de Senu e seu arsenal.
- O ensaio Senu/Quaternius v2 usa a física, os contatos e os poderes de SenuPlayer; a apresentação só acompanha as ações aceitas. Oito direções e equipamentos vivem em módulos próprios do laboratório. Fontes anteriores e campanha preservadas; detalhes em [SENU_QUATERNIUS_V2.md](SENU_QUATERNIUS_V2.md).
- **HUD por contexto (13/12/2026):** na exploração, só vida/nível e arma/recargas ficam fixos; contadores, nome do lugar e nome da arma aparecem quando mudam. Dados completos ficam no caderno de pausa.
- **Descoberta sem interferência (13/12/2026, Kauã):** mapas e menus não mostram porcentagem de completude nem marcam segredos ou lugares não visitados; só o que Senu já viu (ou o que o jogador comprou, como o mapa da loja).
- **Porto 1,5× (13/12/2026, Kauã):** o mundo cresce por `PortLayout.WORLD_SCALE` sem reescrever coordenadas; construções e atores mantêm o tamanho e os interiores ficam na escala antiga. Monumentos grandes são 3D+2D envelhecidos (pedra gasta, areia, paleta v7), peças próprias por distrito; o v7 continua para as peças genéricas. Detalhes em [MAPA_AMPLIADO.md](MAPA_AMPLIADO.md).
- **Porto em terra firme (14/12/2026, Kauã):** nada de lajes sobre o mar. Distritos cercados por muro baixo em terra; o mar só na costa, na bacia do porto interno e no canal do Cais do Cobre; tanques pequenos ficam água. Detalhes em [MAPA_AMPLIADO.md](MAPA_AMPLIADO.md).
- **Sem giro nas casas (24/12/2026, Kauã):** o jogador não gira mais a sala; Z e X ficam livres e a vista é sempre a do lado 0. Substitui a decisão abaixo; a conta das vistas continua no código para os testes.
- **Giro das salas (14/12/2026, Gustavo):** dentro das casas a câmera gira com Z/X em passos de 90°, animado, e para só nos quatro lados isométricos (pixel art, colisão e profundidade certas). Lados ímpares espelham a arte; peças com frente mostram as costas; as quatro paredes têm detalhes. A vista não é salva e volta ao lado 0 ao entrar e sair. Detalhes em [MUNDO_CONSTRUCOES.md](MUNDO_CONSTRUCOES.md).
- **Casas do Mercado (15/12/2026, Gustavo):** os dois armazéns do Mercado das Cinzas abrem como Depósito das Cargas (cargas lacradas e sem dono, do registro do mercador) e Casa de Pesagem (a balança de Thoth e Maat). Quem só conversa usa o objeto `talker`, com falas em sequência que não são salvas; moradores novos sem folha antiga são sempre 3D+2D. Interação perto de uma porta não pode disputar a tecla: o santuário e a estela do Mercado foram afastados das portas, com os mesmos IDs. Detalhes em [MUNDO_CONSTRUCOES.md](MUNDO_CONSTRUCOES.md).
- **Todo armazém de distrito abre (15/12/2026, Gustavo):** Sacristia das Oferendas (Santuário da Primeira Palavra), Salgadeira da Estrada e Armazém do Cobre completam os nove interiores; cada um tem um morador 3D+2D que só conversa e um tema do próprio distrito. A pedra de meditação da partida (`hub`) saiu de diante da porta e foi para (−2; −3); o renascimento segue em `hub_spawn`. Interiores novos ficam à direita, a cada 44 tiles (x 320, 364, 408, 452, 496). Detalhes em [MUNDO_CONSTRUCOES.md](MUNDO_CONSTRUCOES.md).

## Plano de expansão — aprovado por Kauã em 15/12/2026
- Seis fases, cada uma testada sozinha antes da seguinte: 1) arte (ícones v1, aplicada); 2) torre (aplicada em 15/12/2026); 3) famílias de armas (aplicada em 15/12/2026, Gustavo); 4) inscrições, forja e tipos de dano (aplicada em 15/12/2026, Gustavo); 5) árvore maior e Ren; 6) próximos mapas. Fases 5 e 6 ainda não aplicadas.
- Oito mapas, um por véu planetário (Lua/Porto, Mercúrio, Vênus, Sol, Marte, Júpiter, Saturno, O Oitavo e o Nono). Cada mapa dá 5 Fragmentos de Nous e guarda mais 1 secreto atrás de uma habilidade de alma: cerca de 40, ou 48 com os secretos. A árvore cresce para 73 nós (sefirah 2 Nous, folha e caminho 1).
- Habilidades de alma abrem caminhos escondidos com inimigos próprios; Ren vem primeiro, no Porto. Tipos de dano: fogo de Sekhmet, sombra de Apep, água de Hapi e mente de Thoth.
- Árvore, forja (+1 a +4) e troca de build (Banho de Maria, paga em óbolos) só funcionam na torre. Ao morrer, Senu deixa no chão os Nous e os óbolos não gastos; morrer de novo antes de buscá-los perde tudo. A morte grava só essa sombra no save, exceção pedida à regra das torres, para que fechar o jogo não desfaça a perda.
- Invocações de companheiro fantasma (Sahu) chegam mais tarde; as primeiras são Sabu, Nakht, Merit e o guarda do Porto. A época é uma mescla do Egito hermético; o Reverso explica os anacronismos (Árvore da Vida, Tábua de Esmeralda).

## A torre — fase 2, aplicada em 15/12/2026 (aprovada por Kauã)
- Meditar grava/cura/renova e abre o menu translúcido da torre (Árvore, Forja, Banho de Maria, Levantar; ícone por opção, como a prévia aprovada). Levantar regrava se algo mudou. Fora da torre a árvore só mostra: "Aprenda meditando numa torre". Regras puras em `scripts/progression/tower_services.gd`; menu em `scripts/ui/tower_panel.gd`; detalhes em [SALVAR_NAS_TORRES.md](SALVAR_NAS_TORRES.md).
- Forja +1..+4 por arma: +10% do dano base por nível, só na arma na mão; 60/120/200/300 óbolos. Banho de Maria: devolve todos os Nous, 50 × (banhos + 1) óbolos até 300. Campos `forge`, `respecs`, `shade` opcionais (VERSION 1).
- Sombra de Senu (`scripts/world/death_shade.gd`): a morte e a coleta gravam só `fragments`/`coins`/`shade`, a partir do registro do disco, nunca dos ganhos da sessão.
- O totem da torre é 3D+2D (`tools/blender/monumentos_3d2d/totem.py`) em arenito, como o kit do porto: 89 px (2× Senu), base de 1,25 m, pirâmide e ankh em ouro gasto e veios dourados curtos do ankh até a altura da mão, com brilho quente contido e sem anéis no chão (escolha de Kauã, 15/12). Pivô no **centro** da base, ao contrário dos demais props (canto da frente): Senu o rodeia e o toca por qualquer lado, e a ordem de desenho fica certa dos quatro lados. Senu toca com a mão esquerda pelo sudeste ou leste, onde a câmera vê o braço; os outros lados são reserva. Clipe `tocar_totem` em atlas próprios por arma (`senu_3d2d_v1_totem_*`), sem refazer os atlas existentes.
- Desde 22/12 (escolha de Kauã) o totem aprovado é o texturizado `assets/world/bairros_3d_v1/totem_v3.png`: mesmo desenho, 89 px, mesmos veios e pivô, pedra em blocos com contorno escuro (`tower_totem.gd` USE_TEXTURED); `--objetos-antigos` volta ao arenito liso.
- A Árvore das Emanações saiu do caderno de pausa e tem tela própria (`scripts/ui/emanations_screen.gd`, 16/12, pedido de Kauã no estilo da tela de nível do Elden Ring): grafo, nó escolhido, Nous e atributos antes ▸ depois pelo mesmo cálculo do jogo (`senu_sheet.attributes`). Pelo totem abre com o aprender (segurar E ou o botão 1,5 s); fora da torre T abre só para olhar. O caderno não tem mais a aba Emanações; `skill_book_page.gd` foi retirado.
- Ficha do Senu na página "Senu" do caderno (`scripts/progression/senu_sheet.gd`): Corpo, Arma na mão e Build com dados calculados; campos futuros (família, inscrição, tipo de dano, resistências, almas) só aparecem quando existirem dados, nunca como "—".

- Viagem entre torres (28/12, Kauã): só de torre para torre e só para as já meditadas (`towers` no save); chegar grava e renova como meditar. Poucas torres, em pontos estratégicos, e sempre uma antes de cada chefe. A tela usa só peças que o jogo já tem; entre a partida e a chegada toca uma travessia própria em teatro de sombras. Regras em [SALVAR_NAS_TORRES.md](SALVAR_NAS_TORRES.md).

## Famílias de armas — fase 3, aplicada em 15/12/2026 (Gustavo)
- Cada arma é uma família em três estágios (o domínio do GDD 6.9): acertos com a arma enchem o domínio, sem Nous; com ele pleno, a arma sobe na Forja da torre. O ID da arma não muda (saves, Forja e têmperas seguem valendo). O II melhora a técnica, o III o poder Q; os dois somam dano e trocam nome, ícone e a cor dos acertos. A Chave-Lança fica com um estágio até ter ícones. Campos opcionais `mastery` e `weapon_stage` no save. Detalhes em [FAMILIAS_DE_ARMAS.md](FAMILIAS_DE_ARMAS.md).

## Inscrições e tipos de dano — fase 4, aplicada em 15/12/2026 (Gustavo)
- Um glifo gravado na arma dá o tipo de dano (fogo de Sekhmet, água de Hapi, mente de Thoth, sombra de Apep); uma inscrição por arma, gravada ou trocada só no menu Inscrição da torre (80 óbolos). Nakht ensina fogo e água (página de glifos da forja dele); a estela do Arquivo ensina a mente; vencer o Porteiro ensina a sombra. Cada tipo comum é fraco a um glifo (×1,5) e resiste a outro (×0,65); cada glifo tem um efeito curto (queimar, desacelerar, desequilibrar no 3º acerto, devolver vida). Save: `inscriptions` e `flags.glyph_thoth`, opcionais. Detalhes em [INSCRICOES_E_DANO.md](INSCRICOES_E_DANO.md).

## Árvore de 73 nós — fase 5, entrega 1 em 16/12/2026 (plano aprovado por Kauã)
- A árvore segue a forma da Árvore da Vida: 10 sefirot (2 Nous, medalhões), 22 caminhos (1 Nous, losangos) e 41 folhas (1 Nous, contas), 98 Nous no total; pilar esquerdo Vontade, do meio Matéria, direito Intelecto. Nomes próprios do jogo, não os hebraicos. Plano e prévia em `tmp/fase5_arvore/`.
- Os 13 nós antigos mantêm ID, custo, requisitos e efeitos (saves antigos abrem sem migração e na mesma ordem em `ORDER`); quatro deles viraram caminhos (Contra-ataque ágil, Reflexo da palavra, Esquiva etérea, Convergência do Nous). As sefirot da base pedem a raiz antiga do pilar; as demais sefirot e os caminhos novos pedem um dos vizinhos (`requires_any`).
- Cinco folhas de Apep ficam veladas (`soul: "ren"`) até a habilidade de alma Ren, lida do campo opcional `souls` do save.
- Efeitos: bônus somam, escalas novas multiplicam, o resto substitui na ordem (Convergência ainda troca a recarga do Selo); redução de dano limitada a 40%. Chaves novas nascem neutras.
- Os efeitos de combate e de glifo da árvore ficam em `scripts/progression/tree_combat.gd` (16/12), com ganchos curtos em `player.gd` (`tree` = efeitos somados). O Selo ganha cargas que voltam uma a uma; o último fôlego volta a cada cura de torre; Visão do véu conta vitórias da sessão; o Jarro a mais só soma a quem já comprou um jarro.
- Habilidades de alma ficam em `scripts/progression/soul_abilities.gd`; o save guarda as recuperadas no campo opcional `souls` (VERSION 1). A primeira é o Ren (tecla G, registrada pelo próprio módulo; aparece na tela de controles só depois de recuperada).
- A Galeria dos Nomes Apagados é uma sala montada como os interiores (house_interior.gd), fora da grade do Porto e fora do catálogo das casas; liga-se ao Arquivo por uma parede velada. O mapa e o Arquivo do Gustavo não mudam: só peças novas do módulo `names_gallery.gd`. Os Apagados perseguem em linha reta (a sala não está na navegação dos tiles) e, vencidos, não voltam ao meditar.

## Catacumbas do Eco — fase 6, desenho de 25/12/2026 (Gustavo)
- Segundo mapa, sob o véu de Mercúrio, em quatro entregas: mapa sem chefe (aplicada), Sheut e enigmas, as Irmãs do Eco, arte própria e página do mapa. Desenho completo em [CATACUMBAS.md](CATACUMBAS.md).
- A ideia do lugar: aqui o eco vem **antes**. A mecânica do Sheut é a promessa da sombra (a sombra faz, o corpo cumpre depois); se não ficar boa na mão, vira a sombra que repete, sobre a mesma gravação.
- Chefe: as duas Irmãs juntas, com uma só barra de vida; uma é eco e trocam de papel na metade. Nada ali confirma a culpa de Iri.
- O mapa é um módulo à parte, fora de `PortLayout.ROOMS` e da navegação do Porto; dentro dele `current_room` continua `a02`. Atalho e laje velada são IDs em `collected`; o save segue na versão 1, com os checkpoints `well_rest` e `lament_rest`.
- Só o segredo do mapa depende do Ren, que é opcional. O Sheut virá no caminho principal.
- Parede do fundo nunca cobre chão pisável: desce em degraus onde cobriria. Inimigo da cripta só acorda se enxergar Senu; água funda e poço barram o passo, não o olhar.
- A morte vai ao disco na hora; laje aberta e chefe vencido, só numa torre. Por isso, ao carregar, a sombra que ficou atrás de uma passagem que voltou a fechar espera do lado de fora (`SHADE_WAITS`). Mapa novo com porta própria segue a mesma regra.
- No caderno, cada mapa tem a sua missão principal; a do Porto não recebe objetivo de outro mapa.
- Nada flutua: a sola dos inimigos sobe 2 px do pivô em todo o jogo (`SOLE_LIFT`, 26/12/2026), a peça das Catacumbas desce até encostar na própria sombra, e quem está em água rasa fica com a base dentro dela.

## Objetos 3D com textura — lote 1, barcos, ligado em 22/12/2026 (Kauã)
- Objetos 2D antigos viram arte 3D com textura (Blender `tools/blender/objetos_3d/`, instalada em `assets/world/objetos_3d_v1/`), ligada por `scripts/world/objetos_3d.gd` com ganchos curtos; a arte antiga fica e volta com `--objetos-antigos` (`nono_veu/arte_3d2d/objetos=false`).
- Escala nova: navio 2x, casas 1,5x (portas 50–56 px); o barco do Senu mantém o tamanho.
- Barco parado nunca fica sobre o chão: a vaga é lida do cais (piso + terra) na carga, com o costado paralelo a um eixo do mapa e 6–12 px de água; nenhuma parte tampa a vaga do barco do Senu. `tests/objetos_3d_barcos_test.gd` cobra isso.

## Caderno — mapa à mão e Anotações, 22/12/2026 (aprovado por Kauã)
- O mapa do caderno e a carta do M são um esboço à mão de Senu desenhado em vetor no Godot (linhas suaves, ícones em escala inteira), não pixel art: o desenho vem de `assets/ui/caderno_v2/esboco_mapa.json`, exportado de `port_layout.gd`. Mudou o mapa do porto, rodar `tools/caderno_v2/exportar_esboco.py`. O porto aparece como parte de uma costa que continua além da borda (estradas, rio, mar aberto), só o que Senu visitou ou ouviu.
- Nova aba Anotações (diário de Senu) entre Mapa e Inventário; entradas liberadas por flags já existentes, lidas marcadas em `flags.nota_<id>`. Fólios renumerados: Senu 1, Missões 3, Mapa 5, Anotações 7, Inventário 9, Ajustes 11, Sair 13.
- Escala de letras (Kauã: "as letras estão muito pequenas"), em pixels reais a 1080p, sempre múltiplos de 16: 16 só para o fólio e os nomes dentro do desenho do mapa; 32 para tudo o que se lê (parágrafos, listas, cabeçalhos, botões, aviso "Mapa atualizado"); 48 nos títulos de entrada e de item; 64 nos títulos de página. Usar as constantes de `notebook_ink.gd` (SMALL, BODY, TITLE, DISPLAY). Texto que não cabe rola ou é reescrito mais curto; nunca volta a 16.

## Porto natural — mapa inteiro, 22/12/2026 (Kauã: "Sim, misturando as divisórias")
- O chão do Porto é uma imagem pintada em blocos (`tools/blender/porto_natural/porto.py`), por cima dos mesmos tiles: colisão, passagens, linha da água, missões e saves continuam em `port_layout.gd`. A arte antiga fica e volta com `--porto-antigo`.
- Cada bairro se reconhece pelo chão; cores, plantas e lugar de destaque são definidos em `docs/PORTO_NATURAL.md` §8, e as peças 3D seguem essa ficha. Nada pintado imita água, buraco, item ou passagem.
- Fora da linha de colisão, onde o Senu nada, só se pinta água rasa ou coisa submersa; nunca chão seco.

## Terra ao norte, 22/12/2026 (Kauã: "como um lugar onde não se pode ir, mas fica aparecendo")
- O norte do Porto é terra firme contínua, como no mapa do caderno, e é só visual: não se pisa, não tem item, fera nem missão. Cada saída é fechada por algo que se vê (portão, caravana parada, muro partido e duna), nunca por parede invisível.
- A câmera sobe até 120 px só perto das três saídas do norte; no resto do jogo ela continua a de sempre (escolha do Kauã, 22/12/2026).
- Gente e camelos entram e saem pelas três estradas (pedido do Kauã, 23/12/2026), só visuais e poucos por vez. O muro se abre só no desenho; o Senu continua sem passar.
- A terra nova fica em `layout.far_land`, separada de `layout.land`. Detalhes em `docs/CONTINENTE_NORTE.md`.

## Avisos no canto, 25/12/2026 (Kauã: "Gostei desse estilo")
- Todo aviso de `hud.toast()` aparece no canto inferior direito, só com ícone e texto, sem caixa, em Alegreya Sans suave (`scripts/ui/corner_notice.gd`). Numa frase com " · ", a primeira parte é o título e o resto vira a linha menor; "+N" no começo vai para depois do título. O ícone aparece só em ganhos.
- O convite de interação (tecla E ao lado do objeto) segue o mesmo estilo desde 25/12: sem caixa, só a tecla com moldura (`scripts/ui/interaction_prompt.gd`).
- No mesmo dia o resto do HUD de exploração seguiu (Kauã: "Top!!"): balão de conversa em fundo escuro, nome do lugar, nome e barra do chefe, nome da arma e "Mapa atualizado".
- Alegreya Sans vale no jogo inteiro (25/12, Kauã: "Eu quero que essas fontes sejam aplicadas no jogo todo"): Medium na leitura, Bold nos títulos, sempre com algarismos altos (`assets/fonts/letra_leitura.tres` e `letra_titulo.tres`, usadas por `ui_typography.gd`). Acabou a regra de múltiplos de 16 px; no caderno o mínimo é 20 e a leitura segue em 32. A tela inicial é redesenhada em trabalho próprio.

## Abertura em teatro de sombras, 25/12/2026 (Kauã: "Reimagine por inteiro, com o A")
- Sombra é o que já passou ou é contado; a cor só chega quando Senu pisa no porto e o jogador assume. Não misturar retratos nem sprites coloridos dentro do teatro.
- O texto das 31 falas continua o aprovado. A legenda usa Alegreya Sans; o pescador só aparece como "Djedi" depois de dizer o nome, e o perde na fala em que se esquece.
- A abertura anterior, com retratos, fica guardada e volta com `--abertura-antiga`.

## Cenas do Porteiro e gancho das Catacumbas, 25/12/2026 (Kauã: "Gostei, pode implementar")
- Chegada, derrota e limiar usam o teatro de sombras da abertura; a metade da luta fica no mapa, só sem cor, para não quebrar o ritmo.
- As falas do Porteiro não mudaram. As do limiar são novas. A mão que escreve o nome de Senu fica sem dono: o jogo só levanta a suspeita sobre Iri.
- Os balões antigos voltam com `--cenas-porteiro-antigas`. Detalhes em `docs/CENAS_PORTEIRO.md`.

## Músicas, 25/12/2026 (Kauã: "TOP GOSTEI")
- Todas as músicas nascem do mesmo tema de nove notas, e a nona nunca toca: fica guardada para um momento futuro da história. Música nova deve citar o tema e também parar na oitava.
- Cada bairro tem seu clima; a arena fica muda até a luta. O Porteiro tem uma música por fase, trocada no grito dele.
- Instrumentos reais de uso livre (CC0). Detalhes em `docs/MUSICAS.md`; volta com `--musicas-antigas`.

## Tela inicial "o véu", 25/12/2026 (Kauã: "FICOU MUITO BOM")
- O pôr do sol é o véu: o céu do deserto é um pano bordado, a fenda mostra a noite, e Senu caminha até ela. A pintura é própria, sem peças do jogo; ao começar a jornada o pano se abre inteiro.
- Letreiro e símbolo novos: nove véus pendurados, e o nono é a letra V. Menu só com letra, sem caixas; sem jornada guardada, "Retomar jornada" não aparece.
- Sons só desta tela: passar pelas opções toca as notas do tema do jogo, e a nona continua sem tocar.
- O carregamento existe porque montar o porto trava o jogo por alguns segundos (na abertura e ao recomeçar): os nove véus do símbolo se acendem um a um. Detalhes em `docs/TELA_INICIAL.md`.
- Mira (28/12, Kauã): nada do computador aparece dentro do mundo. Jogando não há ponteiro, a mira é uma marca no chão; nos menus o ponteiro é uma pena de junco. Todo golpe pelo mouse sai para a marca do momento em que o golpe acontece, nunca para o passo. Padrão: corpo segue a mira, selo no chão, ajuda ligada (até 20°); as três escolhas ficam em Ajustes. Regras em [MIRA.md](MIRA.md).

## Ritmo por tamanho de inimigo, 28/12/2026 (regra do Kauã, vale para todo inimigo e chefe)
- Como em Dark Souls: inimigo da altura de uma pessoa é rápido e ágil e emenda combos curtos; cada golpe tira menos.
- Inimigo maior, gigante ou muito grande também é ágil, mas mais lento: golpes mais cadenciados e mais dano em cada um.
- Corrida, ronda e recuo nunca deslizam: o pé de apoio fica parado no chão e o jogo anda exatamente o que a animação anda.

## Nova luta do Porteiro, 28/12/2026 (plano aprovado pelo Kauã)
- O Porteiro tem altura de gente: ronda, corre, recua, salta e emenda golpes. Escolhe o golpe primeiro e depois se posiciona; não repete o mesmo golpe em seguida.
- A mira acompanha o Senu e só trava no brilho da lança. Marca no chão só em golpe de área; nos outros, o corpo avisa.
- Um pouco mais difícil e mais justa: vida igual (720), dano menor por golpe nos combos e brecha de 1,0 a 1,4 s no fim de cada um. O eco e o Porteiro nunca acertam juntos.
- Os pilares só prendem a lança, não quebram. Na fase 2 ele lança até três correntes, uma por vez, em diagonais sorteadas que mudam a cada luta, e o campo vai diminuindo; depois da última, todas se abrem juntas (pedido do Kauã, 28/12).
- A lança lançada também fere na volta: treme e brilha antes, e volta em curva por onde o Senu estava (pedido do Kauã, 28/12).
- Visual, falas, cenas, músicas, recompensas e saves não mudaram. A luta anterior volta com `--luta-porteiro-antiga`. Detalhes em `docs/LUTA_PORTEIRO.md`.

## Dia e noite, 28/12/2026 (plano aprovado pelo Kauã)
- Dia de 14 minutos e noite de 5. À noite lojas, casas e barracas da rua fecham; a Casa da Guarda fica aberta e a saída de qualquer casa sempre funciona.
- O relógio do jogo é o medalhão do nível: sol e lua nascem no leste (direita) e se põem no oeste (esquerda); não há hora escrita no HUD (ideia do Kauã). O número aparece só na torre.
- A hora é gravada só pelas torres. Quem precisar de uma loja à noite espera o amanhecer na torre.
- Esperar na torre: duas vezes; depois, só 1 hora de verdade após a última, mesmo com o jogo fechado (Kauã, 28/12/2026).
- Moradores: até 0h há gente na rua; depois, cada um vai para o seu lugar de dormir. Quem dá missão ou barco (Hori, Sabu, Ankhet) não sai do posto. Detalhes em `docs/DIA_E_NOITE.md`.
- Criaturas da noite: só o Vulto Sem Rosto e o Chacal de Cinza (Kauã, 28/12/2026). Não entram no save; vencidas, voltam só na noite seguinte. Luz enfraquece o Vulto.

## Sheut, a Sombra (mecânica), 29/12/2026 (Gustavo)
- Tecla V (`soul_shadow`); no gamepad futuro, o botão Y. A sombra que guarda o que Senu perde ao morrer e a do Sheut são a mesma na história: agora ela obedece. Nada é renomeado.
- A sombra só aciona peças do grupo `sheut_targets`; o efeito vale na hora e o corpo tem 12 s para repetir. Falhar devolve Senu ao ponto de partida e não tira vida. Uma promessa por vez; a torre (e, quando ligada, a escada do limiar) recusa enquanto ela estiver aberta. Nada da promessa grava: a peça registra o ID pelo caminho normal quando o corpo cumpre.
- O controle volta ao corpo no instante em que a fase da sombra termina; o traço de volta da sombra (0,25 s) é só desenho.
- Em combate a sombra só marca, e só para quem venceu as Irmãs do Eco (ver a seção delas).

## As Irmãs do Eco (entrega 3), 29/12/2026 (Gustavo)
- Tabes diz o que foi (ouro velho); Sebat, o que poderia ter sido (violeta). É o mesmo nome lido nos dois sentidos, e assim está nas duas tampas.
- A luta é em silêncio: só choro, pano e passos. A música só volta à Tumba com a vitória.
- V na luta, e perto de inimigo acordado para quem as venceu, lança a sombra para onde o golpe sairia (a marca da mira, ou o olhar de Senu sem mouse): não fere, prende por 3 s, e o próximo golpe do corpo rende +50%. Não soma com o Eclipse da árvore; vale a maior.
- A vitória é `irmas_do_eco` em `defeated`; o Nous dela, `nous_cata_irmas`. Capela, tampas, textos, pegadas, música e missão leem isso. A vitória também mantém o lacre da Tumba aberto, mesmo sem as Duas Vozes. Fora isso só se grava `sheut_prendeu_irma` em `flags`, que aposenta o aviso do V.
- HUD, música, balão e mundo perguntam pela luta em `sisters_link.gd`, nunca em `game.boss`, que é do Porteiro.
- A cor do aviso diz a defesa, nas três dungeons: **dourado se apara; violeta não, só se desvia.** O violeta leva também traço duplo. Quem ataca se lê pelo corpo e pela posição; a magia de Senu é azul. Cor e aparo saem do mesmo campo `parry` (`scripts/core/defense_tones.gd`). Porteiro e inimigos do Porto ainda não seguem a regra.
- Só o sinal preenchido fere; contorno é aviso do eco. A verdadeira tem sombra e pegadas; no preparo do golpe fica "meio eco" (translúcida, contorno da cor dela, metade do dano) e, do contato em diante ou presa pela sombra, sólida. O eco é sempre translúcido e nunca recebe dano nem marca. Entre o golpe dela e o do eco há pelo menos 0,75 s, para a esquiva recarregar. Números em `resources/bosses/echo_sisters_attacks.json`.
- Morrer, sair da Tumba ou meditar refaz o encontro inteiro; a entrada longa acontece uma vez por jornada (`cata_irmas_vistas`) e as falas da troca, uma vez por sessão.

## Catacumbas, enigmas do Sheut (entrega 2), 29/12/2026 (Gustavo)
- A Tumba das Irmãs fica lacrada até as Duas Vozes (`cata_duas_vozes`). Saves anteriores ao lacre: na carga, `cata_e2` entra em `collected`; se o save já tinha o atalho ou parava na Torre do Lamento, entra também `cata_tumba_livre` (Tumba aberta). Só vai ao disco na torre seguinte.
- O atalho da Capela pode ser aberto pela sombra vinda da Rotunda (a grade do atalho está em `sheut_bars`).
- A grade da Câmara da Sombra abre à mão pelo lado sul para sempre: saves que já passaram dela nunca ficam presos.
- Sombra da morte atrás de peça fechada (ilha, nicho, Tumba lacrada) muda só a figura de lugar ao carregar; o registro fica igual.

## Casa da Vida, 30/12/2026 (Gustavo)
- As portas não gravam estado próprio: cada uma lê `DOORS[].needs` do save e só `LifeHouse.sync_doors` abre ou fecha. IDs e condições em `docs/CASA_DA_VIDA.md`.
- Sombra da morte atrás de porta fechada: só a figura muda de lugar, como nas Catacumbas.
- O objetivo da Casa lê as mesmas condições das portas e só promete o que já existe no mundo (`LifeHouse.awake`); nunca usa texto de "em construção".

## Inimigos da Casa da Vida, 01/01/2027 (Kauã)
- Inimigo da Casa não mexe em `enemy.gd`: estende `life_house_enemy.gd` e guarda os seus tempos em `enemy_tempo.gd`.
- O Arquivista não é `is_boss` (herdaria a tabela do Porteiro). HUD e mundo perguntam pela luta em `archivist_encounter.gd`.
- Estando no mundo, mas no escuro, ele não está no grupo `enemies`: quem procurar por ele usa `life_house_enemies`.
