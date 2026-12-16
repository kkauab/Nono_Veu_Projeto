# Senu/Quaternius v6 — encaixe da capa no ombro

Kauã mostrou que a v5 ainda formava uma peça alta e rígida atrás do pescoço. A v6 refaz o encaixe visual: topo estreito e franzido na parte externa da ombreira esquerda, queda lateral mais curta e balanço amortecido. A tira rígida e o fecho separado da v5 foram retirados.

A fixação acompanha a pose atual da ombreira, inclusive entre as amostras do tecido. A parte livre usa poses com inércia e correções de afastamento das malhas reais do corpo, braços e roupas. As camadas de fixação sob a ombreira são tratadas como contato da roupa; a verificação de atravessamentos cobre a parte livre a partir da quarta faixa.

Os movimentos de corpo inteiro das adagas da v5 continuam iguais: apoio dos pés, flexão dos joelhos, quadril e tronco acompanhando os cortes. J continua com dois contatos de 10 em 0,075/0,17 s; F com um contato de 17 em 0,24 s. Os outros cinquenta movimentos do corpo, o sprite 2D e as regras da campanha foram preservados.

## Testar

Feche a janela anterior e abra `TESTAR_SENU_QUATERNIUS.cmd`, `TESTAR_SENU_3D_2D.cmd` ou `TESTAR_SENU_QUATERNIUS_V6.cmd`. A janela deve indicar v6. Tab escolhe Adagas; J/F fazem os golpes, Q o especial, Espaço esquiva, WASD/setas escolhem oito direções e Shift corre. 2 mostra o 3D ao vivo; 3 os sprites. X desliga efeitos para observar o corpo e a capa.

Executável/ZIP independentes em `build/senu_quaternius_v6/`. O laboratório não carrega nem grava a jornada. Versões anteriores mantidas em seus atalhos próprios.

## Conferência final

- Movimento: 670/670, incluindo cinquenta clipes anteriores preservados e seiscentas amostras sem cortes nas bordas.
- Comandos e contatos: 218/218; controles e folhas: 1291/1291.
- 3D/sprites: 360 comparações aprovadas. Os 5.584 quadros das três armas foram gerados novamente.
- Superfície livre: 4.390 poses e posições intermediárias verificadas com os triângulos efetivamente usados pelo renderizador, contra corpo, braços, braceletes, ombreira e pernas. Nenhum atravessamento detectado nessa rodada. A fixação coberta pela ombreira não integra essa superfície livre.
- Rig com 77 ossos e 52 clipes; 34 peças de equipamento mantidas nas mãos corretas. Trinta fontes/arquivos anteriores protegidos e 108 dependências do pacote conferidas; execução independente A/B/C, ZIP e licenças verificados.
- A leitura artística continua sujeita à avaliação do jogador. Não foi repetido o benchmark geral de desempenho.

## Fontes

Gerador final: `tools/blender/senu_quaternius_v6/render_safe_cape.py`. Fontes do corpo e poses em `blender/personagens/senu_quaternius_v6/`, incluindo `cloth_pose_seeds.npz`; modelo, atlas e dados finais em `assets/models/senu_quaternius_v6/`. O movimento final do tecido depende da apresentação do laboratório e de seus dados de vértices; não é uma simulação que reage a qualquer cenário.

Capturas e resultados em `qa/senu_quaternius_v6/`: `capa_no_jogo_oito_vistas.png`, `render_safe_cape.json`, `cloth_intersections.json`, `motion_checks.json`, `dagger_contacts.json`, `input_and_atlas.json`, `live_baked_checks.json`, `package_manifest.json` e `validation.json`.

Créditos e licenças Quaternius Standard CC0 acompanham o pacote; figurino e armas próprios mantêm a autoria do projeto. Nenhum commit, push ou merge realizado.
