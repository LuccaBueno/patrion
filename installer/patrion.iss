; Instalador do Patrion (Inno Setup 6). SPEC §19; DECISIONS D-06 e D-38.
;
; Gerado por tool/release/build_release.ps1, que passa a versão do
; pubspec.yaml:
;   ISCC /DAppVersion=1.0.0 /DSourceDir=<build\windows\x64\runner\Release> patrion.iss
;
; Regras:
; - Instala por usuário em %LOCALAPPDATA%\Programs\Patrion, sem pedir
;   administrador; o diálogo permite instalar para todos os usuários.
; - Os dados do usuário ficam em %APPDATA%\Patrion (D-05), fora da pasta de
;   instalação. Nem a atualização nem a desinstalação mexem neles: este
;   script não tem [UninstallDelete] e o [InstallDelete] só limpa a pasta
;   "data" do próprio app dentro de {app}.
; - O AppId nunca muda: é o que faz a nova versão instalar por cima da
;   anterior.

#ifndef AppVersion
  #error Informe a versão: ISCC /DAppVersion=X.Y.Z patrion.iss
#endif
#ifndef SourceDir
  #define SourceDir "..\build\windows\x64\runner\Release"
#endif

#define AppName "Patrion"
#define AppExe "patrion.exe"
#define AppRepo "https://github.com/LuccaBueno/patrion"
; Versão numérica para o recurso de versão do Windows: sem o sufixo
; "-beta.1" ou "-rc.1".
#define Dash Pos("-", AppVersion)
#define AppVersionNumeric Dash > 0 ? Copy(AppVersion, 1, Dash - 1) : AppVersion

[Setup]
AppId={{5A345516-F4A3-4E8D-B057-50475B9F06F9}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Lucca Bueno
AppPublisherURL={#AppRepo}
AppSupportURL={#AppRepo}/issues
AppUpdatesURL={#AppRepo}/releases
AppCopyright=Copyright (C) 2026 Lucca Bueno
VersionInfoVersion={#AppVersionNumeric}
VersionInfoProductVersion={#AppVersionNumeric}
VersionInfoProductTextVersion={#AppVersion}
VersionInfoDescription=Instalador do {#AppName}
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
UsePreviousAppDir=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
; O app aberto cria este mutex (windows\runner\main.cpp): o instalador pede
; para fechá-lo antes de continuar, sem fechar à força.
AppMutex=PatrionAppMutex,Global\PatrionAppMutex
CloseApplications=no
ChangesAssociations=yes
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
OutputBaseFilename=Patrion-{#AppVersion}-instalador
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
SetupLogging=yes

[Languages]
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[CustomMessages]
brazilianportuguese.AssocGroup=Arquivos:
brazilianportuguese.AssocSave=Abrir arquivos de save (.invsave) com o Patrion
brazilianportuguese.SaveFileType=Arquivo de save do Patrion
brazilianportuguese.DataKept=O Patrion foi removido. Seus dados continuam em:%n%n%1%n%nPara apagá-los de vez, apague essa pasta manualmente.

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked
Name: "assocsave"; Description: "{cm:AssocSave}"; GroupDescription: "{cm:AssocGroup}"

[InstallDelete]
; Só os arquivos do próprio app (assets da versão anterior). Os dados do
; usuário não ficam aqui.
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "AVISOS_DE_TERCEIROS.txt"; DestDir: "{app}"; Flags: ignoreversion
; Marca a instalação: sem este arquivo (versão portátil, build de
; desenvolvimento), o app não atualiza por dentro (DECISIONS D-80).
Source: "patrion.instalado"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Registry]
; Associação do .invsave (HKA: HKCU na instalação por usuário, HKLM para
; todos os usuários). Removida na desinstalação.
; As chaves do .invsave só somem se ficarem vazias (outro programa pode ter
; posto valores nelas).
Root: HKA; Subkey: "Software\Classes\.invsave"; ValueType: string; ValueName: ""; ValueData: "Patrion.Save"; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assocsave
Root: HKA; Subkey: "Software\Classes\.invsave\OpenWithProgids"; ValueType: string; ValueName: "Patrion.Save"; ValueData: ""; Flags: uninsdeletevalue uninsdeletekeyifempty; Tasks: assocsave
Root: HKA; Subkey: "Software\Classes\Patrion.Save"; ValueType: string; ValueName: ""; ValueData: "{cm:SaveFileType}"; Flags: uninsdeletekey; Tasks: assocsave
Root: HKA; Subkey: "Software\Classes\Patrion.Save\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#AppExe},0"; Tasks: assocsave
Root: HKA; Subkey: "Software\Classes\Patrion.Save\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""; Tasks: assocsave
Root: HKA; Subkey: "Software\Classes\Applications\{#AppExe}"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\Applications\{#AppExe}\SupportedTypes"; ValueType: string; ValueName: ".invsave"; ValueData: ""

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

[Code]
const
  AppMutexes = 'PatrionAppMutex,Global\PatrionAppMutex';
  WaitAppTries = 150; // 30 segundos, de 200 em 200 ms
  WaitKillTries = 50; // mais 10 segundos depois de encerrar o processo

var
  // O app não fechou nem encerrado: não instala nem "reabre" (ele já está
  // aberto).
  AppStillOpen: Boolean;
  // Já reaberto no fim da instalação (ssDone): o DeinitializeSetup não
  // reabre de novo.
  Relaunched: Boolean;

const
  ASFW_ANY = $FFFFFFFF;

function AllowSetForegroundWindow(dwProcessId: DWORD): BOOL;
  external 'AllowSetForegroundWindow@user32.dll stdcall';

function HasParam(const Name: String): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to ParamCount do
    if CompareText(ParamStr(I), Name) = 0 then
      Result := True;
end;

function IsNumber(const S: String): Boolean;
var
  I: Integer;
begin
  Result := Length(S) > 0;
  for I := 1 to Length(S) do
    if (S[I] < '0') or (S[I] > '9') then
      Result := False;
end;

// Espera o mutex do app sumir; devolve quantas vezes esperou.
function WaitAppClosed(MaxTries: Integer): Integer;
begin
  Result := 0;
  while CheckForMutexes(AppMutexes) and (Result < MaxTries) do
  begin
    Sleep(200);
    Result := Result + 1;
  end;
end;

// Atualização pelo app ("Atualizar agora", /WAITAPP; DECISIONS D-80 e
// D-83): o app faz o backup, inicia este instalador em modo silencioso e
// fecha o banco e a janela. Sem esta espera, o instalador encontraria o
// mutex do app ainda aberto e sairia com erro.
//
// Se o app não fechar em 30 s, encerra o processo dele: pelo /APPPID= (só se
// for o patrion.exe) ou, sem ele (o app da 1.9.1 e anteriores não passa o
// PID), o patrion.exe que roda do mesmo caminho do /RELAUNCH=, que é o
// arquivo que esta instalação vai substituir. Se nem assim fechar, sai sem
// instalar nada e registra o motivo no log (/LOG=, na pasta de logs do app).
function InitializeSetup(): Boolean;
var
  Pid, Exe: String;
  Code: Integer;
begin
  Result := True;
  AppStillOpen := False;
  Relaunched := False;
  if not HasParam('/WAITAPP') then
    Exit;
  Log('Esperou o app fechar por ' + IntToStr(WaitAppClosed(WaitAppTries) * 200) + ' ms');
  if not CheckForMutexes(AppMutexes) then
    Exit;
  Pid := ExpandConstant('{param:APPPID|}');
  Exe := ExpandConstant('{param:RELAUNCH|}');
  if IsNumber(Pid) then
  begin
    Log('O app não fechou sozinho; encerrando o processo ' + Pid);
    if Exec(ExpandConstant('{sys}\taskkill.exe'),
      '/F /PID ' + Pid + ' /FI "IMAGENAME eq {#AppExe}"', '', SW_HIDE,
      ewWaitUntilTerminated, Code) then
      Log('taskkill terminou com o código ' + IntToStr(Code))
    else
      Log('taskkill não rodou: ' + SysErrorMessage(Code));
  end
  else if Exe <> '' then
  begin
    Log('O app não fechou sozinho; encerrando o ' + Exe);
    // Aspas simples do caminho dobradas para o PowerShell.
    StringChangeEx(Exe, '''', '''''', True);
    if Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
      '-NoProfile -NonInteractive -Command "Get-Process -Name patrion ' +
      '-ErrorAction SilentlyContinue | Where-Object { $_.Path -eq ''' + Exe +
      ''' } | Stop-Process -Force"', '', SW_HIDE, ewWaitUntilTerminated,
      Code) then
      Log('PowerShell terminou com o código ' + IntToStr(Code))
    else
      Log('PowerShell não rodou: ' + SysErrorMessage(Code));
  end
  else
    Log('Sem /APPPID nem /RELAUNCH: não há processo para encerrar');
  Log('Esperou mais ' + IntToStr(WaitAppClosed(WaitKillTries) * 200) + ' ms');
  if CheckForMutexes(AppMutexes) then
  begin
    Log('O app continua aberto: atualização cancelada, nada foi instalado');
    AppStillOpen := True;
    Result := False;
  end;
end;

// Reabre o app no fim (/RELAUNCH=<patrion.exe>), também em modo silencioso,
// tenha instalado ou não: se a instalação falhou, a versão anterior abre e
// avisa. /DATADIR e /CACHEDIR repetem as pastas com que o app estava aberto.
// Fica aqui, e não no [Run]: o [Run] só roda se a instalação der certo, e a
// entrada de lá (postinstall, skipifsilent) é a do assistente normal.
// --apos-atualizacao traz a janela para a frente (D-84); versões que não a
// conhecem ignoram a opção.
procedure Relaunch();
var
  Exe, DataDir, CacheDir, Args: String;
  Code: Integer;
begin
  Exe := ExpandConstant('{param:RELAUNCH|}');
  if (Exe = '') or Relaunched then
    Exit;
  if AppStillOpen then
  begin
    Log('Não reabre: o app continua aberto');
    Exit;
  end;
  Relaunched := True;
  if not FileExists(Exe) then
    Exe := ExpandConstant('{app}\{#AppExe}');
  Args := ' --apos-atualizacao';
  DataDir := ExpandConstant('{param:DATADIR|}');
  if DataDir <> '' then
    Args := Args + ' --data-dir "' + DataDir + '"';
  CacheDir := ExpandConstant('{param:CACHEDIR|}');
  if CacheDir <> '' then
    Args := Args + ' --cache-dir "' + CacheDir + '"';
  Log('Reabrindo ' + Exe + Args);
  // Com /SILENT, a janela do instalador tem o foco: deixa o app reaberto
  // tomá-lo, para não abrir atrás das outras janelas (D-84).
  AllowSetForegroundWindow(ASFW_ANY);
  if ExecAsOriginalUser(Exe, Args, '', SW_SHOW, ewNoWait, Code) then
    Log('App reaberto')
  else
    Log('Não reabriu o app: ' + SysErrorMessage(Code));
end;

// Instalou: reabre já, com a janela do instalador (/SILENT) ainda aberta.
procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssDone then
    Relaunch();
end;

// Não instalou (erro ou cancelado): reabre a versão anterior, que avisa.
procedure DeinitializeSetup();
begin
  Relaunch();
end;

// Ao terminar a desinstalação, lembra onde os dados ficaram (não são
// apagados; SPEC §19).
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  DataDir: String;
begin
  if (CurUninstallStep = usPostUninstall) and not UninstallSilent then
  begin
    DataDir := ExpandConstant('{userappdata}\Patrion');
    MsgBox(FmtMessage(CustomMessage('DataKept'), [DataDir]), mbInformation, MB_OK);
  end;
end;
