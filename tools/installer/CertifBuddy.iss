; Certif Buddy Inno Setup installer

#ifndef CertifBuddyVersion
  #define CertifBuddyVersion "1.0.0"
#endif

#define AppId "{5A8A9F52-53C1-4D67-A7A2-5A7D37A8F16D}"
#define AppName "Certif Buddy"
#define AppExeName "CertifBuddy.Desktop.exe"
#define CliExeName "CertifBuddy.Decks.exe"

[Setup]
AppId={#AppId}
AppName={#AppName}
AppVersion={#CertifBuddyVersion}
AppPublisher=Magellan
DefaultDirName={autopf}\Certif Buddy
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallInCurrentProcessMode=x64compatible
OutputBaseFilename=CertifBuddy-{#CertifBuddyVersion}-Setup
OutputDir=output
Compression=lzma2
SolidCompression=yes
SignTool=Authenticode $p
SignedUninstaller=yes
ChangesEnvironment=yes
UninstallDisplayName={#AppName}
UninstallDisplayIcon={app}\{#AppExeName}

[Files]
Source: "{#SourceDir}\publish\desktop\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs
Source: "{#SourceDir}\publish\cli\{#CliExeName}"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\tools\installer\Configure-CertifBuddy.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\prerequisites\windowsdesktop-runtime-10-x64.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall; Check: NeedsDesktopRuntime

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExeName}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"

[Run]
Filename: "{tmp}\windowsdesktop-runtime-10-x64.exe"; Description: "Installer le runtime Microsoft .NET Desktop 10 x64"; Check: NeedsDesktopRuntime; StatusMsg: "Installation du runtime Microsoft .NET Desktop 10 x64..."
Filename: "powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\Configure-CertifBuddy.ps1"" -CliPath ""{app}\{#CliExeName}""{code:GetConfigurationSwitches}"; Flags: runhidden; StatusMsg: "Configuration du PATH et de GitHub Copilot CLI..."

[Tasks]
Name: addpath; Description: "Ajouter le dossier de Certif Buddy au PATH utilisateur"; Flags: checkedonce
Name: registermcp; Description: "Enregistrer Certif Buddy MCP auprès de GitHub Copilot CLI"; Flags: checkedonce

[Code]
var
  PreviousPathChoice: Boolean;
  PreviousMcpChoice: Boolean;
  CopilotCliDetected: Boolean;

function InitializeSetup(): Boolean;
begin
  PreviousPathChoice := RegValueExists(HKCU, 'Software\CertifBuddy', 'AddCliToPath') and
                       (RegQueryDWordValue(HKCU, 'Software\CertifBuddy', 'AddCliToPath', PreviousPathChoice) = 0);
  PreviousMcpChoice := RegValueExists(HKCU, 'Software\CertifBuddy', 'RegisterMcp') and
                       (RegQueryDWordValue(HKCU, 'Software\CertifBuddy', 'RegisterMcp', PreviousMcpChoice) = 0);
  CopilotCliDetected := FileExists(ExpandConstant('{commonpf64}\GitHub Copilot\copilot.exe')) or
                        FileExists(ExpandConstant('{userpf}\GitHub Copilot\copilot.exe'));
  Result := True;
end;

function NeedsDesktopRuntime: Boolean;
begin
  Result := not RegKeyExists(HKLM64, 'SOFTWARE\dotnet\Setup\InstalledVersions\x64\sharedfx\Microsoft.WindowsDesktop.App\10.0', 'Version');
  if not Result then
  begin
    Result := not FileExists(ExpandConstant('{tmp}\windowsdesktop-runtime-10-x64.exe'));
  end;
end;

function GetConfigurationSwitches(Param: String): String;
begin
  Result := '';
  if IsTaskSelected('addpath') then
    Result := Result + ' -AddToPath';
  if IsTaskSelected('registermcp') then
    Result := Result + ' -RegisterMcp';
  if WizardSilent then
    Result := Result + ' -Silent';
end;
