; The Windows installer (Inno Setup 6), for the current user: no administrator
; rights. Built by .github/workflows/build.yml. Unsigned until a certificate
; exists, so SmartScreen warns.
#ifndef Channel
  #define Channel "stable"
#endif
#if Channel == "staging"
  #define AppName "Nexora Staging"
  #define AppGuid "8B5C2B0E-3C1D-4C58-9A43-5F0B5E1B2D02"
#else
  #define AppName "Nexora"
  #define AppGuid "8B5C2B0E-3C1D-4C58-9A43-5F0B5E1B2D01"
#endif

[Setup]
AppId={{{#AppGuid}}
AppName={#AppName}
AppVersion={#AppVersion}.{#Build}
AppPublisher=TCL Informatix
DefaultDirName={autopf}\{#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
SourceDir=..\..
OutputDir=dist
OutputBaseFilename=nexora-{#AppVersion}-{#Build}-setup
SetupIconFile=windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\nexora.exe
Compression=lzma2
SolidCompression=yes
CloseApplications=yes

[Files]
; "prod": pubspec.yamls default-flavor, which names the folder.
Source: "build\windows\x64\prod\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\nexora.exe"

[Run]
Filename: "{app}\nexora.exe"; Description: "Start {#AppName}"; Flags: nowait postinstall skipifsilent
