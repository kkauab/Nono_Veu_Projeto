# Senu/Quaternius v12 — luz do cenário

O ensaio usa o piso de pedra, as caixas e o pilar do laboratório como referência direta. A luz fixa entra pela esquerda, com tom ocre nas superfícies iluminadas e sombra mais fria nos planos opostos. Os volumes do modelo determinam três intensidades por material. As texturas do traje continuam visíveis e uma borda curta reforça a silhueta no lado sombreado. O render usa a grade de pixels do sprite.

As sombras em degraus seguem a posição dos dois pés e perdem força quando eles se elevam. No modo 3, a posição e a intensidade das sombras acompanham o quadro exportado. O pivô do ator e a ordenação de profundidade do laboratório seguem o mapa.

O uso de um modelo 3D para produzir sprites com sombreamento estilizado segue o princípio descrito pelo artista de Dead Cells. A luz desta versão foi calibrada para o cenário de pedra do teste. [Relato de Thomas Vasseur](https://www.gamedeveloper.com/production/art-design-deep-dive-using-a-3d-pipeline-for-2d-animation-in-i-dead-cells-i-).

## Testar

Abra TESTAR_SENU_QUATERNIUS_V12.cmd. A tecla 1 mostra o sprite original, 2 mostra o 3D com luz pintada e 3 mostra os sprites exportados. Shift corre, Espaço esquiva, Tab troca de arma e J/F golpeiam. Executável e ZIP em build/senu_quaternius_v12/.

## Conferência

- Comparação no mesmo cenário em qa/senu_quaternius_v12/senu_no_cenario_antes_depois.png, com v11 em cima e v12 embaixo.
- Modelo e animações idênticos aos da v11. 5.584 quadros das três armas com margem e 11.168 posições de contato válidas. A corrida alterna o apoio.
- Paridade de pixels e dos apoios em 360 amostras. Comandos e folhas passaram em 1.291 verificações, golpes das adagas em 218. EXE A/B/C e ZIP verificados.
