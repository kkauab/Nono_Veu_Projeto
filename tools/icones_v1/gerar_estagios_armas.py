"""Gera os ícones dos estágios das famílias de armas (fase 3, Gustavo, 15/12/2026).

O gerador do Kauã (gerar_icones_v1.py) grava os três estágios do Khopesh e das Adagas só em
64 px; a casa do inventário usa 32 px e o HUD 48 px. Este script reaproveita os mesmos desenhos
(khopesh/adagas/centrado, sem alterar nada lá) e grava os tamanhos que faltam:
armas/<arma>_<estágio>_32.png e _48.png para os estágios II e III.

Uso: python gerar_estagios_armas.py [pasta de saída]  (padrão: assets/ui/icones_v1)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gerar_icones_v1 as v1  # noqa: E402

OUT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "..", "assets", "ui", "icones_v1"))
# Mesmas contas do gerador: 32 px direto; 48 px é o desenho de 60 (khopesh) ou 58 (adagas)
# centrado pelo contorno, como HUD_ARMAS faz com o estágio I.
DESENHOS = {"khopesh": (v1.khopesh, 60), "adagas": (v1.adagas, 58)}


def main():
    os.makedirs(os.path.join(OUT, "armas"), exist_ok=True)
    for arma, (desenho, base_48) in DESENHOS.items():
        for tier, nome in enumerate(v1.TIER_NAMES[arma]):
            if tier == 0:
                continue
            desenho(tier, 32).save(os.path.join(OUT, "armas", "%s_%s_32.png" % (arma, nome)))
            v1.centrado(desenho(tier, base_48), 48).save(os.path.join(OUT, "armas", "%s_%s_48.png" % (arma, nome)))
    print("estágios gravados em", OUT)


if __name__ == "__main__":
    main()
