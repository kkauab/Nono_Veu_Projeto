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
- O totem da torre é 3D+2D (`tools/blender/monumentos_3d2d/totem.py`, veios ciano com pulso em shader) com pivô no **centro** da base, ao contrário dos demais props (canto da frente): Senu o rodeia e o toca por qualquer lado, e a ordem de desenho fica certa dos quatro lados. Senu toca com a mão esquerda pelo sudeste ou leste, onde a câmera vê o braço; os outros lados são reserva. Clipe `tocar_totem` em atlas próprios por arma (`senu_3d2d_v1_totem_*`), sem refazer os atlas existentes.
- Ficha do Senu na página "Senu" do caderno (`scripts/progression/senu_sheet.gd`): Corpo, Arma na mão e Build com dados calculados; campos futuros (família, inscrição, tipo de dano, resistências, almas) só aparecem quando existirem dados, nunca como "—".

## Famílias de armas — fase 3, aplicada em 15/12/2026 (Gustavo)
- Cada arma é uma família em três estágios (o domínio do GDD 6.9): acertos com a arma enchem o domínio, sem Nous; com ele pleno, a arma sobe na Forja da torre. O ID da arma não muda (saves, Forja e têmperas seguem valendo). O II melhora a técnica, o III o poder Q; os dois somam dano e trocam nome, ícone e a cor dos acertos. A Chave-Lança fica com um estágio até ter ícones. Campos opcionais `mastery` e `weapon_stage` no save. Detalhes em [FAMILIAS_DE_ARMAS.md](FAMILIAS_DE_ARMAS.md).

## Inscrições e tipos de dano — fase 4, aplicada em 15/12/2026 (Gustavo)
- Um glifo gravado na arma dá o tipo de dano (fogo de Sekhmet, água de Hapi, mente de Thoth, sombra de Apep); uma inscrição por arma, gravada ou trocada só no menu Inscrição da torre (80 óbolos). Nakht ensina fogo e água (página de glifos da forja dele); a estela do Arquivo ensina a mente; vencer o Porteiro ensina a sombra. Cada tipo comum é fraco a um glifo (×1,5) e resiste a outro (×0,65); cada glifo tem um efeito curto (queimar, desacelerar, desequilibrar no 3º acerto, devolver vida). Save: `inscriptions` e `flags.glyph_thoth`, opcionais. Detalhes em [INSCRICOES_E_DANO.md](INSCRICOES_E_DANO.md).
