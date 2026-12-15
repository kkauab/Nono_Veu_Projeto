# Arena 3D — Lanceiro do Porto

Abra [TESTAR_ARENA_3D.cmd](../TESTAR_ARENA_3D.cmd). A versão Windows é independente, em `build/arena_3d/Arena_3D.exe`. O atalho também encontra o Godot deste computador para abrir a cena-fonte.

| Comando | Ação |
| --- | --- |
| WASD ou setas, Shift | Andar, mirar e correr |
| Espaço, K | Esquivar, aparar |
| J, F, Q | Golpe leve, golpe forte, especial |
| Tab | Alternar Khopesh, Adagas e Chave-Lança |
| R, Esc | Reiniciar duelo, fechar |

O Lanceiro persegue Senu e alterna uma estocada estreita (17 PV) e uma varrida ampla (22 PV). A área desenhada no piso corresponde ao alcance e ao ângulo de cada golpe. O giro da varrida parte do pé da frente. Os dois golpes deixam uma abertura na recuperação. Um aparo no último instante desequilibra o Lanceiro e libera a riposta do Khopesh. Ambos podem cair e R reinicia o duelo.

## Apresentação

Senu v12, Lanceiro, lajes, caixa, barril, parede em ruínas, obelisco e marco de madeira são malhas na mesma cena ortográfica. O figurino do Lanceiro usa elmo com crista, placas de bronze patinado e lança de ponta foliforme, presos ao esqueleto Quaternius. O cenário foi modelado para o laboratório, com a composição da captura como referência. A luz em três intensidades, as sombras de contato e a imagem de 640×360 ampliada por vizinho mais próximo dão o acabamento pixelado. A câmera e a profundidade são 3D, com o chão projetado no plano de colisão e combate 2D do jogo. Os ataques do Lanceiro têm tempos e alcances próprios para este duelo. A arena é isolada da campanha e dos arquivos da jornada.

A cena é `scenes/art/arena_3d/demo.tscn`. Os componentes de malha, figurino, arena e duelo estão em `scripts/art/arena_3d/`. A rotina de exportação isolada é `tools/distribution/package_arena_3d.py`.

## Verificação

`tests/arena_3d_test.gd` passou 45/45 no OpenGL Compatibility com `-- --qa`. Cobre projeção dos apoios, estocada e varrida com dano único, esquiva, aparo, contra-ataque, dois contatos das adagas, golpe pesado, queda, reinício e colisão das figuras. A comparação v12 também passou as 218 verificações de adagas nos três modos. O executável Windows separado abriu e executou os dois ataques. Capturas em `qa/arena_3d/`. A avaliação visual e o ritmo em sessão jogada ainda dependem do teste de Kauã.
