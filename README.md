# 三国杀 · 局域网联机（v1.1.0）

一套可自建、可离线运行的《三国杀》局域网对战实现：Java 17 服务端做**唯一规则裁决**，Flutter Windows 客户端只负责渲染与输入，因此客户端可以随时重连、观战或被替换。

- 客户端：`Three_Kingdom_Client`（本仓库，Flutter Windows）
- 服务端：`../Three_Kingdom`（Java 17 + Maven，默认端口 `9050`）

---

## 一、核心特性

| 特性 | 说明 |
| --- | --- |
| 三种游戏模式 | **身份场**（2~8 人：主公/忠臣/反贼/内奸）、**2v2 排位**（暖/冷方交叉座次）、**斗地主**（地主 vs 双农民，叫分 100/200/300） |
| 插件化武将架构 | 服务端 `com.threekingdom.hero.<武将>` 每将一包（`HeroSkillHandler` + `HeroMeta` + 事件钩子 `damageInterceptors` / `collectAiCandidates`）；客户端 `lib/heroes/<武将>/` 每将一插件（档案、标记、按钮）；新增武将不改引擎 |
| 通用机制底层 | 护甲（上限 5）、翻面、蓄力点（0~3）、协力（同仇/并进/疏财/戮力）、废除装备栏、伤害免疫拦截、技能品阶 |
| 本地原声多通道音效 | 官方素材 153 个（卡牌语音 / 卡牌音效 / 文字播报 / 背景音乐），`winmm!mciSendStringW` 直连播放，进局前预加载常用片段保证零延迟；属性杀音效只在真实掉血时触发 |
| 本地 Ollama 三层混合 AI | ① 合法动作生成器（复用引擎校验：距离/次数/义绝/放逐/仁王盾/藤甲/装备栏废除）② 唯一或零合法动作时**规则快路径**直接返回（不请求模型）③ 其余情况把局势 + 编号候选交给本地 `qwen4:35b-a3b`（`think:false`、`keep_alive:15m`、超时 2500ms、只输出 `{"id": N}`），失败自动回落确定性规则；开局预热模型（冷启动约 66s，热态约 1.2s） |
| 反「无效操作」 | AI 单回合失败黑名单 `AiTurnMemory`：同一指令被服务端拒绝后不再重试，连续 2 次失败主动 PASS 正常结束出牌阶段 |

---

## 二、已实装武将（谋攻篇 5 名）

技能品阶共 7 阶：普通 / 稀有 / 罕见 / 史诗 / 传说 / 神话 / 永恒，随 `SKILLS` 协议下发，按钮描边、微光与角标、图鉴标签统一按品阶渲染。

### 1. 谋关羽（蜀 · 4 体力）
- **武圣**（主动 · 稀有）：任意手牌当【杀】使用或打出，可声明 普通杀 / 雷杀 / 火杀（虚拟牌为无色，继承原牌花色点数仅供判定与防具）；出牌阶段开始可锁定一名非主公的其他角色（`0/3` 长条全员可见），本阶段对其出杀**无距离、无次数限制**，每杀一次摸 2 张（身份场）/ 1 张（其他模式），累计 3 张后不可再指定。
- **义绝**（锁定 · 普通）：谋关羽回合内造成的伤害若将使目标进入濒死，**防止该次伤害**（每名角色每局限一次），并令本回合其对被保护者的用牌自动无效。

### 2. 谋曹仁（魏 · 4 体力，开局 1 点护甲）
- **据守**（主动 · 稀有）：①出牌阶段限一次，弃 0~2 张（手牌或装备）后翻面并获得等量护甲；②受到伤害后若背面朝上，二选一：翻回正面 / 获得 1 点护甲；③翻回正面时摸等同于护甲的牌。
- **解围**（主动 · 稀有）：消耗 1 点护甲观看一名其他角色的手牌并获得其中一张。

### 3. 谋曹丕（魏 · 3 体力，主公技）
- **颂 / 行殇**（主动 · 稀有）：「颂」上限 9（受伤 / 角色阵亡时获得）。出牌阶段限两次，2 枚 → 目标摸 3 或复原武将牌；3 枚 → 目标回复 1 点、上限 +1 并随机恢复一个被废除的装备栏；4 枚 → 追思一名已阵亡角色，获得其全部技能（剔除主公技）并失去行殇/放逐/颂威。
- **放逐**（主动 · 稀有）：2 枚限基本牌 / 4 枚禁响应 / 6 枚封技或仅锦囊 / 8 枚翻面或仅装备，效果持续到目标下回合结束。
- **颂威**（主公 · 普通）：出牌阶段开始获得「其他存活魏势力数 × 2」枚颂。

### 4. 谋张飞（蜀 · 4 体力）
- **咆哮**（锁定 · 稀有）：出【杀】无次数限制；装备武器时无距离限制；本阶段第 2 张及以后的【杀】令所有目标本回合非锁定技失效、该【杀】不可被响应且伤害 +1；结算后每有一名未阵亡目标，谋张飞失去 1 点体力并随机弃 1 张手牌。
- **协击**（主动 · 普通）：准备阶段与一名角色协力；其回合结束协力成功时，视为对至多 3 名角色使用无色普通【杀】（走完整结算，目标需出【闪】），造成伤害后摸等量牌。

### 5. 谋赵云（蜀 · 4 体力）
- **龙胆**（蓄力 · 稀有）：任意角色回合结束获得 1 点蓄力（上限 3）；消耗 1 点把【杀】当【闪】或【闪】当普通【杀】使用/打出；【积著】强化期可把任意基本牌（杀/闪/桃/酒）当任意基本牌（普通杀/雷杀/火杀/闪/桃/酒）使用/打出；以此法**使用**后摸 1 张。
- **积著**（主动 · 普通）：准备阶段选一名角色协力（四任务任选）；成功则【龙胆】升级至自己下个结束阶段，并同时清除「协力成功」与内部强化标记。

---

## 三、通用机制速查

| 机制 | 规则要点 |
| --- | --- |
| 护甲 | 先于体力承受伤害，上限 5；被完全吸收时仍算「受到伤害」（触发受伤技能）；失去护甲不触发受伤事件 |
| 翻面 | 背面朝上时，回合开始先翻回正面并**跳过整个回合**；客户端立绘显示半透明遮罩与「已翻面」 |
| 蓄力 | 0~3 点，武将卡显示 `蓄力 x/3`；蓄力技按钮在不足时置灰加锁 |
| 协力 | 目标回合结束判定：同仇 ≥2 伤害 / 并进 ≥4 摸牌 / 疏财 ≥4 弃牌 / 戮力 ≥3 花色；双方武将卡显示进度长条，成功挂金色「协力成功」徽章 |
| 废除装备栏 | 被废除的栏位不可置入装备，客户端显示红色「已废除」印章 |
| 伤害免疫 | 拦截成功时下发 `SHOW_EFFECT|IMMUNE|玩家ID|技能名`，客户端播放金色六边形护盾 + 涟漪 + 「技能 · 伤害免疫」 |
| 技能锁 | 只有**外部封印**（放逐·封技、咆哮·非锁定技失效）才显示锁图标；条件不足仅置灰 |

---

## 四、环境依赖

| 组件 | 版本 / 说明 |
| --- | --- |
| JDK | **17+**（本项目构建使用 JDK 21 亦可，`pom.xml` 目标为 17） |
| Maven | 3.8+（本地路径示例：`G:\apache-maven-3.9.16\bin\mvn.cmd`） |
| Flutter | 3.x（Windows 桌面已启用：`flutter config --enable-windows-desktop`） |
| Ollama（可选） | 本地 AI 决策引擎，默认 `http://127.0.0.1:11434`，模型 **`qwen4:35b-a3b`**；未安装时自动回落规则引擎 |

```bash
# Ollama 准备（可选）
ollama pull qwen4:35b-a3b
ollama serve            # 默认监听 127.0.0.1:11434
```

---

## 五、快速启动

### 1. 启动服务端

```bash
cd ../Three_Kingdom
mvn -q -DskipTests package                     # 产物 target/three-kingdom-server.jar
java -Dfile.encoding=UTF-8 -jar target/three-kingdom-server.jar 9050
```

常用参数：

| 参数 | 作用 |
| --- | --- |
| `-Dfile.encoding=UTF-8` | 必须，保证中文播报与日志正确 |
| `-Dtk.ollama.enabled=false` | 关闭 AI 大模型，全部走规则引擎 |
| `-Dtk.ollama.model=qwen4:35b-a3b` | 指定模型 |
| `-Dtk.ai.log=false` | 关闭 `[AI]` 决策日志 |

### 2. 启动客户端

```bash
flutter pub get
flutter run -d windows                          # 开发运行
# 或直接运行安装包内的 three_kingdom_client.exe
```

大厅中输入服务端 IP 与端口（默认 `127.0.0.1:9050`）→ 登录/注册 → 选模式建房或加入 → 全屏选将/叫分 → 进入牌桌。

### 3. 联机

1. 房主在大厅选择模式（身份场 / 2v2 / 斗地主）并建房，或从「房间列表」直接加入；
2. 其他玩家在同一局域网输入房主 IP 加入；
3. 房主可调整响应时间（5~600 秒）、添加 AI 补位，准备完成后开局。

---

## 六、构建与打包

```bash
# 客户端正式构建
flutter build windows --release --no-pub
# 产物：build\windows\x64\runner\Release\three_kingdom_client.exe
```

一键发布（服务端 jar + 客户端 + Inno Setup 安装包）：

```bat
build_release.bat
```

脚本流程：读 `pubspec.yaml` 版本 → `mvn clean package` → 复制 jar 到 `dist\server` → `flutter analyze` + `flutter test` → `flutter build windows --release` → `ISCC /DAppVersion=x.y.z installer\setup.iss`（Inno Setup 7，`C:\Program Files\Inno Setup 7\ISCC.exe`）→ 输出 `dist\ThreeKingdom_Setup_v1.1.0.exe`。

安装包结构（默认装入 `%LOCALAPPDATA%\ThreeKingdom`，无需管理员权限）：

```
game\      three_kingdom_client.exe + flutter 资源
server\    three-kingdom-server.jar + start_server.bat
```

自动更新：客户端启动时比较 GitHub Releases 最新版本，主/次版本变化或发布说明含 `[FORCE]` 时强制更新，修订号升级为推荐更新；下载后静默安装并重启。仓库地址在 `lib/config/app_config.dart`（`githubOwner` / `githubRepo`）中配置。

---

## 七、目录结构

```
lib/
├── config/            app_config.dart（版本号、更新仓库）
├── heroes/            武将插件（每将一目录 + hero_plugins.dart 注册表 + skill_rarity_table.dart）
├── models/            card/hero/skill/opponent/player_mark/target_rules/prompt_rules…
├── network/           socket 客户端、命令枚举、数据包解析
├── services/          audio_service（MCI 音频）、update_service、user_service、file_dialog…
└── views/
    ├── game_room_screen.dart      主牌桌（拆分出 game/ 下 7 个 part 文件）
    ├── game/                      packets / actions / state / view / panels / effects / widgets
    ├── components/                hand_card_area、table_seat_card、center_stage_view、
    │                              ancient_choice_overlay、skill_conversion_overlay、
    │                              damage_immune_overlay、player_mark_badge…
    └── dialogs/                   choice_prompt_dialog、update_dialog、settings_dialog…
assets/
├── cards/             30+ 张官方牌面（200×281 PNG）
├── heroes/            24 张武将立绘
└── audio/             卡牌语音 / 卡牌音效 / 文字播报 / 背景音乐
installer/             setup.iss、start_server.bat、readme_release.txt
test/                  布局、协议解析、组件与音频映射回归（127 项）
```

---

## 八、测试与自检

```bash
flutter analyze --no-pub        # 静态检查（应输出 No issues found）
flutter test --no-pub           # 127 项单测/组件测试
```

服务端另有探针自检（`../Three_Kingdom/tools/`）：`HeroSkillProbe`、`MouGuanYuProbe`、`MouCaoRenProbe`、`MouCaoPiProbe`、`FiveMouProbe`、`CoopProbe`、`ImmuneProbe`、`JiZhuProbe`、`AiMenuProbe`、`MarkDisplayProbe`、`RarityProbe`。

---

## 九、版本历史

| 版本 | 内容 |
| --- | --- |
| **v1.1.0** | 谋攻篇五将完整实装（谋关羽/谋曹仁/谋曹丕/谋张飞/谋赵云）；通用机制（护甲·翻面·蓄力·协力·废除栏·伤害免疫）；7 阶技能品阶；本地 Ollama 三层混合 AI + 失败黑名单；原声多通道音效；UI 比例与转化牌结算重构；旧武将分支归档 |
| v1.0.0 | 三模式对战、插件化武将框架、五谷丰登重构、无懈询问重构、自动更新与安装包 |
