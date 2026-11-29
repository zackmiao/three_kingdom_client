@echo off
chcp 65001 >nul
title 三国杀 · 局域网对战  服务端
cd /d "%~dp0"

echo ==================================================
echo   三国杀 · 局域网对战  服务端
echo ==================================================

where java >nul 2>nul
if errorlevel 1 (
  echo [错误] 未检测到 Java 运行环境，请先安装 JDK 17 或更高版本。
  echo        下载地址：https://adoptium.net/
  echo.
  pause
  exit /b 1
)

echo 正在启动服务端（端口 9050）……
echo 关闭本窗口即停止服务端。
echo.
java -Dfile.encoding=UTF-8 -jar "three-kingdom-server.jar" 9050

echo.
echo 服务端已退出。
pause
