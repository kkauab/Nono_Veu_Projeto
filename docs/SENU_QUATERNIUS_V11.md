# Senu/Quaternius v11 — acabamento de sprite

A v11 aproxima o traje sem capa da leitura do Senu 2D. A gola verde-petróleo e a faixa de cabeça recuperam cores reconhecíveis. O linho claro da parte inferior contrasta com o tronco escuro, a faixa vinho e o amuleto de hematita do iniciado.

O laboratório usa a mesma câmera isométrica, com projeção visual cerca de 17% maior na vertical e leve compressão na horizontal. O chão continua no apoio dos pés. O render transparente passa por uma paleta de tons definidos e por um contorno interno nos lados de sombra. O modelo ainda é animado ao vivo no modo 2. O modo 3 mostra os quadros produzidos pelo mesmo render.

## Testar

Abra TESTAR_SENU_QUATERNIUS_V11.cmd. A tecla 1 mostra o sprite original, 2 mostra o 3D estilizado e 3 mostra os sprites da v11. Tab troca de arma, J/F golpeiam, Q usa o especial, Shift corre e Espaço esquiva. O teste usa atalho próprio. Executável e ZIP em build/senu_quaternius_v11/.

## Conferência

- Comparação na escala do mapa em qa/senu_quaternius_v11/comparacao_2d_3d.png. As linhas mostram o sprite original, o 3D da v10 e a v11, nessa ordem.
- 52 clipes e rig preservados. Os 5.584 quadros das três armas foram conferidos com margem nas bordas do render e empacotados com recorte e origem individuais. Folhas 2048×1838, 2048×1506, 2048×4132. Todas as regiões foram verificadas quanto à posição e à separação.
- Paridade 3D/sprites em 360 amostras, comandos/folhas em 1.291 verificações e contatos das adagas em 218. Os modos A/B/C do EXE e o ZIP portátil passaram.
