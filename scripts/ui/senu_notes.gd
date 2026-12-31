extends RefCounted
## Anotações do Senu (22/12/2026): o diário dele no caderno, em primeira pessoa, como as páginas
## de um viajante. Cada entrada aparece quando a história chega ao ponto dela (unlock) e fica
## marcada como nova até ser lida (flag "nota_<id>", gravada com o resto do save nas torres).
##
## Texto: parágrafos simples. {…} marca uma fala citada (tinta de lacre) e ~palavra~ uma palavra
## riscada. unlock: {} sempre; {"flag": x}; {"any": [flags]}; {"visited": sala}; {"collected": id};
## {"defeated": id}; {"alive": id} enquanto não foi vencido. Um parágrafo também pode ser
## [regra, texto] e só aparece com a regra cumprida (`written`).
## loose: folha solta, fora da numeração do capítulo; não conta como página em branco.

const CHAPTER := "Capítulo I · O despertar do discípulo"
const ENTRIES := [
	{"id": "sonho", "numeral": "I", "title": "O livro de páginas vazias", "place": "Antes do porto", "moment": "a noite do ataque",
		"unlock": {},
		"text": [
			"Sonhei com o homem de olhos de bronze. Ele me entregou este livro e disse: {“Não procures meu túmulo. Procura aquele que aprendeu a escrever no lugar dos deuses.”}",
			"Acordei com o livro nas mãos. As páginas estavam em branco, mas a lombada já estava gasta, como se alguém o tivesse carregado por anos. Naquela mesma noite atacaram a ordem, e Iri desapareceu.",
			"Iri dizia que um escriba não guarda o que vê: guarda o que entende. Então vou escrever aqui. Se eu ~esquecer~ me perder, estas linhas lembram por mim."]},
	{"id": "djedi", "numeral": "II", "title": "O nó de Djedi", "place": "Cais dos Esquecidos", "moment": "a chegada",
		"unlock": {"flag": "opening_seen"},
		"text": [
			"Cheguei ao porto na barca de Djedi, um pescador que ainda sabe o próprio nome. Contei que procuro Iri. Ele viu um homem com livros embrulhados seguir entre os armazéns, mas não sabe se era meu mestre.",
			"Antes de eu descer, Djedi deu um nó na rede por mim. Na despedida, esqueceu quem eu era no meio da frase. Só voltou a me reconhecer quando olhou para o nó.",
			"Chamam este lugar de Porto dos Esquecidos. Agora entendo por quê."],
		"sketch": "res://assets/ui/caderno_v2/esboco_barca.png",
		"margin": [["O nó de Djedi.", "red"], ["Ele se lembrou de mim", "red"], ["quando o viu.", "red"], ["", "note"], ["Nós lembram.", "note"], ["Pessoas esquecem.", "note"]]},
	{"id": "cinzas", "numeral": "III", "title": "O que se vende nas Cinzas", "place": "Mercado das Cinzas", "moment": "primeiro dia",
		"unlock": {"visited": "market"},
		"text": [
			"No Mercado das Cinzas as bancas estão cheias, mas ninguém lembra quem trouxe as cargas. Um mercador me vendeu um jarro e, logo depois, me perguntou se eu queria comprá-lo.",
			"Iri chamava isso de Inversão: o mundo continua de pé, mas os nomes escorrem das coisas, e depois das pessoas.",
			"Anoto aqui tudo o que compro. Neste lugar, não confio nem na minha memória."]},
	{"id": "vozes", "numeral": "IV", "title": "Vozes nas caixas", "place": "Armazém das Vozes", "moment": "primeiro dia",
		"unlock": {"visited": "p2"},
		"text": [
			"No armazém, as caixas sussurram quando ninguém está olhando. Encostei o ouvido numa delas e ouvi uma mulher dizendo o nome de um filho, várias vezes, como quem tenta não perdê-lo.",
			"Não sei se as vozes estão presas nas caixas ou se as caixas são tudo o que restou delas.",
			"Saí pelo leste, na direção das Caravanas, com o nome do menino repetindo na cabeça. Escrevo para que alguém ainda o guarde: Tamit."]},
	{"id": "retorno", "numeral": "V", "title": "O caminho de volta", "place": "Guarita do Retorno", "moment": "segundo dia",
		"unlock": {"flag": "shortcut"},
		"text": [
			"Iri deixou palavras gravadas no santuário: {“Se eu não voltar, procura a guarita. A passagem antiga leva de volta à Primeira Palavra.”}",
			"Procurei. O portão da guarita cedeu, e o caminho de volta estava ali o tempo todo, como ele escreveu. Ele esteve aqui antes de mim.",
			"Algo escreve por cima das memórias do cais. Iri sabia disso. Por que não me contou?"]},
	{"id": "lembrancas", "numeral": "VI", "title": "Três lembranças", "place": "Porta das Três Lembranças", "moment": "segundo dia",
		"unlock": {"any": ["seal_bells", "seal_water", "seal_stars"]},
		"text": [
			"A porta da guarita pede três lembranças: a Voz, a Maré e o Céu. Cada uma está escondida num canto do porto, guardada por um enigma que alguém teve o cuidado de deixar.",
			"Os sinos ao norte, a cisterna ao sul, o observatório a leste. Quem trancou essas lembranças queria que só um escriba paciente as encontrasse.",
			"Talvez o próprio Iri."]},
	{"id": "porteiro", "numeral": "VII", "title": "O Porteiro Sem Nome", "place": "Guarita do Retorno", "moment": "terceiro dia",
		"unlock": {"flag": "boss"},
		"text": [
			"O guardião perguntou meu nome antes de atacar. Respondi. Ele repetiu a pergunta, como se a resposta escorresse dele.",
			"Quando caiu, não deixou corpo nem nome. Só um silêncio pesado e o selo da porta desfeito.",
			"Djedi tinha razão: há um guardião que pergunta o nome de todo mundo. Eu ainda lembro o meu. Escrevo para garantir: Senu, discípulo de Iri."]},
	{"id": "limiar", "numeral": "VIII", "title": "O limiar das Catacumbas", "place": "Catacumbas do Eco", "moment": "terceiro dia",
		"unlock": {"flag": "complete"},
		"text": [
			"Desci até o limiar das Catacumbas. Lá embaixo, o eco devolve as palavras um pouco erradas, como um copista cansado.",
			"Iri passou por aqui. Reconheço o jeito dele de alinhar os glifos nas paredes.",
			"O livro que o homem de bronze me deu ainda tem muitas páginas em branco. Amanhã continuo."]},
	{"id": "casa_da_vida", "numeral": "IX", "title": "O outro registro", "place": "Casa da Vida", "moment": "Sala do Registro",
		"unlock": {"collected": "vida_registro"},
		"text": [
			[{"alive": "vida_arquivista"}, "Achei meu nome inteiro."],
			[{"defeated": "vida_arquivista"}, "Achei meu nome inteiro. {“Escreve o que eu não pude.”}"],
			"Se este registro é o verdadeiro, quem precisou do outro?"]},
	{"id": "estelas", "numeral": "", "title": "Nomes na pedra", "place": "Arquivo dos Nomes Velados", "moment": "folha solta", "loose": true,
		"unlock": {"any": ["vida_estela_1", "vida_estela_2", "vida_estela_3", "vida_estela_4", "vida_estela_5"]},
		"text": [
			"Copio as estelas como estão, para não confiar só na memória.",
			[{"flag": "vida_estela_1"}, "{“Neferu, padeira. O cais acordava com o cheiro do seu forno.”}"],
			[{"flag": "vida_estela_2"}, "{“Senbi, remador. Levou todos à outra margem e voltou sozinho.”}"],
			[{"flag": "vida_estela_3"}, "{“Iahmes, ferreiro. Nenhum barco seu perdeu um cravo.”}"],
			[{"flag": "vida_estela_4"}, "{“Taheret, tecelã. Fez uma vela inteira, sem emenda.”}"],
			[{"flag": "vida_estela_5"}, "Numa delas rasparam o começo: {“…, das marés. Contou sete cheias antes de contar nomes.”}"],
			[{"flag": "vida_khaemu"}, "O nome que faltava ao Registro é Khaemu, escriba das marés."]]},
	{"id": "pagina_iri", "numeral": "", "title": "A página de Iri", "place": "Nicho Selado", "moment": "folha solta", "loose": true,
		"unlock": {"collected": "vida_nicho_diario"},
		"text": [
			"Uma folha do diário de Iri, dobrada sobre a mesa. A letra é dele.",
			"{“O escriba me mostrou a sala de baixo. Disse que um nome guardado por uma só pessoa já está meio perdido. Perguntei como se guarda melhor. Ele riu e me deu água para a tinta.”}"]},
]

static func unlocked(entry: Dictionary, data: Dictionary) -> bool:
	return _met(entry.get("unlock", {}), data)

## A entrada como está escrita agora: só os parágrafos cuja regra já se cumpriu.
static func written(entry: Dictionary, data: Dictionary) -> Dictionary:
	var result := entry.duplicate()
	result["text"] = entry["text"].filter(func(part): return part is String or _met(part[0], data)).map(func(part): return part if part is String else part[1])
	return result

## Quantas páginas do capítulo ainda não foram escritas.
static func blanks(data: Dictionary) -> int:
	return ENTRIES.filter(func(entry): return not entry.has("loose") and not unlocked(entry, data)).size()

static func _met(rule: Dictionary, data: Dictionary) -> bool:
	var flags: Dictionary = data.get("flags", {})
	if rule.has("flag"): return bool(flags.get(rule["flag"], false))
	if rule.has("visited"): return rule["visited"] in data.get("visited", [])
	if rule.has("collected"): return rule["collected"] in data.get("collected", [])
	if rule.has("defeated"): return rule["defeated"] in data.get("defeated", [])
	if rule.has("alive"): return rule["alive"] not in data.get("defeated", [])
	if rule.has("any"):
		for flag in rule["any"]:
			if bool(flags.get(flag, false)): return true
		return false
	return true

static func is_read(entry: Dictionary, data: Dictionary) -> bool:
	return bool(data.get("flags", {}).get("nota_" + str(entry["id"]), false))

static func mark_read(entry: Dictionary, data: Dictionary) -> void:
	if data.has("flags"): data["flags"]["nota_" + str(entry["id"])] = true

## Quebra um parágrafo em palavras com estilo: "" comum, "quote" fala citada, "struck" riscada.
static func words(paragraph: String) -> Array:
	var result := []
	var quoting := false
	for raw in paragraph.split(" ", false):
		var word: String = raw
		if word.begins_with("{"):
			word = word.substr(1)
			quoting = true
		var closes := word.ends_with("}")
		if closes: word = word.left(word.length() - 1)
		var struck := word.length() > 2 and word.begins_with("~") and word.ends_with("~")
		if struck: word = word.substr(1, word.length() - 2)
		result.append([word, "struck" if struck else ("quote" if quoting else "")])
		if closes: quoting = false
	return result
