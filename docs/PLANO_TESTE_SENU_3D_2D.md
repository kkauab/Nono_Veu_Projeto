# Teste de Senu 3D no mundo 2D

Data do plano: 01/11/2026. Estado em 02/11/2026: Kauã aprovou as animações do Ranger Quaternius e pediu figurino de Senu, arsenal/especiais/esquiva e oito direções. Nova comparação A/B/C independente em TESTAR_SENU_3D_2D.cmd ou TESTAR_SENU_QUATERNIUS.cmd: [SENU_QUATERNIUS_V4.md](SENU_QUATERNIUS_V4.md), com capa lateral e adagas sincronizadas, mantendo o refino de [cabelo/tecido v3](SENU_QUATERNIUS_V3.md) e o arsenal da [v2](SENU_QUATERNIUS_V2.md) preservados. Ranger aprovado em [QUATERNIUS_FANTASY_TESTE.md](QUATERNIUS_FANTASY_TESTE.md). Estudos anteriores [v3](SENU_HIBRIDO_V3.md), [v2](SENU_HIBRIDO_V2.md) e [v1](SENU_HIBRIDO_V1.md) preservados. A comparação inclui Senu atual, 3D ao vivo e sprites renderizados conforme o estudo de Dead Cells; a campanha permanece separada do ensaio.

## Objetivo para o jogador

Comparar o Senu atual com uma apresentação animada em 3D, mantendo sua identidade egípcia/hermética e a aparência pixelada. O teste precisa demonstrar corrida com apoio dos pés e ataques em que mão, arma e corpo formem um movimento convincente.

Kauã não precisa operar Blender ou Godot: o trabalho técnico fica com o Codex; Kauã avalia aparência, peso, fluidez e resposta dos comandos em uma demonstração jogável.

## Referência e limites

O MMORPG de Ansenjeo demonstra uma separação útil entre movimento e estilo gráfico. O criador confirmou um efeito aplicado individualmente aos modelos 3D dos personagens; cenário, água e grama têm outras técnicas. Não foi confirmado o método exato de animação dele. O objetivo aqui é aproveitar essa separação para pixel art, preservando Senu.

- [Vídeo de referência](https://www.youtube.com/watch?v=E3uAwKwYL-Y).
- [Explicação do criador, preservada em cópia pública](https://teapaw.org/Ansenjeo/status/2116147005177143419).
- [Godot: 3D apresentado no mundo 2D](https://docs.godotengine.org/en/stable/tutorials/rendering/viewports.html).

O projeto já possui `blender/personagens/senu_blockout.blend`, `senu_v2.blend` e scripts em `tools/blender/`. São estudos anteriores; auditar sua qualidade e articulações antes de decidir se serão reutilizados. Sua existência não significa que um modelo final animável esteja pronto.

## Escopo da primeira comparação

Uma cena independente, com o mesmo enquadramento e escala do jogo, controles simples e alternância A/B entre o Senu atual e o experimental. Incluir um trecho de piso, uma parede para testar oclusão, curva de percurso e um alvo de treino. Mostrar também uma ampliação de diagnóstico, sem usá-la como substituta da leitura em tamanho real.

Animações iniciais: repouso, corrida, parada, ataque leve e ataque forte com Khopesh. Começar com perfil e diagonal frontal; só ampliar para oito direções depois da avaliação. O mesmo ciclo não deve trocar de pé arbitrariamente ao virar ou alternar apresentações.

Ficam para depois: outras armas, combos completos, parry, esquiva, morte, barco, nado, montaria e migração de todos os NPCs. A chave-lança e outros trabalhos locais não devem ser sobrescritos.

## Etapas e entregas

1. **Registrar a referência atual.** Conferir `docs/STATUS.md`, checkout e alterações locais. Capturar corrida e dois golpes no mesmo percurso e medir dimensões, pivô dos pés, duração dos ataques e instantes reais de dano. Registrar a base e os hashes dos arquivos utilizados.
2. **Validar a aparência.** Inspecionar os estudos do Blender e as fontes reais do Senu. Preparar um modelo versionado em pasta nova, com rosto, cabelo, roupa, proporções, paleta e Khopesh reconhecíveis. Entregar imagens de perfil e diagonal, no tamanho de jogo. Não regenerar os estudos ou fontes manuais por cima.
3. **Articular corpo e arma.** Criar esqueleto com quadril, coluna, ombros, cotovelos, mãos, joelhos e pés. Ajustar a empunhadura para que os dedos envolvam o cabo; a arma acompanha a mão. Verificar poses de preparação, contato e recuperação, inclusive quando a lâmina passa à frente ou atrás do corpo.
4. **Produzir os movimentos.** Animar corrida por contato, compressão, impulso e passagem. Nos golpes, coordenar apoio, quadril, tronco, ombro e braço. Preparar transições curtas e responsivas; a mistura entre poses não deve apagar o contato nem atrasar os comandos. Ajustes procedurais servem de complemento às poses.
5. **Apresentar no mapa 2D.** Usar uma cena 3D e câmera ortográfica em `SubViewport`, com fundo transparente. Mostrar a textura resultante em um nó 2D ordenado pelo pivô dos pés. Preservar colisão e regras de combate 2D; alinhar perspectiva, sombra, iluminação e densidade de pixels. Avaliar tremulação dos pixels e custo no renderizador GL Compatibility.
6. **Montar a demonstração A/B.** Reutilizar as mesmas entradas e eventos reais de combate para as duas apresentações. O desenho não aplica dano. Manter tempos e alcances atuais nesta etapa, para comparar apresentação sem confundir com balanceamento.
7. **Verificar e revisar.** Executar a demonstração, registrar vídeos em velocidade normal e quadros dos contatos, conferir os critérios abaixo e testar desempenho. Corrigir antes de ampliar o escopo. Entregar um executável separado que rode sem instalar o editor.
8. **Decidir a continuidade.** Kauã avalia a demonstração concreta. Se aprovada, planejar oito direções e demais ações. Caso o modelo 3D não combine com a arte, avaliar renderizar a animação em sprites com retoque manual, preservando o trabalho de poses.

## Critérios de aprovação

| Critério | Evidência esperada |
|---|---|
| Identidade | Kauã reconhece o Senu pelo rosto, roupa, silhueta e cores, em tamanho real. |
| Empunhadura | Cabo preso à mão durante toda a ação, sem saltos, flutuação ou lâmina atravessando o corpo. |
| Corrida | Pés apoiados durante a fase de suporte, passada proporcional à distância e ausência de deslizamento evidente. |
| Peso do golpe | Preparação, giro do corpo, contato e recuperação legíveis em velocidade normal. |
| Resposta | Comandos continuam imediatos; transições visuais não acrescentam espera artificial. |
| Combate | Contato visual coincide com o evento de dano; apresentação não duplica nem antecipa acertos. |
| Integração | Pivô estável, sombra no chão, oclusão correta junto à parede e pixels sem borrão. |
| Desempenho | Registrar máquina, resolução, FPS e tempo de quadro; buscar 60 FPS estáveis na máquina de referência, sem prometer equivalência em qualquer PC. |
| Progresso | Nenhum arquivo real de progresso é lido ou alterado pela demonstração; todos os testes de mundo usam `-- --qa` e `user://qa/`. |

## Organização proposta

- Modelo e fontes novos: `blender/personagens/senu_hibrido_v1/`.
- Scripts de produção: `tools/blender/senu_hibrido_v1/`.
- Modelo exportado: `assets/models/senu_hibrido_v1/`.
- Cena e apresentação experimental: `scenes/art/senu_hibrido_v1/` e `scripts/art/senu_hibrido_v1/`.
- Comparações e medições: `qa/senu_hibrido_v1/`.
- Executável da demonstração: subpasta própria em `build/`, separado do instalador do jogo atual.

Destinos criados para a primeira amostra, com implementação e evidências descritas no relatório acima. A cena usa uma subclasse experimental, sem alterar o jogador da partida normal. Manter a lógica específica no módulo experimental; qualquer gancho futuro no jogador precisa ser pequeno e reversível. Não trocar o Senu principal antes da comparação aprovada, não mudar IDs/saves, não fazer commit, push ou merge sem pedido.

## Perguntas para a avaliação de Kauã

- Parece o mesmo Senu?
- A corrida transmite apoio e impulso, ou ainda parece deslizar?
- A arma parece realmente segurada?
- Os ataques têm peso e continuam rápidos de controlar?
- A aparência combina com o cenário no tamanho real de jogo?

Não há prazo fechado: a maior incerteza é o acabamento artístico. A primeira entrega deve provar aparência, corrida e empunhadura antes de multiplicar as animações.
