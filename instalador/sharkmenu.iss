; Instalador do SharkMenu (Inno Setup 6), gerado por ferramentas\empacotar.ps1.
;
; Instala só para o usuário atual, sem pedir administrador, e escolhe sozinho entre 64 e 32 bits.
; Se faltar o Windows App Runtime, baixa o instalador oficial da Microsoft.

#ifndef Versao
  #error Defina a versão: /DVersao=1.2.3
#endif
#ifndef Pacotes
  #error Defina a pasta dos executáveis: /DPacotes=C:\...\target\pacotes
#endif

[Setup]
AppId={{6C0B2B0E-5D0B-4B43-9C39-2B5E8F2E7A41}
AppName=SharkMenu
AppVersion={#Versao}
AppPublisher=SharkSource
AppPublisherURL=https://github.com/SharkSource/SharkLauncher
AppSupportURL=https://github.com/SharkSource/SharkLauncher/issues
VersionInfoVersion={#Versao}
DefaultDirName={localappdata}\Programs\SharkMenu
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
MinVersion=10.0.17763
ArchitecturesInstallIn64BitMode=x64compatible
; Quem fecha o programa é EncerrarPrograma: o residente não tem janela para o Windows fechar.
CloseApplications=no
OutputDir={#Pacotes}
OutputBaseFilename=sharkmenu-{#Versao}-instalador
SetupIconFile=..\assets\sharkmenu.ico
UninstallDisplayIcon={app}\sharkmenu.exe
UninstallDisplayName=SharkMenu
WizardStyle=modern
Compression=lzma2/max
SolidCompression=yes

[Languages]
Name: "ptbr"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Tasks]
Name: "iniciar"; Description: "Iniciar com o Windows, para o atalho da busca estar sempre pronto"
Name: "area"; Description: "Criar um atalho na área de trabalho"; Flags: unchecked

[Files]
Source: "{#Pacotes}\x64\sharkmenu.exe"; DestDir: "{app}"; Check: EmX64; Flags: ignoreversion
Source: "{#Pacotes}\x86\sharkmenu.exe"; DestDir: "{app}"; Check: not EmX64; Flags: ignoreversion
Source: "{#Pacotes}\LICENCAS-DE-TERCEIROS.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE.md"; DestDir: "{app}"; Flags: ignoreversion

; O programa se chamava FinLauncher até a 0.3.0 e SharkLauncher até a 0.4.0. O AppId é o mesmo,
; então a versão nova entra na pasta em que a antiga estava.
[InstallDelete]
Type: files; Name: "{app}\finlauncher.exe"
Type: files; Name: "{app}\sharklauncher.exe"
Type: files; Name: "{userprograms}\FinLauncher.lnk"
Type: files; Name: "{userdesktop}\FinLauncher.lnk"
Type: files; Name: "{userprograms}\SharkLauncher.lnk"
Type: files; Name: "{userdesktop}\SharkLauncher.lnk"
; Até a 0.5.0, o atalho ficava fora da pasta SharkApps.
Type: files; Name: "{userprograms}\SharkMenu.lnk"

[Icons]
Name: "{userprograms}\SharkApps\SharkMenu"; Filename: "{app}\sharkmenu.exe"
Name: "{userdesktop}\SharkMenu"; Filename: "{app}\sharkmenu.exe"; Tasks: area

[Registry]
; O mesmo valor que a opção dos Ajustes grava. A segunda linha só garante a remoção, caso a opção
; tenha sido ligada depois, por lá.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "SharkMenu"; ValueData: """{app}\sharkmenu.exe"" --bandeja"; Tasks: iniciar
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: none; ValueName: "SharkMenu"; Flags: uninsdeletevalue dontcreatekey

; Fica quando ainda há outro app nela.
[UninstallDelete]
Type: dirifempty; Name: "{userprograms}\SharkApps"
; O instalador que a atualização baixou.
Type: filesandordirs; Name: "{localappdata}\SharkMenu\atualizacao"

[Run]
Filename: "{app}\sharkmenu.exe"; Description: "Abrir o SharkMenu"; Flags: nowait postinstall skipifsilent
Filename: "{app}\sharkmenu.exe"; Parameters: "{code:OQueAbrir}"; Flags: nowait skipifnotsilent; Check: PediuParaAbrir

[Code]
const
  InicioAutomatico = 'Software\Microsoft\Windows\CurrentVersion\Run';
  PacotesDoWindows = 'Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\Repository\Packages';
  PaginaDoRuntime = 'https://learn.microsoft.com/windows/apps/windows-app-sdk/downloads';
  VersaoMinima = '2.6.4.0';

var
  PaginaDeDownload: TDownloadWizardPage;

function EmX64: Boolean;
begin
  Result := IsX64Compatible;
end;

function Arquitetura: String;
begin
  if EmX64 then
    Result := 'x64'
  else
    Result := 'x86';
end;

{ Os pacotes aparecem como Microsoft.WindowsAppRuntime.2_2.7.2.0_x64__8wekyb3d8bbwe. }
function RuntimeInstalado: Boolean;
var
  Nomes: TArrayOfString;
  Prefixo, Resto: String;
  I, Fim: Integer;
  Encontrada, Minima: Int64;
begin
  Result := False;
  Prefixo := 'Microsoft.WindowsAppRuntime.2_';
  if not StrToVersion(VersaoMinima, Minima) then
    Exit;
  if not RegGetSubkeyNames(HKCU, PacotesDoWindows, Nomes) then
    Exit;
  for I := 0 to GetArrayLength(Nomes) - 1 do
  begin
    if CompareText(Copy(Nomes[I], 1, Length(Prefixo)), Prefixo) <> 0 then
      Continue;
    Resto := Copy(Nomes[I], Length(Prefixo) + 1, Length(Nomes[I]));
    Fim := Pos('_', Resto);
    if (Fim > 0)
      and (CompareText(Copy(Resto, Fim, 6), '_' + Arquitetura + '__') = 0)
      and StrToVersion(Copy(Resto, 1, Fim - 1), Encontrada)
      and (ComparePackedVersion(Encontrada, Minima) >= 0) then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

{ O app aberto no meio da troca vê o aviso "instalando", deixa em "reabrir" o que era para abrir e sai;
  veja src\atualizacao.rs. }
function Atualizacao(Nome: String): String;
begin
  Result := ExpandConstant('{localappdata}\SharkMenu\atualizacao\') + Nome;
end;

function PediuParaAbrir: Boolean;
begin
  DeleteFile(Atualizacao('instalando'));
  Result := (ExpandConstant('{param:ABRIR|0}') <> '0') or FileExists(Atualizacao('reabrir'));
end;

function OQueAbrir(Parametro: String): String;
var
  Texto: AnsiString;
begin
  Result := '';
  if ExpandConstant('{param:ABRIR|0}') = 'bandeja' then
    Result := '--bandeja'
  else if LoadStringFromFile(Atualizacao('reabrir'), Texto) then
    Result := UTF8Decode(Texto);
  DeleteFile(Atualizacao('reabrir'));
end;

procedure DeinitializeSetup;
begin
  DeleteFile(Atualizacao('instalando'));
  DeleteFile(Atualizacao('reabrir'));
end;

{ O residente e as janelas são processos deste usuário; não há nada por salvar neles. }
procedure EncerrarPrograma;
var
  Codigo: Integer;
begin
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM sharkmenu.exe /IM sharklauncher.exe /IM finlauncher.exe', '', SW_HIDE, ewWaitUntilTerminated, Codigo);
end;

procedure InitializeWizard;
begin
  PaginaDeDownload := CreateDownloadPage('Windows App Runtime', 'Baixando da Microsoft um componente de que o SharkMenu precisa (cerca de 120 MB).', nil);
end;

function InstalarRuntime: String;
var
  Codigo: Integer;
begin
  Result := '';
  PaginaDeDownload.Clear;
  PaginaDeDownload.Add('https://aka.ms/windowsappsdk/2.7/latest/windowsappruntimeinstall-' + Arquitetura + '.exe', 'windowsappruntimeinstall.exe', '');
  PaginaDeDownload.Show;
  try
    try
      PaginaDeDownload.Download;
    except
      Result := 'Não foi possível baixar o Windows App Runtime: ' + GetExceptionMessage;
    end;
  finally
    PaginaDeDownload.Hide;
  end;
  if Result <> '' then
    Exit;
  if not ShellExec('', ExpandConstant('{tmp}\windowsappruntimeinstall.exe'), '--quiet', '', SW_HIDE, ewWaitUntilTerminated, Codigo) then
    Result := 'Não foi possível instalar o Windows App Runtime: ' + SysErrorMessage(Codigo)
  else if not RuntimeInstalado then
    Result := 'A instalação do Windows App Runtime não foi concluída (código ' + IntToStr(Codigo) + ').';
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if not RuntimeInstalado then
    Result := InstalarRuntime;
  if Result <> '' then
    Result := Result + #13#10#13#10 + 'Instale-o por ' + PaginaDoRuntime + ' e abra este instalador de novo.'
  else
  begin
    EncerrarPrograma;
    DeleteFile(Atualizacao('reabrir'));
    ForceDirectories(Atualizacao(''));
    SaveStringToFile(Atualizacao('instalando'), '', False);
  end;
end;

{ Quem ligou o início com o Windows com um nome antigo continua com ele. }
procedure TrazerInicio(Nome: String);
begin
  if RegValueExists(HKCU, InicioAutomatico, Nome) then
  begin
    RegWriteStringValue(HKCU, InicioAutomatico, 'SharkMenu', ExpandConstant('"{app}\sharkmenu.exe" --bandeja'));
    RegDeleteValue(HKCU, InicioAutomatico, Nome);
  end;
end;

procedure CurStepChanged(Etapa: TSetupStep);
begin
  if Etapa = ssPostInstall then
  begin
    TrazerInicio('SharkLauncher');
    TrazerInicio('FinLauncher');
  end;
end;

procedure CurUninstallStepChanged(Etapa: TUninstallStep);
var
  Dados: String;
begin
  if Etapa = usUninstall then
    EncerrarPrograma;
  if Etapa = usPostUninstall then
  begin
    Dados := ExpandConstant('{localappdata}\SharkMenu');
    if DirExists(Dados) and (SuppressibleMsgBox('Apagar também os favoritos, as categorias e as preferências do SharkMenu?', mbConfirmation, MB_YESNO or MB_DEFBUTTON2, IDNO) = IDYES) then
      DelTree(Dados, True, True, True);
  end;
end;
