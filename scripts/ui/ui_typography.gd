extends RefCounted
## Letra do jogo inteiro (25/12/2026, pedido de Kauã): Alegreya Sans, Medium na leitura e Bold nos
## títulos. Vem com o jogo, então fica igual em todo computador, com os acentos do português.
## As variações `letra_*.tres` ligam os algarismos altos (o zero comum desta letra parece um "o").
const SOURCE = preload("res://assets/fonts/letra_leitura.tres")
const TITLE_SOURCE = preload("res://assets/fonts/letra_titulo.tres")
static var _crisp := {}

static func body() -> Font:
	return SOURCE

static func title() -> Font:
	return TITLE_SOURCE

## Para o texto desenhado direto em pixels da janela: sem sobreamostragem, cada letra é
## rasterizada no tamanho pedido.
static func crisp(heavy := false) -> Font:
	if not _crisp.has(heavy):
		var variation := (TITLE_SOURCE if heavy else SOURCE).duplicate() as FontVariation
		var face := variation.base_font.duplicate() as FontFile
		face.oversampling = 1.0
		variation.base_font = face
		_crisp[heavy] = variation
	return _crisp[heavy]

static func make_theme() -> Theme:
	var result := Theme.new()
	result.default_font = body()
	result.default_font_size = 16
	return result
