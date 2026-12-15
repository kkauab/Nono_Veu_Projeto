# Senu/Quaternius v8 — escriba viajante sem capa

O figurino segue o Senu iniciado em Alexandria que viaja do Egito ao mundo axumita no fim do século III fantástico do GDD. A túnica de linho cru ganha faixas verde-petróleo tecidas dos ombros à barra, com motivos geométricos discretos. Um selo de bronze com pedra azul identifica a ordem hermética. A bolsa de couro e o rolo de escrita junto ao cinto remetem ao ofício. O acabamento do calçado divide couro no pé e faixas nas canelas. Os ombros e as costas ficam sem peças penduradas.

As faixas da túnica tomam como referência vestuário do Egito romano e tardo-antigo. Paleta, selo e detalhes da bolsa são escolhas da fantasia do jogo. [Retrato funerário do Egito romano no Met](https://www.metmuseum.org/art/collection/search/547334) e [túnica do século IV no Met](https://www.metmuseum.org/art/collection/search/444377).

## Testar

Abra TESTAR_SENU_QUATERNIUS_V8.cmd. Use 2 para o traje 3D e 3 para os sprites da v8. A tecla 1 mostra o sprite original da campanha como referência. WASD/setas movem, Shift corre, Espaço esquiva, Tab troca de arma e J/F golpeiam. Executável e ZIP em build/senu_quaternius_v8/. A v7 tem atalho próprio.

## Modelo e verificação

O gerador tools/blender/senu_quaternius_v8/build_costume.py aplica o novo figurino ao mesmo corpo e rig. O GLB da v8 carrega as 52 animações e as 34 peças de armas originais. As faixas são parte dos materiais da túnica. O selo segue o tronco e a bolsa acompanha o quadril.

Foram renderizados 5.584 quadros de sprites. A comparação 3D/sprites passou em 360 amostras. Controles e folhas passaram em 1.291 verificações e os contatos das adagas passaram em 218. Executável A/B/C, ZIP e integridade conferidos. As vistas do traje e das ações estão em qa/senu_quaternius_v8/.
