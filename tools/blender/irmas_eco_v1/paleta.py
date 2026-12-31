"""Paletas das Irmãs do Eco: cada material tem 3 tons (sombra, meio, luz) e a cor do contorno.

O render grava só ÍNDICES (material x tom); a cor entra aqui. A folha sai na paleta "ouro" (a que diz o que foi)
e `irmas_eco_v1_paleta.png` guarda uma linha por paleta, uma coluna por índice: o shader
`irmas_eco_v1_paleta.gdshader` troca a linha. Mudar cor = editar aqui e rodar `render_irmas.py -- --paleta`
(repinta a folha sem renderizar). Regra: numa mesma paleta nenhuma cor se repete (o shader procura pela cor).
"""
MATERIAIS = ["linho", "barra", "pele", "cinza", "cabelo", "fita", "faixa", "olho", "boca", "lagrima"]
TONS = 4        # sombra, meio, luz, contorno

PALETAS = {
    # O que foi: linho amarelado de tumba, ouro velho, pele quente.
    "ouro": {
        "linho": ("866a48", "cfaf7e", "f8e3b0", "2b2119"),
        "barra": ("574a40", "8b7863", "b8a27f", "221a15"),
        "pele": ("5d3626", "945c3c", "c58a5a", "24140f"),
        "cinza": ("857a70", "bdb3a2", "e4dccb", "2a2421"),
        "cabelo": ("120e14", "251c24", "4b3a3c", "0a080c"),
        "fita": ("935c12", "e29c1c", "ffd24e", "3a240c"),
        "faixa": ("70430b", "bd7a14", "f2b838", "2c1a08"),
        "olho": ("0d090b", "0e0a0c", "0f0b0d", "0c080a"),
        "boca": ("2a0c0d", "2b0d0e", "2c0e0f", "290b0c"),
        "lagrima": ("4c433f", "5d524c", "6e625a", "1c1816"),
    },
    # O que poderia ter sido: linho frio de luar, violeta, pele sem sangue.
    "violeta": {
        "linho": ("5f5a80", "a19cc4", "e0def5", "1f1b33"),
        "barra": ("423d60", "6c6690", "9a94bd", "181428"),
        "pele": ("43304f", "715574", "a2839c", "1b1224"),
        "cinza": ("77748c", "b2b0c6", "e2e2f0", "242234"),
        "cabelo": ("0d0b18", "1c1930", "3d3860", "08070f"),
        "fita": ("5a3aa0", "9a6fe0", "d9bcff", "22123f"),
        "faixa": ("3f2480", "6f45bd", "ab82f0", "190c36"),
        "olho": ("08060f", "09070f", "0a0810", "07050e"),
        "boca": ("210a26", "220b27", "230c28", "200925"),
        "lagrima": ("3c3850", "4b4662", "5b5675", "161422"),
    },
}
ORDEM = ["ouro", "violeta"]


def tabela(nome):
    """Lista de cores (0-255) na ordem dos índices: material * TONS + tom."""
    cores = [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for m in MATERIAIS for h in PALETAS[nome][m]]
    if len(set(cores)) != len(cores):
        raise ValueError("paleta %s: cor repetida" % nome)
    return cores
