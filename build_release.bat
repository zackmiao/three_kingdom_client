@echo off
setlocal enabledelayedexpansion
chcp 65001 >nul
cd /d "%~dp0"

echo ==========================================================
echo   Three Kingdoms LAN - one click release build
echo   1^) server  mvn clean package -^> dist\server\three-kingdom-server.jar
echo   2^) client  flutter build windows --release
echo   3^) package Inno Setup -^> dist\ThreeKingdom_Setup_vX.Y.Z.exe
echo ==========================================================
echo.

set "CLIENT_DIR=%~dp0"
for %%I in ("%~dp0..") do set "PARENT_DIR=%%~fI"
set "SERVER_DIR=%PARENT_DIR%\Three_Kingdom"
set "DIST=%CLIENT_DIR%dist"
if not exist "%SERVER_DIR%\pom.xml" (
  echo [ERROR] server project not found: %SERVER_DIR%
  echo         Put Three_Kingdom next to this repo.
  goto :fail
)
if not exist "%DIST%" mkdir "%DIST%"
if not exist "%DIST%\server" mkdir "%DIST%\server"

rem ---------- version from pubspec.yaml (version: 1.6.0+1) ----------
rem 回退值必须与 pubspec.yaml / app_config.dart / Main.java / setup.iss 保持同一版本
set "APP_VERSION=1.6.0"
for /f "tokens=2 delims=:" %%v in ('findstr /b /c:"version:" "pubspec.yaml"') do (
  for /f "tokens=1 delims=+ " %%a in ("%%v") do set "APP_VERSION=%%a"
)
echo [0/5] version: v!APP_VERSION!
echo.

rem ---------- feature flags (模块热插拔) ----------
rem 发版不等人：feature_flags.json 里 enabled=false 的模块会在服务端注册表/客户端入口
rem 被跳过，编译与打包照常进行。这里只把"关掉的模块"打出来，方便发版时确认带了哪些。
set "FLAGS_FILE=%PARENT_DIR%\config\feature_flags.json"
if exist "%FLAGS_FILE%" (
  echo [0/5] feature flags: !FLAGS_FILE!
  for /f "delims=" %%l in ('findstr /i /c:"false" "!FLAGS_FILE!"') do echo       [OFF] %%l
) else (
  echo [0/5] feature flags: none ^(all modules enabled^)
)
echo.

rem ---------- locate mvn ----------
set "MVN="
for /f "delims=" %%m in ('where mvn 2^>nul') do if not defined MVN set "MVN=%%m"
if not defined MVN if defined MAVEN_HOME if exist "%MAVEN_HOME%\bin\mvn.cmd" set "MVN=%MAVEN_HOME%\bin\mvn.cmd"
if not defined MVN for /d %%d in ("%ProgramFiles%\apache-maven-*") do if exist "%%d\bin\mvn.cmd" set "MVN=%%d\bin\mvn.cmd"
if not defined MVN for /d %%d in ("%ProgramFiles(x86)%\apache-maven-*") do if exist "%%d\bin\mvn.cmd" set "MVN=%%d\bin\mvn.cmd"
if not defined MVN for /d %%d in ("G:\apache-maven-*") do if exist "%%d\bin\mvn.cmd" set "MVN=%%d\bin\mvn.cmd"
if not defined MVN (
  echo [ERROR] Maven not found. Add mvn to PATH or set MAVEN_HOME.
  goto :fail
)
echo [1/5] server package: !MVN!
pushd "%SERVER_DIR%"
call "!MVN!" -B -DskipTests clean package
if errorlevel 1 (
  popd
  echo [ERROR] mvn package failed.
  goto :fail
)
popd
if not exist "%SERVER_DIR%\target\three-kingdom-server.jar" (
  echo [ERROR] target\three-kingdom-server.jar missing.
  goto :fail
)
copy /y "%SERVER_DIR%\target\three-kingdom-server.jar" "%DIST%\server\three-kingdom-server.jar" >nul
rem NOTE: admin_overrides.json is runtime user data in %APPDATA%\ThreeKingdomsLAN.
rem       Never copy a local/default admin_overrides.json into dist\server or the installer.
echo       -^> dist\server\three-kingdom-server.jar
echo.

rem ---------- locate flutter ----------
where flutter >nul 2>nul
if errorlevel 1 (
  if exist "G:\flutter\bin\flutter.bat" (
    set "PATH=G:\flutter\bin;!PATH!"
  ) else (
    echo [ERROR] flutter not found. Add it to PATH.
    goto :fail
  )
)
echo [2/5] analyze + test ...
call flutter analyze --no-pub
if errorlevel 1 echo [WARN] analyze reported issues, continue.
call flutter test --no-pub
if errorlevel 1 (
  echo [ERROR] unit tests failed, build aborted.
  goto :fail
)
echo.
echo [3/5] flutter build windows --release ...
call flutter build windows --release --no-pub
if errorlevel 1 (
  echo [ERROR] flutter build failed.
  goto :fail
)
echo.

copy /y "installer\readme_release.txt" "%DIST%\readme_release.txt" >nul 2>nul

rem ---------- locate Inno Setup ----------
set "ISCC="
for /f "delims=" %%i in ('where iscc 2^>nul') do if not defined ISCC set "ISCC=%%i"
if not defined ISCC if exist "%ProgramFiles%\Inno Setup 7\ISCC.exe" set "ISCC=%ProgramFiles%\Inno Setup 7\ISCC.exe"
if not defined ISCC if exist "%ProgramFiles%\Inno Setup 6\ISCC.exe" set "ISCC=%ProgramFiles%\Inno Setup 6\ISCC.exe"
if not defined ISCC if exist "%ProgramFiles(x86)%\Inno Setup 6\ISCC.exe" set "ISCC=%ProgramFiles(x86)%\Inno Setup 6\ISCC.exe"
if not defined ISCC if exist "%ProgramFiles(x86)%\Inno Setup 5\ISCC.exe" set "ISCC=%ProgramFiles(x86)%\Inno Setup 5\ISCC.exe"
if not defined ISCC for /d %%d in ("%LOCALAPPDATA%\Programs\Inno Setup*") do if exist "%%d\ISCC.exe" set "ISCC=%%d\ISCC.exe"
if not defined ISCC (
  echo [ERROR] ISCC.exe not found. Install Inno Setup 6/7 or add iscc to PATH.
  goto :fail
)
echo [4/5] Inno Setup: !ISCC!
"!ISCC!" "/DAppVersion=!APP_VERSION!" "installer\setup.iss"
if errorlevel 1 (
  echo [ERROR] Inno Setup compile failed.
  goto :fail
)
echo.

echo [5/5] done.
for %%f in ("%DIST%\ThreeKingdom_Setup_v*.exe") do echo       installer: %%~ff
echo.
echo Upload that installer as a GitHub Release asset so clients can auto-update.
echo Put [FORCE] in the release notes to require everyone to update.
goto :end

:fail
echo.
echo build aborted.
endlocal & exit /b 1

:end
endlocal & exit /b 0