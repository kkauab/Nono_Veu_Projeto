# Abertura em teatro de sombras (25/12/2026)

Escolha de Kauã entre os estilos de cutscene. Ideia central: **sombra é memória, cor é o presente**.

## Sequência
1. Prólogo, 18,4 s, sem falas: o santuário em chamas e a separação de Iri; a travessia à noite; a chegada a Alexandria.
2. As 31 falas de `resources/dialogue/opening_fisherman.gd`, sem mudança de texto. O sol nasce ao longo da conversa. O que é contado ganha cena própria: Iri e a água, a ordem, o ataque, os armazéns, a ronda, a Inversão, o irmão, os meninos e o nó, a lição do nome, o porteiro, a torre, o nó de Senu.
3. Partida: Senu segue o mesmo caminho de Iri e fica do tamanho do Senu do jogo, no meio da tela.
4. O pano se abre em pontos sobre o mapa real, primeiro em sombra e ouro; a cor volta em círculo a partir de Senu. A câmera já é a do jogo, então a entrega do controle não tem corte.

## Arquivos
- `scripts/ui/opening_shadow.gd`: dirige tudo. Herda de `opening_cutscene.gd` o relógio, as teclas, o pulo (Espaço por 3 s) e a montagem no mapa.
- `scripts/ui/shadow_theatre.gd`: dois palcos de 640 × 360, a troca entre eles e o som ambiente.
- `scripts/ui/shadow_stage.gd`: luzes, cenários, câmera e a pose de cada fala (`scene_for`, `_direct_pier`).
- `scripts/ui/shadow_puppet.gd` e `shadow_shapes.gd`: bonecos articulados e os contornos.
- `scripts/ui/shadow_subtitles.gd`: legenda; usa o motor de `portrait_dialogue.gd`, por isso as vozes continuam.
- `assets/shaders/shadow_*.gdshader`: clarão, cortina e o mapa em sombra e ouro.

Voltar à anterior: `-- --abertura-antiga`. Teste: `tests/opening_shadow_test.gd` com `-- --qa`.
