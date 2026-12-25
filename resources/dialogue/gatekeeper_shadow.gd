extends RefCounted
## As três cenas do Porteiro em teatro de sombras: chegada, derrota e limiar das Catacumbas.
## As falas da chegada e da derrota são as aprovadas, lidas de gatekeeper_dialogue.gd; aqui só se
## diz em que lugar cada uma acontece. As do limiar são novas (25/12/2026).
##
## Passo: [lugar, marcação, segundos] é mudo e anda sozinho.
## [lugar, marcação, segundos de voz, expressão] pega a próxima fala e espera o jogador.

const Approved = preload("res://resources/dialogue/gatekeeper_dialogue.gd")

const INTRO := [
	["guarita", "entra", 2.7],
	["guarita", "ergue", 1.6, "neutral"],
	["guarita", "resposta", 3.4, "resolute"],
	["placas", "ouve", 1.6, "concerned"],
	["placas", "falta", 2.4, "sad"],
	["guarita", "insiste", 1.7, "resolute"],
	["chegadas", "cheio", 1.8, "neutral"],
	["chegadas", "some", 1.8, "sad"],
	["chegadas", "vazio", 2.2, "sad"],
	["guarita", "placa", 1.5, "concerned"],
	["guarita", "cresce", 2.4, "resolute"],
	["guarita", "golpe", .7],
]
const DEFEAT := [
	["guarita", "cai", 2.4],
	["guarita", "solta", 2.6, "sad"],
	["filha", "", 3.0, "sad"],
	["no_placa", "", 4.8],
	["guarita", "descansa", 3.0],
]
const THRESHOLD := [
	["descida", "", 4.6],
	["eco", "chama", 1.1, "concerned"],
	["eco", "devolve", 1.1, "concerned"],
	["eco", "apresenta", 2.4, "neutral"],
	["eco", "torce", 2.4, "neutral"],
	["eco", "nega", 2.0, "concerned"],
	["eco", "sozinha", 3.0, "sad"],
	["eco", "nega", 1.6, "concerned"],
	["eco", "irmas", 1.4, "neutral"],
	["mao", "", 6.4],
]
const THRESHOLD_TEXT := "SENU — Mestre?\n\nECO — Mestre?\n\nSENU — É Senu. Eu vim buscar você.\n\nECO — Eu vim buscar você, Senu.\n\nSENU — Não foi isso que eu disse.\n\nECO — Iri… por que você escreveu o meu nome?\n\nSENU — Eu não disse isso.\n\nECO — Ainda não."

static func steps(which: String) -> Array:
	var plan: Array = {"intro": INTRO, "defeat": DEFEAT, "limiar": THRESHOLD}[which]
	var text: String = {"intro": Approved.INTRO, "defeat": Approved.DEFEAT, "limiar": THRESHOLD_TEXT}[which]
	var lines := text.split("\n\n")
	var result: Array = []
	var next := 0
	for step: Array in plan:
		var entry := {"scene": step[0], "cue": step[1], "seconds": step[2], "speaker": "", "text": "", "expression": "neutral"}
		if step.size() > 3:
			var parts := lines[next].split(" — ", true, 1)
			entry["speaker"] = parts[0]
			entry["text"] = parts[1]
			entry["expression"] = step[3]
			next += 1
		result.append(entry)
	assert(next == lines.size(), "Toda fala precisa de um lugar")
	return result
