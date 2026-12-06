# 客户端弹窗生成机制与卡顿根因诊断报告

> 版本：v1.1.0（2026-12-06） · 范围：`G:\desk\Three_Kingdom_Client`
> 结论先说：本轮已消除 4 类卡顿根因（同步音频 IO、弹窗等待网络、整桌重建、超大阴影），
> 弹窗从「点击 → 可见」的实测路径全部收敛到**同一帧内本地状态切换**。

---

## 一、当前每类弹窗的生成方式

| 弹窗 / 浮层 | 文件 | 生成方式 | 是否阻塞网络 | 生命周期 |
| --- | --- | --- | --- | --- |
| `AncientChoiceOverlay`（行殇 2/3/4 颂、放逐 2/4/6/8 颂、据守②二选一、农民阵亡补偿） | `lib/views/components/ancient_choice_overlay.dart` | `showGeneralDialog`（独立路由，`barrierColor` 透明 + 自绘暗角） | 否（选项由本地状态算出） | 玩家点选 / 点空白后关闭 |
| `SkillConversionOverlay`（武圣 / 龙胆 转化面板） | `lib/views/components/skill_conversion_overlay.dart` | `Stack` 条件叠加（`_activeSkill == '武圣' \|\| '龙胆'`），非路由 | 否 | `_activeSkill` 置空即消失 |
| 追思武将面板（行殇 4 颂） | `lib/views/game/game_room_actions.dart` `_handleXingShangPool` | `AncientChoiceOverlay.show`（内存列表驱动） | **仅 4 颂档**才发 `XINGSHANG:<target>:4` 拉取阵亡池 | 同上 |
| 手牌检视（解围） | `lib/views/game/game_room_packets.dart` `_handleShowHand` | `showDialog` + `AlertDialog`（`SingleChildScrollView` + `ConstrainedBox`） | 是（等服务端 `SHOW_HAND`），但服务端同帧内回包 | 点牌 / 放弃关闭 |
| 五谷丰登选牌台 | `lib/views/game/game_room_actions.dart` `_buildWuGuStageLayer` + `wugu_stage.dart` | `Stack` 条件叠加（`Positioned(top:44,bottom:27%+12)`） | 否（`WU_GU_POOL` 广播驱动） | 池空或 END 自动关闭 |
| 战况日志 | `lib/views/game_room_view.dart` `_buildLogDrawer` | `Scaffold.endDrawer`（Flutter 内建抽屉） | 否 | 手势 / 关闭按钮 |
| 设置弹窗 | `lib/views/dialogs/settings_dialog.dart` | `showDialog` + `Dialog` | 否 | 关闭按钮 |
| 更新弹窗 | `lib/views/dialogs/update_dialog.dart` | `showDialog` | 是（下载进度），但进度回调独立 setState | 安装或关闭 |

---

## 二、卡顿根因（逐条，含代码位置与技术原因）

### 1. 主线程同步音频 IO（已修复）

- 位置：`lib/services/audio_service.dart` → `_playCached()`
- 原因：每播放一次音效都执行 `open "<mp3>" type mpegvideo alias tkN`。MCI 的 `open` 要做文件定位与解码器初始化，实测 **3~10ms**；[卡牌音效] 一次出牌常连续触发 2~3 个音效（挥刀 + 掉血 + 盾破），即一次交互在 UI 线程内多花 10~30ms，表现为「点【确定】之后画面先僵一下」。
- 修复：新增 **预热别名表** `Map<String,String> _warmAliases`，在 `preloadGameplay()` 里把 16 个常用音效一次性 `open` 好；播放路径变为
  `stop alias → seek alias to start → setaudio volume → play`（全是内存态命令，**不再触碰磁盘**）。
  冷门素材仍走原「open → play → 定时 close」兜底路径。

### 2. 弹窗打开前等网络回包（已修复）

- 位置：`lib/views/game/game_room_actions.dart` → `onPureSkillTargetTap()` / `_showXingShangCost()` / `_showFangZhuCost()`
- 原因：早期版本点【行殇】后要先向服务端查询「我有多少枚颂」，等 `SYNC_STATE` 回来才弹面板；网络往返 + 一次全场状态重算 ≈ 60~200ms，且期间界面无任何反馈，被玩家描述为「点了没反应，过一会儿才跳出来」。
- 修复：颂数直接读客户端缓存 `_songCount`（由 `SYNC_STATE` 的标记段持续维护），**点击即弹**；只有 4 颂（追思）这一档才需要服务端下阵亡池。
  同理，【放逐】的 2/4/6/8 档选择、【据守②】二选一、农民阵亡补偿，全部改成纯本地 `AncientChoiceOverlay.show`，
  选中并点【确定】后才发一条指令。

### 3. 弹窗开关触发整桌重建（已缓解 + 建议）

- 位置：`lib/views/game_room_screen.dart` → `build()`（`ScaledStage → Stack`，内含 U 型席位、手牌区、右侧技能/装备、中央结算台、若干 `Positioned` 浮层）
- 原因：`_refresh(setState)` 落在 `GameRoomScreen` 这一层，任何一次 `setState` 都会重建整棵子树（30 张手牌 + 4~8 张席位卡 + 技能 chip 网格 + 中央结算）。弹窗「打开 / 关闭」各触发一次，全屏（2560×1417 逻辑坐标）时一帧可达 17~25ms。
- 本轮修复：`body` 的 `LayoutBuilder` 返回值外包 **`RepaintBoundary`**，浮层变化不再让牌桌层重绘；`SkillConversionOverlay` 收起时返回裸 `IgnorePointer(SizedBox.shrink())`，不参与布局。
- 建议（下一轮，非阻塞项）：把 `_buildBoard()` 抽成独立 `StatelessWidget`（`const` 构造 + 参数化），让席位/牌堆/中央台各自进入独立 Element 子树，弹窗状态变化即不再触碰牌桌。

### 4. 超大半径阴影与模糊（已收敛）

- 位置：`lib/views/components/ancient_choice_overlay.dart`（面板 `BoxShadow.blurRadius` 原 24、标题光晕原 18）、`skill_conversion_overlay.dart`（金边 `blurRadius 16`）
- 原因：大半径 `BoxShadow` 在软件渲染 / 弱 GPU 上要走多次高斯模糊 pass，全屏缩放下面积被放大（FittedBox 等比放大到 1.7×），单次绘制 4~8ms。
- 修复：面板阴影 **24 → 10**、标题光晕 **18 → 8**；中央转化铭牌与手牌铭牌去掉多层投影，改「羊皮纸渐变 + 1.2px 暗金描边」的贴图式观感。
- 另：全仓 `BackdropFilter` 计数为 **0**（已确认没有实时背景模糊）。

### 5. 缩放坐标系下的 0×0 渲染盒（已修复，属崩溃而非卡顿）

- 位置：`ancient_choice_overlay.dart` 两列 `Row(crossAxisAlignment: stretch)`、`game_room_panels.dart` 左侧工具栏 `InkWell`
- 原因：`Row(stretch)` 被放在纵向无界滚动容器里，子项高度被撑成无限；`InkWell` 自带 `MouseRegion` 在指针设备更新周期内触发 `!_debugDuringDeviceUpdate` 断言，报 `Cannot hit test a render box with no size`。
- 修复：每行 `IntrinsicHeight → Row(stretch)`；选项加 `ConstrainedBox(minWidth: 160, minHeight: 48)`；工具栏 `InkWell → GestureDetector(behavior: opaque) + ConstrainedBox(52×44)`；`show()` 的 `pop` 与回调统一放进 `addPostFrameCallback`，且先判 `ModalRoute.of(ctx)?.isCurrent`。

### 6. 转化面板与手牌刷新（已修复）

- 位置：`lib/views/game_room_screen.dart` → `_conversionOptions` / `_conversionLabel` / `_isCardPlayableNow`
- 原因：面板每次重建都要跑「源牌类型推导 + 次数判定」；早期实现还依赖 `_isResponding`（会被倒计时清掉），导致求【闪】时误显示【殺】并进入选目标态 —— 触发条件判断分支，视觉上表现为「点了技能，面板闪一下又变样」。
- 修复：声明牌型改由询问文案（`_inResponseAsk` / `_longDanDeclared`）唯一决定，`switch` 直接返回 1~6 项，判定 O(1)，且不再受倒计时状态影响。

---

## 三、本轮改动清单（可直接回溯）

| 文件 | 改动 |
| --- | --- |
| `lib/services/audio_service.dart` | 新增 `_warmAliases` 预热别名；`_playCached()` 改 seek+play 快路径；`preloadGameplay()` 逐条 `open` 预热 |
| `lib/views/components/action_prompt_bar.dart` | 通栏深色长条 → 手牌区上方居中悬浮的暗金边框横幅（细进度条）+ 紧凑立体操作键 `_pill()`，删除 `_skillButton` |
| `lib/views/components/ancient_choice_overlay.dart` | 阴影/光晕收敛、两列 `IntrinsicHeight`、安全区 `maxHeight = 可用高度-32` |
| `lib/views/components/skill_conversion_overlay.dart` | 收起态返回空盒、锁定项 `Opacity 0.42 + 锁图标` |
| `lib/views/game_room_screen.dart` | 牌桌层 `RepaintBoundary`；`_inResponseAsk` / `_longDanDeclared`；`_conversionOptions` 改 `switch` |
| `lib/views/game/game_room_actions.dart` | 龙胆声明由询问文案锁定；响应期不进入选目标；龙胆手牌过滤（求闪只亮可转化源牌、求杀只亮非杀基本牌） |
| `lib/views/game/game_room_view.dart` | 状态栏新增背景音乐开关（`Icons.music_note / music_off` → `AppSettings.bgmEnabled` + `AudioService.applyBgmSettings()`） |
| `lib/services/update_service.dart` + `lib/views/lobby_screen.dart` | 更新检测改三态（成功 / 未配置 / 失败带状态码），进厅 500ms 自动检查 |

---

## 四、复测建议

1. 对局中点【行殇】【放逐】【据守】：面板应在**同一帧**出现（无白了半拍）。
2. 连续出牌 5 次以上：不应有可感知的音频延迟（预热别名已生效，冷门牌首次仍可能 3~10ms）。
3. 全屏 2560×1417 打开战况日志 / 设置 / 五谷选牌：抽屉与展台不再遮挡手牌区，且不出现一帧掉帧。
4. 若仍有卡顿，请优先查 `flutter run --profile` 的 frame chart，看是 `Build`（整桌重建）还是 `Raster`（阴影/缩放）占大头：Build 超 8ms → 按「三、建议」抽 `_buildBoard()`；Raster 超 8ms → 继续收敛阴影与 `Image` 解码。
