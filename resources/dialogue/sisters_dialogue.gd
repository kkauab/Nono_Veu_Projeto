extends RefCounted
## Falas das Irmãs do Eco. Tabes, em ouro velho, diz o que foi; Sebat, em violeta, o que poderia
## ter sido. Cada linha: [quem fala, texto].

const NAMES := {"tabes": "TABES", "sebat": "SEBAT", "senu": "SENU"}
const TONES := {"tabes": Color("e6c46c"), "sebat": Color("b9a4f2"), "senu": Color("f2e6cf")}

const INTRO := [
	["tabes", "Um homem desceu a escada."],
	["sebat", "Teria voltado, se alguém o chamasse."],
	["tabes", "Choramos por ele."],
	["sebat", "Antes da hora."],
]
const SWAP := [
	["sebat", "Agora eu choro primeiro."],
	["tabes", "E eu chego depois."],
]
const FALL := [
	["tabes", "Ninguém chorou por nós."],
	["sebat", "Alguém teria chorado."],
	["senu", "Digam os nomes."],
	["tabes", "Tabes."],
	["sebat", "Sebat. É o mesmo, voltando."],
]
