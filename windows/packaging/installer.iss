; Inno Setup 安裝腳本：把鄉民端的 Windows 正式版包成一個安裝檔。
; 做法跟 zh-cn-to-tw 的 Windows 版一樣。由 meta repo 的 tools/release-windows.sh 呼叫，
; 不要直接執行：版本號和要包的資料夾都是它傳進來的。
;
; PrivilegesRequired=lowest 加上裝進 {localappdata}：不碰 Program Files，
; 安裝不需要系統管理員權限，一般使用者帳號就裝得起來。
;
; 顯示名稱（開始功能表、桌面捷徑、解除安裝清單）用 app 的名字「看板的鄉民」；
; 安裝檔的檔名和執行檔的檔名維持英文：`gh` 上傳檔名開頭是中文的檔案時會把
; 那幾個字吃掉（zh-cn-to-tw 的 Mac 版實際遇過），Release 上的檔名用英文就沒有這個問題。
;
; 這個檔案要存成帶 BOM 的 UTF-8，Inno Setup 才讀得懂裡面的中文。

#ifndef MyAppVersion
  #error 要用 /DMyAppVersion=<版本> 指定版本，請改用 tools/release-windows.sh build
#endif
#ifndef StageDir
  #error 要用 /DStageDir=<資料夾> 指定要包的檔案，請改用 tools/release-windows.sh build
#endif
#ifndef OutputDir
  #error 要用 /DOutputDir=<資料夾> 指定安裝檔放哪裡，請改用 tools/release-windows.sh build
#endif

#define MyAppName "看板的鄉民"
#define MyAppExeName "cam_board_host.exe"

[Setup]
; AppId 是這個 app 在 Windows 上的身分，新版靠它蓋掉舊版。出版之後不能改。
AppId={{10873FC2-4533-4260-A63F-337E9115FB1D}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher=阿舍老師
DefaultDirName={localappdata}\Programs\CamBoardHost
DefaultGroupName={#MyAppName}
PrivilegesRequired=lowest
DisableProgramGroupPage=yes
OutputDir={#OutputDir}
OutputBaseFilename=cam-board-host-{#MyAppVersion}-setup
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
WizardStyle=modern
; 新版安裝時，還開著的舊版要先關掉才換得掉檔案。
CloseApplications=yes

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Additional icons:"

[Files]
Source: "{#StageDir}\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\Uninstall {#MyAppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Launch {#MyAppName}"; Flags: nowait postinstall skipifsilent
