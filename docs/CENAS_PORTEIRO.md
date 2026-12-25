# Cenas do Porteiro e gancho das Catacumbas (25/12/2026)

Mesmo teatro de sombras da abertura: **sombra é memória, cor é o presente** (`docs/ABERTURA_SOMBRAS.md`). Kauã aprovou o canvas antes da implementação.

## O que acontece
1. **Chegada** (primeira entrada na arena): o mapa perde a cor, o pano se fecha e as falas aprovadas ganham cena. O pano se abre com a luta começando e a câmera em Senu.
2. **Metade da luta:** não sai do mapa. A cor some enquanto ele grita e volta com a segunda fase.
3. **Derrota:** falas aprovadas; sem nome para escrever, Senu amarra um nó na placa vazia, como Djedi na abertura. Depois a câmera mostra o portão aberto, como antes.
4. **Gancho** (primeiro passo em `a02`): a sombra de Senu responde por ele e se abre nas Irmãs do Eco; uma mão escreve e risca o nome de Senu, com o embrulho de Iri ao lado. Fica em dúvida de quem é a mão.

As falas do Porteiro continuam em `resources/dialogue/gatekeeper_dialogue.gd`, sem mudança. As do limiar são novas, em `THRESHOLD_TEXT` de `gatekeeper_shadow.gd`.

## Arquivos
- `resources/dialogue/gatekeeper_shadow.gd`: roteiro (cenário, marcação, fala e tempo de cada passo).
- `scripts/ui/shadow_scene.gd`: toca uma cena curta no meio do jogo. Avisa `covered` (mapa escondido) e `finished`. Enter/E/clique avança; Espaço por 3 s pula.
- `scripts/ui/shadow_stage_gatekeeper.gd`: cenários e poses. Bonecos e contornos em `shadow_puppet.gd` e `shadow_shapes.gd`.
- `scripts/world/gatekeeper_encounter.gd`: decide quando cada cena abre. Recompensas, portões e progresso são os mesmos.

Cada cena passa uma vez (`gatekeeper_intro_seen`, `flags.boss`, `flags.complete`) e, como o resto do progresso, só fica gravada na próxima torre.

Voltar aos balões e ao texto do limiar: `-- --cenas-porteiro-antigas`. Teste: `tests/gatekeeper_shadow_test.gd` com `-- --qa`.
