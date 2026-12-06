// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_brace_in_string_interps
part of '../game_room_screen.dart';

extension _GameRoomPacketsExt on _GameRoomScreenState {
  // ==================== 网络 ====================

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
        _parseState(packet.data);
        break;
      case Command.ASK_ACTION:
        _refresh(() {
          _isMyTurn = true;
          _isResponding = false;
          _isConfirmAsk = false;
          _isDiscardPhase = packet.data.contains("弃牌阶段");
          if (_isDiscardPhase) {
            final m = RegExp(r'请弃置\s*(\d+)\s*张').firstMatch(packet.data);
            _discardRequired = m == null ? null : int.tryParse(m.group(1)!);
          } else {
            _discardRequired = null;
          }
          _askPrompt = packet.data;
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
        break;
      case Command.ASK_RESPONSE:
        _refresh(() {
          _isResponding = true;
          _isDiscardPhase = false;
          _discardRequired = null;
          _askPrompt = packet.data;
          // 「0 = 放弃，1 = 发动」这类被动技能询问：走底部【发动】/【放弃】按钮
          _isConfirmAsk = RegExp(r'0\s*=\s*放弃').hasMatch(packet.data);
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

        if (ChoicePromptDialog.matches(packet.data) && !_isConfirmAsk) {
          ChoicePromptDialog.show(context, packet.data, (v) => _sendResponse(v));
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
          PinDianDialog.show(context, packet.data, _handCards, (idx) => _sendResponse(idx.toString()));
        }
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
    // 出牌语音：杀 / 闪 / 桃 / 酒 / 各锦囊都有对应语音
    AudioService.instance.playCard(cardName);
    // 牌种音效（普杀 / 雷杀 / 火杀 / 加血 / 闪电 / 装备），与语音并行播放
    AudioService.instance.playTypeSound(
        typeKeyRaw.isEmpty ? (CardCatalog.typeKeyOfName(cardName) ?? '') : typeKeyRaw);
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
      Timer(const Duration(milliseconds: 2600), () {
        if (mounted) _refresh(() => _waitingForDodge = false);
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
      Timer(const Duration(milliseconds: 1700), () {
        if (mounted && _aoeBanner == bannerText) {
          _refresh(() => _aoeBanner = null);
        }
      });
    }
    Timer(const Duration(milliseconds: 3400), () {
      if (mounted) _refresh(() => _shownCards.remove(played));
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

  /// 判定结果落到席位的醒目提示：
  /// 【乐不思蜀】生效 → 红色「跳过出牌」；【兵粮寸断】生效 → 红色「跳过摸牌」；
  /// 【八卦阵】红色 → 青色「八卦抵消」。
  void _handleJudgeSeatHint(String data) {
    final report = GameLogParser.judgeReport(data);
    if (report == null) return;
    if (report.who.isEmpty || _findPlayerIdByName(report.who) == null) return;
    final hint = GameLogParser.judgeSeatHint(report);
    if (hint == null) return;
    _spawnSeatFloat(report.who, hint.text, hint.color);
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
    showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        final double screenH = MediaQuery.sizeOf(ctx).height;
        // 安全区：浮层底部永远停在「操作栏 + 手牌区」上方（30% 屏高 + 12px），
        // 内容过多时内部滚动，绝不压住自己的手牌与血量装备区
        return Padding(
          padding: EdgeInsets.only(
              left: 24, right: 24, top: 48, bottom: screenH * 0.30 + 12),
          child: AlertDialog(
        backgroundColor: const Color(0xFF2B2118),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0x88FFC94D)),
        ),
        title: Text('【解围】$targetName 的手牌',
            style: const TextStyle(color: Color(0xFFFFD54F), fontSize: 16)),
        content: SizedBox(
          width: 640,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: screenH * 0.42),
            child: SingleChildScrollView(
              child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < cards.length; i++)
                GestureDetector(
                  key: ValueKey('show-hand-$i-${cards[i]['cardId']}'),
                  onTap: () => Navigator.of(ctx).pop(i),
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
                      Text('$i', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    ],
                  ),
                ),
            ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(-1),
            child: const Text('放弃', style: TextStyle(color: Colors.white54)),
          ),
        ],
          ),
        );
      },
    ).then((pick) {
      if (!mounted) return;
      _sendResponse(pick == null || pick < 0 ? 'PASS' : '$pick');
    });
  }

}
