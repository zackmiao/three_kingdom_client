# assets/audio/handle 音效触发时机报告

> 目录：`G:\desk\Three_Kingdom_Client\assets\audio\handle`（共 **153** 个 mp3：卡牌语音 118、卡牌音效 16、文字播报 12、背景音乐 7）
> 播放通道：`AudioService`（`lib/services/audio_service.dart`）
> - wav 提示音：`winmm!PlaySoundW`，素材 `assets/audio/sfx/*.wav`
> - **官方 mp3：`winmm!mciSendStringW`（mpegvideo 设备）**，素材即本目录；首次播放解包到
>   `%TEMP%\tk_audio\` 并改 ASCII 文件名（避免 MCI 在中文路径上打不开），之后复用缓存
>
> 音量开关：设置里的 `音效`（控制 音效 + 卡牌音效 + 文字播报）、`语音`（控制 卡牌语音）、
> `背景音乐`（控制 背景音乐）。三个开关都为 0/关闭时所有调用直接返回，不产生任何 IO。

## 一、卡牌语音（`卡牌语音/`，20 组 × 男女）

| 触发动作 | 音频文件 | 代码位置 |
| --- | --- | --- |
| 任意角色打出/打出响应牌，且牌名命中下表 | `卡牌语音/NN【男】<牌名>.mp3`（默认男声；`female: true` 取女声） | `lib/services/audio_service.dart` → `playCardVoice()`（映射表 `_cardVoiceNum`）；调用点：`lib/views/game/game_room_packets.dart` `_handleCardPlayed()`、`lib/views/game/game_room_actions.dart` `_handleCardRevealed()`（明置牌）与五谷选牌 |

编号映射（`_cardVoiceNum`）：01 杀、02 火杀、03 雷杀、04 闪、05 决斗、06 酒、07 火攻、08 闪电、
09 无懈可击、10 顺手牵羊、11 过河拆桥、12 乐不思蜀、13 兵粮寸断、14 南蛮入侵、15 万箭齐发、
16 桃园结义、17 借刀杀人、18 铁索连环、19 无中生有、20 五谷丰登。

`桃` 没有语音素材，改用 `卡牌音效/07【音效】加血.mp3`（见下一节）。

**扩展素材（已接入 API，当前卡池未使用）**：`卡牌语音/国战/21~29`、`卡牌语音/特殊/52 个（男女各 26）`、
`卡牌语音/其他/card_11215_1~4 / card_11223_3_1~2 / card_20054_1~2` —— 均登记在
`_extraCardVoice`，只要未来出现的牌名与文件同名（如「知己知彼」「水淹七军」）就会自动播报。

## 二、卡牌音效（`卡牌音效/`）

| 触发动作 | 音频文件 | 代码位置 |
| --- | --- | --- |
| 普通【杀】打出 | `01【音效】普杀-1` / `02【音效】普杀-2`（随机） | `audio_service.dart` `_typeSfx['SHA']` → `playTypeSound()`；调用点 `game_room_packets.dart` `_handleCardPlayed()`、`game_room_actions.dart` `_handleCardRevealed()` / 五谷选牌 |
| 【雷杀】打出 | `03【音效】雷杀-1` / `04【音效】雷杀-2` | 同上 `_typeSfx['THUNDER_SHA']` |
| 【火杀】打出 | `05【音效】火杀-1` / `06【音效】火杀-2` | 同上 `_typeSfx['FIRE_SHA']` |
| 【桃】/【酒】使用、任何 `回复 N 点体力` 播报 | `07【音效】加血` | `game_room_state.dart` `_handleLog()` 回复分支（`audio.playHandle('卡牌音效/07【音效】加血.mp3')`）；`playTypeSound()` 的 `TAO`/`JIU` |
| 任何 `受到 N 点伤害` 播报 | `08【音效】自残` | `game_room_state.dart` `_handleLog()` 伤害分支（`audio.playHurt()`） |
| 【闪电】打出 / 判定 | `09【音效】闪电` | `playTypeSound()` 的 `SHAN_DIAN` |
| 装备牌打出与装备（10 种装备 typeKey） | `10【音效】装备` | `playTypeSound()`（`_equipTypes` 命中时） |
| 护甲/防具吸收普通伤害（`抵消了 N 点伤害`） | `其他/11【音效】盾破-1` / `12【音效】盾破-2` | `game_room_state.dart` 护甲抵消分支（`playShieldAbsorb(nature:'NORMAL')`） |
| 吸收雷电伤害 | `其他/13【音效】雷盾-1` / `14【音效】雷盾-2` | 同上，`nature:'THUNDER'`（日志含「雷」） |
| 吸收火焰伤害 | `其他/15【音效】火盾-1` / `16【音效】火盾-2` | 同上，`nature:'FIRE'`（日志含「火焰/火攻」） |
| 护甲吸满全部伤害（掉 0 血） | `其他/11~16` 随机（`broken: true` 音量大档） | `game_room_state.dart` 「护甲吸收了全部伤害」分支 |

## 三、文字播报（`文字播报/`）

| 触发动作 | 音频文件 | 代码位置 |
| --- | --- | --- |
| 本局第 1 名角色阵亡 | `01【播报】一破 卧龙出山` | `game_room_state.dart` `_handleLog()` 的 `【角色阵亡】` 分支 → `audio.playBroadcast(kills: _deathBroadcastCount)`；计数 `_deathBroadcastCount` 定义在 `game_room_screen.dart` |
| 第 2 / 3 / 4 / 5 / 6 / 7 名阵亡 | `02 双连` / `03 三连` / `04 四连` / `05 五连` / `06 六连` / `07 七连` | 同上（≥7 固定用 `07`） |
| 单次造成 ≥3 点伤害 | `08【播报】无双 万军取首` | 同上，伤害分支 `playBroadcast(damage: n)` |
| 单次造成 ≥4 点伤害 | `09【播报】癫狂屠戮` | 同上（优先于 08） |
| 连续击杀（预留：`kills < 0` 语义） | `10【播报】疯狂杀戮` | `playBroadcast()` 内部分支，当前由阵亡连报覆盖，保留接口 |
| 单次回复 ≥2 点体力 | `11【播报】妙手回春` | 回复分支 `playBroadcast(heal: n)` |
| 单次回复 ≥3 点体力 | `12【播报】医术高超` | 同上（优先于 11） |

## 四、背景音乐（`背景音乐/`，MCI 循环播放）

| 场景 | 音频文件 | 代码位置 |
| --- | --- | --- |
| 大厅 | `02【背景】大厅` | `lobby_screen.dart` `initState()` → `AudioService.instance.playBgm('lobby')` |
| 对局（默认） | `01【背景】经典` | `game_room_screen.dart` `initState()` → `playBgm('classic')`；`game_room_state.dart` `_syncBgm()` |
| 自己 1 血（濒死） | `03【背景】鏖战` | `game_room_state.dart` `_syncBgm()`：`_hp <= 1` 时切 `fierce`，回血后自动切回经典 |
| 离开牌桌 | ——（回大厅曲） | `game_room_screen.dart` `dispose()` → `playBgm('lobby')` |
| 备用曲目 | `04【背景】七夕` / `05【背景】游卡桌游` / `06【Unknow01】` / `07【Unknow02】` | 已在 `AudioService.bgmTracks` 注册（key `qixi`/`yoka`/`unknown1`/`unknown2`），可按节日或活动由设置/活动逻辑切换 |

## 五、wav 提示音（`assets/audio/sfx/`，非本目录但同属音效链路）

| 触发动作 | 音效 | 代码位置 |
| --- | --- | --- |
| 点手牌 / 取消选牌 | `click` | `game_room_panels.dart` `HandCardArea.onCardTap` |
| 点【确定】 | `click` | `game_room_actions.dart` `_onConfirmAction()` |
| 点【放弃】/【取消】 | `click` | `game_room_panels.dart` `ActionPromptBar.onPass` |
| 点技能按钮 | `skill` | `game_room_panels.dart` `_skillChipBase` |
| 判定弹窗 | `judge` | `game_room_packets.dart` `SHOW_JUDGE_RESULT` 分支 |
| 轮到自己 | `turn` | `game_room_state.dart` `_parseState()`（`TURN:` 变化且为自己） |
| 摸牌 / 失去牌（他人） | `draw` / `play` | `game_room_actions.dart` `_handleCardFlow()` |
| 护甲获得 | `shield` | `game_room_state.dart` 「获得 N 点【护甲】」分支 |
| 胜负 | `win` / `lose` | `game_room_packets.dart` `GAME_OVER` 分支 |

## 六、验证方式

1. `flutter analyze --no-pub`（No issues）
2. `test/audio_assets_test.dart`：用 `rootBundle.load` 校验四类目录各抽样文件能被打包并读到字节，
   防止 pubspec 漏声明导致运行期静默无声
3. 手动：大厅听到「大厅」曲 → 进房、进局切「经典」→ 自己 1 血切「鏖战」→ 出【杀】听到男声「杀」+
   普杀音效 → 受伤听到自残音 → 有人阵亡听到递增播报
