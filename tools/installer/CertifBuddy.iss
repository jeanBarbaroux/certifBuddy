; Certif Buddy Inno Setup installer

#ifndef CertifBuddyVersion
  #define CertifBuddyVersion "1.0.0"
#endif

#define AppId "{{5A8A9F52-53C1-4D67-A7A2-5A7D37A8F16D}}"
#define AppName "Certif Buddy"
#define AppExeName "CertifBuddy.Desktop.exe"
#define CliExeName "CertifBuddy.Decks.exe"

[Setup]
AppId={#AppId}
AppName={#AppName}
AppVersion={#CertifBuddyVersion}
AppPublisher=Magellan
DefaultDirName={userpf}\Certif Buddy
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=yes
OutputBaseFilename=CertifBuddy-{#CertifBuddyVersion}-Setup
OutputDir={#SourceDir}\output
Compression=lzma2
SolidCompression=yes
ChangesEnvironment=yes
UninstallDisplayName={#AppName}
UninstallDisplayIcon={app}\{#AppExeName}

[Files]
Source: "{#SourceDir}\desktop\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs
Source: "{#SourceDir}\cli\{#CliExeName}"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\tools\installer\Configure-CertifBuddy.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\prerequisites\windowsdesktop-runtime-10-x64.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall; Check: NeedsDesktopRuntime

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExeName}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"

[Run]
Filename: "{tmp}\windowsdesktop-runtime-10-x64.exe"; Parameters: "/install /quiet /norestart"; Verb: "runas"; Description: "Installer le runtime Microsoft .NET Desktop 10 x64"; Check: NeedsDesktopRuntime; Flags: shellexec waituntilterminated; StatusMsg: "Installation du runtime Microsoft .NET Desktop 10 x64..."
Filename: "powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\Configure-CertifBuddy.ps1"" -CliPath ""{app}\{#CliExeName}""{code:GetConfigurationSwitches}"; Flags: runhidden waituntilterminated; StatusMsg: "Configuration du PATH et de GitHub Copilot CLI..."

[UninstallRun]
Filename: "powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\Configure-CertifBuddy.ps1"" -CliPath ""{app}\{#CliExeName}"" -Uninstall -Silent"; Flags: runhidden waituntilterminated

[Tasks]
Name: addpath; Description: "Ajouter le dossier de Certif Buddy au PATH utilisateur"; Flags: checkedonce
Name: registermcp; Description: "Enregistrer Certif Buddy MCP auprès de GitHub Copilot CLI"; Flags: checkedonce

[Code]
var
  PreviousTasks: String;

function NeedsDesktopRuntime: Boolean;
var
  Versions: TArrayOfString;
  I: Integer;
begin
  Result := True;
  if RegGetSubkeyNames(HKLM64,
     'SOFTWARE\dotnet\Setup\InstalledVersions\x64\sharedfx\Microsoft.WindowsDesktop.App',
     Versions) then
  begin
    for I := 0 to GetArrayLength(Versions) - 1 do
      if (Versions[I] = '10.0') or (Pos('10.0.', Versions[I]) = 1) then
      begin
        Result := False;
        Exit;
      end;
  end;
end;

function GetConfigurationSwitches(Param: String): String;
begin
  Result := ' -PathOptionSpecified -McpOptionSpecified';
  if WizardIsTaskSelected('addpath') then
    Result := Result + ' -AddToPath';
  if WizardIsTaskSelected('registermcp') then
    Result := Result + ' -RegisterMcp';
  if WizardSilent then
    Result := Result + ' -Silent';
end;

procedure InitializeWizard;
begin
  PreviousTasks := GetPreviousData('Tasks', '');
  if PreviousTasks <> '' then
    WizardSelectTasks(PreviousTasks);
end;

procedure RegisterPreviousData(PreviousDataKey: Integer);
begin
  SetPreviousData(PreviousDataKey, 'Tasks', WizardSelectedTasks(False));
end;
