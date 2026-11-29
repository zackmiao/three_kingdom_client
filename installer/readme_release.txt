三国杀 · 局域网对战  v1.0.0
==================================================

安装后目录结构
  game\    客户端（three_kingdom_client.exe）
  server\  服务端（three-kingdom-server.jar + start_server.bat）

联机步骤
  1. 在一台机器上双击 server\start_server.bat 启动服务端（默认端口 9050）；
  2. 其他机器打开客户端，填写主机 IP 后加入同一房间即可。

运行环境
  Windows 10/11 x64；服务端需要 Java 17 或更高版本。
  运行日志：server\logs\server-yyyy-MM-dd.log

三种模式
  身份场   4~8 人：主公 / 忠臣 / 反贼 / 内奸
  2v2 排位 4 人：暖方 2 人对冷方 2 人（交叉座次 1-2-2-1）
  斗地主   3 人：地主 1 人对农民 2 人（抢地主叫分）

更新说明
  大厅右上角可查看当前版本并手动「检查更新」。
  主/次版本变化或 Release 说明含 [FORCE] 时，需要更新后才能联机。