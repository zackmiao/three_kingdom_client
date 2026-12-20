# v1.5.0

## 本轮新增 / 修复

**新武将（服务端 + 客户端，20 位）**
- 曹操、刘备、孙权、周处、杨彪、文鸯、花鬘、刘焉、神甘宁、星黄忠
- 谋陈宫、谋华雄、谋贾诩、谋吕布、谋田豫、谋袁绍、谋于禁、谋张角、谋张辽、谋周瑜

**通用规则机制**
- 主公技统一闸门：只有「身份场 + 主公身份」才生效，2v2 / 斗地主 / 忠臣 / 反贼 / 内奸一律置灰加锁；同时预留特殊强制激活集合。
- 使命技失败机制：`SkillLib.failMission` 记录并全员广播，`SYNC_STATE` 下发 `failedMissions`；身份标签正下方显示暗灰使命铭牌（如【火计】）。修复【谋诸葛亮】使命失败分支（失去【火计】、保留【看破】）。
- 负面效果统一体系：`NegativeEffectType`（跳过阶段 / 翻面 / 减体力上限 / 失去体力；**体力流失（HP_DRAIN）不计入**）+ `NegativeEffectResolver.apply` + `ON_NEGATIVE_EFFECT` 钩子；已接入翻面、乐不思蜀 / 兵粮寸断判定、谣诼。
- 技能失效统一闸门：`SkillLib.isSkillBlocked / areAllSkillsBlocked` 在 `HeroPluginRegistry.dispatch`、主动技能入口、`SkillLimits.isUsable` 顶部强制拦截（放逐封技 / 回合内禁技 / 品阶封印）；客户端技能按钮置灰 + 锁头 + 拦截点击。
- 通用原语：`askAlliesPlayCard`（代打响应）、`disableSkillUntilTurnEnd`（回合内禁技）、`askSelfCards / askGiveCards`（手牌 + 装备混合选牌）、`pickCardsFromZone`（目标区域连选）、`askChoice`（二选一 / 背水）等，供后续武将直接调用。

**统一牌操作交互**
- 弃置 / 获得别人牌：与【过河拆桥】同款可视化区域弹窗；点 1 张结算 1 张，多张询问时弹窗不关闭、实时刷新剩余牌，直到弃满 N 张或区域无牌。
- 选择自己的弃置牌 / 给予牌：复用弃牌阶段原生机制，默认允许同时选装备区；装备从右侧滑入手牌区并标注「武器 / 防具 / -1马 / +1马」，选完未被选中的装备滑回原位；固定目标直接【确定】，不固定目标可先选牌再点目标或先点目标再选牌。
- 拼点等所有需要自己手牌的技能：改在底部真实手牌区点选，中央弹窗只保留对阵槽、对手牌背、规则与【确定】/【取消】。
- 【制衡】支持手牌 + 装备区一次性弃置（`H<i>` / `E<slot>` 协议）。
- 拼点展台 `PindianOverlay` 重做（上方展台 + 底部真实手牌区选中高亮）；`TargetZoneDialog` 支持多张连选。

**管理员系统与测试模式**
- 左侧栏管理面板：口令认证（支持本地持久化与静默续验、退出管理员）；可直接修改任意武将强度评级与技能品阶，保存后作为唯一权威值持久化并全场同步；可总开关「强化测试模式」。
- 强化测试工具箱（牌桌左侧折叠按钮）：发牌 / 伤害 / 流失体力 / 回血 / 设血 / 摸牌 / 护甲 / 翻面 / 增减标记 / 跳过阶段 / 切将。
- 管理员进入测试模式对局自动开启 `testModeEnabled`；测试模式固定管理员主公先手，并可从全部已注册武将中自选。

**选将 / 换将界面重构**
- 换将只局部刷新被替换的单格（`ValueNotifier` 控制器 + `ValueKey`），不再整页 `setState`；立绘 `precacheImage` 预取；移除全屏 `BackdropFilter` 与多层动态阴影，改预热渐变层 + 轻描边高光；指针回调延后至帧末，避免 Windows 端断言。
- 顶部鎏金身份 / 座次铭牌：大号「你是 X 号位」、身份配色与图腾、阶段说明（等待主公选将 / 全员同步选将 / 叫地主阶段 · 当前首叫：X 号位）、2v2 队友预选状态、顶部金边倒计时进度条。
- 候选卡全幅立绘居中裁切，底部渐变条展示武将名、势力标、体力勾玉；只显示图鉴强度评级，技能品阶仅在技能预览中展示；选中金色发光描边 + 微浮；卡片下方独立【技能预览】与单格【换将】（已换置灰）。
- 换将有轻量过渡与防连点；【确认出战】后进入「已确认 · 等待其他玩家…」，全员就绪淡入进入牌桌。

**更新与协议**
- `CONNECT_SUCCESS` 握手增加协议版本字段（服务端协议 v2），两端不一致直接提示「请更新到最新版本」并拒绝连接。
- 更新弹窗新增下载源切换：镜像加速 / GitHub 本站，切换立即改下载链接；超时或失败提示一键切换另一个源重试。
- 安装包写盘后校验 `assetSize`；静默安装完成后自动重启新版游戏。

**其他修复**
- 多人锦囊结算顺序：桃园结义 / 五谷丰登从使用者自己开始顺时针；南蛮入侵 / 万箭齐发跳过使用者、从下家开始。
- 修复【让节】「选择要获得的牌类型」选项不显示的问题（0 = 基本牌，1 = 锦囊牌，2 = 装备牌）。
- 管理员口令本地混淆保存与自动续验。
- 全端版本号统一为 1.5.0（Windows / Android / 服务端）。

**质量与工程**
- 服务端 JUnit 23 条核心单测（负面效果 / 技能闸门 / 选牌协议 / 制衡 token / 协议版本）。
- 一键验证脚本 `verify.ps1`（`mvn compile` → `flutter analyze` → `flutter test`）。
- 客户端新增 `test/protocol_info_test.dart` 等 Widget / 单元测试。

## 资源

| 文件 | 大小 | SHA256 |
|---|---|---|
| `ThreeKingdom_Setup_v1.5.0.exe` | 31,422,755 B | `0BEA520854FA51EF5A58FA48D7F3ECA7BF6434944BFA3A5A8358F53502D9F9A4` |
| `ThreeKingdom_Android_v1.5.0.apk` | 79,580,031 B | `704A5C78FE2E0C53C738C52EB8E129AB99CAC48E9416E74341DDDD3407D40336` |

- Windows：双击安装包，安装后运行 `game\three_kingdom_client.exe`；服务端用 `server\start_server.bat`（默认 9050 端口）。安装包内已含 `dist\server\three-kingdom-server.jar`（929,427 B，SHA256 `95D1698E5382E4457FFBAD626ECA0841CDBED4BB32FF2C38AB553C503E0D8467`）。
- Android：APK 为通用包（arm64-v8a / armeabi-v7a / x86_64），versionName 1.5.0 / versionCode 1，minSdk 24，侧载安装即可。
- 自动更新只识别 `.exe` 资产，请务必同时上传 `ThreeKingdom_Setup_v1.5.0.exe`。
- 1.4.5 → 1.5.0 属次版本升级；协议版本 v2，旧端与服务端混用会提示更新。

## 已知说明

- 服务端未内置 Android 版：手机端通过网络连接 PC 服务端（填 192.168.x.x）。
- Android 包仍使用 debug 签名（仅侧载测试用，后续正式分发需换 release 签名）。
- 管理员默认口令见服务端 `AdminConfigStore`（可用环境变量 `TK_ADMIN_PASSWORD`、`-Dtk.admin.password` 或 `admin_overrides.json` 的 `adminPassword` 修改）；请勿把含口令的 `admin_overrides.json` 提交到仓库。
- 请确保客户端与服务端同为 v1.5.0。
