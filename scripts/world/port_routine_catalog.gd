extends RefCounted

## O dia de cada morador (docs/DIA_E_NOITE.md): trabalho, almoço, noite na rua e lugar de dormir.
## O trabalho é a rotina de port_life_catalog.gd; aqui entra o resto. Horas do Porto, posições em tiles.
##
## - "wake": sai da cama. "lunch": [hora, paradas], por uma hora e meia.
## - "eve": larga o trabalho e vai para `night`, onde fica até a meia-noite.
## - "bed": quanto depois da meia-noite vai embora (0.25 = 0h15). Regra do Kauã (28/12/2026): até
##   0h ainda há gente na rua; depois disso cada um segue o seu rumo para dormir.
## - "home": casa de house_catalog.gd, nome em `HOMES`, ou um tile, para quem dorme ao relento.
## - "lines": o que diz à noite, no lugar das falas do dia.
## Paradas como no catálogo dos moradores: [tile, ação, segundos, extra].

const LUNCH_TIME := 1.5

## Portas sem interior: onde a pessoa some ao entrar.
const HOMES := {
	"casa_cais": Vector2(9.0, 19.6), "armazem_vozes": Vector2(30.6, 9.4), "arquivo": Vector2(7.0, -31.4), "templo_claustro": Vector2(-12.0, 6.6),
	"tenda_oeste": Vector2(45.0, -1.8), "tenda_leste": Vector2(50.0, -2.0), "tenda_sal": Vector2(60.6, 23.4),
	"tenda_estrada": Vector2(58.0, 20.4), "templo_ibis": Vector2(7.6, 74.4),
}

## Ditas por quem já está a caminho da cama.
const GOING := [
	"Já passou da meia-noite. A cama não espera, e eu também não.",
	"Boa noite. Se eu esquecer o caminho, os pés lembram.",
	"Amanhã começa cedo. Vá dormir também, viajante.",
	"A rua agora é dos gatos. Eu vou para casa.",
	"Fico mais um pouco e acordo sem saber quem sou. Melhor dormir.",
]
const SLEEPING := ["Dorme sentado, com a respiração lenta. Melhor deixar.", "Resmunga um nome que não é o seu e continua dormindo."]

const PEOPLE := {
	# Santuário e Claustro.
	"peregrina_santuario": {"home": "sacristia_santuario", "wake": 5.6, "lunch": [12.2, [[Vector2(.6, 1.2), "idle", 30.0]]], "eve": 18.6, "bed": .15,
		"night": [[Vector2(.4, .4), "chat", 9.0], [Vector2(-1.6, -2.0), "pray", 12.0], [Vector2(1.6, -.6), "idle", 8.0]],
		"lines": ["De noite a pedra do santuário ainda guarda o calor do dia. Encoste a mão.", "Rezo mais baixo agora. Os deuses também precisam de silêncio."]},
	"sacerdote_santuario": {"home": "sacristia_santuario", "wake": 5.2, "lunch": [13.0, [[Vector2(-3.4, -1.6), "idle", 30.0]]], "eve": 19.2, "bed": .5,
		"night": [[Vector2(-.4, 1.0), "chat", 10.0], [Vector2(-1.4, -1.2), "pray", 14.0]],
		"lines": ["À noite o Véu fica mais fino. Por isso acendemos as chamas: não para ver, para sermos vistos.", "Guardo a última vela até a meia-noite. Depois, quem vigia é a lua."]},
	"novico_claustro": {"home": "templo_claustro", "wake": 6.2, "lunch": [12.0, [[Vector2(-10.0, 11.6), "idle", 30.0]]], "eve": 18.2, "bed": .1,
		"night": [[Vector2(-9.0, 8.6), "idle", 9.0], [Vector2(-6.6, 11.0), "chat", 7.0], [Vector2(-4.4, 8.4), "idle", 6.0]],
		"lines": ["Conto as estrelas no lago, porque as do céu não param quietas.", "Se o mestre perguntar, eu estava estudando."]},
	# Cais dos Esquecidos.
	"pescador_cais": {"home": "sacristia_santuario", "wake": 4.8, "lunch": [11.0, [[Vector2(18.9, .4), "buy", 6.0, "peixeira"], [Vector2(17.2, 1.4), "idle", 14.0]]], "eve": 17.8, "bed": .05,
		"night": [[Vector2(10.0, .6), "chat", 9.0], [Vector2(8.6, 2.2), "fish", 24.0, -1], [Vector2(9.0, -.8), "idle", 8.0]],
		"lines": ["De noite o peixe sobe para ver a lua. É quando a rede enche.", "Deixo uma luz no cais até a meia-noite. Se meu irmão vier, vem por ela."]},
	"marinheiro_cais": {"home": Vector2(6.4, .6), "wake": 6.8, "lunch": [13.2, [[Vector2(8.0, .8), "idle", 30.0]]], "eve": 18.4, "bed": .6,
		"night": [[Vector2(11.0, .8), "chat", 10.0], [Vector2(12.0, -1.2), "idle", 9.0], [Vector2(9.2, .2), "chat", 8.0]],
		"lines": ["Durmo aqui mesmo, encostado no cais. Cama que não balança me dá enjoo.", "A lua puxa a maré, e a maré puxa a minha saudade."]},
	# Mercado das Cinzas.
	"carregador_mercado": {"home": "deposito_cargas", "wake": 5.4, "lunch": [12.4, [[Vector2(18.9, .4), "buy", 6.0, "peixeira"], [Vector2(20.0, 1.8), "drop", 1.0], [Vector2(20.2, 2.2), "idle", 20.0]]], "eve": 18.8, "bed": .1,
		"night": [[Vector2(20.4, .4), "chat", 9.0], [Vector2(22.8, -1.0), "idle", 8.0], [Vector2(21.0, 1.8), "chat", 7.0]],
		"lines": ["Hoje carreguei quarenta sacos. Ou o mesmo saco quarenta vezes.", "Sem carga nas costas eu ando torto. O corpo sente falta."]},
	"aguadeira_mercado": {"home": "casa_pesagem", "wake": 5.8, "lunch": [13.0, [[Vector2(23.0, 1.2), "idle", 26.0]]], "eve": 18.2, "bed": .25,
		"night": [[Vector2(21.6, .9), "chat", 9.0], [Vector2(19.6, 1.4), "idle", 7.0], [Vector2(22.8, 1.8), "chat", 8.0]],
		"lines": ["De noite a água fica mais fria e a conversa, mais quente.", "Lembrei para quem era o peixe! Não, já fugiu."]},
	"velho_mercado": {"home": "deposito_cargas", "wake": 7.0, "lunch": [12.0, [[Vector2(21.4, 2.2), "idle", 34.0]]], "eve": 17.4, "bed": .0,
		"night": [[Vector2(20.2, 1.2), "chat", 10.0], [Vector2(21.4, 2.4), "idle", 14.0], [Vector2(22.4, .2), "chat", 8.0]],
		"lines": ["As luminárias voltaram. Antes da cheia elas ficavam acesas a noite inteira.", "Sente um pouco. À noite até as cinzas deste mercado descansam."]},
	"mercadora_mercado": {"home": "casa_pesagem", "wake": 6.4, "lunch": [12.8, [[Vector2(23.2, 2.6), "buy", 6.0, "tamareiro"], [Vector2(22.6, 1.6), "drop", 1.0], [Vector2(22.4, 1.2), "idle", 18.0]]], "eve": 19.0, "bed": .35,
		"night": [[Vector2(22.6, .8), "chat", 9.0], [Vector2(21.8, -1.4), "idle", 7.0], [Vector2(20.8, .0), "chat", 9.0]],
		"lines": ["O lápis-lazúli só mostra as estrelas de dentro quando está escuro. Olhe.", "Escondo as joias antes de dormir. O difícil é lembrar onde."]},
	# Armazém, Jardim e Pátio das Memórias.
	"estivador_armazem": {"home": "emporio_merit", "wake": 5.5, "lunch": [12.6, [[Vector2(32.0, 3.0), "idle", 28.0]]], "eve": 18.4, "bed": .3,
		"night": [[Vector2(33.4, 2.0), "chat", 8.0], [Vector2(35.0, 4.4), "idle", 9.0], [Vector2(31.6, 2.6), "chat", 8.0]],
		"lines": ["Merit me deixa dormir nos fundos. Acordo cheirando a mirra.", "As vozes do armazém ficam mais altas de noite. Eu respondo, por educação."]},
	"velho_patio": {"home": "armazem_vozes", "wake": 6.6, "lunch": [12.2, [[Vector2(30.6, 26.4), "idle", 34.0]]], "eve": 17.6, "bed": .0,
		"night": [[Vector2(28.0, 23.4), "idle", 16.0], [Vector2(29.4, 24.6), "chat", 8.0]],
		"lines": ["Venho ouvir as cordas. É a única lembrança que chega inteira.", "Quando o alaúde para, eu sei que é hora de ir."]},
	"mendigo_alaude": {"home": Vector2(26.4, 22.2), "wake": 7.2, "eve": 18.0, "bed": .0,
		"night": [[Vector2(26.4, 22.2), "play", 24.0], [Vector2(26.4, 22.2), "idle", 6.0]], "lines": []},
	"padeira_jardim": {"home": "casa_cais", "wake": 6.0, "lunch": [12.4, [[Vector2(16.4, 27.6), "idle", 30.0]]], "eve": 18.6, "bed": .2,
		"night": [[Vector2(12.6, 23.0), "chat", 8.0], [Vector2(10.8, 21.6), "idle", 8.0], [Vector2(14.0, 24.6), "idle", 7.0]],
		"lines": ["De noite o jardim faz um barulho de bicho bebendo. É só a água, eu acho.", "Os juncos brilham quando a lua passa por cima. Colho amanhã."]},
	# Embarcadouro Velho e Cisterna.
	"estivador_embarcadouro_1": {"home": "armazem_cobre", "wake": 5.0, "lunch": [12.0, [[Vector2(28.0, 32.0), "idle", 30.0]]], "eve": 19.0, "bed": .05,
		"night": [[Vector2(29.0, 33.0), "chat", 9.0], [Vector2(27.4, 24.4), "idle", 10.0], [Vector2(28.4, 32.2), "chat", 7.0]],
		"lines": ["Depois do último navio eu fico olhando o escuro, para ver se vem mais um.", "De noite as marcas raspadas das caixas quase dá para ler com o dedo."]},
	"estivador_embarcadouro_2": {"home": Vector2(31.6, 33.2), "wake": 5.6, "lunch": [12.8, [[Vector2(31.0, 32.0), "idle", 30.0]]], "eve": 19.4, "bed": .5,
		"night": [[Vector2(30.2, 33.4), "chat", 9.0], [Vector2(31.4, 34.4), "idle", 9.0]],
		"lines": ["O capitão dorme no navio. Eu durmo no cais, para garantir que ele não me esqueça.", "Conto as ondas até dormir. Nunca passei de nove."]},
	"pescador_pier": {"home": "armazem_cobre", "wake": 4.6, "lunch": [11.4, [[Vector2(33.4, 36.4), "idle", 32.0]]], "eve": 18.0, "bed": .0,
		"night": [[Vector2(33.6, 38.0), "fish", 28.0, 1], [Vector2(31.0, 33.0), "chat", 9.0]],
		"lines": ["Peixe da noite não tem sombra. Dizem que nem devia ser pescado.", "Fico até a meia-noite. Depois disso, a linha puxa coisa que não é peixe."]},
	"aguadeira_cisterna": {"home": "casa_guarda", "wake": 5.8, "lunch": [12.6, [[Vector2(20.6, 36.4), "idle", 28.0]]], "eve": 18.4, "bed": .1,
		"night": [[Vector2(18.4, 32.6), "idle", 8.0], [Vector2(20.0, 31.4), "chat", 8.0], [Vector2(16.4, 32.4), "idle", 7.0]],
		"lines": ["Tarek me deixa dormir na Casa da Guarda. Em troca, levo água para o turno.", "À noite dá para ouvir as duas fontes. Uma delas fala mais alto."]},
	# Cais do Cobre e Reservatório.
	"estivador_cobre_1": {"home": "armazem_cobre", "wake": 5.2, "lunch": [12.2, [[Vector2(49.0, 35.2), "idle", 30.0]]], "eve": 18.8, "bed": .35,
		"night": [[Vector2(48.4, 36.0), "chat", 9.0], [Vector2(50.2, 37.0), "idle", 8.0]],
		"lines": ["O cobre esfria devagar. Encoste na pilha, é quase uma lareira.", "Se um navio chegar agora, que espere. Eu também sou gente."]},
	"carregador_cobre": {"home": "armazem_cobre", "wake": 5.5, "lunch": [12.8, [[Vector2(46.4, 36.0), "idle", 30.0]]], "eve": 18.8, "bed": .2,
		"night": [[Vector2(47.2, 36.6), "chat", 9.0], [Vector2(46.4, 39.0), "idle", 9.0]],
		"lines": ["Tomei um gole do vinho que carrego. Só para conferir se ainda era vinho.", "O mar de noite é igual ao armazém fechado: a gente só ouve."]},
	"alquimista_cobre": {"home": "armazem_cobre", "wake": 7.0, "lunch": [13.2, [[Vector2(50.0, 38.6), "idle", 26.0]]], "eve": 19.2, "bed": .7,
		"night": [[Vector2(48.6, 37.4), "chat", 8.0], [Vector2(51.4, 38.0), "idle", 9.0], [Vector2(47.4, 38.0), "idle", 7.0]],
		"lines": ["A prata só aceita a mudança sob a lua. O cobre é menos exigente.", "Anoto tudo antes de dormir. De manhã leio com a letra de um estranho."]},
	"aguadeira_reservatorio": {"home": "armazem_cobre", "wake": 6.0, "lunch": [12.4, [[Vector2(58.6, 30.4), "idle", 30.0]]], "eve": 17.8, "bed": .0,
		"night": [[Vector2(57.6, 33.6), "idle", 8.0], [Vector2(50.6, 35.6), "chat", 9.0]],
		"lines": ["Não olho para as estátuas depois que escurece. Elas olham de volta.", "Venho para perto do cobre à noite. Aqui pelo menos tem conversa."]},
	# Portão das Caravanas.
	"caravaneiro_portao": {"home": "tenda_oeste", "wake": 5.4, "lunch": [12.0, [[Vector2(44.6, 5.6), "idle", 32.0]]], "eve": 18.0, "bed": .4,
		"night": [[Vector2(50.6, 3.4), "chat", 9.0], [Vector2(49.2, 5.0), "idle", 9.0], [Vector2(52.6, 4.4), "chat", 8.0]],
		"lines": ["No deserto, a noite é que é hora de viajar. Aqui é hora de contar mentira.", "O cervejeiro guardou o último jarro para nós. Sente, se quiser."]},
	"carregador_caravana": {"home": "tenda_oeste", "wake": 5.8, "lunch": [12.6, [[Vector2(46.0, 6.4), "idle", 28.0]]], "eve": 18.6, "bed": .15,
		"night": [[Vector2(51.8, 3.2), "chat", 9.0], [Vector2(48.4, 4.0), "idle", 8.0]],
		"lines": ["A última carga do dia pesa o dobro. A primeira cerveja da noite, metade.", "Durmo na tenda ao lado dos camelos. Eles roncam menos."]},
	"sentinela_portao": {"home": "tenda_leste", "wake": 6.0, "lunch": [13.4, [[Vector2(48.0, 5.0), "idle", 26.0]]], "eve": 19.6, "bed": .75,
		"night": [[Vector2(45.0, 4.0), "idle", 8.0], [Vector2(49.6, 2.2), "idle", 8.0], [Vector2(47.0, 6.2), "chat", 6.0], [Vector2(53.4, 5.8), "idle", 7.0]],
		"lines": ["Faço a última volta à meia-noite. Quem estiver na rua depois disso, está por conta própria.", "O portão está fechado. Do lado de fora, alguma coisa ainda anda."]},
	# Fornos do Bronze.
	"remador_fornos": {"home": "forja_nakht", "wake": 5.6, "lunch": [12.2, [[Vector2(63.4, 4.4), "idle", 30.0]]], "eve": 18.4, "bed": .1,
		"night": [[Vector2(66.4, 3.4), "chat", 8.0], [Vector2(64.0, 5.0), "idle", 8.0]],
		"lines": ["Nakht deixa a gente dormir perto do forno. No frio, não tem casa melhor.", "O carvão de noite parece um céu de cabeça para baixo."]},
	"fundidor_fornos": {"home": "forja_nakht", "wake": 5.0, "lunch": [13.0, [[Vector2(69.6, 3.8), "idle", 28.0]]], "eve": 19.0, "bed": .45,
		"night": [[Vector2(67.6, 3.0), "chat", 9.0], [Vector2(69.4, 1.6), "idle", 9.0], [Vector2(66.6, 5.0), "chat", 7.0]],
		"lines": ["Abafo o fogo à meia-noite. Se ele dormir e eu também, amanhã a gente se entende.", "De noite dá para ver a cor certa do bronze. De dia, o sol mente."]},
	# Escadaria dos Peregrinos.
	"peregrina_escadaria": {"home": "casa_pesagem", "wake": 6.2, "lunch": [12.2, [[Vector2(21.4, -9.6), "idle", 30.0]]], "eve": 18.0, "bed": .0,
		"night": [[Vector2(24.6, -11.6), "chat", 9.0], [Vector2(22.4, -10.6), "idle", 8.0]],
		"lines": ["De noite os sinos ficam quietos, mas a corda ainda balança.", "Desço antes que o sono me alcance no meio da escada."]},
	"aguadeira_escadaria": {"home": "deposito_cargas", "wake": 5.6, "lunch": [12.8, [[Vector2(26.6, -10.4), "idle", 28.0]]], "eve": 18.4, "bed": .1,
		"night": [[Vector2(23.4, -12.2), "chat", 9.0], [Vector2(21.2, -12.6), "idle", 8.0]],
		"lines": ["Ainda sobra um pouco de água. Quem sobe de noite sobe com mais sede.", "O vento lá de cima desce para dormir também."]},
	"romeira_estelas": {"home": "casa_pesagem", "wake": 6.8, "lunch": [13.0, [[Vector2(28.8, -11.6), "idle", 30.0]]], "eve": 18.8, "bed": .05,
		"night": [[Vector2(25.6, -12.6), "chat", 9.0], [Vector2(28.6, -11.4), "pray", 10.0]],
		"lines": ["Sob a lua os pedidos das estelas aparecem melhor. Um deles é meu, eu sinto.", "Peço uma coisa por noite. Hoje pedi para lembrar do pedido."]},
	# Pátio dos Escribas e Arquivo.
	"escriba_patio": {"home": "arquivo", "wake": 6.4, "lunch": [12.4, [[Vector2(5.4, -14.6), "idle", 30.0]]], "eve": 18.6, "bed": .3,
		"night": [[Vector2(6.4, -24.0), "chat", 9.0], [Vector2(4.4, -22.6), "idle", 8.0], [Vector2(8.4, -27.0), "idle", 8.0]],
		"lines": ["Fico acordado para ver quem reescreve os nomes. Sempre durmo antes.", "A tinta fresca brilha no escuro. A velha, não."]},
	"escriba_arquivo": {"home": "arquivo", "wake": 7.0, "lunch": [12.0, [[Vector2(1.6, -27.4), "idle", 32.0]]], "eve": 18.2, "bed": .15,
		"night": [[Vector2(7.6, -24.6), "chat", 9.0], [Vector2(10.4, -25.6), "idle", 9.0]],
		"lines": ["Fecho o arquivo à meia-noite. Os nomes também precisam de escuro.", "Li um nome hoje e quase respondi."]},
	# Estrada do Sal.
	"caravaneiro_sal": {"home": "tenda_estrada", "wake": 5.4, "lunch": [12.4, [[Vector2(60.8, 19.4), "idle", 30.0]]], "eve": 18.4, "bed": .25,
		"night": [[Vector2(60.8, 17.6), "chat", 9.0], [Vector2(59.8, 19.0), "idle", 9.0]],
		"lines": ["O sal ao luar parece neve. Nunca vi neve, mas parece.", "Escuto as patas lá fora, na areia. Chacal, com sorte."]},
	# Ilhas: quem mora lá não sai de lá.
	"escriba_ibis": {"home": "templo_ibis", "wake": 6.0, "eve": 18.0, "bed": .2,
		"night": [[Vector2(12.4, 78.6), "idle", 12.0], [Vector2(11.0, 77.6), "pray", 10.0]],
		"lines": ["À noite o íbis de pedra parece mexer o pescoço. Não conto para ninguém.", "Repito a ordem das estelas até dormir. Olho, pena... como era mesmo?"]},
	"naufrago_recife": {"home": Vector2(80.2, 69.6), "wake": 6.4, "eve": 18.0, "bed": .4,
		"night": [[Vector2(81.6, 69.6), "idle", 12.0], [Vector2(79.0, 68.8), "idle", 9.0]],
		"lines": ["Deixo o lampião virado para o mar. Vai que o capitão perdeu a hora.", "Durmo de costas para o navio. Se ele partir, prefiro não ver."]},
}

## Quem de dia está na bancada ou dentro da loja e só aparece na rua depois de fechar. O vendedor
## da bancada e o dono da loja continuam sendo os de sempre; estes existem só fora do expediente.
## "post": bancada (id do vendedor) de onde sai e para onde volta; sem ele, sai da porta de "home".
const AFTER_WORK := {
	"noite_peixeira": {"look": "peixeira", "title": "Peixeira sem nome", "speed": 28.0, "post": "peixeira", "home": "deposito_cargas", "wake": 5.0, "eve": 19.0, "bed": .2,
		"night": [[Vector2(19.8, .2), "chat", 9.0], [Vector2(20.8, 2.6), "idle", 8.0]],
		"lines": ["Lavei as mãos três vezes. O peixe fica, como uma lembrança teimosa.", "Vendi tudo hoje. Ou não trouxe nada. A bancada está vazia, de qualquer jeito."]},
	"noite_tamareiro": {"look": "mercador", "title": "Vendedor de tâmaras", "speed": 27.0, "post": "tamareiro", "home": "casa_pesagem", "wake": 5.0, "eve": 19.0, "bed": .3,
		"night": [[Vector2(22.0, 2.0), "chat", 9.0], [Vector2(23.2, .2), "idle", 9.0]],
		"lines": ["As tâmaras que sobram eu divido. Amanhã elas seriam passado.", "No Faium, as noites eram mais claras. Ou eu é que era mais novo."]},
	"noite_padeira": {"look": "padeira", "title": "Padeira das caravanas", "speed": 28.0, "post": "padeira", "home": "tenda_oeste", "wake": 4.2, "eve": 19.0, "bed": .0,
		"night": [[Vector2(49.6, 3.8), "chat", 9.0], [Vector2(46.0, 4.6), "idle", 9.0]],
		"lines": ["Acendo o forno antes do sol, então não me segure muito.", "A massa de amanhã já está descansando. Só falta eu."]},
	"noite_cervejeiro": {"look": "caravaneiro", "title": "Cervejeiro do deserto", "speed": 28.0, "post": "cervejeiro", "home": "tenda_leste", "wake": 5.0, "eve": 19.0, "bed": .6,
		"night": [[Vector2(51.4, 4.6), "chat", 12.0], [Vector2(52.8, 2.8), "idle", 6.0]],
		"lines": ["De dia eu vendo. De noite eu bebo o que não vendi.", "Cada um aqui já contou a mesma história três vezes. Fica melhor a cada volta."]},
	"noite_salgador": {"look": "mercador", "title": "Salgador da estrada", "speed": 27.0, "post": "salgador", "home": "salgadeira_estrada", "wake": 5.2, "eve": 19.0, "bed": .1,
		"night": [[Vector2(61.8, 18.2), "chat", 9.0], [Vector2(60.4, 16.4), "idle", 8.0]],
		"lines": ["O sal seca até a conversa. Por isso falo pouco depois do trabalho.", "Nebet me aluga um canto da salgadeira. Durmo conservado."]},
	"noite_merit": {"look": "mercadora", "atlas": "merit", "title": "Merit", "speed": 28.0, "home": "emporio_merit", "eve": 19.2, "bed": .25,
		"night": [[Vector2(28.4, 2.2), "idle", 6.0], [Vector2(23.6, -.6), "chat", 10.0], [Vector2(26.4, 1.2), "idle", 7.0]],
		"lines": ["A loja fechou, mas o nariz não. Sinto a chuva de uma terra longe daqui.", "À noite colho o cheiro das flores que só abrem no escuro. Amanhã ele está num frasco."]},
	"noite_nakht": {"look": "estivador", "atlas": "nakht", "title": "Nakht", "speed": 29.0, "home": "forja_nakht", "eve": 20.2, "bed": .35,
		"night": [[Vector2(68.4, 4.2), "chat", 10.0], [Vector2(65.6, 1.6), "idle", 9.0]],
		"lines": ["Sem o martelo, eu escuto o resto do mundo. É mais baixo do que eu lembrava.", "Venho ver se eles abafaram o fogo direito. Confiar é bom, olhar é melhor."]},
	"noite_adiam": {"look": "caravaneiro", "atlas": "adiam", "title": "Adiam", "speed": 28.0, "home": "tenda_adiam", "eve": 20.2, "bed": .5,
		"night": [[Vector2(48.4, 2.4), "idle", 7.0], [Vector2(50.2, 5.4), "chat", 11.0], [Vector2(46.4, 3.2), "idle", 7.0]],
		"lines": ["As estrelas são o único mapa que ninguém consegue apagar.", "Pergunto a cada viajante por onde veio. De noite eles respondem a verdade."]},
}
