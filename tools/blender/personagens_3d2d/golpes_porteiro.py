"""Dois golpes do Porteiro a partir do KayKit Character Animations 1.1 (CC0): Última Advertência e Último Nome. Ligado por render_porteiro.py -- --golpes. Mesmas 9 poses, segundos e eventos de
gatekeeper_attacks.json; os outros sete continuam os de clips_porteiro.py
(Investida e Varredura do preset foram testadas em 21/12/2026 e tinham menos movimento que as atuais).
"""
import golpes_presets as GP

NOVOS = ["warning", "last_name"]
FONTE = {"k2_talha": "Melee_2H_Attack_Chop"}
GIRO = {"k2_giro": "Melee_2H_Attack_Spin"}
# por golpe: ação, 7 quadros da fonte (pegada, carga, antecipação, aceleração, CONTATO, continuação, recuperação) e peso do corpo
POSES = {
    "warning": ("k2_talha", (4, 9, 14, 19.3, 22, 27, 34), (0, -.02, -.05, .02, .08, .08, .02)),
    "last_name": ("k2_giro", (4, 8, 12.5, 24, 33, 39, 50), (0, .06, .02, .02, .12, .12, .03)),
}
BRILHO = (0.55, 0.8, 1.0, 1.0, 1.0, 0.85, 0.6)


def ligar(C, rig):
    glb = GP.FONTES / "Rig_Medium_CombatMelee.glb"
    GP.instalar(rig, glb, FONTE, GP.MAPA_KK)
    GP.instalar(rig, glb, GIRO, GP.MAPA_KK, limite=None)      # o giro completo é o próprio golpe
    G = C.GUARD
    for nome, (acao, quadros, peso) in POSES.items():
        meio = [C.K(G, src=(acao, q / 24.0), drop=G["drop"] + p, grip=0.32, glow=b, mostra=1.0, ease="lin")
                for q, p, b in zip(quadros, peso, BRILHO)]
        C.CLIPS[nome] = C.attack([C.K(G)] + meio + [C.K(C.SETTLE)], nome)