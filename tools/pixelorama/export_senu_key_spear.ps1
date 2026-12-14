param([string]$StagingDirectory='')
$ErrorActionPreference='Stop'
$spearRoot=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$spearPython=Join-Path $env:USERPROFILE '.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe'
$spearPixelorama=Join-Path $env:USERPROFILE 'Downloads\Pixelorama-Windows-64bit\Pixelorama.exe'
$spearStage=if ($StagingDirectory) { [IO.Path]::GetFullPath($StagingDirectory) } else { Join-Path $spearRoot ('qa\chave_lanca\export_'+[Guid]::NewGuid().ToString('N')) }
if (-not $spearStage.StartsWith((Join-Path $spearRoot 'qa\chave_lanca\'),[StringComparison]::OrdinalIgnoreCase)) { throw 'Pasta de exportacao fora de QA.' }
New-Item -ItemType Directory -Path $spearStage -Force | Out-Null
& $spearPython -B (Join-Path $PSScriptRoot 'export_senu_key_spear.py') split
if ($LASTEXITCODE -ne 0) { throw 'Falha nas fontes editaveis.' }
foreach ($spearDirection in @('down','down_right','right','up_right','up','up_left','left','down_left')) {
 $spearPng=Join-Path $spearStage ($spearDirection+'.png')
 $spearLog=Join-Path $spearStage ($spearDirection+'.log')
 $spearSource=Join-Path $spearRoot ('art\pixelorama\senu_key_spear_v1\directions\'+$spearDirection+'.pxo')
 if (-not (Test-Path -LiteralPath $spearPng)) {
  $spearArguments='--rendering-method gl_compatibility --log-file "{0}" --quit-after 600 --max-fps 60 -- --export --spritesheet --json --output "{1}" "{2}"' -f $spearLog,$spearPng,$spearSource
  for ($spearAttempt=1;$spearAttempt -le 3;$spearAttempt++) {
   $spearProcess=Start-Process -FilePath $spearPixelorama -ArgumentList $spearArguments -WindowStyle Hidden -Wait -PassThru
   if ($spearProcess.ExitCode -eq 0) { break }
  }
  if ($spearProcess.ExitCode -ne 0) { throw "Pixelorama: $spearDirection" }
 }
 if ((Get-Content -LiteralPath $spearLog -Raw) -match '(?im)^\s*(?:SCRIPT ERROR|ERROR):') { throw "Erro em $spearLog" }
 Write-Output "Senu chave-lanca exportado: $spearDirection"
}
& $spearPython -B (Join-Path $PSScriptRoot 'export_senu_key_spear.py') pack $spearStage
if ($LASTEXITCODE -ne 0) { throw 'Falha no atlas.' }
& (Join-Path $env:USERPROFILE 'Downloads\Godot_v4.7.2-stable_win64_console.exe') --headless --editor --path $spearRoot --import --quit
if ($LASTEXITCODE -ne 0) { throw 'Falha ao importar no Godot.' }
