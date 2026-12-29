# Bairros em 3D: casas, marco, objetos e portal

Objetivo: reconhecer o bairro numa olhada, sem ler o nome, com a mesma pedra do porto e a mesma luz em todos.
Chão, cor dominante, planta e divisória vêm da ficha de cada bairro em `docs/PORTO_NATURAL.md` §8 (ela manda);
aqui ficam só as peças 3D: casas, peça-marco, objetos de rua e emblema do portal.

Regras de todas as peças: mesma posição, colisão, profundidade e sombra da peça que trocam; nada parece item
coletável nem mecanismo; nada cobre passagem, porta, item ou inscrição. Arte nova em
`assets/world/bairros_3d_v1/`, ligada por bairro, com volta por `--objetos-antigos`. Prévia antes de ligar:
`qa/objetos_3d/bairro_<id>_r1.png` (hoje em cima, novo embaixo, Senu em pé, 2x).

Medidas: 1 tile = 2,39 m = 96 × 48 px na tela; Senu em pé tem 44 px; 1 m na vertical = 24,6 px.

## Marcos: base e posição (para a sessão do mapa desenhar o chão em volta)

| Bairro | Marco | Posição (tile) | Base | Altura | Colisão |
|---|---|---|---|---|---|
| Mercado das Cinzas | **Mastro da festa**: poste de cedro com bandeirolas desbotadas (ocre, azul gasto, barro), coroa de palma seca e guirlanda estendida por cima da rua até o muro do outro lado | (23,4; -6), no muro ao lado da passagem para os Peregrinos (x 20 a 22), com a guirlanda acima de 60 px sobre ela; aprovado pela sessão do mapa. A guirlanda fica translúcida com o Senu embaixo ou atrás | pé 0,6 × 0,5 tile, dentro de 1,6 × 0,7 | 118 px | nenhuma (pé no muro; guirlanda no alto) |
| Fornos do Bronze | **Grande forno de Nakht**: forno de tijolo em sino, boca de bronze com brasa, chaminé alta de fuligem, concha de fundir pendurada e lingotes esfriando no peitoril | (68; 1,1), no lugar do `kit_forno` | a mesma do `kit_forno` (cerca de 1,2 × 0,8 tile) | 128 px | a mesma do `kit_forno` |

## Marcos dos outros bairros (lugar e base da ficha, PORTO_NATURAL.md §8.3 e §8.4)

Todos trocam a peça indicada, com a mesma base e a mesma colisão; só o dos Três Sinos fica fora do piso.

| Bairro | Marco 3D | No lugar de | Cuidado |
|---|---|---|---|
| Jardim Inundado | fonte de duas bocas com lótus (até 90 px) | poço (13,24; 21), 0,76 × 0,78 | — |
| Armazém das Vozes, Caravanas, Cais do Cobre | carroça carregada sob toldo, uma carga por bairro (fardos, odres, lingotes) | carroças (31,87; 5,72), (45,22; 0,4), (50,12; 33,56), 0,38 × 0,67 | a carroça não pode parecer mecanismo |
| Estrada do Sal | monte de sal com pá, cesto e marco de estrada | monte de sal (68,68; 15,5), 0,76 × 0,99 | — |
| Terraço do Farol | o próprio farol refeito | farol (83; 23), 2,3 × 2,3 | — |
| Pátio dos Escribas | estela grande gravada | estela (9,87; -16,1), 0,38 × 0,25 | — |
| Arquivo dos Nomes Velados | templo do arquivo com friso e rolos | templo (6,8; -32,4), 3,39 × 2,97 | o objeto de missão a 1,3 tile continua visível e alcançável |
| Praça dos Três Sinos | pórtico com estandartes sobre o muro norte | (25; -37), fora do piso, sem colisão | os sinos do jogo não mudam |
| Escadaria dos Peregrinos | obelisco com oferendas no pé | obelisco (31,5; -17,5), 0,61 × 0,61 | — |
| Observatório | esfera armilar de bronze | esfera (84,22; 31,9), 0,21 × 0,20 | a marca de Iri a 1,6 tile continua visível e alcançável |
| Catacumbas, Galeria e Descida do Eco | sarcófago partido com raízes | sarcófagos (-20,04; 21,24) e (-15,96; -3), 0,82 × 0,32 | — |
| Santuário Soterrado | cabeça soterrada em lama escura, sem areia clara no pé | cabeça (-8,13; 36,1), 0,81 × 0,74 | — |
| Claustro dos Iniciados | templete com cúpula baixa | templo (-12,3; 5,7), 0,71 × 0,76 | — |
| Cisterna, Reservatório | poço com roldana e jarras | poços (12,64; 42,44) e (67,24; 28) | — |
| Galeria das Comportas | shaduf de bronze e cedro | shaduf (2,97; 41,08), 0,13 × 0,30 | — |
| Pátio das Memórias | estátua com flores secas no pé | estátua (34; 23), 0,35 × 0,35 | — |

## Peças por bairro

| Bairro | Casas (2 ou 3, silhueta própria) | Marco | Objetos de rua (4 a 6) | Portal: emblema |
|---|---|---|---|---|
| Mercado das Cinzas | Depósito das Cargas (comprido, porta dupla, sacos no pé); Casa de Pesagem (dois pisos, balança pintada sobre a porta, alpendre de esteira); bancas de peixe e de tâmaras com toldo listrado | Mastro da festa | balança de pratos, cestos de especiarias em cone (ocre, barro, verde), tecidos pendurados entre fachadas, jarros de água, pilha de sacos, tabuleiro de tâmaras | cesto com balança |
| Cais dos Esquecidos, Embarcadouro, Cais do Cobre | casa de pescador baixa com rede no telhado; armazém de cais com guindaste de vara | guindaste de carga (cabrea de madeira) | redes secando em varas, remos encostados, varal de peixe, lingotes de cobre, ânforas em estante | âncora de pedra e peixe |
| Armazém das Vozes, Portão das Caravanas | galpão comprido de porta dupla; estalagem de caravana com pátio | carroça carregada sob toldo | fardos amarrados, bebedouro de pedra, estacas de amarrar burro, pilha de cestos, odres | roda de carroça |
| Fornos do Bronze | forja de Nakht (oficina com chaminé, porta larga, brilho de brasa); casa de fundidor enegrecida; telheiro de carvão | Grande forno de Nakht | bigorna com limalha, moldes de pedra, lenha e carvão, cadinho, ânforas de água para têmpera, foles de couro | martelo sobre lingote |
| Estrada do Sal, Farol | casas caiadas gastas, pé de sal; torre de vigia baixa | monte de sal com pá e cesto | sacos e montes de sal, rolos de corda, lanterna de óleo, marco de estrada | grão de sal e chama |
| Jardim Inundado, Pátio das Memórias, Cisterna | casas claras com pérgula de vinha; casa de jardineiro com shaduf | fonte de duas bocas | vasos de papiro, bancos de pedra, canteiros, jarras de rega | lótus |
| Pátio dos Escribas, Alcova, Arquivo | fachada sóbria com friso pintado; sala de cópia com janelas altas | estela grande gravada | mesas de escriba, estantes de rolos, paletas, potes de tinta | paleta e cálamo |
| Santuário, Três Sinos, Escadaria | pilone pequeno com estandartes; casa do sacerdote | trio de sinos num pórtico | braseiros, mesas de oferenda, estandartes, potes de incenso | sino |
| Catacumbas, Soterrado, Descida, Galeria do Eco | ruína de pedra úmida, porta entaipada | sarcófago partido com raízes | sarcófagos quebrados, raízes, lamparinas frias, ossos de animal | olho fechado |
| Observatório, Claustro | casa de terraço com cúpula baixa | esfera armilar de bronze | instrumentos de bronze, mesas de mapas de estrelas, gnômon | estrela de cinco pontas |

## Estado

- 22/12/2026: Mercado, Fornos e Jardim Inundado ligados no jogo (`scripts/world/bairros_3d.gd`, só desenho; volta com `--objetos-antigos`). Totem texturizado em todas as torres.
- Ponto livre: a roda da festa do Mercado fica em (23; -1,1). Nenhuma peça nova perto dele.
- Casas de fileira: base de ~1 tile, a mesma colisão da casa antiga; porta na altura do Senu; três por bairro (`merc_`, `forn_`, `jard_fileira_a/b/c`), com telhado (torre de vento, segundo andar com toldo, quartinho recuado), cor e carga diferentes. Valem nas fileiras a até 4 tiles do bairro (6,6 nos Fornos, para as duas colunas do leste), e a vizinha nunca repete a mesma. As casas soltas do porto natural também são trocadas quando entram.
- Trocas gerais fora dos bairros: `kit_lenha` → `jard_lenha`; `kit_papiro_moita` → três touceiras `jard_papiro_a/b/c`.
- 28/12/2026: últimas peças antigas do mapa trocadas (`scripts/world/restantes_3d.gd`, arte `rest_*`, fonte `tools/blender/objetos_3d/restantes.py`): braseiros com fogo em três quadros (pedra, cais, ruína e o das casas), arcos inteiro e em ruína, templetes do Claustro e do Íbis, casa do sal, escada, muros em ruína, cabeços do cais, altar das Adagas (fica vazio depois de pegar, também ao carregar o save), altar e braseiros da Ilha do Bennu (abertos/acesos conforme a missão), pedras, colunas e redes das ilhas e os três objetos de missão. IDs e missões iguais; volta com `--objetos-antigos`; teste `tests/restantes_3d_test.gd`. Ficou de fora: Catacumbas do Eco.
