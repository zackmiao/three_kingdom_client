// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_brace_in_string_interps
part of '../game_room_screen.dart';

/// 转化牌名（服务端下发的是繁体牌名）→ 牌型 key，用于播放正确的牌种音效。
///
/// 与 [AudioService.playCard] 的语音表配套：把红桃【桃】当【杀】打出时，
/// 语音喊「杀」、音效放「普杀」，两者都必须看转化后的牌名。
const Map<String, String> _convertedTypeKeys = <String, String>{
  '殺': 'SHA',
  '杀': 'SHA',
  '雷殺': 'THUNDER_SHA',
  '雷杀': 'THUNDER_SHA',
  '火殺': 'FIRE_SHA',
  '火杀': 'FIRE_SHA',
  '閃': 'SHAN',
  '闪': 'SHAN',
  '桃': 'TAO',
  '酒': 'JIU',
  '無懈可擊': 'WU_XIE_KE_JI',
  '无懈可击': 'WU_XIE_KE_JI',
};

extension _GameRoomPacketsExt on _GameRoomScreenState {
  // ==================== 网络 ====================

  /// 「弹窗白名单」最后一道闸：只看选项文案是否在描述**具体的牌**。
  ///
  /// 通用正则（`0 = xxx，1 = yyy`）原本会无条件弹中央选项框，把「手牌 · ♠5 杀」
  /// 这类选牌交互也变成列表弹窗，与底部提示重叠。现在的规则是：
  /// - 选项里只要出现「手牌 / 装备 / 【」，说明这是**选牌**交互 → 一律不弹中央框，
  ///   交给底部手牌区 + 装备区 + 场上目标点选（原生交互流）；
  /// - 纯文字分支（不发动 / 凿险 / 戎备 …）→ 仍可走中央选项面板。
  static bool _isCardPickPrompt(String data) => isCardPickPromptData(data);

  /// 中央浮层白名单：只有这些**明确需要专用面板**的交互才允许弹中央浮层。
  static const List<String> _centralPanelMarkers = <String>[
    '【清正】', // 谋曹操 · 2×2 四花色网格面板（专属）
    '【破军】', // 界徐盛 · 横排手牌/装备抽牌面板（专属）
    '【鸩咽】', // 赵忠 · 与破军同款盲扣手牌/装备面板（专属，不亮明手牌牌面）
    '【顺手牵羊】', // 指定角色选牌
    '【过河拆桥】', // 指定角色选牌
    '【五谷丰登】', // 牌池选牌
  ];

  static bool _centralPanelAllowed(String data) {
    for (final String m in _centralPanelMarkers) {
      if (data.contains(m)) return true;
    }
    return false;
  }


  ///
  /// 服务端一旦进入新阶段（新的 ASK_ACTION、回合翻篇、有人阵亡），上一阶段弹出的
  /// 交互浮层就已经失效：它的应答早被 `ClientSession.doAsk` 的过期队列清掉了，
  /// 玩家再点它只会得到一个「点了没反应」的假面板，并且挡住新阶段的操作。
  ///
  /// 保留项：
  /// - `judge`：判定结果展示，自带 3.8s 自动关闭，与阶段无关；
  /// - `settings`：玩家主动打开的面板，不该被对局推进打断；
  /// - `game:over`：结算面板。
  void _purgeStaleOverlays() {
    final List<String> keep = <String>[
      'judge',
      'settings',
      'game:over',
      // 正在等待玩家应答的选将 / 座次面板：服务端随后紧跟的 ASK_ACTION 不应把它关掉。
      if (_pinnedOverlay != null) _pinnedOverlay!,
    ];
    final int removed = GlobalOverlays.instance.popAllExcept(keep);
    if (removed > 0) {
      debugPrint('[overlay] 阶段推进，清理过期交互浮层 $removed 层');
    }
  }

  /// 取出结构化浮层标记 `[[TAG:payload]]` 里的 payload；没有该标记时返回 null。
  ///
  /// 服务端在 ASK_RESPONSE 的提示文本尾部追加这类标记，客户端只认标记本身，
  /// 不再靠正则去猜中文描述，避免被通用选项正则误吞。
  String? _overlayMarkerOf(String data, String tag) {
    final String open = '[[$tag:';
    final int start = data.indexOf(open);
    if (start < 0) return null;
    final int end = data.indexOf(']]', start + open.length);
    if (end < 0) return null;
    return data.substring(start + open.length, end).trim();
  }

  void _handlePacket(Packet packet) {
    if (!mounted) return;
    switch (packet.command) {
      case Command.GAME_OVER:
        _stopCountdown();
        _playResultAudio(packet.data);
        _showGameOverDialog(packet.data);
        break;
      case Command.ROOM_SYNC:
        final parts = packet.data.split('|');
        if (parts.length > 4 && parts[4] == "WAITING") {
          _latestRoomRaw = packet.data;
        }
        break;
      case Command.ASK_TARGET_ZONE:
        TargetZoneDialog.show(context, packet.data, _sendResponse);
        break;
      case Command.ASK_WU_GU:
        // 五谷丰登：清掉上一阶段的提示并隐藏操作栏，避免「确定 / 结束出牌」
        // 把上一阶段的响应当成五谷的答案发出去（服务端会静默取第一张牌）
        _stopCountdown();
        _refresh(() {
          _askPrompt = null;
          _isResponding = false;
          _isConfirmAsk = false;
          _isMyTurn = false;
          _selectedIndices.clear();
          _selectedTargetIds.clear();
          _isZhangBaMode = false;
        });
        // 共享选牌台已经在场（WU_GU_POOL 下发过）时直接点牌，不再弹旧对话框
        if (!_wuguVisible) {
          WuGuDialog.show(context, packet.data, _sendResponse);
        }
        break;
      case Command.WU_GU_POOL:
        _handleWuGuPool(packet.data);
        break;
      case Command.ASK_LUCKY:
        _handleLuckyPrompt(packet.data);
        break;
      case Command.SHOW_HAND:
        _handleShowHand(packet.data);
        break;
      case Command.SHOW_EFFECT:
        _handleShowEffect(packet.data);
        break;
      case Command.XINGSHANG_POOL:
        _handleXingShangPool(packet.data);
        break;
      case Command.SHOW_JUDGE_RESULT:
        // 判定牌：直接弹判定结果窗口（不再做「牌飞向武将」的特效）
        AudioService.instance.playSfx('judge');
        JudgeResultDialog.show(context, packet.data);
        _handleJudgeSeatHint(packet.data);
        // 【闪电】只在「黑桃 2~9 判定生效、真的吃到 3 点雷电伤害」时响雷声；
        // 出牌/放置/判定失效（移到下家）都不响，避免雷声滥用。
        final judge = GameLogParser.judgeReport(packet.data);
        if (judge != null &&
            judge.trick.contains('闪电') &&
            judge.effect.contains('判定生效')) {
          AudioService.instance.playLightningStrike();
        }
        break;
      case Command.CARD_PLAYED:
        _handleCardPlayed(packet.data);
        break;
      case Command.WAITING_RESPONSE:
        _handleWaitingResponse(packet.data);
        break;
      case Command.WUXIE_STATUS:
        _handleWuxieStatus(packet.data);
        break;
      case Command.WUXIE_ASK:
        _handleWuxieAsk(packet.data);
        break;
      case Command.WUXIE_ASK_CLOSE:
        _handleWuxieAskClose(packet.data);
        break;
      case Command.SKILL_TARGET_LINE:
        _handleSkillTargetLine(packet.data);
        break;
      case Command.CARD_TRANSFER:
        _handleCardTransfer(packet.data);
        break;
      case Command.CARD_FLOW:
        _handleCardFlow(packet.data);
        break;
      case Command.CARD_REVEALED:
        _handleCardRevealed(packet.data);
        break;
      case Command.BROADCAST_MSG:
        _parseBroadcastLog(packet.data);
        _refresh(() => _logs.add(packet.data));
        _scrollToBottom();
        break;
      case Command.SYNC_STATE:
        // 必须整体包在 _refresh 里：_refresh 通过「变更前 / 变更后」的签名比对
        // 决定是否 bump 手牌层与牌桌层的 ValueNotifier。若像以前那样让 _parseState
        // 先就地改状态、内部再 _refresh(() {})，取快照时改动已经发生，
        // 前后签名相同 → 手牌层不重建（表现为「有摸牌飞入特效但手牌区不刷新」）。
        final int prevRound = _roundNo;
        final int prevAlive = _aliveCount;
        _refresh(() => _parseState(packet.data));
        // 协议状态自动清理：回合翻篇或有人阵亡 → 上一阶段的交互浮层必然过期
        if (_roundNo != prevRound || _aliveCount < prevAlive) {
          _purgeStaleOverlays();
        }
        break;
      case Command.ASK_ACTION:
        _refresh(() {
          _isMyTurn = true;
          _isResponding = false;
          _isConfirmAsk = false;
          _isGuanShiFuDiscard = false;
          _isJueZhiPick = false;
          _isDingZhouPick = false;
          _isXiaoLuGive = false;
          _isCandOwnPick = false;
          _isAskDiscard = false;
          _askDiscardAllowEquip = false;
          _dingZhouNeed = 0;
          _discardEquipKeys.clear();
          _isDiscardPhase = packet.data.contains("弃牌阶段");
          if (_isDiscardPhase) {
            final m = RegExp(r'请弃置\s*(\d+)\s*张').firstMatch(packet.data);
            _discardRequired = m == null ? null : int.tryParse(m.group(1)!);
          } else {
            _discardRequired = null;
          }
          _askPrompt = packet.data;
          _phasePrompt = packet.data;
          _phaseConfirmAsk = false;
          _selectedIndices.clear();
          _selectedTargetIds.clear();
          _isZhangBaMode = false;
          _isRenDeMode = false;
          _isZhiHengMode = false;
          _isChuHaiMode = false;
          _huoGongDiscardSuit = null;
          _huoGongShown = null;
          _huoGongExposeMine = false;
        });
        // 进入新的出牌阶段：上一阶段的交互浮层（旧选项面板 / 旧选牌面板）已过期，
        // 立即退场，避免栈里堆积没人能点掉的旧面板挡住新操作。
        _purgeStaleOverlays();
        _startCountdown();
        break;
      case Command.ASK_RESPONSE:
        _refresh(() {
          _isResponding = true;
          _isDiscardPhase = false;
          _discardRequired = null;
          _isGuanShiFuDiscard = false;
          _isJueZhiPick = false;
          _isDingZhouPick = false;
          _isXiaoLuGive = false;
          _isCandOwnPick = false;
          _isAskDiscard = false;
          _askDiscardAllowEquip = false;
          _dingZhouNeed = 0;
          _discardEquipKeys.clear();
          _askPrompt = packet.data;
          _phasePrompt = packet.data;
          _phaseConfirmAsk = false;
          // 【贯石斧】弃两张牌：完全复用弃牌阶段同一套多选状态机
          // （手牌区点选 + 装备槽点选，凑够 2 张后底部【确定】亮起），
          // 不再有任何独立的询问弹窗或特殊选牌弹窗。
          // 只认提示文本本身以「【贯石斧】」开头/出现的正式询问：
          // 【看破】的 ALLOW 牌名表里也会出现「贯石斧」三个字，此前 contains('贯石斧')
          // 会把看破面板误判成贯石斧弃牌，底部串出「【贯石斧】请点亮两张牌……」。
          if (packet.data.contains('【贯石斧】')) {
            _isDiscardPhase = true;
            _discardRequired = 2;
            _isGuanShiFuDiscard = true;
          }
          // 【爵制】多选弃牌（至少 2 张）：手牌全亮可点，提示栏实时显示已选点数之和 mod 13 的余数
          if (packet.data.contains('【爵制】')) {
            _isJueZhiPick = true;
          }
          // 【神鲁肃·定州】交牌：手牌与装备牌皆可，恰好 X 张；复用同一套多选状态机
          if (packet.data.contains('【定州】') &&
              packet.data.contains('请选择要交给')) {
            _isDingZhouPick = true;
            final m = RegExp(r'的\s*(\d+)\s*张牌').firstMatch(packet.data);
            _dingZhouNeed = m == null ? 0 : (int.tryParse(m.group(1)!) ?? 0);
          }
          // 【韩悝·宵赂】：二选一之后——
          //   弃牌：与弃牌阶段完全一致的原生手牌多选（恰好 2 张）；
          //   给牌：原生「手牌区选 2 张 + 牌桌点击一名其他角色 + 确定」。
          if (packet.data.contains('【宵赂】') &&
              packet.data.contains('请选择 2 张手牌弃置')) {
            _isDiscardPhase = true;
            _discardRequired = 2;
          }
          if (packet.data.contains('【宵赂】') &&
              packet.data.contains('请选择 2 张手牌并点击一名其他角色')) {
            _isXiaoLuGive = true;
          }
          // 通用【多区弃牌协议】ASK_DISCARD：手牌区 + 装备区任意组合弃置 N 张
          final askDiscard =
              RegExp(r'\[\[ASK_DISCARD:(\d+)~(\d+)~(\d+)\]\]').firstMatch(packet.data);
          if (askDiscard != null) {
            _isAskDiscard = true;
            _askDiscardAllowEquip = askDiscard.group(3) != '0';
            _isDiscardPhase = true;
            _discardRequired = int.tryParse(askDiscard.group(2)!) ?? 0;
          }
          // 被动技能的「是否发动」询问：底部直接给【确定】/【取消】两颗按钮，
          // 提示语里统一用「点【确定】…点【取消】…」表述，不再出现 0 = / 1 = 之类的协议编号。
          _isConfirmAsk = !_isDingZhouPick &&
              (packet.data.contains('点【确定】') ||
                  RegExp(r'0\s*=\s*(放弃|停止|只转化)').hasMatch(packet.data));
          // 数量询问（`[[COUNT:min-max]]`）：默认值取上界，例如【奸雄】开局默认选满 2 个【治世】
          final countRange =
              RegExp(r'\[\[COUNT:(\d+)-(\d+)\]\]').firstMatch(packet.data);
          if (countRange != null) {
            _countValue = int.tryParse(countRange.group(2)!) ?? 0;
          }
          _selectedIndices.clear();
          _selectedTargetIds.clear();
          _isZhangBaMode = false;
          _isRenDeMode = false;
          _isZhiHengMode = false;
          _isChuHaiMode = false;
          _huoGongDiscardSuit = null;
          _huoGongShown = null;
          _huoGongExposeMine = false;
        });
        _startCountdown();

        // 神郭嘉【慧识】：判定展台常驻，逐帧追加；进入「交牌选目标」询问时收起展台。
        // 「是否继续判定」的询问由展台自身的【✓ 继续】/【✕ 停止】按钮应答
        // （展台已抬到底部提示条上方，按钮在面板最顶层，绝不被提示条或遮罩拦截）。
        if (packet.data.contains('【慧识') || packet.data.contains('【广材')) {
          if (packet.data.contains('【选择目标】') || packet.data.contains('|CAND|')) {
            JudgeStage.instance.dismiss();
          } else if (packet.data.contains('继续判定')) {
            JudgeStage.instance.markAwaitingContinue();
          }
        }

        // 通用原语①：座次调整 [[SEATSWAP:...]]（【神鲁肃·榻谟】【司马师·败移】等复用）。
        // 结构化标记优先于下方所有通用正则，绝不被 ChoicePromptDialog.matches 吞成文字列表。
        final String? seatSwapRaw = _overlayMarkerOf(packet.data, 'SEATSWAP');
        if (seatSwapRaw != null) {
          _openSeatSwap(seatSwapRaw);
          break;
        }

        // 通用原语②：选武将 / 选技能 [[HEROPICK:...]]（【追思】【司马师·擅立】等复用）。
        final String? heroPickRaw = _overlayMarkerOf(packet.data, 'HEROPICK');
        if (heroPickRaw != null) {
          _openHeroSkillPicker(heroPickRaw);
          break;
        }

        // 通用原语③：移动场上牌 [[MOVEFIELD:...]]（【杨彪·让节】等复用）。
        final String? moveFieldRaw = _overlayMarkerOf(packet.data, 'MOVEFIELD');
        if (moveFieldRaw != null) {
          _openMoveFieldCard(moveFieldRaw);
          break;
        }

        // 通用原语④：双人看手牌 · 选 4 张不同花色弃置 [[FOURSUIT:...]]
        // （【神甘宁·魄袭】【栗嵩·窥机】等复用）。
        final String? fourSuitRaw = _overlayMarkerOf(packet.data, 'FOURSUIT');
        if (fourSuitRaw != null) {
          _openFourSuitDiscard(fourSuitRaw);
          break;
        }

        // 通用原语⑤：拼点三阶段展台（【义争】【谣诼】【除害】【推弑】【筹伐】等复用）。
        // 服务端「请选择一张手牌 / 请选择一张牌（拼点）」询问统一走 PindianOverlay，
        // 既不再落进 |CAND| 文字列表，也不再弹旧的 PinDianDialog。
        // 注意：【筹伐】的「令你展示至少一张手牌…成为你的拼点牌」也是拼点流程，
        // 但它是展示多张（逗号序号）而非选一张拼点牌，不含「请选择一张」，不会误入此处。
        if (packet.data.contains('拼点') &&
            (packet.data.contains('请选择一张手牌') ||
                packet.data.contains('请选择一张牌'))) {
          _handlePindianPrompt(packet.data);
          break;
        }

        // 【奇正相生】：发动者暗选「奇兵 / 正兵」，复用古风二选一面板。
        if (packet.data.contains('【奇正相生】') &&
            packet.data.contains('奇兵') &&
            packet.data.contains('正兵')) {
          _refresh(() => _isConfirmAsk = false);
          _openChoice(
            title: '奇正相生',
            twoColumn: true,
            hint: '暗选本牌效果，对手看不到你的选择',
            options: const [
              AncientChoiceOption(
                  key: '0', label: '奇兵', subtitle: '目标未打出【杀】则受到 1 点伤害'),
              AncientChoiceOption(
                  key: '1', label: '正兵', subtitle: '目标未打出【闪】则你获得其一张牌'),
            ],
            onPick: (k) => _sendResponse(k),
          );
        }

        // 【讨灭】：公孙康对持有「讨灭」标记的角色造成伤害时，三选一（含华丽【背水】选项）。
        if (packet.data.contains('【讨灭】') && packet.data.contains('背水')) {
          _refresh(() => _isConfirmAsk = false);
          _openChoice(
            title: '讨灭',
            hint: '对持有「讨灭」标记的角色造成伤害时发动',
            options: const [
              AncientChoiceOption(
                  key: '0', label: '令此伤害 +1', subtitle: '本次伤害 +1'),
              AncientChoiceOption(
                  key: '1',
                  label: '获得其区域内一张牌',
                  subtitle: '可将此牌交给另一名角色'),
              AncientChoiceOption(
                  key: '2',
                  label: '背水',
                  subtitle: '同时执行【1】与【2】；移去其「讨灭」标记，且本次伤害不再令其获得标记',
                  style: 'BEISHUI'),
            ],
            onPick: (k) => _sendResponse(k),
          );
        }

        // 【却敌】：文鸯使用【杀】或【决斗】指定唯一目标后，三选一（含华丽【背水】选项）。
        if (packet.data.contains('【却敌】') && packet.data.contains('背水')) {
          _refresh(() => _isConfirmAsk = false);
          _openChoice(
            title: '却敌',
            hint: '使用【杀】或【决斗】指定唯一目标后发动',
            options: const [
              AncientChoiceOption(
                  key: '0', label: '获得其一张手牌', subtitle: '随机获得该角色一张手牌'),
              AncientChoiceOption(
                  key: '1',
                  label: '弃置一张基本牌',
                  subtitle: '令此牌造成的伤害 +1'),
              AncientChoiceOption(
                  key: '2',
                  label: '背水',
                  subtitle: '同时执行【1】【2】，然后减 1 点体力上限',
                  style: 'BEISHUI'),
            ],
            onPick: (k) => _sendResponse(k),
          );
        }

        if (packet.data.contains('【谋弈】')) {
          // 铁骑·谋弈：古风二选一面板（直取敌营=红 / 扰阵疲敌=蓝），双方同时选择、互不可见
          _refresh(() => _isConfirmAsk = false);
          _openChoice(
            title: '谋弈',
            twoColumn: true,
            hint: '双方同时选择，选项不同即谋弈成功',
            options: const [
              AncientChoiceOption(key: '0', label: '直取敌营', cost: '红 · 成功获得对方一张牌'),
              AncientChoiceOption(key: '1', label: '扰阵疲敌', cost: '蓝 · 成功摸两张牌'),
            ],
            onPick: (k) => _sendResponse(k),
          );
        } else if (packet.data.contains('分配|') &&
            (packet.data.contains('【遗计】') ||
                packet.data.contains('【遗计·濒死】'))) {
          // 【遗计】分牌：服务端把「可分配的牌 + 其他存活角色」编码进提示，
          // 客户端用古风选项面板依次完成「选牌 → 选接收者」，回包 YIJI:i:t:...
          _refresh(() => _isConfirmAsk = false);
          _startYiJiDistribute(packet.data);
        } else if (packet.data.contains('【破降】') && packet.data.contains('|')) {
          // 【破降】选牌：手牌与装备区的牌都由服务端列成候选（"手牌 · ♠5 杀" / "装备 · 青釭剑"），
          // 回包是下标；走古风选项面板，不另写弹窗。
          _refresh(() => _isConfirmAsk = false);
          final rawCards =
              packet.data.substring(packet.data.indexOf('|') + 1);
          final cards = rawCards
              .split('~')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toList();
          if (cards.isNotEmpty) {
            _openChoice(
              title: '破降 · 选择要交出的牌',
              hint: '交给其他角色后你摸 3 张牌（本回合不计上限），再移去所有【绝】并失去 1 点体力',
              twoColumn: true,
              options: [
                for (var i = 0; i < cards.length; i++)
                  AncientChoiceOption(key: '$i', label: cards[i]),
              ],
              onPick: (k) => _sendResponse(k),
            );
          }
        } else if ((packet.data.contains('【破军】') ||
                packet.data.contains('【鸩咽】')) &&
            packet.data.contains('|')) {
          // 【破军】/【鸩咽】扣置：专属「手牌背面 + 装备明牌」横排面板，可多选/单选，
          // 只暴露数量与装备名，绝不把目标手牌亮给发动者，也不走纯文字按钮列表。
          _refresh(() => _isConfirmAsk = false);
          PoJunPickDialog.show(context, packet.data, _sendResponse);
        } else if (packet.data.contains('【清正】') && packet.data.contains('|')) {
          // 【清正】第二步：服务端下发目标的完整手牌（按花色分组，'|' 之后为
          // 「SPADE=SHA:7,TAO:3|HEART=|CLUB=|DIAMOND=」），弹出专属四宫格看牌面板。
          _refresh(() => _isConfirmAsk = false);
          final String text = packet.data;
          final String rawGroups = text.substring(text.indexOf('|') + 1);
          final String targetName =
              RegExp(r'观看 (.+?) 的手牌').firstMatch(text)?.group(1) ?? '目标';
          final Map<String, List<QingZhengCardInfo>> groups =
              <String, List<QingZhengCardInfo>>{};
          for (final String seg in rawGroups.split('|')) {
            final String s = seg.trim();
            if (s.isEmpty) continue;
            final int eq = s.indexOf('=');
            if (eq <= 0) continue;
            final String suit = s.substring(0, eq).trim().toUpperCase();
            final String body = s.substring(eq + 1).trim();
            final List<QingZhengCardInfo> cards = <QingZhengCardInfo>[];
            for (final String item in body.split(',')) {
              final String t = item.trim();
              if (t.isEmpty) continue;
              final int colon = t.indexOf(':');
              if (colon <= 0) continue;
              cards.add(QingZhengCardInfo(
                t.substring(0, colon).trim(),
                t.substring(colon + 1).trim(),
              ));
            }
            groups[suit] = cards;
          }
          GlobalOverlays.instance
              .push<String>(
                (BuildContext c) => QingZhengWatchDialog(
                  targetName: targetName,
                  groups: groups,
                  subtitle: _heroName == '谋曹操'
                      ? null
                      : '观看 $targetName 的手牌，选择要弃置的一种花色（其该花色的手牌将全部弃置）',
                  onClose: (String? v) => GlobalOverlays.instance.pop<String>(v),
                ),
                name: 'qingzheng:watch',
              )
              .then((String? v) {
            if (!mounted) return;
            // 被「阶段推进清理」收掉时会拿到 null：这条询问已经过期，
            // 绝不能再回包（否则空应答会被塞进下一次 ask 的队列里）。
            if (_askPrompt == null || !_askPrompt!.contains('【清正】')) return;
            // 点【取消】回空串：服务端据此跳过弃置与伤害（清正已发动，治世照常询问）
            _sendResponse(v ?? '');
          });
        } else if (packet.data.contains('【看破】') &&
            packet.data.contains('|LIMIT:')) {
          // 谋诸葛亮【看破】：单次批量牌名声明（每轮只发 1 次请求），复用公共原语
          // CardNameDeclareOverlay（基本牌 + 锦囊网格、同名可叠 ×N、上轮已记录牌名压暗锁定）。
          // 回传 typeKey 列表（逗号分隔，重复牌名重复出现；取消回空串 = 本轮不记录）。
          _refresh(() => _isConfirmAsk = false);
          int limit = 4;
          List<String> locked = <String>[];
          Set<String>? allowed;
          for (final seg in packet.data.split('|')) {
            if (seg.startsWith('LIMIT:')) {
              limit = int.tryParse(seg.substring(6).trim()) ?? limit;
            } else if (seg.startsWith('LOCK:')) {
              final v = seg.substring(5).trim();
              locked = v.isEmpty
                  ? <String>[]
                  : v
                      .split(',')
                      .map((e) => e.trim())
                      .where((e) => e.isNotEmpty)
                      .toList();
            } else if (seg.startsWith('ALLOW:')) {
              final v = seg.substring(6).trim();
              allowed = v.isEmpty
                  ? <String>{}
                  : v
                      .split(',')
                      .map((e) => e.trim())
                      .where((e) => e.isNotEmpty)
                      .toSet();
            }
          }
          CardNameDeclareOverlay.open(
            limit: limit,
            lockedNames: locked,
            allowedNames: allowed,
            title: '看破 · 声明牌名',
            subtitle: '本轮其他角色使用同名实体牌时，可移去一条记录、摸 1 张牌并令此牌无效',
          ).then((List<String>? picked) {
            if (!mounted) return;
            if (_askPrompt == null || !_askPrompt!.contains('【看破】')) return;
            _sendResponse(picked == null ? '' : picked.join(','));
          });
        } else if (packet.data.contains('【观星】') &&
            packet.data.contains('|ORDER:')) {
          // 谋诸葛亮【观星】：单次控顶排序，复用公共原语 StarOrderOverlay
          // （牌堆顶 / 星 两行拖拽）；回传 `topOrder|starOrder`（cardId 逗号串，首项 = 最上），
          // 取消回空串 = 星全部留在武将牌上。
          _refresh(() => _isConfirmAsk = false);
          final int oi = packet.data.indexOf('|ORDER:');
          final String idRaw = oi < 0 ? '' : packet.data.substring(oi + 7).trim();
          final List<int> wantIds = idRaw
              .split(',')
              .map((t) => int.tryParse(t.trim()))
              .whereType<int>()
              .toList();
          final Map<int, CardModel> byId = <int, CardModel>{
            for (final c in _starCards) c.cardId: c,
          };
          final List<CardModel> cards = <CardModel>[
            for (final id in wantIds)
              if (byId[id] != null) byId[id]!,
          ];
          if (cards.isEmpty) cards.addAll(_starCards);
          StarOrderOverlay.open(
            cards: cards,
            title: '观星 · 置顶排序',
            subtitle: '将任意张【星】置于牌堆顶并排序（先选的排在牌堆顶）',
          ).then((StarOrderResult? r) {
            if (!mounted) return;
            if (_askPrompt == null || !_askPrompt!.contains('【观星】')) return;
            if (r == null) {
              _sendResponse('');
              return;
            }
            _sendResponse('${r.topOrder.join(',')}|${r.starOrder.join(',')}');
          });
        } else if (packet.data.contains('【定汉】') && packet.data.contains('|')) {
          // 【定汉②】牌名选择：服务端把候选牌名用 ~ 编码在 '|' 之后，回包是下标。
          // 走古风选项面板（与谋弈/遗计同一套 AncientChoiceOverlay），不另写弹窗。
          _refresh(() => _isConfirmAsk = false);
          final rawNames =
              packet.data.substring(packet.data.indexOf('|') + 1);
          final names = rawNames
              .split('~')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toList();
          if (names.isNotEmpty) {
            _openChoice(
              title: packet.data.contains('移出') ? '定汉 · 移出牌名' : '定汉 · 记录牌名',
              hint: '选中的牌名本局生效，之后可用【定汉②】再调整',
              twoColumn: true,
              options: [
                for (var i = 0; i < names.length; i++)
                  AncientChoiceOption(key: '$i', label: names[i]),
              ],
              onPick: (k) => _sendResponse(k),
            );
          }
        } else if (packet.data.contains('|CAND|')) {
          // 神郭嘉【慧识】交牌 / 【辉逝】目标 / 【天翊】授予【佐幸】：
          // 服务端把可选的存活角色编码成 `id~名字,id~名字`（可含自己）；
          // 选中后回传玩家 id，点【取消】回空串（= 不交牌 / 放弃发动 / 默认选择）。
          _refresh(() => _isConfirmAsk = false);
          final String rawCand =
              packet.data.substring(packet.data.indexOf('|CAND|') + 6);
          final List<List<String>> cands = <List<String>>[];
          for (final String item in rawCand.split(',')) {
            final String s = item.trim();
            if (s.isEmpty) continue;
            final int sep = s.indexOf('~');
            if (sep <= 0) continue;
            cands.add(<String>[s.substring(0, sep).trim(), s.substring(sep + 1).trim()]);
          }
          if (cands.isNotEmpty) {
            if (packet.data.contains('【景略】')) {
              // 【景略】要选的是目标手里的具体牌：直接渲染真实 5:7 牌面供玩家看牌画/花色/点数，
              // 不再用纯文字按钮条（纯文字看不出牌画，选错成本高）。
              _pickJingLueCard(cands);
              return;
            }
            final String head =
                packet.data.substring(0, packet.data.indexOf('|CAND|'));
            String bracket = '';
            final int lb = head.indexOf('【');
            final int rb = head.indexOf('】');
            if (lb >= 0 && rb > lb) bracket = head.substring(lb + 1, rb).trim();
            String rest = rb >= 0 ? head.substring(rb + 1).trim() : '';
            rest = rest.replaceAll(RegExp(r'\[\[[^\]]*\]\]'), '').trim();
            // 牌候选询问（`cardId~牌名标签`，如【妙语】【流离】【嬉战】【却敌】【洛神】）：
            // 若候选全是自己手牌/装备，`_pickCandCard` 会改走底部真实手牌区（+ 装备栏）；
            // 其余（他人手牌 / 判定区 / 他人装备）才用真实 5:7 牌面浮层。
            final bool looksLikeCardLabels = cands.every((c) {
              String label = c[1];
              final int paren = label.lastIndexOf('（');
              if (paren > 0) label = label.substring(0, paren).trim();
              return parseCardLabel(label) != null;
            });
            if (rest.contains('请选择一张牌') ||
                rest.contains('一张基本牌') ||
                looksLikeCardLabels) {
              _pickCandCard(cands, bracket.isEmpty ? '选择一张牌' : bracket);
              return;
            }
            final String title = bracket.isEmpty
                ? '请选择角色'
                : bracket == '慧识'
                    ? '慧识 · 交给一名角色'
                    : bracket == '辉逝'
                        ? '辉逝 · 选择角色'
                        : bracket == '天翊'
                            ? '天翊 · 授予【佐幸】'
                            : bracket == '擅立'
                                ? '擅立 · 授予主公技'
                                : bracket == '智盟'
                                    ? '智盟 · 选择角色'
                                    : bracket == '党锢'
                                        ? '党锢 · 选择副将'
                                        : bracket.contains(' · ')
                                            ? bracket
                                            : '$bracket · 选择目标';
            final String hint = rest.isEmpty || rest == '（可以是你自己）'
                ? '可以选择自己（点【取消】则放弃）'
                : rest;
            _openChoice(
              title: title,
              hint: hint,
              twoColumn: cands.length > 4,
              options: [
                for (final c in cands)
                  AncientChoiceOption(key: c[0], label: c[1]),
              ],
              onPick: (k) => _sendResponse(k),
              onCancel: () => _sendResponse(''),
            );
          }
        } else if (packet.data.contains('|TRICK|')) {
          // 神郭嘉【佐幸】：列出所有可视为使用的常规普通锦囊牌（KEY~中文名）；
          // 回传所选 typeKey；点【取消】回空串（放弃发动、不扣体力上限）。
          _refresh(() => _isConfirmAsk = false);
          final String rawTrick =
              packet.data.substring(packet.data.indexOf('|TRICK|') + 7);
          final List<List<String>> tricks = <List<String>>[];
          for (final String item in rawTrick.split(',')) {
            final String s = item.trim();
            if (s.isEmpty) continue;
            final int sep = s.indexOf('~');
            if (sep <= 0) continue;
            tricks.add(<String>[s.substring(0, sep).trim(), s.substring(sep + 1).trim()]);
          }
          if (tricks.isNotEmpty) {
            _openChoice(
              title: '佐幸 · 选择普通锦囊牌',
              hint: '令神郭嘉减 1 点体力上限，视为使用所选锦囊（取消则不发动）',
              twoColumn: true,
              options: [
                for (final t in tricks)
                  AncientChoiceOption(key: t[0], label: t[1]),
              ],
              onPick: (k) => _sendResponse(k),
              onCancel: () => _sendResponse(''),
            );
          }
        } else if (packet.data.contains('【宵赂】') &&
            packet.data.contains('请选择：')) {
          // 【宵赂】二选一（弃置 2 张手牌 / 将 2 张手牌交给一名其他角色）：
          // 选项文案里带「手牌」，会被 _isCardPickPrompt 误判成选牌询问，
          // 必须在此走底部古风按钮条立即回传 0 / 1。
          _refresh(() => _isConfirmAsk = false);
          _showBottomOptions(packet.data);
        } else if (ChoicePromptDialog.matches(packet.data) &&
            !_isConfirmAsk &&
            // 【贯石斧】强命弃牌是「手牌区 + 装备区直接点选 2 张」的交互，
            // 严禁路由到中央 AncientChoiceOverlay 列表弹窗（会与底部提示同时出现）
            !_isGuanShiFuDiscard &&
            !packet.data.contains('贯石斧') &&
            // 专属面板优先：这些提示里也会带 `0 = …` 之类的字样，但必须走各自的
            // 专属浮层（【清正】四花色网格 / 【谋弈】二选一 / 【遗计】分牌 /
            // 【破降】选牌 / 【定汉】牌名），绝不能被通用正则吞成纯文字列表。
            !packet.data.contains('【清正】') &&
            !packet.data.contains('【谋弈】') &&
            !packet.data.contains('【遗计】') &&
            !packet.data.contains('【破降】') &&
            !packet.data.contains('【破军】') &&
            !packet.data.contains('【鸩咽】') &&
            !packet.data.contains('【定汉】') &&
            // 【看破】/【观星】的牌名/星列表已走上方 AncientChoiceOverlay 专属分支
            !packet.data.contains('【看破】') &&
            !packet.data.contains('【观星】') &&
            // 【颂威】只做全场播报与标记刷新，玩家侧没有可选项：任何带「【颂威】」的
            // 询问都不允许掉进中央旧式列表框（选人一律走场上头像高亮点选）。
            !packet.data.contains('【颂威】') &&
            // 弹窗白名单：选牌类交互（选项里出现「手牌 / 装备 / 【」）一律不弹中央框，
            // 改走底部手牌区 + 装备区 + 场上目标点选 + 底部【确定】的原生交互流。
            (_centralPanelAllowed(packet.data) || !_isCardPickPrompt(packet.data))) {
          // 选择性技能统一走底部横排古风按钮条（第十二批任务⑤）：
          // 不再弹中央列表，玩家视线始终留在手牌区上方。
          _showBottomOptions(packet.data);
        } else if (packet.data.contains("【火攻】请弃置")) {
          // 火攻第二步（我是使用者）：中央并排展示目标亮出的那张牌 + 底部真实手牌只留同花色
          final token = packet.data.split('|');
          final shownTypeKey = token.length >= 2 ? token[1] : '';
          final shownSuitKey = token.length >= 3 ? token[2] : '';
          final shownPoint = token.length >= 4 ? token[3] : '';
          final shownName = token.length >= 5 ? token[4] : '展示牌';
          _refresh(() {
            _isConfirmAsk = false;
            _huoGongDiscardSuit = shownSuitKey;
            _huoGongExposeMine = false;
            _huoGongShown = <String, String>{
              'typeKey': shownTypeKey,
              'suitKey': shownSuitKey,
              'points': shownPoint,
              'name': shownName,
              'owner': _huoGongTargetName,
            };
            _askPrompt =
                '$_huoGongTargetName 展示了【$shownName】，请选择 1 张${_suitCn(shownSuitKey)}手牌弃置';
          });
        } else if (packet.data.contains("【火攻展示】")) {
          // 火攻第一步（我是目标）：直接从底部手牌里挑一张展示
          _refresh(() {
            _isConfirmAsk = false;
            _huoGongDiscardSuit = null;
            _huoGongShown = null;
            _huoGongExposeMine = true;
            _askPrompt = '请从手牌中选择 1 张展示';
          });
        } else if (packet.data.contains("拼点")) {
          // 兜底：其余拼点询问同样走三阶段拼点展台（旧 PinDianDialog 已退役）。
          _handlePindianPrompt(packet.data);
        }
        break;
      case Command.ASK_PICK_HERO:
        // 双将选副将（【十常侍·结党】等）：与 [[HEROPICK:...]] 同一套浮层与回包。
        _onAskPickHero(packet.data);
        break;
      default:
        break;
    }
  }

  /// 手气卡询问：服务端 payload 形如 `手气卡剩余 4 张|序号#类型#花色#点数#ID#中文名#NONE;...`
  /// 回 "1" = 换一副起手牌，"0" = 就用这手牌。
  Future<void> _handleLuckyPrompt(String data) async {
    final sep = data.indexOf('|');
    final head = sep >= 0 ? data.substring(0, sep) : data;
    final tail = sep >= 0 ? data.substring(sep + 1) : '';

    int remaining = 0;
    final m = RegExp(r'(\d+)').firstMatch(head);
    if (m != null) remaining = int.tryParse(m.group(1)!) ?? 0;

    final hand = tail
        .split(';')
        .where((t) => t.trim().isNotEmpty)
        .map((t) => CardModel.parse(t))
        .whereType<CardModel>()
        .toList();

    _refresh(() {
      _askPrompt = "手气卡：剩余 $remaining 次换牌机会，不满意可以再换一副起手牌";
      _isMyTurn = false;
      _isResponding = false;
      _selectedIndices.clear();
      _selectedTargetIds.clear();
    });

    final ans = await LuckyCardDialog.show(context, remaining: remaining, hand: hand);
    if (!mounted) return;
    _refresh(() => _askPrompt = "");
    _sendResponse(ans ?? '0');
  }

  /// 结构化出牌广播（服务端 CARD_PLAYED）：
  /// sourceId|sourceName|typeKey|suitKey|point|cardName|targetId:targetName,...
  /// 有了它，中央展示的就是「真正打出的那张牌」，不需要再从中文播报里猜。
  void _handleCardPlayed(String data) {
    final parts = data.split('|');
    if (parts.length < 6) return;
    final sourceId = parts[0].trim();
    final sourceName = parts[1].trim();
    final typeKeyRaw = parts[2].trim();
    final suitKey = parts[3].trim();
    final point = parts[4].trim();
    final cardName = parts[5].trim();
    // 第 9 段：技能转化牌的转换后牌名（殺/雷殺/火殺/閃/桃/酒），空串表示普通出牌
    final convertedRaw = parts.length > 8 ? parts[8].trim() : '';
    final convertedName = convertedRaw.isEmpty ? null : convertedRaw;

    final targetNames = <String>[];
    final targetIds = <String>[];
    if (parts.length > 6 && parts[6].trim().isNotEmpty) {
      for (final seg in parts[6].split(',')) {
        final kv = seg.trim().split(':');
        if (kv.isEmpty || kv[0].trim().isEmpty) continue;
        targetIds.add(kv[0].trim());
        if (kv.length > 1) targetNames.add(kv[1].trim());
      }
    }

    _lastCardPlayedAt = DateTime.now();
    // 最近一次出牌者：伤害播报按「当前回合行动者的战绩」统计时需要它
    //
    // 出牌语音 / 牌种音效一律按「转化后的最终牌」播报：
    // 把红桃【桃】当【杀】打出去，应该喊「杀」，而不是喊「桃」。
    final String effectiveName =
        (convertedName != null && convertedName.isNotEmpty)
            ? convertedName
            : cardName;
    final String effectiveTypeKey = (convertedName != null &&
            convertedName.isNotEmpty)
        ? (_convertedTypeKeys[convertedName] ??
            CardCatalog.typeKeyOfName(convertedName) ??
            (typeKeyRaw.isEmpty
                ? (CardCatalog.typeKeyOfName(cardName) ?? '')
                : typeKeyRaw))
        : (typeKeyRaw.isEmpty
            ? (CardCatalog.typeKeyOfName(cardName) ?? '')
            : typeKeyRaw);
    AudioService.instance.playCard(effectiveName);
    // 牌种音效（普杀 / 雷杀 / 火杀 / 加血 / 闪电 / 装备），与语音并行播放
    AudioService.instance.playTypeSound(effectiveTypeKey);
    final played = PlayedCard(
      name: cardName,
      typeKey: typeKeyRaw.isEmpty ? CardCatalog.typeKeyOfName(cardName) : typeKeyRaw,
      sourceName: sourceName,
      targetNames: targetNames,
      suit: suitKey.isEmpty ? null : suitKey,
      points: point.isEmpty ? null : point,
      convertedName: convertedName,
    );

    final resolvedTypeKey =
        typeKeyRaw.isEmpty ? (CardCatalog.typeKeyOfName(cardName) ?? '') : typeKeyRaw;

    // 响应阶段打出的牌（服务端 isResponse 标记）：与主牌同尺寸平铺在中央结算区，
    // 底部标注「响应 · 出处」，不再缩成小牌叠压在主牌右下角。
    final isResponse = parts.length > 7 && parts[7].trim() == '1';
    if (isResponse) {
      _refresh(() {
        _shownCards.add(PlayedCard(
          name: cardName,
          typeKey: played.typeKey,
          sourceName: '响应 · $sourceName',
          targetNames: const <String>[],
          suit: played.suit,
          points: played.points,
          convertedName: convertedName,
        ));
        while (_shownCards.length > 5) {
          _shownCards.removeAt(0);
        }
      });
      return;
    }
    final nature = _natureOf(resolvedTypeKey);
    final gen = ++_cardGen;
    _refresh(() {
      // 同一次出牌可能先到中文播报、后到结构化广播：把猜出来的那张撤掉，避免中央重复
      final guess = _lastTextPlayed;
      if (guess != null &&
          DateTime.now().difference(_lastTextPlayedAt).inMilliseconds < 900 &&
          guess.sourceName == sourceName) {
        _shownCards.remove(guess);
        _lastTextPlayed = null;
      }
      _activeCardSourceId = sourceId.isEmpty ? _findPlayerIdByName(sourceName) : sourceId;
      _activeCardTargetNames = List<String>.from(targetNames);
      // 【火攻】记住目标名：第二步要在中央水印里写「XX 火攻展示」
      if (resolvedTypeKey == 'HUO_GONG' && targetNames.isNotEmpty) {
        _huoGongTargetName = targetNames.first;
      }
      _activeNature = nature;
      // 目标光束逐个点亮，形成「按座次依次扫射」的节奏
      _activeCardTargetIds = <String>[];
      _dodgedStamp = false;
      _wuxieStampVisible = false;
      _waitingForDodge = _isShaNature(nature) && targetIds.isNotEmpty;
      _shownCards.add(played);
      while (_shownCards.length > 5) {
        _shownCards.removeAt(0);
      }
    });
    // 对自己使用的牌（桃 / 酒 / 无中生有 / 闪电 / 自用铁索·火攻）不画指向自己的退化光束
    final beamSrcId = sourceId.isEmpty ? _findPlayerIdByName(sourceName) : sourceId;
    for (var i = 0; i < targetIds.length; i++) {
      if (beamSrcId != null && targetIds[i] == beamSrcId) continue;
      Future.delayed(Duration(milliseconds: 120 * i), () {
        if (!mounted || gen != _cardGen) return;
        _refresh(() => _activeCardTargetIds.add(targetIds[i]));
      });
    }
    if (_waitingForDodge) {
      _later(const Duration(milliseconds: 2600), () {
        _refresh(() => _waitingForDodge = false);
      });
    }
    // 群体锦囊：屏幕上方展开横幅（战象奔腾 / 箭雨阵）
    String? bannerText;
    if (resolvedTypeKey == 'NAN_MAN_RU_QIN') bannerText = '🐘 南蛮入侵';
    if (resolvedTypeKey == 'WAN_JIAN_QI_FA') bannerText = '🏹 万箭齐发';
    if (resolvedTypeKey == 'TAO_YUAN_JIE_YI') bannerText = '🌸 桃园结义';
    if (resolvedTypeKey == 'WU_GU_FENG_DENG') bannerText = '🌾 五谷丰登';
    if (bannerText != null) {
      _refresh(() => _aoeBanner = bannerText);
      _later(const Duration(milliseconds: 1700), () {
        if (_aoeBanner == bannerText) {
          _refresh(() => _aoeBanner = null);
        }
      });
    }
    _later(const Duration(milliseconds: 3400), () {
      _refresh(() => _shownCards.remove(played));
    });

    // 出牌动画：牌从出牌者席位飞向中央结算区（所有人出牌都有这个「牌感」）
    final srcId = sourceId.isEmpty ? _findPlayerIdByName(sourceName) : sourceId;
    if (srcId != null && srcId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final seatKey = _seatKeys[srcId];
        final from = seatKey == null ? null : _stageCenterOf(seatKey);
        if (from == null) return;
        _spawnFlight(
          fromPos: from,
          dest: 'center',
          typeKey: played.typeKey,
          name: cardName,
          suitSymbol: _suitSymbolOf(suitKey),
          points: point,
          isRed: suitKey == 'HEART' || suitKey == 'DIAMOND',
          width: 86,
          height: 122,
          arc: 46,
        );
      });
    }
    _cardDisplayTimer?.cancel();
    _cardDisplayTimer = Timer(const Duration(milliseconds: 3200), () {
      if (mounted) {
        _refresh(() {
          _activeCardTargetNames.clear();
          _activeCardSourceId = null;
          _activeCardTargetIds.clear();
        });
      }
    });
  }

  // ==================== 牌滑动动画 ====================

  /// 由牌的类型键推导属性（决定攻击光束的颜色：赤红 / 炽橙 / 紫蓝）
  String _natureOf(String typeKey) => GameLogParser.natureOf(typeKey);

  /// 是否是【杀】类（普通杀 / 火杀 / 雷杀）
  bool _isShaNature(String nature) => GameLogParser.isShaNature(nature);

  /// 从「杀【黑桃5】」这类播报文本里还原牌的类型键（用于飞行卡面）
  String _typeKeyOfLabel(String label) {
    final cleaned = label.replaceAll(RegExp(r'【.*?】'), '').trim();
    final key = CardCatalog.typeKeyOfName(cleaned.isEmpty ? label : cleaned);
    return key ?? 'SHA';
  }

  /// 属性对应的主色（解析逻辑见 game/game_log_parser.dart）
  Color _natureColor(String nature) => GameLogParser.natureColor(nature);

  /// 取某个控件在战局舞台坐标系里的中心点（ScaledStage 内部空间）
  Offset? _stageCenterOf(GlobalKey key) {
    final stageBox = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (stageBox == null || box == null || !stageBox.hasSize || !box.hasSize) return null;
    return box.localToGlobal(box.size.center(Offset.zero), ancestor: stageBox);
  }

  /// 从 fromPos 飞向 toPos 的一张牌（typeKey 为 null 时画牌背，用于摸牌）
  /// 虚拟牌堆坐标：优先用牌桌正中央的锚点，取不到再退回结算区 / 旧「剩余牌数」文本。
  Offset? _deckCenter() =>
      _stageCenterOf(_deckAnchorKey) ??
      _stageCenterOf(_centerKey) ??
      _stageCenterOf(_deckKey);

  void _spawnFlight({
    Offset? fromPos,
    Offset? toPos,
    required String dest,
    String? typeKey,
    String name = '',
    String suitSymbol = '',
    String points = '',
    bool isRed = true,
    double width = 76,
    double height = 107,
    int delayMs = 0,
    double arc = 30,
  }) {
    final from = fromPos ?? _deckCenter();
    Offset? to = toPos;
    if (to == null) {
      if (dest == 'hand') to = _stageCenterOf(_handKey);
      if (dest == 'equip') to = _stageCenterOf(_equipKey);
      if (dest == 'center') to = _stageCenterOf(_centerKey);
      if (dest == 'deck') to = _deckCenter();
      if (dest == 'stage') to = _stageCenterOf(_stageKey);
    }
    if (from == null || to == null) return;
    final f = _FlyingCard(
      seq: _flyingSeq++,
      from: from,
      to: to,
      typeKey: typeKey,
      name: name,
      suitSymbol: suitSymbol,
      points: points,
      isRed: isRed,
      width: width,
      height: height,
      delayMs: delayMs,
      arc: arc,
    );
    _refresh(() => _flying.add(f));
  }

  /// 把服务端选项文案转成选项条目：`背水：…` 自动套用 BEISHUI 华丽样式，
  /// 底部选项条本身会渲染「背水」徽章，因此主标题只留冒号后的效果说明。
  AncientChoiceOption _promptChoiceOption(String key, String rawLabel) {
    final b = splitBeishuiOptionLabel(rawLabel);
    if (b != null) {
      return AncientChoiceOption(
        key: key,
        label: b.subtitle ?? '背水',
        style: 'BEISHUI',
      );
    }
    return AncientChoiceOption(key: key, label: rawLabel);
  }

  /// 选择性技能询问 → 底部横排古风按钮条。
  /// 选项来自服务端提示里的 `0 = xxx，1 = yyy` 形式；点选后立刻回传 key。
  void _showBottomOptions(String prompt) {
    final opts = ChoicePromptDialog.options(prompt);
    if (opts.length < 2) return;
    _refresh(() {
      _bottomOptionTitle = ChoicePromptDialog.titleOf(prompt);
      _bottomOptionHint = '点选一项后立即结算';
      _bottomOptions = <AncientChoiceOption>[
        for (final e in opts) _promptChoiceOption(e.key, e.value),
      ];
      // 选项来自服务端询问：回包统一走 _sendResponse
      _bottomOptionPick = null;
      _bottomOptionCancel = null;
    });
  }

  /// 判定结果落到席位的醒目提示：
  /// 【乐不思蜀】生效 → 红色「跳过出牌」；【兵粮寸断】生效 → 红色「跳过摸牌」；
  /// 【八卦阵】红色 → 青色「八卦抵消」。
  ///
  /// 演出时序：判定展台 1.2s 翻牌、3.8s 自动收起（含 ✓/×）。席位飘字必须等展台
  /// 展示完毕后再出现，否则会在判定牌翻开前剧透「跳过出牌阶段 / 跳过摸牌阶段」。
  void _handleJudgeSeatHint(String data) {
    final report = GameLogParser.judgeReport(data);
    if (report == null) return;
    if (report.who.isEmpty || _findPlayerIdByName(report.who) == null) return;
    final hint = GameLogParser.judgeSeatHint(report);
    if (hint == null) return;
    final String who = report.who;
    Future.delayed(JudgeStage.singleDismissDelay, () {
      if (!mounted) return;
      _spawnSeatFloat(who, hint.text, hint.color);
    });
  }

  /// 牌在席位之间移动（【闪电】判定未命中移交下家）：图标从原席位飞向下家席位
  void _handleCardTransfer(String data) {
    final seg = data.split('|');
    if (seg.length < 6) return;
    final fromId = seg[0].trim();
    final fromName = seg[1].trim();
    final toId = seg[2].trim();
    final toName = seg[3].trim();
    final typeKey = seg[4].trim();
    final cardName = seg[5].trim();

    _spawnSeatFloat(fromName, '$cardName 移出', const Color(0xFFB0BEC5));
    _spawnSeatFloat(toName, '$cardName 移入', const Color(0xFF9575CD));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final from = _stageCenterOf(_seatKeyOf(fromId));
      final to = _stageCenterOf(_seatKeyOf(toId));
      if (from == null || to == null) return;
      _spawnFlight(
        fromPos: from,
        toPos: to,
        dest: 'seat',
        typeKey: CardFace.hasArt(typeKey) ? typeKey : null,
        name: cardName,
        width: 64,
        height: 90,
        arc: 70,
      );
    });
  }
  /// 技能指定目标的光效线：`技能名|来源ID|来源名|目标ID|目标名`。
  /// 【武圣】【协力】这类不经过实体牌的技能，用与【杀】相同的贝塞尔光效连线 1.2 秒。
  void _handleSkillTargetLine(String data) {
    final seg = data.split('|');
    if (seg.length < 5) return;
    final skill = seg[0].trim();
    final fromId = seg[1].trim().isEmpty ? _findPlayerIdByName(seg[2].trim()) : seg[1].trim();
    final toId = seg[3].trim().isEmpty ? _findPlayerIdByName(seg[4].trim()) : seg[3].trim();
    if (fromId == null || toId == null || fromId.isEmpty || toId.isEmpty) return;
    _showSkillLine(skill.isEmpty ? '技能' : skill, fromId, toId);
  }

  /// 【解围】等观看类技能：仅自己收到的目标手牌，点一张即回传序号。
  /// 通用技能特效：`类型|目标玩家ID|技能名`。
  /// 目前只处理 `IMMUNE`（伤害免疫）——义绝等免伤技能拦截成功时下发。
  void _handleShowEffect(String data) {
    final seg = data.split('|');
    if (seg.length < 2) return;
    final kind = seg[0].trim().toUpperCase();
    if (kind != 'IMMUNE') return;
    final targetId = seg.length > 1 ? seg[1].trim() : '';
    final skill = seg.length > 2 ? seg[2].trim() : '';
    _spawnImmune(targetId, skill);
    if (skill.isNotEmpty) {
      // 席位上再补一条轻量飘字，保证即便护盾动画被裁切也能看到结果
      final targetName = _playerNameById(targetId) ?? '';
      if (targetName.isNotEmpty) {
        _spawnSeatFloat(targetName, '$skill · 免伤', const Color(0xFFFFD54F));
      }
    }
  }

  void _handleShowHand(String data) {
    final seg = data.split('|');
    if (seg.length < 3) return;
    final targetName = seg[1].trim();
    // 可选第 4/5 段：技能名与提示语（缺省按【谋曹仁·解围】兜底），
    // 让【司马师·景略】等看牌技能复用同一套真实牌面选牌浮层。
    final skillName = seg.length > 3 && seg[3].trim().isNotEmpty ? seg[3].trim() : '解围';
    final subtitle = seg.length > 4 && seg[4].trim().isNotEmpty
        ? seg[4].trim()
        : '点击一张牌弃置，或选择放弃';
    final cards = <Map<String, String>>[];
    for (final raw in seg[2].split(';')) {
      final p = raw.split('#');
      if (p.length < 5) continue;
      cards.add(<String, String>{
        'cardId': p[0].trim(),
        'typeKey': p[1].trim(),
        'suitKey': p[2].trim(),
        'point': p[3].trim(),
        'name': p[4].trim(),
      });
    }
    if (cards.isEmpty) return;
    // 全局浮层（非路由弹窗）：固定安全区尺寸，单一滚动区，牌桌零重建
    GlobalOverlays.instance.push<int>(
      (ctx) => OverlayShell(
        title: '$skillName · $targetName 的手牌',
        subtitle: subtitle,
        width: 720,
        height: 440,
        child: SingleChildScrollView(
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < cards.length; i++)
                GestureDetector(
                  key: ValueKey('show-hand-$i-${cards[i]['cardId']}'),
                  onTap: () => GlobalOverlays.instance.pop<int>(i),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CardFace(
                        typeKey: cards[i]['typeKey']!,
                        name: cards[i]['name']!,
                        index: 0,
                        isRed: cards[i]['suitKey'] == 'HEART' ||
                            cards[i]['suitKey'] == 'DIAMOND',
                        suitSymbol: GameLogParser.suitCn(cards[i]['suitKey']!),
                        points: cards[i]['point']!,
                        width: 84,
                        showIndex: false,
                      ),
                      const SizedBox(height: 4),
                      Text('$i',
                          style: const TextStyle(
                              color: kOverlayMuted, fontSize: 11)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: <Widget>[
          OverlayButton(
            label: '放弃',
            onTap: () => GlobalOverlays.instance.pop<int>(-1),
          ),
        ],
      ),
      barrierDismissible: false,
      name: 'show:hand',
    ).then((int? pick) {
      if (!mounted) return;
      _sendResponse(pick == null || pick < 0 ? 'PASS' : '$pick');
    });
  }

}
