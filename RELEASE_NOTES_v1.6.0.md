# v1.6.0

本次为 v1.5.5 之后的累积更新（2026-12-26 工作树）。核心是 **v2.0.0 自制武将底座** 与 **技能品阶/管理员配置持久化修复**。

## 本轮新增 / 修复

**自制武将底座（v2.0.0 模板 + 外部化配置）**
- 服务端模板 `hero/_template/`：`TemplateHero.java`（标准武将元数据）、`TemplateSkillHandler.java`（事件监听 + 统一原语调用注释模板）、`README.md`（《新武将接入 5 步检查表》）。模板**不注册进 HeroRegistry 正式池**。
- 客户端模板 `lib/heroes/_template/template_plugin.dart`：纯声明式 `HeroPlugin`（不含任何弹窗 / Overlay / Widget），通过插件纯数据护栏。
- 两端约定 `config/custom_heroes.json`（默认 `[]`）：字段 `id / name / force / hp / maxHp / initialArmor / tier / portrait / deckPack / skills[{name,type,rarity,description}]`。
- 新增双端 `CustomHeroConfigLoader`：纯数据武将只需改 JSON + 放立绘，即可被图鉴、选将、品阶、强度档位、立绘识别；服务端 `HeroRegistry` 合并自定义武将（同名去重、保留技能）、`HeroTierSupport` 读取配置档位。
- 武将元数据扩展：初始体力、初始护甲、强度档位、立绘、牌堆扩展包；对局开局按 `initialHp` 初始化体力、按 `initialArmor` 加护甲。
- 客户端 `HeroCatalog` 支持服务端 HERO_LIST 与本地配置合并（服务端优先）；`HeroTiers` / `SkillRarityTable` / `HeroPortrait` / `HeroPlugins` 支持配置型武将扩展。

**管理员技能品阶持久化修复**
- 管理员配置固定写入 `%APPDATA%\ThreeKingdomsLAN\admin_overrides.json`（无 APPDATA 时 `~/.threekingdoms-lan/`），不再受 `mvn clean` / 重建 / 重装 / 启动目录变化影响。
- 旧版相对路径配置首次启动自动迁移（保留源文件备份）；写入改为原子替换，避免写一半损坏。
- 客户端新增 `admin_cache.json` 本地缓存：启动时先恢复管理员品阶/评级，即使没有服务端同步也不会闪回静态默认值。
- `SkillRarityTable.of` 无条件优先管理员持久化值；修复技能描述含 `~`（如 `0~2`）被误拆成伪技能、在 `skillRarities` 中产生脏键的问题。
- 打包脚本/安装器补防呆注释：严禁把本地 `admin_overrides.json` 复制进分发包。

**牌面与展示**
- `CardFace` 支持复制牌（`isCopied`）：半透明青金幻影边框 +「复制」角标。
- `CardFace` 支持「点数视为 2」：左上角点数改为虚线 2，保留原花色与牌图。
- 选将 / 图鉴支持特殊血量 `？/？` 与初始护盾徽章（仅护盾 > 0 显示）。

**武将**
- 新增：势·邓艾。
- 移除：谋张辽（旧插件 / 立绘 / 注册同步清理）。
- 武·关羽（【绝武】视为 2、获得他人牌标记）、武·陆抗、武·皇甫嵩、武·诸葛亮相关技能收尾与修复。

## 质量与验证

- 服务端 `mvn -B -q -DskipTests compile` PASS；`mvn -B -q test` PASS（54 条 JUnit）。
- 客户端 `flutter analyze --no-pub` → No issues found；`flutter test --no-pub` → 285 条全部通过。
- `verify.ps1 -WithServerTests` 四步全绿；`build_release.bat` 成功产出 Windows 安装包。

## 资源

| 文件 | 大小 | SHA256 |
|---|---|---|
| `ThreeKingdom_Setup_v1.6.0.exe` | 32,483,203 B | `5DD14061895306CAD026C8CCF7979347E849D1798695E176A7EEFC56E0E92FD8` |
| `ThreeKingdom_Android_v1.6.0.apk` | 81,052,054 B | `E8244799958DDAF5F37CB74BFB3971BAEFDE1F2B1B12C8B3EF87963EE6098142` |
| `three-kingdom-server.jar`（安装包内附带） | 1,093,271 B | `B2F72D4F84E6CA76B3E9D319BECF745BEC38CCFA6A4D56D55DB3D7C648042ACD` |

- Windows：双击安装包，安装后运行 `game\three_kingdom_client.exe`；服务端用 `server\start_server.bat`（默认 9050 端口）。安装包内已含 `dist\server\three-kingdom-server.jar`。
- Android：通用包（arm64-v8a / armeabi-v7a / x86_64），versionName 1.6.0 / versionCode 1，minSdk 24，竖屏，侧载安装即可。
- 自动更新只识别 `.exe` 资产，请务必同时上传 `ThreeKingdom_Setup_v1.6.0.exe`。
- 服务端协议版本仍为 v2，继续兼容旧版客户端进入大厅检查更新；但建议所有玩家尽快更新到 v1.6.0。

## 已知说明

- 服务端未内置 Android 版：手机端通过网络连接 PC 服务端（填 192.168.x.x）。
- Android 包使用 debug 签名（仅侧载测试用）。
- 管理员默认口令见服务端 `AdminConfigStore`（可用环境变量 `TK_ADMIN_PASSWORD`、`-Dtk.admin.password` 或 `admin_overrides.json` 的 `adminPassword` 修改）；请勿把含口令的 `admin_overrides.json` 提交到仓库或上传 Release。
- 配置型自制武将需要服务端与客户端各自放置同一份 `config/custom_heroes.json`（客户端也会回退读取内置 `assets/config/custom_heroes.json`）；仅客户端配置的武将只会在图鉴/本地出现，无法在联机对局中被服务端选中。
