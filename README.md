# 三国杀 · 局域网联机（Flutter 客户端）

配套服务端见 `../Three_Kingdom`（Java 17，默认端口 9050）。客户端只做渲染与输入，
所有规则结算都在服务端完成，因此客户端可以重连、可以观战、可以被替换。

## 运行

```bash
flutter pub get
flutter run -d windows       # 或 -d macos / -d linux
```

打包：

```bash
flutter build windows --release
```

登录页填写服务端 IP（本机 `127.0.0.1`）、端口（`9050`）和昵称即可。

## 界面

| 页面 | 说明 |
| --- | --- |
| 登录页 `main.dart` | 连接服务端、握手、进入大厅 |
| 大厅 `views/lobby_screen.dart` | **模式选择**（身份场 / 2v2 / 斗地主）、建房 / 加入房间、武将图鉴入口，断线自动重连 |
| 房间 `views/room_screen.dart` | 座位格、**抽将面板**（3 选 1，可重抽）、房主切换模式、准备、房主加/删 AI、开局 |
| 对局 `views/game_room_screen.dart` | 圆桌布局、手牌区、装备/判定区、身份牌、操作倒计时、**手气卡**弹窗 |
| 武将图鉴 `views/hero_book_screen.dart` | 全部武将网格 + 扩展包筛选 + 技能原文详情（大厅与房间都能进） |

### 三种模式

大厅顶部的三张卡片决定本局模式，房主在房间里也能用底栏的模式按钮切换（切换会按模式重置人数：2v2 固定 4 人、斗地主固定 3 人）：

- **身份场**：主公 / 忠臣 / 反贼 / 内奸，2~8 人，只有主公与阵亡者身份公开；
- **2v2**：暖方 2 人 对 冷方 2 人，座位交替站位，阵营身份全员公开；
- **斗地主**：地主 1 人（体力上限 +1、起手多摸 1 张）对 农民 2 人，阵营身份全员公开。

对局内左上角的局势面板会按模式显示 `主/忠/反/内`、`暖方/冷方` 或 `地主/农民` 的人数统计。

### 抽将与手气卡

- 房间里**不再选将**：加入/加 AI 后服务端只下发候选，房间底栏显示「开局后选将 · 候选中 N 名」。
- 点「开始游戏」后进入**选将阶段**：服务端通过 `ASK` 发 `HERO_CANDIDATES`，客户端弹出抽将面板
  （三张立绘卡片，点卡片即确认），结果用 `RESPOND_CARD` 回传武将名；45 秒未选自动取第一位。
- 选将结束后弹出**手气卡**面板：显示当前起手牌与剩余次数（默认 4 次），
  「换一副起手牌」回 `1`，「就用这手牌」回 `0`。

### 选将面板

服务端在登录/进房时下发 `HERO_LIST`，客户端据此渲染选将面板与武将图鉴：

- 6 列将面缩略图（图片来自 `assets/heroes/`，缺失时自动退化为势力色渐变 + 姓名）；
- 顶部按扩展包筛选（全部 / 标准 / 谋攻篇-能包 / 知包 / 同包 / 识包 / 虞包）；
- 底部实时显示所选武将的势力、体力与技能原文；
- 已被其他玩家占用的武将不再出现（不可重复选将）。
- 大厅与房间都能打开「武将图鉴」，浏览全部武将的立绘、势力、体力与技能原文。

### 对局内

- **将面立绘**直接铺在席位卡上，配合体力条、身份徽记、距离提示（距N）、横置/标记与阵亡遮罩；
- **牌在飞**：任何人摸牌（牌背从牌堆飞向该席位）、出牌（牌从出牌者席位飞向中央结算区）、
  弃牌（手牌飞向弃牌堆）、上装备（牌飞向装备栏）都有滑动动画，己方与对手一视同仁；
- 谋攻篇主动技（武圣 / 乱击 / 突袭 / 扬威 / 国色 / 明策 …）以技能按钮形式出现，点按钮后按提示选牌/选目标再点“确定”；
- **技能按钮三态**：可发动（金色发光）、本回合/本轮已用过（置暗 + 显示「已用」，点击无反应）、
  响应阶段可用（发光并标注「可用」）；**长按技能按钮**可查看技能类型与完整描述；
- **次数计数**：有次数概念的技能在按钮上方显示剩余/上限（国色 `N/4`、颂 `N/2`、雷击 `兵N/4`、
  蓄力技龙胆 `蓄力N/3`），没次数时按钮直接暗下去，不再弹「已发动」提示；
- **响应阶段置暗**：服务端要「闪」「杀」「桃」「无懈可击」时，手牌里用不上的牌会灰化，能响应的牌保持明亮；
  点选可转换的技能（武圣 / 龙胆 / 倾国）后，可被转换的牌会立刻亮起；
- **出牌阶段置暗**：手里当前用不了的牌（没次数了的【杀】、【闪】、【无懈可击】、满血时的【桃】）直接灰掉；
- **护甲条**：有护甲时在左侧竖排体力勾玉**上方**显示蓝色盾徽与数值；
- **标记**：判定区标记按牌种配色（乐不思蜀粉红「乐」、兵粮寸断蓝色「兵粮」、闪电紫色「雷」、铁索棕色「铁索」），
  带发光与悬浮说明，尺寸随席位卡缩放；武将自身标记（如谋黄忠的「烈弓♠♥」、谋于禁的护甲）也会显示；
- **铁索重铸**：选中【铁索连环】后提示条中央出现「重铸铁索」按钮，重铸后弃牌并摸一张；
- **火攻两栏界面**：左边显示被火攻者展示的牌，右边列出自己同花色的手牌供弃置；没有同花色时右侧直接一行小字
  「火攻发动失效，这张牌不会造成伤害」，并可点「放弃（火攻落空）」；
- **五谷已选**：同一次五谷丰登里已被选走的牌会按下去变灰并标注「是谁选走的」，能看不能选，新牌带「选择」角标；
- **是被动技能的“是/否”询问**（如谋于禁【狭援】）不再弹选项框，直接用提示条中央的【发动】/【放弃】按钮应答；
- **颂 → 追思**：谋曹丕的【颂】可选「4 个【颂】→ 追思一名已阵亡角色的技能」，弹窗列出已阵亡角色供点选；
- **飘字落在当事人身上**：掉血 `-N`、回复 `+N`、护甲 `+🛡N`、格挡 `🛡N` 直接在该武将席位卡上方浮起；
- 服务端要求选目标时（`【选择目标】` 前缀提示），直接点击席位即可，确认后把目标 ID 回传；
- 确认 / 取消 / PASS 等操作按钮集中在提示条**中央**，不再贴右边缘；
- 响应倒计时圆环（常规 25 秒，无懈 5 秒），超时自动放弃。

对局页支持：

- **拖拽出牌**：把手牌拖到对手席位上即可指定目标；
- **点选出牌**：先点手牌，再点席位，最后点「确定」；
- **技能按钮**：仁德 / 制衡 / 除害 / 丈八出杀（按武将或武器动态出现）；
- **响应倒计时**：圆形进度条显示服务端等待时间，超时自动 PASS；
- **身份与阶段**：顶部显示自己的身份，席位卡显示当前回合、阶段、体力条、横置/标记、明置身份（主公/阵亡者）；
- **弹窗**：五谷选牌、拆牌/顺手选区域、火攻展示、拼点、判定牌动画；
- **战况日志**：右侧抽屉查看完整对局记录。

## 代码结构

```
lib/
├ main.dart                 登录页
├ models/                   CardModel / OpponentModel / SkillModel / RoomMemberModel
├ network/
│  ├ command.dart           与服务端 Command 枚举一一对应
│  ├ packet.dart            `命令|发送者|数据` 编解码
│  └ socket_service.dart    TCP 连接、行解析、断线通知与自动重连
└ views/
   ├ lobby_screen.dart
   ├ room_screen.dart
   ├ game_room_screen.dart
   ├ components/            手牌区、席位卡、装备栏、提示栏、箭头绘制、日志
   └ dialogs/               五谷、区域选择、火攻、拼点、判定
```

## 素材说明

`assets/heroes/*.jpg` 为武将**将面立绘**，取自「三国杀 WIKI」（`wiki.biligame.com/msgs`）的公开武将页，
仅用于本地学习与局域网联机娱乐，版权归游卡桌游 / 哔哩哔哩 WIKI 原作者所有，请勿用于商业用途。
如需替换为自己的素材，把同名 `.jpg` 丢进 `assets/heroes/` 即可（没有图片的武将会自动显示势力色占位卡面）。

`assets/cards/*.png` 为**牌面**（30 张标准牌，200×281），取自开源项目 `Mogara/QSanguosha`。
所有牌面统一走 `CardFace` 渲染：宽度由布局决定，高度按原图比例 `200/281` 自动推导，
因此手牌、中央结算区、五谷/火攻/拼点弹窗里的牌长宽比完全一致，不会被拉伸变形。

`assets/audio/voice/` 为**角色语音**（52 条）与 `assets/audio/sfx/`（11 个**音效**），
全部由本机 SAPI 中文语音 `Microsoft Huihui Desktop` 离线合成、音效由脚本程序合成（22.05kHz 单声道 16bit WAV），
不依赖任何在线服务与第三方音频插件；播放走系统 `winmm.dll` 的 `PlaySoundW`（配合 `package:ffi`）。
重新生成素材：`pwsh -File tools_gen_audio.ps1`。

## 与服务端的约定

- 收到 `SYNC_STATE` 即整体刷新本地状态，字段为 `键:值|键:值`（武将/HP/DECK/SKILLS/EQUIP/JUDGE/MARKS/OPPONENTS/CARDS/TURN/PHASE/ROLE/ALIVEC/ROUND/TIMEOUT）。
- 所有对服务端询问的回应都通过 `RESPOND_CARD` 发送，格式见服务端 README。
- `LEAVE_ROOM` 表示离开房间但保持连接（回到大厅可继续建房）；`DISCONNECT` 才会真正断开。

## 本轮新增（多房间 / 技能可见 / 牌感）

- **大厅**：可选择模式与房间号，新增「快速加入」与「房间列表」（显示房间号·模式·人数，对局中/满员不可加入）。
- **酒后血气**：使用【酒】后武将牌出现红色血气光效（红色边框 + 红光 + `🍶+N` 标记），数据来自 `SYNC_STATE` 的 `WINE:` 字段。
- **技能全部可见**：技能栏现在显示全部技能（含锁定技/触发技），被动技能按钮置灰并标注「被动」或 `剩余/上限`；长按任意技能按钮弹出完整描述。
- **长按看对手技能**：长按对手武将牌弹出其技能列表（名字 + 类型 + 描述），数据来自 `OPPSKILLS:`。
- **五谷丰登**：进入选牌时会清空底部操作栏，避免误把上一阶段的响应当成选牌结果；已被别人选走的牌灰显并标注「谁 已选」。
- **牌感**：判定牌会从牌堆飞向被判定的角色；技能摸牌、弃牌、装备、出牌、摸牌都保留飞行动画。

## 本轮新增（明牌 / 手牌流水 / 拖拽 / 音效）

- **看得见被拆的牌**：`CARD_REVEALED` 到达时，把那张牌（真实牌面+花色点数）摆到中央结算区，并在席位卡旁飘出提示
  「★ 某人的【杀♠5】被拆掉了 / 被夺走了」，同时从当事人席位飞一张牌到自己的手牌区（被夺）或弃牌堆（被拆）。
  过河拆桥、顺手牵羊、火攻命中展示牌都会触发。
- **手牌流水可视化**：服务端在每次状态同步时比对**手牌数快照**并广播 `CARD_FLOW`（`玩家ID|玩家名|增减量`），
  客户端据此让**任何人的得失牌**都在自己席位上飞牌（摸牌飞入席位、失去牌飞向牌堆），
  不再依赖中文播报正则，无中生有、五谷、桃园、南蛮、装备替换、弃牌阶段都能看见。
- **拖到出牌区直接释放**：中央结算区现在是 `DragTarget`（拖上去会亮金色边框）。不需要指定目标的牌
  （装备、无中生有、五谷丰登、南蛮入侵、万箭齐发、桃园结义、铁索重铸…）拖到中央即直接打出；
  需要目标的牌会被自动选中并提示「点圆桌上的角色，或把牌拖到他身上」；弃牌阶段拖到中央则转为选中待弃。
- **音效与角色语音**：
  - 音效：出牌 / 摸牌 / 伤害 / 回复 / 护甲 / 判定 / 技能 / 回合开始 / 胜利 / 失败；
  - 语音：出牌时念牌名（杀、闪、桃、酒、各类锦囊…）、选将完成后念武将出场语音（24 位谋将均有）、
    技能发动念「技能」、轮到自己念「我的回合」、结算念「胜利 / 败北」；
  - 语音与音效有「让位」规则：刚播过语音的 400ms 内，音效自动降低音量，避免抢戏；
  - 素材全部离线生成，`main()` 里预热初始化，不卡第一声。

## 账号系统 / 设置 / 图鉴分级（本轮）

### 账号与头像
- 登录页改为账号制：**登录并进入 / 注册新账号 / 游客进入** 三条路径。
  - 登录：`LOGIN`（`用户名|密码`）→ 服务端回 `ACCOUNT_RESULT OK|用户名|头像base64`；
  - 注册：`REGISTER` 同上，成功后直接进大厅；
  - 游客：只做握手不发账号包，昵称即玩家名。
- 头像上传：点登录页左上角头像（或「上传头像」）→ Windows 原生文件对话框（`lib/services/file_dialog.dart`，
  直接调 `comdlg32!GetOpenFileNameW`，无第三方插件）→ 读文件转 base64 → `UPDATE_AVATAR` → 服务端保存。
- 房间席位与登录页都会显示头像（`Account.instance.avatarOf(name)`，进入房间时用 `GET_AVATAR` 逐个拉取）。

### 设置界面
- 入口：登录页右上角齿轮、对局内底部左侧齿轮。
- 可调项（`lib/services/user_service.dart` 的 `AppSettings`，存 `%APPDATA%\ThreeKingdomsLAN\settings.json`）：
  - 音效开关 + 音量、角色语音开关 + 音量；
  - 动画速度（0.5×~2×，直接缩放飞牌时长）；
  - 界面缩放（0.85×~1.15×，叠加在 `ScaledStage` 上）；
  - 手牌自动排序（按点数从大到小）、拖拽出牌需要确认、显示战况日志按钮。

### 武将图鉴按强度分级
- 不再按扩展包分，改成 **BOSS / 强 / 中 / 弱 / 废物** 五档（`lib/models/hero_tier.dart`）：
  标准包 → 废物，谋攻篇 → 弱；未知扩展包默认「中」。
- 卡片右上角有档位角标，列表按档位分节，顶部 chips 可按档位筛选。
- 为后续「自制武将」「BOSS 武将」预留：在 `HeroTiers.overrides` 里登记单个武将的档位即可。
## 司马昭专属 UI（本轮）

- **武将卡（`table_seat_card.dart`）**
  - 势力色跟随服务端 `faction` 动态刷新：魏=蓝 `0xFF3D6DB5`、群=灰金 `0xFF9E8B5A`（适配【篡权】变身），蜀/吴/神也有对应色；未下发势力时回退到按武将名猜。
  - 体力列新增护盾徽章 🛡️数字（血条上方，白蓝渐变 + 发光），与护甲徽章并存。
  - 左上角金标「扣:N」显示武将牌上的扣置牌数量；标记区改为彩色小胶囊：社=金「社×N」、弑=赤红、颂=紫、酒/烈弓等各自配色，判定区与标记合并到同一列。
- **手牌（`hand_card_area.dart`）**：两仪牌左下角金渐变「两仪×2」角标、潜龙牌紫渐变「潜龙+N」角标。
- **技能面板**：【弑龙】【推弑】【筹伐】【篡权】【成务】等主动技由服务端 `SKILLS` 下发后自动出现在底部按钮区；点击走统一的「选目标 / 选参数」流程。
- **专属弹窗**
  - 【成务】：先列出司马昭武将牌上的扣置牌（可点选消耗哪一张），再选要转化成的 7 种伤害牌之一；无扣置牌时提示并禁用按钮；协议 `CHENGWU:牌型[:目标id][:cardId]`。
  - 【篡权】：二选一（0=专政光环 / 1=群起光环）。
  - 【朽政】：服务端以 `0 = 不发动，1 = 凿险，2 = 戎备，3 = 筑舰，4 = 灭吴` 询问，直接复用通用 `ChoicePromptDialog` 生成按钮。
- 协议补充：`SYNC_STATE` 新增 `FACTION:` / `SHIELD:` / `EXILE:` / `EXILECARDS:`；手牌 token 第 8/9 段为两仪标记与潜龙层数；对手 token 第 16/17/18 段为势力/护盾/扣置数。

## 测试模式 / 个人信息 / 音效精简（本轮）

### 测试模式（内测权限）
- 大厅的模式卡片新增「测试模式」（1~8 人，可自选武将）；**只有内测权限账号可见**，服务端也会再校验一次，非内测账号点进去会被拒绝。
- 房间内房主的模式切换按钮同样按权限过滤，`_modeLabels` 新增 `TEST → 测试模式`。
- 开局选将：服务端在测试模式下把**全部武将**作为候选下发（数量 > 8），客户端自动改用带扩展包筛选的完整武将网格 `HeroSelectDialog` 自选；常规对局仍是 3 选 1 的抽将弹窗。

### 个人信息与设置
- 大厅顶栏新增「个人信息」与「设置」入口；`lib/views/dialogs/profile_dialog.dart` 展示 88×88 圆形头像（点按可上传）、名字、内测权限徽章、账号/测试模式状态，并提供「上传头像 / 设置 / 退出登录」。
- 上传头像复用 `FileDialog.pickOpenFile` → ≤1MB → base64 → `UPDATE_AVATAR` → 等 `AVATAR_RESULT`。

### 音效精简
- **角色语音全部移除**：`AudioService.playVoice`/`playHeroIntro` 改为空实现，`playCard` 只播出牌音效；`assets/audio/voice/` 目录（52 个 wav）删除，`pubspec.yaml` 只保留 `assets/audio/sfx/`。
- 设置面板去掉「角色语音」开关与音量滑杆，只留音效开关与音量。

### 技能按钮自适应
- 技能数量 > 6（如司马昭 13 技）时，右栏技能条自动切紧凑样式：高度 50、内边距 9/3、技能名字号 12.5、上方小字 7.5、按钮间距 5，技能名超长省略。

### 护盾与护甲合并
- 服务端已把护盾并入护甲，客户端 `TableSeatCard` 去掉独立的护盾徽章，只保留护甲徽章（数值即护甲/护盾）。

## 本轮新增：牌面交互（按「每张牌具体逻辑」清单落地）

| 牌 / 场景 | 观感 |
| --- | --- |
| 【杀】【火杀】【雷杀】 | 光束按属性配色：普通杀赤红、火杀炽橙、雷杀紫蓝；指定目标时按座次逐个点亮；选中/拖动【杀】时从主武将卡拉出动态准星线（虚线 + 准星环）；攻击范围外的对手边框变灰并标注「距离不足」；出牌后中央显示「等待 XXX 响应【闪】…」 |
| 【闪】 | 对方打出【闪】时中央盖上青白「已 抵 消」印章，攻击光束消散，席位飘出「已抵消」 |
| 【桃】 | 治愈时绿色 +N 飘字，并有一张【桃】从中央飞回被治疗者的武将卡 |
| 【酒】 | 主武将卡周围燃起暗金色醉意光晕；手牌中的【杀】右上角出现「伤害+1」角标 |
| 【决斗】 | 每次「X 打出 杀 继续决斗」都会从该席位飞出一张【杀】到中央并飘出「斩！」；双向对峙光束为赤金色 |
| 【过河拆桥】/【顺手牵羊】 | 专属光束配色（暗紫锁链 / 青金牵引），被拆或顺走的牌在中央亮明并飞向对应位置 |
| 【南蛮入侵】【万箭齐发】【桃园结义】 | 顶部弹出金色横幅，指示线按座次依次扫过目标 |
| 【火攻】/雷击 | 命中时在目标武将卡位置炸开橙红 / 紫蓝光团 |
| 【铁索连环】 | 横置状态改为金色小锁图标（带提示「铁索连环（横置）」），受到属性伤害时在目标身上炸开淡紫爆点 |
| 判定（乐不思蜀 / 兵粮寸断 / 闪电） | 判定展台分三拍：先显示「正在判定【X】…」（牌堆呼吸）→ 1.2s 后翻出判定牌 → 再浮出后果说明（生效红 / 失效绿），3.8s 自动关闭 |
| 濒死 | 濒死角色整张武将牌压灰并覆盖红底「濒死求桃」标识 |
| 五谷丰登 | 展台顶部显示「还剩 N 张可选 · 已被选走 M 张」以及谁选走了什么；旁观视角也会弹出「XXX 选走了 YYY」提示 |
| 装备 | 新装备从中央飞入装备栏；被替换的旧装备同时从装备栏飞向弃牌堆 |

### 验证
`flutter analyze --no-pub`（No issues）· `flutter test --no-pub`（22 tests 全绿）· `flutter build windows --release --no-pub`（14.6s~17.3s）
## 手牌卡面重构（5:7 标准比例，无遮罩）

- 单张手牌固定 **130 × 182**（`CardFace.handW / handH`，比例 5:7），所有状态（可打出 / 置暗 / 酒加成 / 两仪 / 潜龙 / 视为X）共用同一外框，绝不因角标缩水。
- **卡面只保留插画 + 左上角花色点数**：官方牌面自带牌名，因此不再叠加顶部黑色渐变压暗、牌名羊皮纸底条、效果简述底条，插画 100% 不被遮挡。
- 花色符号与点数竖排（`♠` 在上、点数在下），距左/上边缘 8px 安全内边距，字号加大加粗并带双层投影，压在任何底图上都清晰。
- 所有角标（酒「伤害+1」、两仪「两仪×2」、潜龙「潜龙+N」、视为X、序号）一律放在最外层 `Stack` 的 `Positioned` 悬浮，不参与内部排版。
- 手牌排布：≤ 6 张时 10px 舒适间距居中；> 6 张（或超出可用宽度）自动按负边距平稳重叠，悬停/选中的牌放大 1.1 倍、上浮 22px，并在绘制顺序上置顶。
- 回归测试 `test/hand_card_area_size_test.dart` 固定住「任何状态下外框都是 130×182」「悬停只影响绘制、不影响布局」「12 张重叠不溢出」三条约束。

## 免登录与技能开关（本轮）

- **记住我 / 自动登录**：登录页勾选「记住我（下次启动自动登录）」后，账号与密码（本机做异或+base64 混淆，仅防肩窥）写入 `%APPDATA%\ThreeKingdomsLAN\settings.json`，下次启动软件直接自动登录并进大厅；服务器地址与端口也一并记住。点「退出登录」会清掉记住的账号。
- **开局选将不再在房间弹窗**：服务端对局内「选将阶段」的候选包带 `DRAW|` 前缀，客户端只在收到带前缀的包时才弹选将框；房间级的候选包只更新「开局后选将 · 候选中 N 名」提示。因此每局结束回到房间时不会再莫名其妙弹出一次选将。
- **武将技能整体清空（本版本策略）**：`HeroRegistry.SKILLS_ENABLED = false`，所有武将不带技能，技能栏只剩基础操作；新增白板武将 **小卒**（群势力 / 4 血 / 无技能，扩展包「自定义」）用于纯基础牌对局测试。日后把该开关改回 `true` 即可恢复全部技能。
## 第九轮：房间/判定/滚动/测试模式（本轮）

- 房间席位卡不再显示「出战武将」（选将改为开局后进行）。
- 判定只弹判定结果窗口，去掉了「牌飞向武将」的特效。
- 弃牌阶段所有手牌都可选，不再置暗。
- 桌面端可以用鼠标拖动横向滚动（火攻 / 五谷 / 拼点等牌阵），由 `ScrollConfiguration.dragDevices` 放开。
- 测试模式（内测账号）对局内左侧新增「摸一张」「附身」两个工具：摸一张=从牌堆直接发一张；附身=接管任意在场座位（附身后出牌没有时间限制）。
## 本轮修复：逐牌表现缺陷（D1–D13）

依据 `docs/card-client-matrix.md` 的缺陷清单，本轮修复 5 类问题：

| 类别 | 内容 | 关键改动 |
|---|---|---|
| 交互/定位 | 决斗响应手牌置暗失效（D1） | 新增 `lib/models/prompt_rules.dart` 的 `promptAsksSha`，统一识别「请打出 N 张【杀】回应」/「请打出一张【杀】抵抗」/「视为【杀】」等措辞；`_isCardPlayableNow` 改为调用它 |
| 交互/定位 | 濒死救援 +N 与桃飞回落错人（D4） | `_parseBroadcastLog` 增加 `使用了 桃，为 X 回复` 专用正则，落点取被救者 X |
| 交互/定位 | 火攻弃牌只有牌背（D7） | 服务端 `TrickResolver` 火攻弃牌广播改 `DISCARD_ALL`；客户端 `faceUp` 对该 action 恒为真 |
| 交互/定位 | 万箭出闪不盖「已抵消」印章（D2） | `躲过了万箭齐发` 与 `躲避了攻击` 走同一条印章/飘字/音效分支 |
| 牌感 | 技能转化牌无飞牌/光束/横幅 | 服务端 `CardPlayDispatcher` 的【龙胆】【武圣】【乱击】【国色】补发结构化 `CARD_PLAYED` |
| 视觉反馈 | 护甲吸满无反馈（D3） | 匹配「护甲吸收了全部伤害」→ 青蓝「护甲抵消」飘字 + `shield` |
| 视觉反馈 | 藤甲火焰 +1 无反馈（D5） | 匹配「受到火焰伤害 +1」→ 橙色爆点 + 「火焰 +1」飘字 |
| 视觉反馈 | 铁索重铸中央无牌（D8） | 匹配「重铸…铁索连环」→ 中央补一张带「重铸」水印的牌 2.4s |
| 响应牌被吞 | 无懈不在猜牌白名单（D13）/ 800ms 门槛吞牌（D12） | 白名单补「无懈可击」；与结构化包的防重窗口 800ms → 250ms |
| 音效层次 | 30 张牌同一个 `play`（D11） | `playCard` 按牌种分档：杀类 play、装备 shield、锦囊 judge、桃/酒 heal、闪 shield |

新增测试 `test/prompt_rules_test.dart`（7 条）覆盖决斗/南蛮/万箭/火攻/求桃/龙胆/出牌阶段七种提示串。

## 本轮重构：【五谷丰登】全员同步共享选牌台

原先每名角色轮到才弹一个模态框，旁观者与其他人完全看不到过程，中央大字还会压住弹窗。本轮改为**全桌共享浮层**：

| 场景 | 表现 |
|---|---|
| 服务端翻牌瞬间 | 所有人（含旁观者）中央同步展开半透明展台，一字排开显示全部明牌，顶部显示「剩余 N 张 · 已被选走 M 张」 |
| 不是我的回合 | 卡牌锁定展示态（不可点但全貌清晰），状态栏显示「正在等待【某人】选牌…」 |
| 有人选走一张 | 该牌从展台原位飞向拿牌者席位，原格变灰并盖「某某 已选」印章，席位飘「获得【X】」 |
| 轮到我了 | 剩余牌亮起金色可点边框 + 发光，状态栏变「轮到你了！请点击选择一张牌」；点选后该牌飞入我的手牌区 |
| 全员选完 | 展台延迟 0.8s 自动收起 |

配套修复：
- `WU_GU_FENG_DENG` 补上顶部卷轴横幅「🌾 五谷丰登」（1700ms）。
- 展台在场期间关闭中央 56px 大字（`_flash` 转为席位飘字），彻底消除与展台重叠。
- 新增 `lib/views/components/wugu_stage.dart`（`WuGuStage` / `WuGuSlot`），格位按「牌面指纹」保持稳定，飞走/盖章不会让其余牌跳位。
- `Command.WU_GU_POOL` 驱动；旧 `WuGuDialog` 保留为「没收到牌池包」时的兜底。
- 新增 `test/wugu_stage_test.dart`（3 条：展台与印章渲染、轮到我可点选且已选牌不可点、锁定态点击无效）。

## 本轮：响应可见性（AI 节拍 / 思考提示 / 响应牌叠压）

| 改动 | 位置 |
| --- | --- |
| 席位呼吸脉冲 | `lib/views/components/table_seat_card.dart` 新增 `isWaitingResponse`：青色边框 + 脉冲光晕（`_WaitingPulse`，900ms 往返）+ 顶部「思考响应中…」胶囊 |
| 谁在思考响应 | `lib/views/game_room_screen.dart` 的 `_handleWaitingResponse`：解析 `WAITING_RESPONSE`，空串清空，8 秒兜底自动复位；所有席位（含自己）都传 `isWaitingResponse` |
| 响应牌叠压 | `_handleCardPlayed` 识别 `CARD_PLAYED` 末尾 `|1`：不进主卡槽，改为中央主牌右下角的微缩卡片（`_buildResponseCard`，46 宽 + 「响应 · 某某」标签，1.8s 淡出） |
| 响应期丈八蛇矛 | `_onConfirmAction`：响应【南蛮入侵】/【决斗】要【杀】时，恰好选两张手牌点确定即发 `ZHANGBA:i,j`（由服务端校验武器与合法性） |
## 本轮：规则对齐配套的视觉与反馈

| 修复 | 位置 |
| --- | --- |
| 公开信息明置 | `_handleCardRevealed` 的 `faceUp` 增加 `DISCARD`（过河拆桥弃置）、`SHOW`（火攻展示）、`GAIN`（顺手牵羊）：V3 旁观也能看到正面牌面 |
| 「已被弃置 / 公开展示」标记 | 中央结算台的牌带「已被弃置」/「被 X 拿走」/「公开展示」标签，席位同时飘暗紫「牌被弃置」、青色「被拿走 1 张」、橙色「展示手牌」 |
| 自用牌不再画退化光束 | `_handleCardPlayed` 里目标光束循环跳过 `targetId == sourceId`：桃 / 酒 / 无中生有 / 闪电 / 自用铁索·火攻不再出现「指向自己」的光束 |
| 【闪电】移交轨迹 | 新增 `_handleCardTransfer`：解析 `CARD_TRANSFER`，牌从原席位飞向下家席位，两端席位各飘「移出 / 移入」提示 |
| 顺手牵羊冗余飞牌 | 新增 `_suppressFlowUntil`：刚播过明牌动画的席位在 700ms 内屏蔽 `CARD_FLOW` 负增量的「手牌飞向牌堆」动画 |
| 濒死救人的桃 | 服务端补发结构化 `CARD_PLAYED` 后，中央结算台直接显示【桃】，绿色 `+1` 与治愈回流精准落在被救者身上 |
| 桃园满血跳过 | 解析「满血跳过」，在对应席位飘灰白「满血跳过」 |
| 判定生效提示 | `_handleJudgeSeatHint`：乐不思蜀生效 → 红色「❌ 跳过出牌」，兵粮寸断生效 → 红色「❌ 跳过摸牌」，八卦阵红判 → 青色「🔮 八卦抵消」 |
| 目标合法性预校验 | 选牌后点对手席位：过河拆桥/顺手牵羊对「三个区域全空」的目标直接拦截并提示；火攻对无手牌目标拦截；自己的席位在【铁索连环】/【火攻】下可作为目标被点击（铁索最多 2 人） |

## 本轮：房间设置、不限时与两处 Flutter 异常修复

| 项目 | 实现 | 位置 |
| --- | --- | --- |
| 房间设置入口 | 房主在房间页底部「响应时间：- 25s +」调节（每次 ±5 秒，5~600），标题栏也对所有人显示当前响应时间；`ROOM_SYNC` 第 8 段解析 | `room_screen.dart`（`_bumpResponseSeconds` / `_stepChip`） |
| 测试模式不限时 | 收到 `TIMEOUT:0` 时 `_startCountdown` 直接返回：不倒计时、不自动收起操作栏，测试局可以慢慢思考 | `game_room_screen.dart` |
| 修复 ListTile 材质断言 | 房间列表 `ListView.separated` 外层补 `Material(type: MaterialType.transparency)`，解决「ListTile requires a Material widget ancestor」 | `lobby_screen.dart` |
| 修复 Duplicate keys | `WuGuSlot` 新增唯一 `keyId`/`uniqueKey`（牌池可能有同描述同花色的两张牌），展台格位按 `uniqueKey` 生成 `GlobalKey` 与 `ValueKey`；手牌 `Positioned` 补 `ValueKey('hand-<cardId>-<位置>')` | `wugu_stage.dart`、`game_room_screen.dart`、`hand_card_area.dart` |
| 回归测试 | 新增「两张完全相同的牌不触发 Duplicate keys」与「房间设置第 8 段显示与调节」两条 widget 测试（共 41 条） | `test/wugu_stage_test.dart`、`test/room_screen_mode_chips_test.dart` |
## 本轮：火攻新交互 / 跳动宝剑 / 弃牌滑动多选

| 项目 | 实现 | 位置 |
| --- | --- | --- |
| 【火攻】去掉居中大弹窗 | 不再弹 `HuoGongDialog`：目标亮出的那张牌直接渲染在 `CenterStageView` 里【火攻】牌右侧并排，牌面下半部分叠半透明黑底白字水印「「目标名」火攻展示」 | `CenterStageView`（`PlayedCard.watermark`）、`game_room_screen._huoGongShown` |
| 【火攻】底部真实手牌点选 | 弃同花色那一步只高亮与展示牌同花色的手牌（金框可点），其余自动压暗禁点；点选后点【确定】完成，点【取消】放弃加伤 | `game_room_screen._huoGongDiscardSuit`、`_isCardPlayableNow` |
| 底部操作栏倒计时 | `ActionPromptBar` 顶部新增红色进度条（≤5 秒转深红），配合既有【确定】/【取消】与提示文字 | `action_prompt_bar.dart` |
| 全卡牌目标校验 `canTargetPlayer` | 新增 `targetBlockReason(typeKey, TargetContext, attackRange, wuShengLocked)`：杀类（排除自己 + 距离）、决斗、过河拆桥、顺手牵羊（距离 1 + 三区非空）、乐不思蜀 / 兵粮寸断（判定区已有同名延时锦囊）、火攻（有手牌，含自己）、铁索连环（含自己、最多 2 名） | `lib/models/target_rules.dart` |
| 跳动宝剑 | 选中需要指定目标的牌后，所有合法目标席位上方浮现赤金宝剑（上下 ±6px 往复 + 金色光晕），不可选目标压暗且不显示；点击时给出具体拦截原因 | `table_seat_card.dart._JumpingSword`、`game_room_screen` 的 `seatWidget` / 主视角席位 |
| 弃牌阶段滑动多选 | 弃牌阶段按住手牌横向滑动即可连续勾选（滑过哪张选哪张），替代一张张点 | `hand_card_area.dart._withSlideSelect` |
## 本轮：无懈状态角标 / 弃牌阶段交互

| 项目 | 实现 | 位置 |
| --- | --- | --- |
| 无懈可击状态角标 | 解析新协议 `WUXIE_STATUS`（`targetId\|targetName\|trickName\|state`）：被询问的目标席位正上方显示绿色「即将生效·锦囊」（提示敌方可用无懈）或红色「即将失效·锦囊」（提示友方反无懈），收到 `DONE` 自动清除 | `lib/views/components/table_seat_card.dart` 的 `_WuxieBadge`、`game_room_screen._handleWuxieStatus` |
| 弃牌阶段精确张数 | 从服务端提示里解析「请弃置 X 张」，底部提示栏实时显示「已选 Y / X 张」；未选满 X 张时【确定 (Y/X)】按钮置灰不可点，选多也不能提交 | `lib/views/components/action_prompt_bar.dart` 的 `exactCount`、`game_room_screen._displayPrompt` |
| 不可跳过 | 弃牌阶段隐藏「结束出牌 / 放弃」按钮，必须选满张数；客户端仍会二次校验，服务端也会打回重选 | `ActionPromptBar`、`_onConfirmAction` |
| 手牌全亮 + 滑动多选 | 弃牌阶段所有手牌保持可选（不置灰），支持按住横向滑动连续勾选 / 再滑一次取消 | `_isCardPlayableNow`、`HandCardArea.onSlideSelect` |
## 本轮：暗牌可读性 / 五谷展台重复 / 斗地主 UI

| 项 | 说明 |
| --- | --- |
| 暗着的牌太透明 | `HandCardArea` 不可用牌的置暗由 `Opacity 0.34 + 灰度 0.3` 改为 `Opacity 0.86 + 灰度 0.42`：只做「去色 + 轻微压暗」，牌面文字与插画仍然清晰可读 |
| 五谷丰登显示重复 | `_handleWuGuPool` 改为**按服务端快照重建**展台（已拿走 `t|` + 池内剩余 `idx=` 一次成型），不再在上一轮结果上叠加；同名牌按「指纹 + 第几次出现」复用上一轮 `keyId`，Key 唯一且牌不换位 |
| 斗地主地主/农民徽章 | `TableSeatCard` 身份徽章：地主金色（`0xFFFFC94D`）、农民改为绿色（`0xFF66D38A`） |
| 地主锁定技标签 | 新增 `lordTags` 参数与 `_LordTag` 组件：斗地主模式下地主武将卡左侧竖排挂「飞扬」「跋扈」金色小标签（主视角与对手席位都显示） |
| 三席位三角布局 | 斗地主固定 3 人：底部主视角 + 左右上方各一名对手，沿用现有自适应席位布局 |
## 本轮：2v2 排位 / 无懈浮条 / 丈八主动技 / 目标校验

| 项目 | 说明 |
| --- | --- |
| 顶部无懈浮条 | 收到 `WUXIE_ASK` 时在屏幕中上方渲染金色（可打出）/红色（反无懈）浮条：提示文案 + 秒级倒计时进度条 +【使用无懈】【放弃】，不再占用底部主操作栏；`WUXIE_ASK_CLOSE` 立即收起 |
| 印章联动 | `WUXIE_STATUS=NEGATED` 时中央结算台的锦囊牌盖红色「已抵消」印章，翻回 `ACTIVE`/`DONE` 时自动移除 |
| 丈八蛇矛 | 装备后在技能栏出现「丈八蛇矛」主动按钮（两牌当杀），选中两张手牌后点确定即可出杀；底部不再有切换按钮 |
| 2v2 排位 | 大厅模式项改为「2v2 排位（4 人 · 暖方 2 对 冷方 2 · 交叉座次 1-2-2-1）」，席位卡右上角显示暖（橙红）/冷（冰蓝）阵营角标 |
| 目标校验 | `lib/models/target_rules.dart` 覆盖全部 30 张牌的目标合法性；合法目标在席位卡上方显示跳动宝剑，不可选目标压暗并拦截点击 |
| 飞扬/跋扈标签 | 地主技能小标签移到武将卡右边缘、身份角标「地」的下方，不再压住角色名 |
| 防御性牌面映射 | `CardCatalog.of` 增加坐骑别名（赤兔/大宛/紫骍→`OFFENSIVE_HORSE`，的卢/绝影/爪黄飞电→`DEFENSIVE_HORSE`），即使服务端只给中文名也能命中牌面 |
## 本轮：技能网格 / 装备栏瘦身 / 武将插件化 / 视图拆分

| 改动 | 位置 | 说明 |
| --- | --- | --- |
| 技能每行 3 个 | `lib/views/game_room_screen.dart` | 横向滚动条改为 `Wrap` 三列网格（`itemW = (maxWidth - gap*2)/3`），技能再多也不会挤爆右栏 |
| 装备栏缩小 | 同上 | 装备列 136→104，格子 56→40 高，缩略牌面 24→17，间距与字号同步收紧 |
| 武将插件目录 | `lib/heroes/<武将>/` | 每个武将独立目录，内含 `HeroPlugin`（立绘/技能文本/专属标记/专属按钮），已建司马昭、周处、谋张飞、谋曹操、谋于禁、谋曹丕 |
| 插件注册表 | `lib/heroes/hero_plugins.dart` | `HeroPlugins.of / all / noteOf / markSpec`，技能总览弹窗会展示插件里的专属提示 |
| 解析层拆分 | `lib/views/game/game_log_parser.dart` | 牌属性/配色/花色/判定播报解析全部迁出主视图（`GameLogParser` + `JudgeReport` + `SeatHint`），并有单测覆盖 |
## 本轮追加：主视图拆分（game_room_screen → 7 个 part 文件）

| 文件 | 行数 | 职责 |
| --- | --- | --- |
| `lib/views/game_room_screen.dart` | ~350 | 状态字段、生命周期、`build` 布局骨架（+ `_refresh` 包装 setState） |
| `lib/views/game/game_room_packets.dart` | ~520 | 网络包分发与 CARD_PLAYED / 位移 / 判定提示 |
| `lib/views/game/game_room_actions.dart` | ~1370 | 出牌确认、响应、弃牌、选择弹窗、五谷选牌、技能/AI 交互 |
| `lib/views/game/game_room_state.dart` | ~730 | SYNC_STATE 解析、播报日志解析、倒计时、结算弹窗 |
| `lib/views/game/game_room_view.dart` | ~830 | 身份面板、状态胶囊、牌桌（U 型席位） |
| `lib/views/game/game_room_panels.dart` | ~800 | 底部操作栏、左工具栏、右区（技能网格/装备/主视角）、日志抽屉 |
| `lib/views/game/game_room_effects.dart` | ~215 | 飞牌/迸发/席位飘字等视觉特效 |
| `lib/views/game/game_room_widgets.dart` | ~185 | 席位飘字、准星画笔、响应牌背等独立小部件 |

拆分方式：`part` / `part of` + `extension ... on _GameRoomScreenState`，仍是同一库（共享全部私有成员），因此无需改动任何业务逻辑；扩展方法内统一调用 `_refresh(...)` 代替 `setState(...)`，避免 protected 成员告警。
## 本轮：三模式开局选将 / 抢地主界面 + 未知身份标记

| 项目 | 说明 |
| --- | --- |
| 顶部阶段条 | 新增 `lib/views/game/game_room_draft.dart`：`DRAFT_PHASE` 驱动顶部阶段条（主公选将 / 其余玩家选将 / 同步选将 / 抢地主叫分），带倒计时与已亮将、队友预选列表 |
| 亮将 / 预选 | `DRAFT_PICK` 到达时在阶段条内列出「玩家 · 武将」，并在席位飘字提示（2v2 队友预选可见） |
| 抢地主弹窗 | 新增 `lib/views/dialogs/landlord_bid_dialog.dart`：不叫 / 100 / 200 / 300 四档，低于当前最高分自动禁用，回包 `0/100/200/300` |
| 叫分进度 | `BID_STATE` 更新当前最高分与领先者并写入日志浮条；`LANDLORD_CHOSEN` 弹出「你成为地主 / 地主：X」 |
| 选将弹窗适配 5 选 1 | `hero_draw_dialog.dart` 改为 `Wrap` 自动换行，候选多于 3 张时卡片宽度自适应（152） |
| 未知身份 | `TableSeatCard` 新增 `roleMark` / `onRoleTap`：身份场里 `HIDDEN` 显示灰色「？」，点击角标循环标记 未知 → 忠 → 反 → 内（本地猜测，不回传服务器） |
## 本轮：选将卡片「换」按钮 + 斗地主先看将面

| 项目 | 说明 |
| --- | --- |
| 候选卡「换」 | `HeroDrawDialog` 每张候选武将右上角新增「换」按钮（金框胶囊）：点击即回包 `REROLL:武将名`，服务端换掉该名候选后重新下发列表；点过后本地锁为「已换」防止连点 |
| 房间级抽将不变 | 未传 `onRerollHero` 时（房间内「抽取武将」）不显示逐将按钮，仍用底部「重新抽取」整体重抽 |
| 先看将面 | 斗地主先收 `HERO_CANDIDATES` 的 `PREVIEW|` 消息，在顶部阶段条下方渲染非模态「候选将框」预览条（武将名 / 势力·体力 / 技能），看完再叫分 |
| 预览让位 | 进入 `ALL_PICK` 同步选将阶段时自动清掉预览条，交给选将弹窗 |
| 阶段条 | 新增 `PREVIEW` 阶段文案「先看将面」 |
## 本轮：独立选将大厅 + 中央结算统一牌面

| 项目 | 说明 |
| --- | --- |
| 独立选将页 | 新增 lib/views/hero_select_screen.dart，房间开局后先进全屏「选将 / 抢地主」页，全员确认（DRAFT_DONE）后才进入牌桌并发牌 |
| 候选武将卡 | 完整武将卡（立绘 / 势力 / 体力上限 / 技能预览），卡下独立【换将】按钮，按 slotIndex 请求，换过即置灰「已换」（每格一次） |
| 斗地主三阶段 | 先看 3 张完整将面 → 底部叫分按钮 + 对手叫分气泡 → 地主扩至 5 张 → 点选一张 + 【确认出战】 |
| 身份/阵营徽章 | 顶部显示模式·阶段、我的身份（主公/忠臣/反贼/内奸、暖方/冷方、地主/农民）与倒计时红条 |
| 中央结算 | 废除缩微叠压的响应牌：主动牌与响应牌（【闪】/【无懈】/决斗续【杀】）统一 128×180，按顺序从左到右平铺，底部标「响应 · 出处」，最多 5 张，最早的向左淡出 |
| 清理 | 移除牌桌内的选将条与预览条、landlord_bid_dialog.dart（叫分改在选将页内） || 就绪握手 | 牌桌 initState 上报 DRAFT_READY；服务端确认全部真人都已进入牌桌后才开始发牌与开局询问 |
## 本轮：响应牌生命周期 + 无懈底部交互

| 项目 | 说明 |
| --- | --- |
| 3 秒自动淡出 | PlayedCard 新增 createdAt；主视图新增 _cardSweepTimer（400ms 扫描），中央结算区任何牌（主动牌 / 响应牌 / 判定牌）超过 3000ms 自动从列表移除，由 CenterStageView 做向左淡出 |
| 阶段清场 | SYNC_STATE 的 PHASE 进入"出牌阶段"（且上一相位不是出牌阶段）时清空 _shownCards，上一轮的【闪】不再卡在牌桌正中央 |
| 无懈底部化 | 删除屏幕中上方的独立无懈浮条与 _buildWuxieAskBar；WUXIE_ASK 改为写入底部 _askPrompt + 红色倒计时，手牌区只有【无懈可击】亮起（其余压暗禁点） |
| 无懈操作 | 点手牌【无懈可击】→ 底部【确定】= 打出（RESPOND_WUXIE:askId:cardUid），【放弃】= PASS；保留服务端 askId 并发槽位防抢锁 |
| 转化牌展示 | 服务端下发的 sourceLabel/cardLabel 直接渲染在中央：牌下方标注"丈八蛇矛 · 谋黄忠"，牌名显示"虚拟【杀】（红杀）" |
| 测试 | 新增 test/center_stage_lifetime_test.dart（createdAt 记录、被移除的响应牌淡出后彻底消失）；全套 105 passed |

## 阶段 C：自动更新与 v1.0.0 安装包

| 项目 | 说明 |
| --- | --- |
| 版本常量 | `lib/config/app_config.dart`：`version='1.0.0'`、`buildNumber=1`、`githubOwner`/`githubRepo`（改成你自己的仓库即启用自动更新）、`latestReleaseApi`、`displayVersion` |
| 更新服务 | `lib/services/update_service.dart`：`HttpClient.findProxyFromEnvironment` 自动走系统代理；解析 `releases/latest` 的第一个 `.exe` 附件；`VersionUtils` 三段式比较；`downloadInstaller` 实时进度回调；`installAndExit` 用 `/VERYSILENT /SUPPRESSMSGBOXES /NOCANCEL` 静默安装后退出进程 |
| 兼容策略 | 主/次版本变化或 Release 说明含 `[FORCE]` → **强制更新**（弹窗不可关闭、无「稍后再说」）；仅修订号升级 → **推荐更新**（可稍后再说，向下兼容联机） |
| 更新弹窗 | `lib/views/dialogs/update_dialog.dart`：新版本号、更新日志、下载进度条与已下载体积、失败提示与「重新下载」 |
| 入口接入 | 大厅 AppBar 显示 `v1.0.0` +【检查更新】按钮；进入大厅静默检查一次（只有发现新版本才弹窗，网络失败不打扰玩家） |
| 作弊按钮清理 | 删除 TEST 模式的「摸一张」「附身」按钮与 `_showPossessDialog`（正式版不暴露调试入口） |
| 安装包 | `installer/setup.iss`：AppId 固定便于同目录覆盖升级，默认装到 `{localappdata}\ThreeKingdom`，桌面快捷方式，安装完自动启动游戏；`game\` 为客户端、`server\` 为 JAR + `start_server.bat` |
| 一键打包 | 根目录 `build_release.bat`：服务端 `mvn clean package` → `dist\server\three-kingdom-server.jar` → `flutter analyze/test/build windows --release` → Inno Setup（自动探测 `Inno Setup 7/6` 与环境变量 `iscc`）→ `dist\ThreeKingdom_Setup_v<版本>.exe` |
| 发布流程 | 把 `dist\ThreeKingdom_Setup_vX.Y.Z.exe` 作为 GitHub Release 附件上传，`tag_name` 写成 `vX.Y.Z`；客户端据此自动提示更新 |
## 谋关羽武将插件 + 通用技能转化浮层

| 项目 | 说明 |
| --- | --- |
| 武将插件目录 | `lib/heroes/mouguanyu/mouguanyu_plugin.dart`：立绘 `assets/heroes/mou_guanyu.jpg`、武圣/义绝技能文案、标记「武圣目标」「义绝」、按钮 `wusheng`；在 `HeroPlugins` 注册表登记 |
| 通用转化浮层 | `lib/views/components/skill_conversion_overlay.dart` 的 `SkillConversionOverlay`：半透明黑金遮罩，中央技能大字标题 + 纵向虚拟牌名横幅（水墨底纹 + 艺术字），底部提示条与【取消】；不遮挡底部手牌、顶部角色卡与右侧面板，后续所有转化系武将可直接复用 |
| 武圣交互 | 点技能按钮进入武圣转化模式（再点或点【取消】退出），手牌**全部亮起**可选（不再限制红牌）；选牌 → 合法目标浮现跳动宝剑（锁定目标无视距离且未满 3 张）→ 点目标发出 `USE_SKILL_CONVERT: WUSHENG\|手牌UID\|SHA\|目标ID`；响应阶段则回 `CONVERT:WUSHENG:UID:SHA:` |
| 中央结算 | 服务端下发虚拟【杀】（继承原手牌花色点数），底部标注「武圣 · 谋关羽」，与其它转化牌统一走中央结算台 |
| 测试 | 新增 `test/skill_conversion_overlay_test.dart`（标题/横幅/提示/取消回调、多选项切换） |
## 本轮：武圣三杀转化浮层 / 通用状态标记徽章

| 项 | 说明 |
| --- | --- |
| 两阶段转化浮层 | `SkillConversionOverlay` 去掉实心黑框，改无边框悬浮（仅 `ConversionVignette` 极淡上下暗角）：阶段一显示金色标题「武圣 ▾」+ 纵向 殺/雷殺/火殺；阶段二（已选牌）`collapsed` 自动收起。 |
| 手牌内嵌铭牌 | `HandCardArea.conversionLabel` 把当前声明的牌名贴在选中手牌中央（横向古风铭牌）。 |
| 底部统一提示 | 转化引导文案与【取消转化】移入 `ActionPromptBar`（`isSkillConvert` / `onCancelSkill`），不再与中央浮层重复。 |
| 通用标记徽章 | 新增 `models/player_mark.dart` 与 `components/player_mark_badge.dart`：武将卡中下部横排暗褐金边长条，只显示「名 + 数量」（如 `义绝 1`、`武圣 2/3`），点击弹出详情卡（效果说明 + 已记录角色）。 |
| 协议 | `command.dart` 新增 `USE_SKILL_CONVERT`；旧 `marks` 字符串保留为兜底渲染。 |
## 本轮：谋关羽精修（浮层边框上移 / 标记详情 / 五谷与濒死）

| 项 | 说明 |
| --- | --- |
| 武圣浮层 | 标题与三个横幅加黑色描边框，整体上移到屏幕中线以上；发出转化后立即退出转化模式，结算后不再弹出 |
| 转化铭牌 | 选中手牌后中央选项收起，牌面中央贴「殺 / 雷殺 / 火殺」横向铭牌，底部提示切为「选择 1 名角色，作为【X】的目标」 |
| 标记徽章 | 武将卡立绘中下部渲染暗褐金边长条，只显示「名称 + 数量」（义绝 1、武圣 2/3），点击弹详情卡（效果说明 + 已记录角色） |
| 标记协议 | MARKS 段改为 名^数量^说明^名单，与 SYNC_STATE 的 | 分隔符解耦 |
| 五谷丰登 | 展台上移到牌桌中上部，底部 330px 让给手牌与操作栏；无懈询问期间点【无懈可击】直接应答 |
| 濒死 | 武将卡在求桃阶段写「濒死」，只有真正阵亡才显示「阵亡」遮罩 |
## 本轮：谋曹仁界面 + 通用护甲/翻面展示

| 项 | 说明 |
| --- | --- |
| 护甲徽章 | 武将卡血量旁金色 🛡 数字（护甲 0 时不显示），服务端 ARMOR/SHIELD 段驱动 |
| 翻面印章 | 背面朝上时立绘叠加半透明遮罩 + 「已翻面」印章 |
| 据守 | 技能按钮进入选择模式：手牌点选 + 装备栏可点击选中（红框），最多 2 张，确定后发 JUSHOU:h0,eWEAPON |
| 解围 | 技能按钮选择目标 → 服务端下发 SHOW_HAND（仅自己可见）→ 客户端弹出手牌检视浮窗，点一张即获得 |
| 义绝免疫 | 触发时目标席位套一圈蓝色光效并飘「已免疫」，谋关羽的义绝记录随同步刷新 |
## 本轮：武将卡标记 / 音效全量 / 据守多选 / 转化特效

| 项 | 说明 |
| --- | --- |
| 内部标记过滤后的展示 | 武将卡只画公开标记（义绝 1、武圣 2/3 等），长条徽章贴立绘中下部左侧，点击弹详情（名称、说明、已记录角色）|
| 已翻面印记 | 改为斜向半透明暗金/紫黑印章，压在立绘中段不挡脸 |
| 护甲徽章 | 金色盾牌 `🛡N` 横排，与体力勾玉居中对齐 |
| 音效全量接入 | 新增 MCI（`winmm!mciSendStringW`）播放 `assets/audio/handle` 的 153 个 mp3；卡牌语音/卡牌音效/文字播报/背景音乐全部接线，映射见 `docs/audio-handle-report.md`；设置新增「背景音乐」开关与音量 |
| 【据守】多选 | 0~2 张手牌/装备混合勾选，选满 2 张提示上限，底部显示「已选 X / 2 张」 |
| 武圣转化攻击线 | 转化出【杀/雷杀/火杀】时与普通【杀】共用光束管线（红/紫/橙），不再缺指示线 |
| 铁索重铸动画 | 手牌飞向中央（虚拟弃牌堆）→ 430ms 后一张牌背飞回手牌区 |
| 虚拟牌堆锚点 | 新增 `_deckAnchorKey` 居中锚点，摸牌/弃牌/判定/重铸的起终点全部改用屏幕正中 |
| 音效素材自检 | 新增 `test/audio_assets_test.dart`：四类目录抽样都能从 bundle 读到字节 |
## 本轮：语音触发修正 / 攻击线仅限杀 / 右下布局 / 技能品阶

| 项 | 说明 | 位置 |
| --- | --- | --- |
| 语音只在真正打出时播 | CARD_REVEALED（火攻展示、五谷亮牌与选牌、被拆牌、判定牌）改为只播翻牌轻音 playSfx('draw')，不再播卡牌语音 | iews/game/game_room_actions.dart |
| 普杀-1 / 普杀-2 拆分 | 出【杀】固定播  1 普杀-1； 2 普杀-2 改为「单次掉 2 点血」专用 | services/audio_service.dart、iews/game/game_room_state.dart |
| 攻击指示线仅限【杀】 | 只有普通/火/雷杀、【武圣】转化、【丈八蛇矛】合成且已选有效目标时才画线；锦囊、装备、据守弃牌一律不画 | iews/game/game_room_view.dart |
| 右下区域布局 | 技能按钮改为武将卡**左侧竖排**（96 宽可滚动），主视角武将卡 illHeight: 300 占满右下、与手牌区齐高 | iews/game/game_room_panels.dart、iews/components/table_seat_card.dart |
| 技能品阶 UI | 新增 SkillRarity（7 阶，含七彩流光边框与微光）与 SkillRarityTable（图鉴静态品阶表）；技能按钮按品阶描边/发光/右上角角标，技能总览弹窗与武将图鉴在技能名旁显示 [传说] 等标签 | models/skill_rarity.dart、heroes/skill_rarity_table.dart、iews/game/game_room_panels.dart、iews/hero_book_screen.dart |

## 本轮：技能锁标 / 古风选项面板 / 真实掉血音效 / 谋曹丕界面

| 项目 | 说明 |
| --- | --- |
| 技能「禁用锁」 | 主动技不可发动时按钮压暗并在右下角挂金色小锁（`Icons.lock`），点击只提示原因：次数用完、背面朝上（据守）、护甲不足（解围）、「颂」不足（行殇/放逐）、已失去【行殇】 |
| 古风选项面板 | 新增 `components/ancient_choice_overlay.dart`（暗角 + 金色技能艺术字「技能名 ▾」 + 宣纸横幅选项，不足项加锁），`ChoicePromptDialog` 改为委托它，覆盖据守②、农民阵亡二选一、谋弈等所有 `0 = / 1 =` 提示 |
| 普杀音效 | 只有在「真实扣血」时才播：掉 1 血→`01 普杀-1`，掉 2 血→`02 普杀-2`；被【闪】躲避/免疫/【义绝】/护甲吸满一律不播 |
| 背景音乐 | 进入选将/牌桌立即停大厅音乐并切 `01 经典`（`HeroSelectScreen` 与 `GameRoomScreen`），离开牌桌回大厅切回 `02 大厅` |
| 谋曹丕界面 | `lib/heroes/moucaopi/` 档案（行殇/放逐/颂威）+ 行殇消耗面板（2/3/4 颂，不足加锁）+ 放逐双列竹简面板（2/4/6/8 颂，6/8 再选子效果）+ 追思面板（`XINGSHANG_POOL`） |
| 废除装备栏 | 解析 `|ABOLISHED:` 段，被废除的格子显示红色斜向「已废除」印章并跳过可装备状态 |
| 品阶 | 谋曹丕：行殇/放逐 稀有、颂威 普通 |
### 本轮：谋张飞 / 谋赵云 与通用协力、蓄力点

| 模块 | 实现 |
| --- | --- |
| 技能转化浮层 | `SkillConversionOverlay` 支持两套选项：武圣（殺/雷殺/火殺）与龙胆（常规 殺/閃，积著强化后 殺/雷殺/火殺/閃/桃/酒） |
| 龙胆 | 选中手牌后按声明类型发 `LONGDAN:cardId:TYPE:target`（响应期用 `CONVERT:LONGDAN:cardId:SHAN:`），转化出杀同样画攻击指示线并退出浮层 |
| 技能锁 | `_skillLockReason` 新增：龙胆蓄力 <1 上锁；协击/积著在已有协力状态时上锁 |
| 武将插件 | `lib/heroes/mouzhangfei`、`lib/heroes/mouzhaoyun` 插件档案（技能说明、标记、按钮），并补 `skill_rarity_table`（咆哮/龙胆 稀有，协击/积著 普通） |
| 状态标记 | 通用 `蓄力 1/3`、`协力·任务`、`协力成功`、`非锁定技失效` 均以 `PlayerMarkBadge` 长条展示，可点开详情 |
### 本轮：技能按钮封印语义 / 纯选目标 / 桌面断言修复

| 问题 | 修复 |
| --- | --- |
| `mouse_tracker` 断言崩溃 | 新增 `_deferSkillAction`：所有技能按钮 onTap（含丈八）与判定面板回调统一经 `addPostFrameCallback` 执行，避免鼠标悬停退出与 setState 同帧冲突 |
| 锁 vs 置灰 | 新增 `_skillSealedReason`（只认 `非锁定技失效` / `放逐·封技` 标记）→ 才显示锁；`_skillConditionReason`（次数用完/背面朝上/护甲或颂不足）只压暗，不挂锁 |
| 纯选目标技能 | `pureTargetSkills = {解围, 行殇, 放逐}`：点技能后不进手牌选牌（`_isCardPlayableNow` 直接 false），场上合法目标浮现宝剑，点目标即发 `JIEWEI` / 弹行殇·放逐消耗面板；自己的卡也支持【行殇】选自己 |
| 龙胆/积著 | 技能锁条件改为「蓄力 <1」「已有协力」时只置灰；准备阶段【积著】询问按 `【选择目标】` 前缀进入目标选择态 |
## 本轮：四名谋将界面 + 交互与性能修复

| 项 | 内容 |
| --- | --- |
| 龙胆转化 | 复用 SkillConversionOverlay 两阶段：常规 殺/閃，积著强化 殺/雷殺/火殺/閃/桃/酒；阶段二按已选手牌过滤，手牌区只亮可转化牌 |
| 积著协力 | 选定搭档后弹古风四选一面板（同仇/并进/疏财/戮力），与谋张飞【协击】完全同流程 |
| 义绝视觉 | 目标武将卡金色护体脉冲 + 飘字「义绝·免伤」 |
| 音效 | 属性杀音效只在真实掉血时播（普通 01/02、雷 03/04、火 05/06）；进入牌局预加载常用音效（preloadGameplay），点击零 IO |
| 卡顿与断言 | 0×0 占位改 IgnorePointer + 最小尺寸；攻线 CustomPaint 与中央结算台包 RepaintBoundary；浮层未激活返回裸 SizedBox.shrink |
| 技能按钮 | 仅外部封印（放逐·封技 / 非锁定技失效）显示锁；条件不足只置灰 |
| 报告 | 四名谋将机制详见服务端 docs/four-mou-heroes-report.md |
## 本轮：谋曹丕面板 0×0 命中崩溃修复

| 根因 | 修复 |
| --- | --- |
| 两列面板用 `Row(crossAxisAlignment: stretch)` 放在纵向 `SingleChildScrollView` 里，高度无界 → 子项被撑成无限高，桌面端 hitTest 报 `Cannot hit test a render box with no size` | 两列 `Row` 外包 `IntrinsicHeight`，让每行先量出真实高度再 stretch |
| 选项外框只有 `minHeight`，缺横向下限；取消按钮是 `TextButton`（内含 InkWell/MouseRegion），悬停中被销毁会触发 `mouse_tracker.dart: '!_debugDuringDeviceUpdate'` | 选项改 `GestureDetector(behavior: opaque) → ConstrainedBox(minWidth: 160, minHeight: 48)`；取消按钮改纯 `GestureDetector` + `Container(key: ancient-choice-cancel, minWidth 96, minHeight 36)` |
| `show()` 在指针事件回调里同步 `Navigator.pop()` 再回调业务逻辑 | `onPick`/`onCancel` 统一包进 `WidgetsBinding.instance.addPostFrameCallback`，本帧结束（设备更新完成）后才 pop |
| 点空白关闭依赖透明 `ModalBarrier`，没有显式全屏层 | 顶层加 `Positioned.fill(GestureDetector(behavior: opaque, child: SizedBox.expand(child: _ChoiceVignette())))` 作为全屏关闭层 |
| 左侧工具栏仍是 `InkWell`（52 宽无下限） | 改 `GestureDetector(behavior: opaque) → ConstrainedBox(minWidth: 52, minHeight: 44)` |

- 新增 `test/ancient_choice_overlay_test.dart`（3 条）：两列奇数选项无 0 尺寸且不抛异常、锁住项不可点而可用项回传 key、取消按钮可命中并有非零尺寸。
- 验证：`flutter analyze` No issues、`flutter test` **124 passed**、`flutter build windows --release` **22.3s**。
## 本轮：八项实机问题修复（面板布局 / 取消闪退 / 龙胆 / 音效 / 播报）

| 问题 | 修复 |
| --- | --- |
| 【行殇】/【放逐】面板按钮叠压、遮挡底部操作栏 | `AncientChoiceOverlay` 的 `maxWidth` 默认 720 → **520**（选项横幅不再超宽）；面板 `Center` → `Align(0, -0.10)` 上移给【确定】/【结束出牌】让位；**面板内的大红【取消】框已删除**（取消统一走点空白 / 底部操作栏） |
| 点【取消】闪退 | `onPick`/`onCancel` 在 `addPostFrameCallback` 里先判 `ModalRoute.of(ctx)?.isCurrent`，只关闭当前这一层浮层，绝不再 pop 掉游戏房间页 |
| 点【行殇】卡顿 | 面板完全本地生成：`onPureSkillTargetTap` 里 `_showXingShangCost` 直接按本地「颂」标记弹 2/3/4 颂（不足项本地置灰加锁），只有点选后才发 `XINGSHANG:` 指令；仅 4 颂（追思）才等待服务端 `XINGSHANG_POOL` |
| 【龙胆】转化失败 | `case '龙胆'` 不再用 `['SHA','SHAN']` 下标（会与过滤后的面板选项错位），改为按源牌类型推导声明：点【杀】→ SHAN、点【闪】→ SHA，强化期按 `['SHA','THUNDER_SHA','FIRE_SHA','SHAN','TAO','JIU']` 取 |
| 【雷杀】/【火杀】出牌瞬间误响 | `AudioService._typeSfx` 删除 `THUNDER_SHA`/`FIRE_SHA` 条目（只保留 桃/酒 加血、闪电），03/04/05/06 只在 `game_room_state.dart` 判定真实掉血且属性为雷/火时播放 |
| 无双·万军取首 / 癫狂屠戮 播报错位 | `AudioService.playBroadcast` 规则修正：`damage >= 4` → **08 无双 万军取首**、`damage >= 3` → **09 癫狂屠戮**（原先两者写反）；新增 `_trackTurnDamage`：按「当前回合行动者」累计本回合伤害（行动者取自最近一次 `CARD_PLAYED`），累计 ≥4 播 08、≥3 播 09，同回合同一行动者只播最高档一次，回合切换自动清零 |

- 回归：`test/ancient_choice_overlay_test.dart` 第 3 条改为「面板内不再出现【取消】大按钮，点空白回传取消」。
- 验证：`flutter analyze --no-pub` No issues、`flutter test --no-pub` **124 passed**、`flutter build windows --release --no-pub` **22.1s**。
## 本轮：播报阈值改单次 / 龙胆手牌过滤收紧

| 项 | 修复 |
| --- | --- |
| 播报改为单次判定 | 撤销 `_trackTurnDamage`（按回合累计、字段 `_damageTurnId/_lastActorName/_turnDamageByActor/_broadcastDone08/09` 全部删除）；`game_room_state.dart` 改回 `if (amount >= 3) AudioService.instance.playBroadcast(damage: amount);`，配合 `playBroadcast` 既有映射：`== 3` → **09 癫狂屠戮**、`>= 4` → **08 无双 万军取首** |
| 【龙胆】响应期点亮了不可转化的牌 | `_isCardPlayableNow` 的 `_isResponding` 分支拆细：求【闪】时 无蓄力只亮真【闪】、有蓄力亮 闪+杀类、【积著】强化期亮全部基本牌；求【杀】时 无蓄力只亮真杀、有蓄力亮【闪】、强化期全部基本牌 |
- 验证：`flutter analyze --no-pub` No issues、`flutter test --no-pub` **124 passed**。

## 本轮：伤害免疫特效 + 手牌区瘦身 + 主视角卡黄金比例 + 弹窗安全区

| 项 | 实现 |
| --- | --- |
| 伤害免疫特效 | 新增 `lib/views/components/damage_immune_overlay.dart`（金色六边形护盾 `_HexShieldPainter` + 两层涟漪 `_Ripple` + 飘字「义绝 · 伤害免疫」，1.2s 渐隐、`IgnorePointer`）；`SHOW_EFFECT` 包解析后 `_spawnImmune` 定位到目标席位中心并播 `卡牌音效/其他/11【音效】盾破-1.mp3` |
| 底部手牌区瘦身 | `game_room_screen.dart` 的 `Column` 外包 `LayoutBuilder`，底部总高改为 `(maxHeight * 0.27).clamp(206, 300)`（原固定 330），`_buildBottomBar(height:)` 内用 `Expanded` 吃掉剩余高度 |
| 主视角卡黄金比例 | 右下主视角 `TableSeatCard` 不再 `fillHeight: 300` 拉伸，改由 `LayoutBuilder` 取可用高 `h` 并 `SizedBox(width: h * 0.75, height: h)`；`table_seat_card.dart` 的 `cardHeight = fillHeight - bubbleH`（22px 状态气泡）避免纵向溢出 |
| 古风弹窗黑底与安全区 | `AncientChoiceOverlay` 外层加半透明黑底容器（`0xB80D0F14` + 1px `0x55D4AF37` 描边 + `padding: 24/16`）；整块用 `Padding(top: 56, bottom: 屏高*0.30+12)` + `ConstrainedBox(maxHeight: 可用高 - 32)` + `SingleChildScrollView`，绝不压住底部操作栏与手牌区；手牌检视、五谷展台按同一安全区口径调整 |
| 转化提示栏 | `ActionPromptBar` 的显示条件由 `_activeSkill == '武圣'` 改为 `_isConverting`（含【龙胆】），底部提示与倒计时对两个转化技都生效 |

- 验证：`flutter analyze --no-pub` No issues、`flutter test --no-pub` **124 passed**、`flutter build windows --release --no-pub` 20.7s。
## 本轮：底部比例复原 + 转化技双模式分流 + 龙胆链路

| 项 | 实现 |
| --- | --- |
| 底部手牌区复原 | 底部（提示栏 + 手牌/武将区）总高由 27% 调回 **31%**（`(maxHeight * 0.31).clamp(240, 360)`），手牌回到标准卡牌尺寸不再挤压；`test/game_room_layout_test.dart` 四尺寸（1500×940 / 1920×1080 / 1000×627 / 2560×1417）无 RenderFlex 溢出 |
| 主视角武将卡 | 仍是 `LayoutBuilder` 取可用高 `h`、`SizedBox(width: h * 0.75, height: h)`，随底部复原一起变高，宽高比保持不变；装备栏与技能列 `crossAxisAlignment: end` 与其底边对齐 |
| 转化双模式分流 | `_conversionNeedsPanel = _conversionOptions.length > 1`：≥2 项（武圣 3 项 / 强化龙胆 6 项）走中央 `SkillConversionOverlay` 面板；唯一项（常规龙胆 殺/閃、响应求牌）**不弹面板**，底部提示改「请选择一张基本牌转化为【X】」，并在每张可转化手牌下半部分贴红底横向铭牌（`HandCardArea.conversionBadge`） |
| 龙胆可点与可用 | 技能按钮：出牌阶段需有蓄力 + 对应可转化手牌（常规只要【闪】、强化任意基本牌），响应期只要有可转化基本牌即保持可点；`_isCardPlayableNow` 常规态只亮【闪】 |
| 强化期判断 | 改读 `SYNC_STATE` 的 `LONGDANUP:1`（不再解标记名，避免「协力成功」统一文案后失效） |

- 验证：`flutter analyze --no-pub` No issues、`flutter test --no-pub` **127 passed**（新增 `test/hand_card_conversion_badge_test.dart` 3 条）、`flutter build windows --release --no-pub` 21.7s。
## 本轮：底部比例还原 + 转化牌次数限制与中央铭牌

| 项 | 实现 |
| --- | --- |
| 底部比例 | 底部总高由 31% 提到 **34%**（`(maxHeight * 0.34).clamp(262, 392)`，非有限时 320），手牌与操作栏恢复舒展高度；左下工具栏压缩内边距（`minHeight 42 / margin 1 / padding 4`，4 个按钮约 186px）、右下武将卡 `cardH = maxHeight - 2`，两处 RenderFlex 溢出（18px / 1.5px）彻底消除 |
| 转化次数限制 | 新增解析 `SYNC_STATE` 的 `SHAOK:` / `WINEUSED:`，行内 `_conversionOptionLocked(label)`：本回合【杀】次数用尽 → 殺/雷殺/火殺 置灰；【酒】已用 → 酒置灰；`SkillConversionOverlay` 新增 `lockedOptions`（灰化 + 中央小锁 + 不可点），全部锁定后底部提示「本回合的【杀】次数已用尽…（可点【取消转化】）」 |
| 转化牌结算 | `CenterStageView` 的 `PlayedCard` 新增 `convertedName`，在原牌牌面正中叠加红底金边横向铭牌（殺/雷殺/火殺/閃/桃/酒，34 号粗体），底部仍保留「武圣 · 谋关羽」等出处小字；服务端转化时不再广播 `CARD_REVEALED(DISCARD)`，中央不再出现「已弃置」 |
| 铭牌数据链路 | 服务端 `CARD_PLAYED` 第 9 段新增转换牌名（`GameContext.convertedLabel`），武圣/龙胆/丈八蛇矛等全部转化路径都已携带 |

- 验证：`flutter analyze --no-pub` No issues、`flutter test --no-pub` **127 passed**、`flutter build windows --release --no-pub` 18.8s。

## 本轮：积著强化态解锁 + 弹窗性能 + 铭牌材质 + 品阶复原 + 背景音乐开关

| 项 | 实现 |
| --- | --- |
| 【龙胆】强化解锁 | `_longDanUpgraded` 改为 `LONGDANUP` 标志 **或** 武将卡上带「协力成功」徽章即视为强化（兜底旧标记名失效）；按钮可用性、手牌高亮、转化面板选项全部随之切换为「杀/雷杀/火杀/闪/桃/酒」互转 |
| 弹窗不再卡顿 | 牌桌层（背景 + 座位 + 中央结算 + 底部手牌）整体包进 `RepaintBoundary`，弹窗/特效出现时不再触发整张牌桌重绘；`AncientChoiceOverlay` 阴影半径 24→10、标题光晕 18→8，全仓无 `BackdropFilter`；行殇/放逐/据守/武圣/龙胆面板均为纯本地 state 弹出（零网络等待），提示音走预加载缓存通道 |
| 转化铭牌材质统一 | 手牌上的转化条（`HandCardArea.conversionBadge`）与中央结算台铭牌（`CenterStageView.convertedName`）统一改为【武圣】同款：淡黄羊皮纸三色渐变 + 暗金细边（`0xFF8D6E2F`）+ 深棕黑立体字（`0xFF3E2A16`），废除纯红底与黑色投影 |
| 品阶显示复原 | `_skillChipBase` 的 `useRarity` 不再排除置灰态（`rarity != common` 即渲染），技能按钮即使不可发动也保留品阶描边配色与右上角品阶角标 |
| 背景音乐开关 | 设置面板新增「背景音乐」开关与音量滑杆（绑定 `AppSettings.bgmEnabled/bgmVolume`）；关闭或音量 0 时 `AudioService.applyBgmSettings()` 立即 `stop`+`close` 掉 MCI 进程，重新打开时恢复上一个场景曲 |

- 验证：`flutter analyze --no-pub` No issues、`flutter test --no-pub` **127 passed**、`flutter build windows --release --no-pub` 21.9s。