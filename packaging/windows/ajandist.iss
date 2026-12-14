#ifndef MyAppVersion
  #define MyAppVersion "0.1.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\dist\windows"
#endif
#ifndef OutputDir
  #define OutputDir "..\..\dist"
#endif
#ifndef OutputBaseFilename
  #define OutputBaseFilename "Ajandist-" + MyAppVersion + "-windows-x64-setup"
#endif

[Setup]
AppId={{8F5E3B62-7A9C-4E1B-9D3E-4C1A2B8F6A10}
AppName=Ajandist
AppVersion={#MyAppVersion}
AppVerName=Ajandist {#MyAppVersion}
AppPublisher=TATLINR
AppPublisherURL=https://github.com/TATLINR/Ajandist
AppSupportURL=https://github.com/TATLINR/Ajandist/issues
AppUpdatesURL=https://github.com/TATLINR/Ajandist/releases
DefaultDirName={autopf}\Ajandist
DefaultGroupName=Ajandist
AllowNoIcons=yes
LicenseFile=..\..\LICENSE
OutputDir={#OutputDir}
OutputBaseFilename={#OutputBaseFilename}
SetupIconFile=ajandist.ico
UninstallDisplayIcon={app}\ajandist.exe
UninstallDisplayName=Ajandist
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Languages]
Name: "turkish"; MessagesFile: "compiler:Languages\Turkish.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Ajandist"; Filename: "{app}\ajandist.exe"
Name: "{group}\{cm:UninstallProgram,Ajandist}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\Ajandist"; Filename: "{app}\ajandist.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\ajandist.exe"; Description: "{cm:LaunchProgram,Ajandist}"; Flags: nowait postinstall skipifsilent
