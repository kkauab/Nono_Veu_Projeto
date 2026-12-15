# Senu — Chave-Lança do Porteiro

Terceira arma jogável, sem substituir as fontes de Senu/Khopesh/Adagas. Os cels do corpo compartilhado v6 são reutilizados; nos ataques, antebraços/empunhaduras próprios acompanham a haste. Rosto e apoio dos pés são preservados. Não são496 desenhos manuais: há composição articulada local e reutilização dos sprites reais, sem API paga.

- Mestre `senu_key_spear_v1.pxo`:496 cels,512×576, pivô256,400, escala0,26. Três camadas: arma posterior, corpo, arma/empunhaduras. `directions/*.pxo` permitem abrir/exportar por vista. Hashes protegem alterações manuais.
- `build_senu_key_spear.py` prepara fontes/cels/tempos; só reconstruir enquanto os hashes confirmarem que não há retoques manuais.
- `export_senu_key_spear.ps1` exporta pelo Pixelorama por vista, permite retomar via `-StagingDirectory`, compacta e importa. Não sobrescrever uma vista editada com o separador; preservá-la e conciliar com o mestre antes de validar.
- `validate_senu_key_spear.py`:1683 verificações de fonte/pixels/alpha/margens, corpo e contato JSON. O compositor do Pixelorama arredonda RGB até2/255 em pixels com composição de alpha; alpha e geometria coincidem exatamente. Fonte do corpo, cabeça e pés são comparados sem tolerância.

Runtime4096×5056 (~83 MB RGBA), carregado sob demanda pela apresentação da arma. Cada ação tem nove poses e compartilha o relógio de contato com `resources/weapons/key_spear_moves.json`. Locomoção reaproveita a fase e o corpo existentes; não se deforma a haste para imitar respiração. Uma pose da recuperação de esquiva foi inclinada para manter a arma inteira no canvas.

Provas/capturas em `qa/chave_lanca/`. `TESTAR_CHAVE_LANCA.cmd`: mesmo jogador/arma/combate, com progresso separado. Na partida normal, obter do Porteiro, equipar no inventário e meditar numa torre. Saves com o antigo marcador de coleção passam a permitir equipar, sem segunda vitória ou pagamento repetido.
