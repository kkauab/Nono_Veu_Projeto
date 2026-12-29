# Dia e noite

Pedido do Kauã em 28/12/2026: relógio com dias, noite azul-escura com luminárias nas ruas, casas e lojas trancadas à noite, barracas da rua fechadas e o sol e a lua cruzando o medalhão do nível. Na mesma noite veio a vida própria de cada morador.

| O quê | Como está |
|---|---|
| Duração | Dia (6h às 20h) em 14 min; noite em 5 min. |
| O relógio para | Jogo pausado, abertura, morte, viagem entre torres, menu da torre e luta com o Porteiro. |
| Relógio na tela | No medalhão do nível, o sol nasce à direita (leste) às 6h, cruza e se põe à esquerda (oeste) às 20h; a lua nasce do lado contrário e faz o mesmo caminho até as 6h. O sentido fica em `tools/noite/sol_e_lua.py`. Dia e hora escritos ficam em Esperar, na torre. |
| Lojas e casas | Cada uma tem seu horário (abre entre 6h e 8h, fecha entre 19h e 21h). A Casa da Guarda fica sempre aberta. Bater numa porta trancada traz a resposta de quem está dentro e a hora em que abre. A saída sempre funciona. |
| Barracas | 6h às 19h. À noite o vendedor se recolhe, o pano desce e a banca não vende. |
| Moradores | 42 rotinas diferentes: trabalho, almoço (perto do meio-dia), noite na rua a partir das 18h/19h e cama. Todos ficam na rua até 0h; entre 0h e 0h45 cada um vai a pé para onde dorme, e às 2h30 a rua está vazia. Quatro sem casa dormem sentados ao relento. Acordam entre 4h30 e 7h. |
| Quem trabalha em loja ou banca | Depois de fechar, os 5 vendedores e Merit, Nakht e Adiam aparecem na rua e voltam à noite. Bater na porta com o dono fora: ninguém responde. |
| Cais do Cobre | Sem embarque nem carga entre 21h30 e 5h30. |
| Torre | Esperar até o amanhecer (7h) ou o anoitecer (21h), com a animação do sol e da lua cruzando o céu (3 a 5 s; Espaço adianta). |
| Limite de esperas | Duas. Depois, só passada 1 hora de verdade da última, mesmo com o jogo fechado (`WAIT_LIMIT` e `WAIT_REST` em `day_night.gd`). |
| Vulto Sem Rosto | Das 20h às 6h. Em 8 dos 12 cantos escuros (o sorteio muda a cada noite) sobe do chão em fumaça quando Senu chega perto. Dois golpes de foice; sob uma luminária fica lento e sofre 50% a mais. Vida 95, dano 8. Às vezes deixa uma frase de quem foi. |
| Chacal de Cinza | Das 21h às 6h, em matilhas de três no Portão das Caravanas, na Estrada do Sal e na Escadaria. Um salta e morde por vez, os outros rodeiam. Vida 45, dano 7. |
| Criaturas vencidas | Só voltam na noite seguinte. Dão XP e óbolos, não entram no save e somem às 6h ou quando Senu cai. O Vulto é fraco ao fogo; o Chacal, à água. |
| Salvamento | Campo opcional `clock` {day, hour, waits: [esperas, quando foi a última]}, gravado só pelas torres. Saves antigos começam no dia 1, 8h. |
| Voltar atrás | `-- --sem-dia-noite` desliga tudo, inclusive os postes novos; `-- --sem-rotina` desliga só a vida dos moradores; `-- --sem-criaturas`, só o Vulto e o Chacal. |

## Onde mexer

- `scripts/world/day_night.gd`: horas, duração, horários das portas, respostas e cores do céu (`TINTS`, `NIGHT_COLOR`).
- `scripts/world/night_light.gd` + `assets/shaders/night_light.gdshader`: a noite é um retângulo que multiplica o mundo; até 48 luminárias por tela. Não usa `Light2D`, que aceita 16 por peça. A luz de cada setor (`ambient_audio.gd`) continua por baixo. Casas, galeria e Catacumbas não escurecem.
- `scripts/world/street_lamps.gd`: lista dos postes. `tools/noite/escolher_postes.gd` imprime uma lista nova quando o mapa mudar.
- `scripts/world/night_trade.gd`: portas, vendedores e bancas a cada hora cheia.
- `scripts/world/port_routine_catalog.gd`: o dia de cada morador (horas, lugares, casa e falas da noite). `port_routine.gd` conduz: perto de Senu todos andam; longe dele, ou quando a hora salta, já aparecem no lugar. `townsfolk.gd` continua sendo quem anda.
- `scripts/world/night_creatures.gd`: onde, quando e quantas criaturas surgem. `scripts/actors/night_enemy.gd`: como lutam; tempos em `enemy_tempo.gd`, prêmios em `economy.gd`. Olhos, brasas e o aviso do golpe são desenhados por cima da noite, em `night_light.gd`.
- `scripts/ui/clock_badge.gd`: medalhão do HUD com o sol e a lua.
- `scripts/ui/tower_wait_scene.gd`: animação da espera na torre; `tests/tower_wait_preview.gd` fotografa.
- Criaturas: `tools/noite/criaturas/{vulto,chacal}.py` esculpem e gravam as folhas de `assets/sprites/noite_v1` (corpo, brilho e tempos). O Vulto é malha 3D de verdade, montada em `malha.py` e iluminada no Blender: precisa de `pip install bpy OpenEXR`. O Chacal usa só numpy.
- Artes geradas: `tools/noite/bancas_fechadas.py`, `sol_e_lua.py`, `passagem_do_tempo.py`, `icones.py`, `batida_na_porta.py`.

Nos testes (`--qa`) o relógio nasce parado às 10h, com luz neutra. `tests/day_night_test.gd -- --qa` cobre o recurso; `tests/port_routine_test.gd` anda um dia inteiro com todos os moradores; `tests/night_creatures_test.gd` luta com o Vulto e a matilha; `tests/day_night_preview.gd` tira fotos em qualquer hora.

## Fora da rotina

Hori, Sabu e Ankhet ficam no lugar dia e noite: missões e o barco dependem deles. Os viajantes das estradas do norte também não seguem horário.
