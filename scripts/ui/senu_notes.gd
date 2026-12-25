extends RefCounted
## Anotações do Senu (22/12/2026): o diário dele no caderno, em primeira pessoa, como as páginas
## de um viajante. Cada entrada aparece quando a história chega ao ponto dela (unlock) e fica
## marcada como nova até ser lida (flag "nota_<id>", gravada com o resto do save nas torres).
##
## Texto: parágrafos simples. {…} marca uma fala citada (tinta de lacre) e ~palavra~ uma palavra
## riscada. unlock: {} sempre; {"flag": x}; {"any": [flags]}; {"visited": sala}.

const CHAPTER := "Capítulo I · O despertar do discípulo"
const ENTRIES := [
	{"id": "sonho", "numeral": "I", "title": "O livro de páginas vazias", "place": "Antes do porto", "moment": "a noite do ataque",
		"unlock": {},
		"text": [
			"Sonhei com o homem de olhos de bronze. Ele me entregou este livro e disse: {“Não procures meu túmulo. Procura aquele que aprendeu a escrever no lugar dos deuses.”}",
			"Acordei com o livro nas mãos. As páginas estavam em branco, mas a lombada já estava gasta, como se alguém o tivesse carregado por anos. Naquela mesma noite atacaram a ordem, e Iri desapareceu.",
			"Iri dizia que um escriba não guarda o que vê: guarda o que entende. Pelos meus cadernos antigos, entendi pouco. Vou escrever aqui assim mesmo. Se eu ~esquecer~ me perder, estas linhas lembram por mim."]},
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
			"No Mercado das Cinzas as bancas estão cheias, mas ninguém lembra quem trouxe as cargas. Um mercador me vendeu um jarro e, logo depois, me perguntou se eu queria comprá-lo. Respondi que já tinha um igual. Ele elogiou meu gosto. Ri até a esquina. Depois ouvi ele perguntar a mesma coisa ao próximo, e parei de rir.",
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
			"Algo escreve por cima das memórias do cais. Iri sabia disso. ~Deve~ ~ter~ ~tido~ ~um~ ~bom~ ~motivo.~ Ele corrigia até o espaço entre as minhas letras e esqueceu de me avisar disto?"]},
	{"id": "lembrancas", "numeral": "VI", "title": "Três lembranças", "place": "Porta das Três Lembranças", "moment": "segundo dia",
		"unlock": {"any": ["seal_bells", "seal_water", "seal_stars"]},
		"text": [
			"A porta da guarita pede três lembranças: a Voz, a Maré e o Céu. Cada uma está escondida num canto do porto, guardada por um enigma que alguém teve o cuidado de deixar.",
			"Os sinos ao norte, a cisterna ao sul, o observatório a leste. Quem trancou essas lembranças queria que só um escriba paciente as encontrasse.",
			"Talvez o próprio Iri."]},
	{"id": "porteiro", "numeral": "VII", "title": "O Porteiro Sem Nome", "place": "Guarita do Retorno", "moment": "terceiro dia",
		"unlock": {"flag": "boss"},
		"text": [
			"O guardião perguntou meu nome antes de atacar. Respondi, e ele disse que eu não estava ali. Mandei procurar de novo, como se fosse um copista distraído. ~Não~ ~tive~ ~medo.~",
			"Depois ele perguntou onde estava escrito o nome dele. Eu tinha uma resposta engraçada pronta. Não usei. Quando caiu, não deixou corpo nem nome. Só um silêncio pesado e o selo da porta desfeito.",
			"Djedi tinha razão: há um guardião que pergunta o nome de todo mundo. Eu ainda lembro o meu. Escrevo para garantir: Senu."]},
	{"id": "limiar", "numeral": "VIII", "title": "O limiar das Catacumbas", "place": "Catacumbas do Eco", "moment": "terceiro dia",
		"unlock": {"flag": "complete"},
		"text": [
			"Desci até o limiar das Catacumbas. Lá embaixo, o eco devolve as palavras um pouco erradas, como um copista cansado.",
			"Iri passou por aqui. Reconheço o jeito dele de alinhar os glifos nas paredes.",
			"Comecei este caderno para achar Iri. Relendo, quase tudo aqui é sobre mim. ~Que~ ~falta~ ~de~ ~assunto.~ Amanhã continuo."]},
]

static func unlocked(entry: Dictionary, data: Dictionary) -> bool:
	var rule: Dictionary = entry.get("unlock", {})
	var flags: Dictionary = data.get("flags", {})
	if rule.has("flag"): return bool(flags.get(rule["flag"], false))
	if rule.has("visited"): return rule["visited"] in data.get("visited", [])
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
