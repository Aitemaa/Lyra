; Lyra Audio Windows installer (Inno Setup 6).
; Build from the repo root with absolute paths:
;   ISCC.exe /DAppVersion=0.1.3 /DSourceDir=<abs>\target\release /DOutputDir=<abs>\target\release packaging\windows\lyra.iss

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\target\release"
#endif
#ifndef OutputDir
  #define OutputDir "..\..\target\release"
#endif

[Setup]
; Never change AppId: Windows uses it to recognise upgrades and the uninstall entry.
AppId={{41709DE9-BE8D-46E2-A9F4-B1DEB75A5F83}
AppName=Lyra Audio
AppVersion={#AppVersion}
AppVerName=Lyra Audio {#AppVersion}
AppPublisher=Ignatius Karel
AppPublisherURL=https://github.com/Aitemaa/Lyra
AppSupportURL=https://github.com/Aitemaa/Lyra/issues
AppCopyright=Copyright (c) Ignatius Karel
VersionInfoVersion={#AppVersion}
VersionInfoDescription=Lyra Audio Setup
; Same folder as scripts\install.ps1, so either one upgrades the other.
DefaultDirName={autopf}\Lyra
DefaultGroupName=Lyra Audio
DisableProgramGroupPage=yes
DisableReadyPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
SetupIconFile=..\..\assets\icons\icon.ico
UninstallDisplayIcon={app}\lyra.exe
UninstallDisplayName=Lyra Audio
WizardStyle=modern
Compression=lzma2/ultra
SolidCompression=yes
OutputDir={#OutputDir}
OutputBaseFilename=lyra-{#AppVersion}-windows-x64-setup
CloseApplications=yes
RestartApplications=no
ChangesEnvironment=yes

[Tasks]
Name: "desktopicon"; Description: "Create a &desktop shortcut"; GroupDescription: "Shortcuts:"; Flags: unchecked
Name: "addtopath"; Description: "Add the lyractl command to &PATH"; GroupDescription: "Command line:"

[Files]
Source: "{#SourceDir}\lyra.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\lyractl.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\LICENSE"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Lyra Audio"; Filename: "{app}\lyra.exe"; Comment: "Free soundboard with a virtual microphone"
Name: "{autodesktop}\Lyra Audio"; Filename: "{app}\lyra.exe"; Comment: "Free soundboard with a virtual microphone"; Tasks: desktopicon

[Registry]
; "lyra" in the Run dialog (Win+R).
Root: HKA; Subkey: "Software\Microsoft\Windows\CurrentVersion\App Paths\lyra.exe"; ValueType: string; ValueName: ""; ValueData: "{app}\lyra.exe"; Flags: uninsdeletekey
; The app writes this value itself when "launch on login" is on.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: none; ValueName: "Lyra"; Flags: dontcreatekey uninsdeletevalue

[Run]
Filename: "{app}\lyra.exe"; Description: "Launch Lyra Audio"; Flags: nowait postinstall skipifsilent

[Code]
// Closing the window only hides Lyra in the tray, so it has to be ended to replace its files.
// `lyractl quit` lets it save and exit; taskkill covers versions without that command.
procedure StopLyra();
var
  CtlPath: String;
  ResultCode: Integer;
begin
  CtlPath := ExpandConstant('{app}\lyractl.exe');
  if FileExists(CtlPath) then
    Exec(CtlPath, 'quit', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM lyra.exe /IM lyractl.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Sleep(500);
end;

function EnvironmentRoot(): Integer;
begin
  if IsAdminInstallMode() then
    Result := HKEY_LOCAL_MACHINE
  else
    Result := HKEY_CURRENT_USER;
end;

function EnvironmentKey(): String;
begin
  if IsAdminInstallMode() then
    Result := 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment'
  else
    Result := 'Environment';
end;

procedure AddToPath(Dir: String);
var
  Path: String;
begin
  if not RegQueryStringValue(EnvironmentRoot(), EnvironmentKey(), 'Path', Path) then
  begin
    // Never overwrite a PATH that exists but can't be read.
    if RegValueExists(EnvironmentRoot(), EnvironmentKey(), 'Path') then
      exit;
    Path := '';
  end;
  if Pos(';' + Lowercase(Dir) + ';', ';' + Lowercase(Path) + ';') > 0 then
    exit;
  if (Path <> '') and (Path[Length(Path)] <> ';') then
    Path := Path + ';';
  RegWriteExpandStringValue(EnvironmentRoot(), EnvironmentKey(), 'Path', Path + Dir);
end;

procedure RemoveFromPath(Dir: String);
var
  Path: String;
  Start: Integer;
begin
  if not RegQueryStringValue(EnvironmentRoot(), EnvironmentKey(), 'Path', Path) then
    exit;
  Start := Pos(';' + Lowercase(Dir) + ';', ';' + Lowercase(Path) + ';');
  if Start = 0 then
    exit;
  Delete(Path, Start, Length(Dir) + 1);
  if Start > Length(Path) then
    while (Path <> '') and (Path[Length(Path)] = ';') do
      Delete(Path, Length(Path), 1);
  RegWriteExpandStringValue(EnvironmentRoot(), EnvironmentKey(), 'Path', Path);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  StopLyra();
  Result := '';
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if (CurStep = ssPostInstall) and WizardIsTaskSelected('addtopath') then
    AddToPath(ExpandConstant('{app}'));
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
  begin
    StopLyra();
    RemoveFromPath(ExpandConstant('{app}'));
  end;
end;
