extends RefCounted
## Opening conversation, v2 (13/12/2026): situates the player (the order, the attack, Iri,
## the Inversion, the Forgotten Port, the gatekeeper and the towers) and ends with the
## fisherman forgetting Senu mid-farewell. The approved v1 text is in git history.
## Display wrapping and pagination belong to the dialogue view, not the prose.

const LINES := [
	{"speaker":"PESCADOR", "expression":"neutral", "listener_expression":"concerned", "stage":"mooring", "text":"Passe por baixo do poste. Isso… Agora pode descer."},
	{"speaker":"SENU", "expression":"neutral", "listener_expression":"neutral", "text":"Que recepção. Esperava pelo menos alguém me cobrando taxa."},
	{"speaker":"PESCADOR", "expression":"sad", "listener_expression":"concerned", "text":"A esta hora já tinha gente brigando por um lugar para descarregar. Hoje só você. Os outros esqueceram o caminho até aqui."},
	{"speaker":"SENU", "expression":"concerned", "listener_expression":"sad", "text":"Esqueceram o caminho até o próprio cais?"},
	{"speaker":"PESCADOR", "expression":"sad", "listener_expression":"concerned", "stage":"port_name", "text":"Alguns esqueceram até o próprio nome. Já chamam este lugar de Porto dos Esquecidos."},
	{"speaker":"SENU", "expression":"concerned", "listener_expression":"sad", "text":"Estou procurando um homem. Iri, meu mestre. Um escriba mais velho, com os livros embrulhados num pano escuro."},
	{"speaker":"PESCADOR", "expression":"concerned", "listener_expression":"concerned", "text":"Pano escuro… Vi alguém assim antes de clarear. Pediu água, mas não soltou o embrulho nem para beber."},
	{"speaker":"SENU", "expression":"concerned", "listener_expression":"concerned", "text":"Ele estava ferido?"},
	{"speaker":"PESCADOR", "expression":"concerned", "listener_expression":"concerned", "text":"Andava devagar. Não vi sangue. Quem é você, para correr atrás de um velho a esta hora?"},
	{"speaker":"SENU", "expression":"sad", "listener_expression":"concerned", "stage":"order", "text":"O discípulo mais atrasado dele. Sou iniciado do Santuário da Primeira Palavra. Guardamos os textos de Hermes… ou guardávamos."},
	{"speaker":"SENU", "expression":"sad", "listener_expression":"concerned", "stage":"attack", "text":"Esta noite entraram no santuário e queimaram as salas de cópia. Nos separamos na fuga. Disseram que ele veio para o porto."},
	{"speaker":"PESCADOR", "expression":"sad", "listener_expression":"sad", "text":"Sinto muito. Eu devia ter perguntado se ele precisava de ajuda."},
	{"speaker":"SENU", "expression":"resolute", "listener_expression":"sad", "text":"Você deu água a ele. Já fez alguma coisa. Para onde ele foi?"},
	{"speaker":"PESCADOR", "expression":"concerned", "listener_expression":"resolute", "text":"Entrou pelo caminho dos armazéns. Depois, perdi de vista. Não posso jurar que era seu mestre."},
	{"speaker":"SENU", "expression":"resolute", "listener_expression":"concerned", "text":"É a primeira pista que tenho desde o ataque."},
	{"speaker":"PESCADOR", "expression":"concerned", "listener_expression":"resolute", "stage":"warning", "text":"Então vá com cuidado. Há homens armados lá dentro… e gente que já não sabe quem tem diante dos olhos."},
	{"speaker":"SENU", "expression":"concerned", "listener_expression":"concerned", "text":"Por causa da Inversão?"},
	{"speaker":"PESCADOR", "expression":"sad", "listener_expression":"concerned", "stage":"net", "text":"É o nome que os sacerdotes deram. Meu irmão passou aqui ontem. Perguntou quanto eu queria por esta rede."},
	{"speaker":"SENU", "expression":"concerned", "listener_expression":"sad", "text":"Ele não reconheceu você?"},
	{"speaker":"PESCADOR", "expression":"sad", "listener_expression":"concerned", "stage":"knot_pause", "text":"Não. Ficou esperando eu dizer o preço. Foi ele quem me ensinou a dar esses nós."},
	{"speaker":"SENU", "expression":"sad", "listener_expression":"sad", "stage":"lesson", "text":"Iri dizia que o nome não é a pessoa. Mas quem perde o nome perde o caminho de volta para si."},
	{"speaker":"PESCADOR", "expression":"concerned", "listener_expression":"sad", "stage":"gatekeeper", "text":"Então cuide do seu. Na porta velha há um guardião que pergunta o nome de todo mundo. Dizem que procura o dele."},
	{"speaker":"PESCADOR", "expression":"neutral", "listener_expression":"concerned", "stage":"towers", "text":"E se a cabeça pesar, suba numa das torres de vigia. Os velhos dizem que lá em cima a memória assenta."},
	{"speaker":"SENU", "expression":"resolute", "listener_expression":"neutral", "text":"Subir escada para pensar melhor. Iri ia gostar de você… Eu nem perguntei seu nome."},
	{"speaker":"PESCADOR", "expression":"sad", "listener_expression":"resolute", "text":"Djedi. Pelo menos hoje ainda é."},
	{"speaker":"SENU", "expression":"resolute", "listener_expression":"sad", "stage":"promise", "text":"Djedi. Eu sou Senu. Se você esquecer, eu volto e digo de novo."},
	{"speaker":"PESCADOR", "expression":"neutral", "listener_expression":"resolute", "stage":"knot", "text":"Vou dar um nó por você nesta rede. Nó é mais difícil de esquecer que nome."},
	{"speaker":"PESCADOR", "expression":"neutral", "listener_expression":"resolute", "stage":"forgetting", "text":"…Bom dia, rapaz. Chegou cedo. Precisa de ajuda com a corda?"},
	{"speaker":"SENU", "expression":"sad", "listener_expression":"neutral", "text":"Já amarramos, Djedi. Olhe a rede. O nó é meu."},
	{"speaker":"PESCADOR", "expression":"concerned", "listener_expression":"sad", "text":"Djedi… Isso, sou eu. Desculpe. Hoje a cabeça está longe."},
	{"speaker":"SENU", "expression":"resolute", "listener_expression":"concerned", "text":"Eu volto para contar o que encontrar."}
]

## Authored delivery beats in seconds. These drive acting, independently of
## text reveal speed, punctuation processing, or the reader revealing a line.
const DELIVERY_SECONDS := [
	2.9, 3.5, 7.1, 2.4, 4.9, 6.4, 5.9, 1.7, 5.1, 7.3, 7.2, 3.7, 3.5, 5.5, 2.6, 5.9, 1.7, 6.1, 1.7, 4.6, 5.4, 6.5, 5.9, 4.8, 1.8, 3.6, 4.4, 4.6, 2.6, 3.3, 2.2
]

static func legacy_lines() -> Array:
	var result: Array = []
	for line in LINES: result.append([line["speaker"], line["text"]])
	return result
