# Vestes (skins) do Senu

Aprovadas por Kauã em 01/01/2027, a partir do canvas "Skins do Senu". São só aparência: dano, tempos, colisão e atributos não mudam.

| Veste | Onde | Como liberar | Lida de |
|---|---|---|---|
| Discípulo | Porto | já vem com Senu | |
| Eco das Irmãs | Catacumbas do Eco | vencer as Irmãs do Eco | `defeated`: `irmas_do_eco` |
| Linho do Escriba | Casa da Vida | vencer o Arquivista | `defeated`: `vida_arquivista` |
| Bronze do Porteiro | Guarita do Retorno | vencer o Porteiro Sem Nome | `defeated`: `porteiro` |
| Pano da Maré | Ilhas | visitar Bennu, Íbis e o Recife do Navio | `visited`: `isle`, `ibis`, `wreck` |
| Noite do Chacal | Porto à noite | vencer um Vulto e um Chacal de Cinza | `flags`: `noite_vulto`, `noite_chacal` |

## No jogo

- **Caderno:** fita "Vestes" (`scripts/ui/notebook_skins_page.gd`). Mostra Senu com a arma que está na mão, gira em oito direções, corre e golpeia. A veste bloqueada aparece na prévia, mas não se veste.
- **Aviso:** `scripts/progression/skin_rewards.gd` espera 7 s depois da conquista, para não cobrir os avisos do chefe.
- **Save:** só `skin` (opcional), gravado na torre como o resto da jornada. O que está liberado é calculado, então jornadas antigas recebem na hora o que já conquistaram. Versões antigas do jogo abrem o save e ignoram o campo. A noite só marcou vitórias a partir desta versão.
- **Quem desenha:** `View.wear()` em `senu_3d2d_view.gd` e `Remo.wear()` em `senu_remo_view.gd` trocam o atlas de tudo que usa o Senu 3D+2D: terra, mar, barco, sombra e prévia. Sem a arte da veste, vale a roupa de sempre. `--senu-antigo` não tem vestes.
- **Não mudam de roupa:** os retratos dos diálogos e o teatro de sombras.

## Arte

`assets/sprites/senu_3d2d_v1/skins/<id>/`, 13 atlas por veste (5.888 quadros), com os mesmos nomes, clipes, tempos e eventos da roupa de sempre. Os quadros da página ficam em `assets/ui/vestes/`: `<id>_pintura.png` (liberada), `<id>_traco.png` (bloqueada, em sépia) e `<id>.png` (rosto do aviso). Mostram o Senu do jogo em pé, de corpo inteiro: `tools/blender/senu_3d2d_v1/figura_vestes.py` faz a figura e a pose de cada veste, e `tools/pixelorama/build_vestes_v1.py` põe o fundo e reduz.

Peças e cores: `tools/blender/senu_3d2d_v1/skins.py`. Para refazer, na raiz do projeto:

```
PYTHON_BPY=python bash tools/blender/senu_3d2d_v1/skins.sh chacal eco
SO="comum mar" bash tools/blender/senu_3d2d_v1/skins.sh chacal
```

A simulação da capa é a mesma para todas; fica em `tmp/skins/` e deve ser apagada se os clipes mudarem. O remo usa o casco de `qa/objetos_3d/casco_v3` (`casco.py --textura`).

**Novo golpe ou clipe do Senu:** refaça também o atlas de cada veste. `tests/senu_skins_test.gd` acusa o que faltar.
