# Nova luta do Porteiro Sem Nome (28/12/2026)

Pedido do Kauã: movimento refeito, combos rápidos, mais golpes e um chefe que se move pela arena. Plano aprovado por ele no mesmo dia.
Voltar à luta anterior: `-- --luta-porteiro-antiga` (ou `--porteiro-antigo`, que volta também o desenho).

## Onde fica
| O quê | Arquivo |
|---|---|
| Decisões, movimento e golpes | `scripts/actors/porteiro_luta/porteiro_luta.gd` (estende `nameless_gatekeeper.gd`) |
| Quadros e eventos | `scripts/actors/porteiro_luta/vista.gd` + `assets/sprites/porteiro_luta_v1/` |
| Marcas no chão, rastro, corrente | `chao.gd` |
| Eco, lança no ar, correntes que fecham o campo | `eco.gd`, `lanca.gd`, `guarita.gd` |
| Alcance, dano, ritmo, brechas | `resources/bosses/porteiro_luta.json` |
| Animação (Blender) | `tools/blender/personagens_3d2d/clips_porteiro_luta.py` e `render_porteiro_luta.py` |
| Teste | `tests/porteiro_luta_test.gd` |

Encontro, cenas de sombra, falas, música, recompensas e save são os de sempre.

## Pés presos ao chão
- Cada passo é uma perna com IK: o pé de apoio fica no mesmo ponto do chão enquanto o corpo passa. O atlas guarda a passada em px e o jogo escolhe o quadro pela distância andada.
- Ronda, cerco e recuo usam só as oito direções da animação. O corpo gira uma vista por vez.
- Nos golpes, o atlas traz a `raiz` (px que o corpo avança em cada meio tique) e o jogo anda por ela.
- Conferir o deslize: `render_porteiro_luta.py -- --conferir`.

## Golpes
Fase 1: Ronda do Guarda (3 golpes, às vezes para no segundo), Investida da Guarita (prende em pilar, muro, braseiro ou estátua), Salto do Registro, Golpe do Registro (duplo), Passo Atrás, Cabo da Lança (em quem fica nas costas), Lança Lançada, Sino do Esquecimento e Última Advertência (segura por tempos diferentes).
Fase 2: Eco do combo, Correntes do Limiar (puxam o Senu), Nomes Esquecidos, Fechar a Guarita e Golpe do Último Nome. Abaixo de 20% da vida ele acelera e as brechas crescem.

## Justiça
- A mira acompanha até 0,16 s antes do golpe; aí a lança brilha e ele não corrige.
- Primeiro golpe de um combo avisa por 0,54 s; os seguintes vêm a cada 0,42 a 0,46 s.
- Lança Lançada: a volta também fere (15). A lança treme e brilha 0,45 s antes e volta em curva por onde o Senu estava 0,16 s antes do puxão; pilar no caminho protege. Dá para esquivar ou aparar.
- Fechar a Guarita: três correntes, com um golpe entre uma e outra, em diagonais sorteadas que não repetem as da vez anterior; sobram cerca de 50%, 30% e 18% do campo. Cada uma avisa 0,9 s, nunca separa o Senu do Porteiro, e encostar tira 8. Abrem 8 s depois da última.
- Brecha de 1,0 s ou mais no fim de cada combo. Presa no pilar ou de joelhos: cerca de 2 s.
- O eco espera se o Porteiro estiver para acertar: os dois nunca batem no mesmo instante.
- Um Senu automático com a mesma perícia levou de 234 a 277 de dano por luta na nova e 198 na anterior.

## Refazer a arte
`render_porteiro_luta.py -- --clipes todos --cels tmp/porteiro_luta`, depois `--pontas` e `--montar`. As 8 direções de um quadro saem num render só.
