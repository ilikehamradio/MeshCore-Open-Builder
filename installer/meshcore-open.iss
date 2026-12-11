; Inno Setup script for the MeshCore Open Windows build (build-windows.sh).
; Defines passed on the ISCC command line:
;   AppVersion   e.g. 99.0.5
;   SourceDir    Flutter release bundle (build\windows\x64\runner\Release)
;   IconFile     windows\runner\resources\app_icon.ico from the upstream checkout
;   OutputDir    where the installer is written
;   OutputName   installer file name without .exe
;
; Installs per user (no admin / UAC prompt) so the in-app updater can run it
; silently. A silent install still runs the [Run] entry, relaunching the app.

#define AppName "MeshCore Open"
#define AppExe "meshcore_open.exe"

[Setup]
; Never change AppId: it ties upgrades and the uninstaller to earlier installs.
AppId={{CFBD5F09-9642-4109-A2EB-91A947EA7273}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=MeshCore-Open-Builder
AppPublisherURL=https://github.com/ilikehamradio/MeshCore-Open-Builder
DefaultDirName={localappdata}\Programs\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
DisableDirPage=auto
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#OutputDir}
OutputBaseFilename={#OutputName}
SetupIconFile={#IconFile}
UninstallDisplayIcon={app}\{#AppExe}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[InstallDelete]
; Clear the previous bundle so files upstream dropped don't linger.
Type: filesandordirs; Name: "{app}\data"
Type: files; Name: "{app}\*.dll"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{group}\Uninstall {#AppName}"; Filename: "{uninstallexe}"
Name: "{userdesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall
