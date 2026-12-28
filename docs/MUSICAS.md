# Músicas do jogo (25/12/2026)

Escolha de Kauã: ouviu as amostras, pediu mais emoção na luta com uma fase 2 frenética e temas para os bairros, e aprovou ("TOP GOSTEI").

## A ideia
Todas nascem de um tema de nove notas em escala hijaz de Ré (lá, si bemol, lá, sol, fá sustenido, sol, fá sustenido, mi bemol, ré). **A nona nunca toca.** Fica guardada para um momento futuro da história.

## Onde toca cada uma
| Tema (`assets/audio/music/temas/`) | Lugares |
|---|---|
| `porto_dos_esquecidos` | Cais, Ponte, Embarcadouro |
| `mercado_das_cinzas` | Mercado, Caravanas, Armazém |
| `fornos_do_bronze` | Fornos, Cais do Cobre |
| `jardim_inundado` | Jardim, Claustro |
| `arquivo_dos_nomes` | Arquivo, Escribas, Alcova |
| `tres_sinos` | Três Sinos, Peregrinos, Santuário |
| `estrada_do_sal` | Estrada do Sal, Farol |
| `aguas_do_aqueduto` | Aqueduto, Reservatório, Cisterna, Comportas |
| `observatorio` | Observatório |
| `catacumbas_do_eco` | Catacumbas, Descida e Galeria do Eco, Santuário Soterrado |
| `patio_das_memorias` | Pátio das Memórias, Guarita, arena depois da vitória |
| `ilhas` | Bennu, Íbis, Navio Esquecido, barco |
| `porteiro_fase1`, `porteiro_virada`, `porteiro_fase2` | luta do Porteiro |

## Regras
- `scripts/audio/place_music.gd`: troca após 2 s no bairro novo, com fusão de 3,5 s; o tema continua de onde parou. Mais baixa dentro de casa, em conversa, em pausa e perto do Mendigo das Cordas. Muda na abertura, nas cenas de sombra e na arena antes da luta.
- `scripts/audio/gatekeeper_music.gd`: a fase 1 entra com a luta; na metade ela se cala, o grito dispara a virada (4,2 s) e a fase 2 entra no fim dela ou quando a luta voltar. Morrer ou vencer cala tudo.
- Volumes nas constantes `*_DB` do começo de cada script. Bus `Musica`.
- Voltar ao que era: `-- --musicas-antigas` (`gatekeeper_music_antiga.gd` e os WAV antigos continuam no projeto).
- Teste: `tests/music_test.gd` com `-- --qa`.

## Origem
Composição original, montada por código em `tools/audio/musicas/` com gravações de instrumentos reais em domínio público (CC0): VCSL e VSCO 2 Community Edition, de Versilian Studios (`github.com/sgossner/VCSL` e `github.com/sgossner/VSCO-2-CE`). Pode ser usada em jogo vendido, sem crédito obrigatório. Os programas ficam como registro: os caminhos no topo de `samp.py` e `eng.py` apontam para a máquina onde rodaram, e os 15 GB de gravações não estão no repositório.
