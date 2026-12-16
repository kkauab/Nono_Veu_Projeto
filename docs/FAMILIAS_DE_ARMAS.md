# Famílias de armas (fase 3)

Gustavo, 15/12/2026. Fase 3 do plano de expansão aprovado pelo Kauã (`DECISIONS.md`), feita depois da torre (fase 2). Base no GDD 6.9 ("domínio da arma" em três estágios) e nos ícones de estágio que o Kauã já tinha desenhado (`docs/ICONES_V1.md`).

## Regras

- **Família = a arma com três estágios.** O ID da arma nunca muda: saves, Forja (+1..+4) e têmperas do Nakht continuam valendo em qualquer estágio.
- **Domínio:** cada acerto em inimigo com a arma na mão soma 1, sem gastar Nous. Isso vale para golpe, poder e eco. O Selo de Mercúrio não conta. Ao encher, aparece o aviso "Domínio pleno" uma vez, e a barra para até a arma subir.
- **Subida só na torre:** com o domínio pleno, a Forja do menu da torre mostra a linha **Elevar: (nome do próximo estágio)**. Fora da torre nada sobe. Acertar não grava nada; a torre grava como todo o resto.
- **Cada estágio:**
  - o II melhora a técnica e o III fortalece o poder Q;
  - os dois somam um pouco de dano e trocam o nome e o ícone;
  - os dois mudam a cor dos acertos e do poder: lápis no II, ciano no III.
- **Chave-Lança:** família de um estágio só, até haver ícones dos estágios dela.

| Arma | Estágio | Nome | Dano | O que muda |
|---|---|---|---|---|
| Khopesh | I | Khopesh do Discípulo | — | — |
| | II (60 acertos) | Khopesh de Bronze | +3 | aparo preciso +0,05 s; a riposta perfeita espera 3,8 s (era 2,8) |
| | III (+160) | Khopesh Lendário | +6 | Riposta hermética +10 de dano (perfeita +18) e +8 px de alcance |
| Adagas | I | Adagas do Reverso | — | — |
| | II (100 acertos) | Adagas de Lápis | +1 por golpe | Passo de sombra 1,65× mais longo; eco +8 px de alcance |
| | III (+260) | Adagas do Nono Véu | +2 por golpe | corte de entrada +6 e eco +14 de dano |
| Chave-Lança | I | Chave-Lança do Porteiro | — | — |

A técnica do Khopesh II alarga a janela do aparo **preciso**, não a do aparo inteiro. Assim as animações do aparo, que usam `parry_window`, ficam como estão. As Adagas acertam duas vezes por golpe, por isso pedem mais acertos.

## Save

Os campos são opcionais (VERSION 1, como os da fase 2) e um save antigo carrega com os dois vazios:

- `mastery` guarda `{weapon_id: acertos somados}`;
- `weapon_stage` guarda `{weapon_id: 0..2}`.

Valores fora do limite, IDs desconhecidos ou frações fazem o save ser recusado. O limite é o total para o último estágio; a Chave-Lança só aceita 0.

## Arquivos

- `scripts/progression/weapon_families.gd`: dados dos estágios e regras puras (domínio, elevação, nome, ícone, cor, validação do save).
- `scripts/actors/player.gd`: o sinal `enemy_struck`, os estágios em `weapon_stage` e `_stage_value(chave)` no aparo, na Riposta e no Passo de sombra. O dano do estágio entra em `damage_bonus`, calculado em `port_demo._apply_upgrades`.
- `scripts/world/port_demo.gd`: liga o acerto ao domínio e tem `tower_ascend`, que funciona como `tower_forge`.
- `scripts/ui/tower_panel.gd`: linha Elevar na Forja. Com mais de 5 linhas, o passo entre elas encolhe.
- `scripts/ui/game_hud_v6.gd`: nome e ícone de 48 px do estágio.
- `scripts/economy/inventory_catalog.gd`, `scripts/ui/inventory_book_page.gd` e `scripts/ui/pause_notebook.gd`: nome, ícone e dano no inventário e no caderno.
- `scripts/progression/senu_sheet.gd`: a ficha mostra Família (estágio), Domínio e o ganho do estágio.
- `scripts/actors/combat_fx.gd`: `stage_accent`.
- `scripts/save/save_store.gd`: campos novos na jornada nova, validação e normalização.
- **Ícones:**
  - `tools/icones_v1/gerar_estagios_armas.py` grava os estágios II e III em 32 e 48 px. Ele reaproveita os desenhos do `gerar_icones_v1.py` sem alterá-lo.
  - Os 8 PNGs novos ficam em `assets/ui/icones_v1/armas/`.
  - Foram gerados aqui com um substituto mínimo da PIL, que reproduziu idênticos, pixel a pixel, 9 ícones já existentes do Kauã.

## Teste

`tests/weapon_families_test.gd`, com `-- --qa`, cobre:
- as regras e o limite do domínio;
- os ícones de cada estágio nos três tamanhos;
- os campos do save, incluindo os casos recusados e o save antigo;
- no mundo:
  - acertos reais enchendo o domínio sem gravar;
  - a elevação na Forja da torre;
  - nome, ícone, dano, ficha e cor do estágio;
  - a riposta do II, a Riposta do III e o Passo de sombra das Adagas III;
  - o estágio gravado ao levantar.
