# Distribuição independente para Windows

O jogador recebe um instalador ou um ZIP com executável e pacote de dados. Não precisa instalar Godot, Blender ou Python. Esta edição se destina a Windows 10/11 x86_64 com suporte a OpenGL 3.3; Linux, macOS e celulares precisam de exportações próprias.

## Arquivos da entrega

- `O_Nono_Veu_Setup.exe`: instalação por usuário, sem exigir administrador, com desinstalador e atalhos. A pasta padrão é `%LOCALAPPDATA%\Programs\O Nono Veu`.
- `O_Nono_Veu_Windows_Portatil.zip`: extrair a pasta inteira e abrir `O_Nono_Veu.exe`; manter o `.pck` ao lado.
- `SHA256SUMS.txt`: verificação dos dois arquivos antes de redistribuir.
- `O_Nono_Veu/VERSAO.json`: versão, data UTC de geração, base Git e indicação de alterações locais. A entrega não equivale necessariamente a um commit limpo.
- `LEIA-ME.txt` e `LICENCAS/`: instruções, créditos e licenças do motor, de suas dependências e da fonte.

O código do jogo permanece no pacote de recursos compilado, que não deve ser tratado como criptografia ou proteção contra extração. Fontes `.pxo`/`.blend`, ferramentas, testes, documentos de produção, pastas de QA e segredos locais não são distribuídos.

## Geração automática no GitHub

`.github/workflows/instalador.yml` roda quando a `main` recebe mudança no jogo ou na geração do instalador (mudanças só em documentos, `art/` ou `blender/` não contam). Ele usa os mesmos `build_windows.py` e `verify_windows.py` descritos abaixo e, se tudo passar, cria uma versão `v0.2.0-demo.<número>` em Releases. Se algo falhar, nada é publicado e a versão anterior continua no ar.

- Link fixo da versão mais nova: `https://github.com/kkauab/nono_veu_projeto/releases/latest/download/O_Nono_Veu_Setup.exe`. O repositório é público: qualquer pessoa com o link baixa, sem conta.
- Em pull request que muda a geração, ele gera e testa, mas não publica.
- Para gerar à mão: aba **Actions** > **Instalador do Windows** > **Run workflow**, na `main`. Para pausar: **Disable workflow**, na mesma página.
- O jogo já instalado não se atualiza sozinho: é preciso baixar e instalar por cima. O progresso é mantido.
- Ao mudar o número da demo, altere `VERSAO` nesse arquivo, `file_version`/`product_version` em `export_presets.cfg` e `VersionInfoVersion` em `windows_setup.iss`.

## Gerar novamente nesta máquina

Execute `GERAR_SETUP.cmd`, ou use:

```powershell
python tools/distribution/build_windows.py --version 0.1.0-demo
```

Python, Godot 4.7.2 e o compilador Inno Setup são necessários apenas na máquina de produção. O caminho do Godot pode ser informado com `--godot`; o do compilador, com `--compiler`. A versão aceita letras, números, ponto, hífen e sublinhado.

O gerador cria pastas novas em `build/windows/<data UTC>/` e `build/releases/<versão>-<data UTC>/`. A localização da última entrega concluída fica em `build/ULTIMA_ENTREGA.txt`. Ele nunca apaga entregas anteriores, altera o `JOGAR.cmd` ou exporta por cima da pasta principal.

Antes de exportar, copia apenas `project.godot`, `export_presets.cfg`, `assets/`, `scripts/`, `resources/` e `scenes/`. Registra os hashes e verifica se os originais mudaram durante a operação; em caso de mudança concorrente, interrompe e pede nova execução. A importação do Godot ocorre na cópia, preservando os arquivos `.import` da pasta principal.

O preset inclui JSONs e textos lidos por `FileAccess`, necessários aos atlas e às definições de combate. Uma exportação que abre mas omite esses arquivos não é uma entrega válida. Cenas e scripts de estudo em `scenes/art/` e `scripts/art/` são excluídos, assim como os modelos 3D de `assets/models/`. Exceção: o jogo usa `scripts/art/personagens_3d2d/manifest_sheet.gd` e `scripts/art/senu_3d2d_v1/flipbook.gd`, que precisam ir no pacote; o ensaio do PCK carrega cada script do jogo e acusa a falta. O ícone do EXE e do instalador é `assets/ui/icon_v.ico`, gerado de `icon_v.svg`. O cache de recursos importados pode ser copiado para acelerar a preparação, mas o Godot ainda valida/reimporta os arquivos necessários.

## Ferramentas oficiais utilizadas

Preparadas em `build/dependencies/`, fora do versionamento:

- [Templates Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/): arquivo `Godot_v4.7.2-stable_export_templates.tpz`, conferido com o `SHA512-SUMS.txt` da mesma versão. Extrair de `templates/` os arquivos `windows_release_x86_64.exe`, `windows_debug_x86_64.exe` e `version.txt` para `build/dependencies/templates/`.
- [Inno Setup 6.7.4](https://jrsoftware.org/isdl.php): instalador oficial com assinatura válida de Pyrsys B.V. Preparado em modo portátil, com `/PORTABLE=1 /VERYSILENT /NORESTART /CURRENTUSER /NOICONS /TASKS= /DIR=<pasta absoluta build/dependencies/inno>`. O compilador fica em `ISCC.exe`; não é incluído no jogo.
- Licenças do Godot preservadas em `tools/distribution/legal/`, provenientes do código oficial da versão `4.7.2-stable`.

Não instalar templates de uma versão diferente da utilizada pelo editor. O gerador exige `4.7.2.stable` e falha se faltar uma dependência; não baixa nem executa ferramentas silenciosamente.

## Verificação da entrega

O gerador importa e exporta em release. Como o template oficial não aceita `--script`/`--path`, executa `tools/distribution/export_smoke.gd` com o editor da mesma versão apontado ao **PCK exportado**, sem acessar recursos-fonte. Esse ensaio usa `-- --qa`, confirma os recursos empacotados, a cena principal, o atlas de Senu, inimigos/HUD e a regra de salvar somente nas torres. Seus saves ficam exclusivamente em `user://qa/`. Depois executa o **EXE de release** por 20 quadros, sem depender do editor, também em QA.

Para repetir o teste completo do pacote, use o editor com `--main-pack`, o caminho absoluto do script externo e o `source_manifest.json` daquela geração:

```powershell
& "$env:USERPROFILE\Downloads\Godot_v4.7.2-stable_win64_console.exe" --headless --main-pack '<pasta da entrega>\O_Nono_Veu\O_Nono_Veu.pck' --script 'D:/Nono_Veu/tools/distribution/export_smoke.gd' -- --qa '--export-manifest=<caminho absoluto source_manifest.json>'
```

Os logs ficam em `build/windows/<data UTC>/logs/`. `verify_windows.py <pasta da entrega> <pasta de trabalho>` instala em uma pasta nova com espaços/acentos dentro de `build/qa/`, confere os hashes, abre menu e Cais no próprio EXE usando `-- --qa --capture-menu`/`--capture-cais`, verifica o ZIP extraído e ensaia a desinstalação. O instalador aceita `/QA=1` para o ensaio: não cria atalhos nem registro de desinstalação no Windows, mas conserva o desinstalador na pasta escolhida. Usar `/DIR=<pasta exclusiva dentro de build>`; nunca usar a instalação real para ensaiar desinstalação.

Testes automatizados não substituem avaliação de áudio, uma partida humana ou execução em outro computador. Resultados efetivamente executados e limites devem ser registrados ao concluir a entrega; este documento descreve o processo, não afirma que todos os testes já passaram.

## Progresso em outro computador

O jogo usa `%APPDATA%\nono_veu_demo\`, como o projeto atual. Só torres salvam. Instalação e desinstalação não removem essa pasta. O ZIP é portátil quanto à execução; o progresso continua no perfil do Windows, não acompanha automaticamente o pendrive.

Não existe sincronização em nuvem. Para transportar uma jornada, salvar numa torre, fechar o jogo e copiar a pasta de progresso para o outro PC, guardando backup antes de substituir arquivos. Os pacotes de distribuição nunca incluem o progresso do desenvolvedor.

## Disponibilizar para baixar

O instalador e o ZIP são arquivos prontos para envio ou hospedagem. Criá-los localmente não cria um link na internet. Depois da verificação, escolher um destino e a visibilidade com Kauã: por exemplo, armazenamento compartilhado ou uma release de distribuição. Publicar somente os pacotes finais e seus hashes, sem ferramentas, fontes ou progresso pessoal. Não fazer push, commit ou criar uma release sem pedido.

Esta primeira entrega não possui certificado de assinatura digital. Não orientar o jogador a desativar proteções do Windows. Uma publicação posterior pode adicionar assinatura e um endereço de download confiável.

## Entrega verificada em 30/12/2026

Pasta: `build/releases/0.2.0-demo-20261230T152535510604Z/`. PCK com 2.319 verificações; EXE de release em janela; menu, Cais, Mercado e arena capturados; abertura pulada com Espaço até o mapa (PCK no editor, em QA); instalação de 9 arquivos, ZIP e desinstalação aprovados; ícone extraído do EXE e do instalador. Ao fechar, o jogo registra o vazamento de uma textura estática; o verificador aceita só essas mensagens exatas. Não testado em outro computador nem com progresso real.

## Entrega verificada em 01/11/2026

Pasta: `build/releases/0.1.0-demo-20261102T002441167093Z/`. A data no identificador é UTC; a geração e os ensaios ocorreram em 01/11 no horário de São Paulo. Kauã escolheu guardar e compartilhar os arquivos por conta própria; não houve publicação na internet.

| Verificação executada | Resultado |
|---|---|
| Importação/exportação em cópia isolada | Concluídas; cenas de estudo excluídas do pacote. |
| Recursos, mundo, HUD, Senu e salvamento no PCK | 573 verificações aprovadas; `user://qa/`. |
| EXE release sem editor | Inicialização e 20 quadros concluídos com saída 0. |
| Instalação em caminho com espaços/acentos | Oito arquivos conferidos por SHA256; saída 0. |
| Menu e Cais do jogo instalado | Capturados pelo próprio EXE e inspecionados visualmente. |
| ZIP extraído em outro caminho | CRC/hashes conferidos e runtime iniciado; saída 0. |
| Desinstalação de QA | Removeu o jogo e preservou um arquivo alheio ao instalador. |
| Fonte principal após os ensaios | Todos os hashes dos arquivos usados coincidem com a cópia exportada. |

Instalador: 81.213.350 bytes (77,5 MiB). ZIP: 93.368.752 bytes (89,0 MiB). Hashes em `SHA256SUMS.txt`; resumo em `VERIFICACAO.json`.

Logs do pacote em `build/windows/20261102T002441167093Z/logs/`. Instalação, desinstalação, imagens e ensaio do ZIP em `build/qa/distribution_20261102T003446408362Z/`. Nenhum progresso real foi utilizado. Uma sondagem inicial com encerramento automático apresentou os avisos já conhecidos de instâncias/recursos retidos ao sair; a rodada final do ZIP encerrou sem esses avisos. O verificador distingue somente esse diagnóstico específico de encerramento e continua rejeitando falhas de carregamento/script.

Não foram executados testes em outro computador, uma campanha completa ou avaliação humana do áudio. O instalador distribui o jogo atual, incluindo as alterações locais presentes no momento da cópia; não contém o protótipo de Senu 3D.
