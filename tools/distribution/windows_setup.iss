; Compilado por build_windows.py; caminhos recebidos por /D.
#ifndef GameSource
  #error GameSource deve apontar para a pasta do jogo exportado.
#endif
#ifndef ReleaseOutput
  #error ReleaseOutput deve apontar para a pasta de entrega.
#endif
#ifndef GameIcon
  #error GameIcon deve apontar para o .ico do jogo.
#endif
#ifndef GameVersion
  #define GameVersion "0.1.0-demo"
#endif

[Setup]
AppId={{87365029-296B-42D1-9754-152481BAB95C}
AppName=O Nono Véu
AppVersion={#GameVersion}
AppVerName=O Nono Véu {#GameVersion}
DefaultDirName={localappdata}\Programs\O Nono Veu
DefaultGroupName=O Nono Véu
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir={#ReleaseOutput}
OutputBaseFilename=O_Nono_Veu_Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
SetupIconFile={#GameIcon}
UninstallDisplayIcon={app}\O_Nono_Veu.exe
InfoBeforeFile={#GameSource}\LEIA-ME.txt
CloseApplications=yes
RestartApplications=no
CreateUninstallRegKey=not IsQATest
VersionInfoVersion=0.2.0.0
VersionInfoDescription=Instalador de O Nono Véu

[Languages]
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Tasks]
Name: "desktopicon"; Description: "Criar um atalho na área de trabalho"; GroupDescription: "Atalhos:"; Flags: unchecked

[Files]
Source: "{#GameSource}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\O Nono Véu"; Filename: "{app}\O_Nono_Veu.exe"; WorkingDir: "{app}"; Check: not IsQATest
Name: "{group}\Como jogar"; Filename: "{app}\LEIA-ME.txt"; Check: not IsQATest
Name: "{autodesktop}\O Nono Véu"; Filename: "{app}\O_Nono_Veu.exe"; WorkingDir: "{app}"; Tasks: desktopicon; Check: not IsQATest

[Run]
Filename: "{app}\O_Nono_Veu.exe"; Description: "Jogar O Nono Véu"; WorkingDir: "{app}"; Flags: nowait postinstall skipifsilent

[Code]
function IsQATest: Boolean;
begin
  { O ensaio instala/desinstala em build/qa sem registrar um produto no Windows. }
  Result := ExpandConstant('{param:QA|0}') = '1';
end;
