; ============================================================
;  三国杀 · 局域网对战  Inno Setup 打包脚本
;  由 build_release.bat 自动调用：ISCC.exe installer\setup.iss
;  产物：dist\ThreeKingdom_Setup_v<版本>.exe
; ============================================================

#define AppName "三国杀 · 局域网对战"
; 版本号由 build_release.bat 通过 /DAppVersion=x.y.z 传入；单独编译时用下面的默认值
#ifndef AppVersion
  #define AppVersion "1.6.0"
#endif
#define AppPublisher "ThreeKingdom"
#define AppExeName "game\three_kingdom_client.exe"

[Setup]
; AppId 必须保持不变，安装器才能识别旧版本并做同目录覆盖升级
AppId={{9F4C2B71-6D3A-4C58-9E2B-7A1D5C8F0E63}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} v{#AppVersion}
AppPublisher={#AppPublisher}
VersionInfoVersion={#AppVersion}
VersionInfoDescription={#AppName} 安装程序
VersionInfoProductName={#AppName}
VersionInfoProductVersion={#AppVersion}

; 默认安装到当前用户的本地应用目录，无需管理员权限
DefaultDirName={localappdata}\ThreeKingdom
DisableDirPage=no
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesInstallIn64BitMode=x64compatible
ArchitecturesAllowed=x64compatible

; 输出设置
OutputDir=..\dist
OutputBaseFilename=ThreeKingdom_Setup_v{#AppVersion}
SetupIconFile=..\windows\runner\resources\app_icon.ico
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern

; 覆盖升级：先让正在运行的旧版本退出（先发 WM_CLOSE，不强制杀进程）
CloseApplications=yes
CloseApplicationsFilter=*.exe
RestartApplications=no
UninstallDisplayName={#AppName}
UninstallDisplayIcon={app}\{#AppExeName}

[Languages]
Name: "default"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式"; GroupDescription: "附加任务:"; Flags: checkedonce

; 重要：管理员配置 admin_overrides.json 属于运行期用户数据，固定保存在
; %APPDATA%\ThreeKingdomsLAN\admin_overrides.json，不随安装包分发；
; 严禁在此处或 build_release.bat 中收录/覆盖该文件（安装器只装 jar 与 start_server.bat）。
[Files]
; 客户端 Release 全部产物（含 data\、DLL、资源与牌面素材）
; 精简体量：客户端只会播放 01经典 / 02大厅 / 03鏖战 三首 BGM，
; 04七夕、05游卡桌游、06Unknow01、07Unknow02 从不被 playBgm 引用（合计约 2.7 MB），
; 只在打包层排除，源码素材保留，避免无效增量包体。
; 注意：Flutter Windows 构建产物里的中文路径是 percent-encoded 的（背景音乐 = %E8%83%8C%E6%99%AF%E9%9F%B3%E4%B9%90），
; Excludes 必须写编码后的路径，写中文原文匹配不到。
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}\game"; Flags: ignoreversion recursesubdirs createallsubdirs; Excludes: "data\flutter_assets\assets\audio\handle\%E8%83%8C%E6%99%AF%E9%9F%B3%E4%B9%90\04*,data\flutter_assets\assets\audio\handle\%E8%83%8C%E6%99%AF%E9%9F%B3%E4%B9%90\05*,data\flutter_assets\assets\audio\handle\%E8%83%8C%E6%99%AF%E9%9F%B3%E4%B9%90\06*,data\flutter_assets\assets\audio\handle\%E8%83%8C%E6%99%AF%E9%9F%B3%E4%B9%90\07*"
; 服务端 JAR（由 build_release.bat 复制到 dist\server\）
Source: "..\dist\server\three-kingdom-server.jar"; DestDir: "{app}\server"; Flags: ignoreversion
; 服务端启动脚本
Source: "start_server.bat"; DestDir: "{app}\server"; Flags: ignoreversion
; 说明文档（存在则打包）
Source: "..\dist\readme_release.txt"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist

[Icons]
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"; WorkingDir: "{app}\game"; Tasks: desktopicon
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExeName}"; WorkingDir: "{app}\game"
Name: "{group}\启动服务端"; Filename: "{app}\server\start_server.bat"; WorkingDir: "{app}\server"
Name: "{group}\卸载 {#AppName}"; Filename: "{uninstallexe}"

[Run]
; 安装完成后自动启动游戏
Filename: "{app}\{#AppExeName}"; WorkingDir: "{app}\game"; Description: "立即启动 {#AppName}"; Flags: nowait postinstall

[UninstallDelete]
; 清理运行日志与更新缓存
Type: filesandordirs; Name: "{app}\server\logs"
Type: filesandordirs; Name: "{app}\update"
