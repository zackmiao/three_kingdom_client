// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_brace_in_string_interps
part of '../game_room_screen.dart';

extension _GameRoomActionsExt on _GameRoomScreenState {
  String _suitCn(String suitKey) => GameLogParser.suitCn(suitKey);

  /// 底部提示栏要显示的文案：弃牌阶段动态显示「已选 Y / X 张」。
  String get _displayPrompt {
    if (_isDiscardPhase && _discardRequired != null) {
      return '【弃牌阶段】你的手牌超过上限，请弃置 $_discardRequired 张手牌（已选 ${_selectedIndices.length} / $_discardRequired 张）';
    }
    // 技能转化（武圣 / 龙胆）：引导文案与【取消转化】统一放这里，中央浮层不再重复
    if (_isConverting) {
      final String target = _conversionLabel;
      final String tail = _isResponding ? '（点手牌后点【确定】）' : '（点手牌后选择目标）';
      if (_conversionAllLocked) {
        // 本回合【杀】/【酒】次数已用尽：面板与手牌全部不可转化
        return '本回合的【杀】次数已用尽${_wineUsedThisTurn ? '、且【酒】已用' : ''}，'
            '无法再以此法转化（可点【取消转化】）';
      }
      if (_selectedIndices.isEmpty) {
        if (!_conversionNeedsPanel) {
          // 模式二：唯一可声明牌型 —— 不弹面板，直接引导选一张可转化的基本牌
          return '请选择一张基本牌转化为【$target】$tail';
        }
        final String charge = _activeSkill == '龙胆' ? '（已蓄力 $_chargeCount/3）' : '';
        if (_conversionSelfTarget) {
          // 【桃】【酒】是自用牌：选完手牌直接点【确定】，不提示选角色
          return _isResponding
              ? '你可发动$_activeSkill，将 1 张手牌当【$target】用在自己身上$charge（点手牌后点【确定】）'
              : '你可发动$_activeSkill，将 1 张手牌当【$target】使用$charge（点手牌后点【确定】，目标是自己）';
        }
        return _isResponding
            ? '你可发动$_activeSkill，将 1 张手牌当【$target】打出$charge（点手牌后点【确定】）'
            : '你可发动$_activeSkill，将 1 张手牌当【$target】使用$charge（点手牌后选择目标）';
      }
      if (_conversionSelfTarget) {
        return '已选定 1 张手牌，点【确定】把它当【$target】用在自己身上';
      }
      return '选择 1 名角色，作为【$target】的目标';
    }
    if (_activeSkill == '据守') {
      final n = _selectedIndices.length + _juShouEquips.length;
      return '【据守】请选择 0 ~ 2 张手牌或装备牌弃置并翻面（已选 $n / 2 张）';
    }
    if (_activeSkill == '解围') {
      return '你可发动解围：消耗 1 点护甲，选择一名有手牌的其他角色，观看并获得其一张手牌';
    }
    return _askPrompt ?? '';
  }

  /// 【铁索连环】重铸：两段连贯飞牌 —— 手中这张牌飞向牌桌中央（虚拟弃牌堆），
  /// 紧接着从中央飞出一张牌背落进手牌区，然后刷新新摸到的手牌。
  /// 技能转化出牌（【武圣】等）的攻击指示线：与普通出【杀】完全同一条视觉管线，
  /// 直接从自己武将卡中心画向目标武将卡中心（颜色按声明的 殺/雷殺/火殺 取属性色）。
  void _flashConvertBeam(String targetId, String typeKey) {
    if (targetId.isEmpty) return;
    final nature = _natureOf(typeKey);
    final gen = ++_cardGen;
    _refresh(() {
      _activeCardSourceId = widget.playerId;
      _activeNature = nature;
      _activeCardTargetIds = <String>[targetId];
      _waitingForDodge = _isShaNature(nature);
    });
    Timer(const Duration(milliseconds: 3200), () {
      if (!mounted || gen != _cardGen) return;
      _refresh(() {
        _activeCardSourceId = null;
        _activeCardTargetIds = <String>[];
        _waitingForDodge = false;
      });
    });
  }

  void _recastTieSuo(CardModel card) {
    final isRed = card.suitKey == 'HEART' || card.suitKey == 'DIAMOND';
    final from = _stageCenterOf(_seatKeyOf(widget.playerId)) ??
        _stageCenterOf(_handKey);
    if (from != null) {
      _spawnFlight(
        fromPos: from,
        dest: 'deck',
        typeKey: card.typeKey,
        name: card.name,
        suitSymbol: _suitSymbolOf(card.suitKey),
        points: card.points,
        isRed: isRed,
        width: 84,
        height: 118,
        arc: 52,
      );
    }
    _sendResponse('TIESUO_RECAST:${card.index}');
    Future.delayed(const Duration(milliseconds: 430), () {
      if (!mounted) return;
      _spawnFlight(dest: 'hand', width: 78, height: 110, arc: 36);
    });
  }

  bool _isCardRequiringTarget(CardModel card) => cardNeedsTarget(card.typeKey);

  /// 当前选中的手牌类型（用于全卡牌目标合法性判定）
  String? _selectedSingleTypeKey() {
    if (_selectedIndices.isEmpty) return null;
    for (final c in _handCards) {
      if (_selectedIndices.contains(c.index)) return c.typeKey;
    }
    return null;
  }

  void _onConfirmAction() {
    AudioService.instance.playSfx('click', volume: 0.6);
    // 【无懈可击】并发询问（底部栏统一交互）：点【确定】= 打出无懈
    if (_wuxieAskId != null) {
      _answerWuXie(true);
      return;
    }

    // 【火攻】两步交互（全部走底部真实手牌区，不再弹居中大窗）
    if (_huoGongExposeMine || _huoGongDiscardSuit != null) {
      if (_selectedIndices.isEmpty) {
        _showToast(_huoGongExposeMine ? '请从手牌中选择 1 张展示' : '请选择 1 张同花色手牌弃置');
        return;
      }
      final idx = (_selectedIndices.toList()..sort()).first;
      _sendResponse(idx.toString());
      return;
    }

    // 服务端要求选择目标（【选择目标】前缀）
    if (_askPrompt != null && _askPrompt!.contains('【选择目标】')) {
      if (_selectedTargetIds.isEmpty) {
        _showToast("请先在上方席位点击一名目标角色！");
        return;
      }
      _sendResponse(_selectedTargetIds.first);
      return;
    }

    // 谋攻篇主动技
    if (_activeSkill != null) {
      final list = _selectedIndices.toList()..sort();
      final target = _selectedTargetIds.isEmpty ? null : _selectedTargetIds.first;
      switch (_activeSkill) {
        case '武圣':
          if (list.isEmpty) {
            _showToast("【武圣】请选择一张手牌");
            return;
          }
          final wuShengCard = _handCards.firstWhere(
            (c) => c.index == list.first,
            orElse: () => _handCards.first,
          );
          // 声明的杀类型：0=殺 1=雷殺 2=火殺（虚拟牌在服务端统一为无色）
          final declaredSha = switch (_conversionOption) {
            1 => 'THUNDER_SHA',
            2 => 'FIRE_SHA',
            _ => 'SHA',
          };
          if (_isResponding) {
            // 响应需要【杀】的询问（南蛮/决斗等）：直接回传转化指令
            _sendResponse('CONVERT:WUSHENG:${wuShengCard.cardId}:$declaredSha:');
            _refresh(() {
              _activeSkill = null;
              _selectedIndices.clear();
              _selectedTargetIds.clear();
            });
            return;
          }
          if (target == null) {
            _showToast("【武圣】请指定一名目标");
            return;
          }
          // 通用技能转化协议：技能|源手牌UID|目标牌名|目标角色
          _socket.sendPacket(Packet(
            command: Command.USE_SKILL_CONVERT,
            senderId: widget.playerId,
            data: 'WUSHENG|${wuShengCard.cardId}|$declaredSha|$target',
          ));
          // 转化出【杀】与普通出【杀】共用同一条攻击指示线：立刻从自己武将卡指向目标
          _flashConvertBeam(target, declaredSha);
          // 结算后立刻退出转化模式，避免再次弹出武圣浮层
          _refresh(() {
            _activeSkill = null;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
            _conversionOption = 0;
          });
          return;
        case '龙胆':
          if (list.isEmpty) {
            _showToast("【龙胆】请选择一张要转化的手牌");
            return;
          }
          final longDanCard = _handCards.firstWhere(
            (c) => c.index == list.first,
            orElse: () => _handCards.first,
          );
          // 声明牌名：
          // ① 被动响应（求闪/求杀/濒死求桃）→ 由服务端询问文案锁定（_longDanDeclared），
          //    绝不能按源牌反推，否则求【闪】时会误声明成【殺】并要求选目标；
          // ② 出牌阶段 → 强化期用面板选项，常规期由源牌类型决定（闪→殺、杀→閃）。
          final String declared;
          if (_inResponseAsk && _longDanDeclared.isNotEmpty) {
            declared = _longDanDeclared;
          } else if (_longDanUpgraded) {
            const upgradedLabels = <String>[
              'SHA', 'THUNDER_SHA', 'FIRE_SHA', 'SHAN', 'TAO', 'JIU'
            ];
            declared =
                upgradedLabels[_conversionOption.clamp(0, upgradedLabels.length - 1)];
          } else {
            final srcKey = longDanCard.typeKey.toUpperCase();
            declared = srcKey == 'SHAN' ? 'SHA' : 'SHAN';
          }
          if (_inResponseAsk) {
            // 响应需要【闪】的场合：杀→闪
            _sendResponse(
                'CONVERT:LONGDAN:${longDanCard.cardId}:$declared:');
            _refresh(() {
              _activeSkill = null;
              _selectedIndices.clear();
              _selectedTargetIds.clear();
              _conversionOption = 0;
            });
            return;
          }
          // 【闪】只能「打出」；【桃】【酒】是自用牌：目标永远是玩家自己，不再要求选角色
          if (declared == 'SHAN') {
            _showToast('【龙胆】把牌当【闪】只能在需要打出【闪】时使用');
            return;
          }
          final bool selfUse = declared == 'TAO' || declared == 'JIU';
          if (!selfUse && target == null) {
            _showToast('【龙胆】请指定一名目标');
            return;
          }
          final String finalTarget = selfUse ? widget.playerId : (target ?? widget.playerId);
          // 与【武圣】统一走通用转化协议 USE_SKILL_CONVERT（LONGDAN|uid|声明|目标）
          _socket.sendPacket(Packet(
            command: Command.USE_SKILL_CONVERT,
            senderId: widget.playerId,
            data: 'LONGDAN|${longDanCard.cardId}|$declared|$finalTarget',
          ));
          if (!selfUse) _flashConvertBeam(finalTarget, declared);
          _refresh(() {
            _activeSkill = null;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
            _conversionOption = 0;
          });
          return;
        case '国色':
          if (list.isEmpty || target == null) {
            _showToast("【国色】请选择一张♦牌并指定目标");
            return;
          }
          _sendResponse('GUOSE:${list.first}:$target');
          return;
        case '明策':
          if (list.isEmpty || target == null) {
            _showToast("【明策】请选择一张手牌并指定目标");
            return;
          }
          _sendResponse('MINGCE:${list.first}:$target');
          return;
        case '乱击':
          if (list.length != 2) {
            _showToast("【乱击】请恰好选择两张手牌");
            return;
          }
          _sendResponse('LUANJI:${list[0]},${list[1]}');
          return;
        case '突袭':
          if (list.isEmpty) {
            _showToast("【突袭】请选择任意张要弃置的手牌");
            return;
          }
          _sendResponse('TUXI:${list.join(",")}');
          return;
        case '反间':
          if (list.isEmpty || target == null) {
            _showToast("【反间】请选择一张手牌并指定目标");
            return;
          }
          _sendResponse('FANJIAN:${list.first}:$target');
          return;
        case '清正':
          if (target == null) {
            _showToast("【清正】请指定一名其他角色");
            return;
          }
          _sendResponse('QINGZHENG:${_skillParam ?? '0'}:$target');
          return;
        case '颂':
          if (target == null) {
            _showToast("【颂】请指定一名角色");
            return;
          }
          _sendResponse('SONG:${_skillParam ?? '2'}:$target');
          return;
        case '据守':
          final tokens = <String>[
            for (final i in list) 'h$i',
            for (final e in _juShouEquips) 'e$e',
          ];
          if (tokens.length > 2) {
            _showToast('【据守】最多只能弃置 2 张牌（当前已选 ${tokens.length} 张）');
            return;
          }
          _sendResponse(tokens.isEmpty ? 'JUSHOU' : 'JUSHOU:${tokens.join(",")}');
          _refresh(() => _juShouEquips.clear());
          return;
        case '解围':
          if (target == null) {
            _showToast("【解围】请指定一名其他角色");
            return;
          }
          _sendResponse('JIEWEI:$target');
          return;
        case '行殇':
          if (target == null) {
            _showToast('【行殇】请先选择一名存活角色');
            return;
          }
          _showXingShangCost(target);
          return;
        case '放逐':
          if (target == null) {
            _showToast('【放逐】请先选择一名其他存活角色');
            return;
          }
          _showFangZhuCost(target);
          return;
        case '雷击':
          if (target == null) {
            _showToast("【雷击】请指定一名其他角色");
            return;
          }
          _sendResponse('LEIJI:$target');
          return;
        case '弑龙':
          if (target == null) {
            _showToast("【弑龙】请指定一名其他角色");
            return;
          }
          _sendResponse('SHILONG:$target');
          return;
        case '推弑':
          if (target == null) {
            _showToast("【推弑】请指定一名没有【镇主】的角色进行拼点");
            return;
          }
          _sendResponse('TUISHI:$target');
          return;
        case '筹伐':
          if (target == null) {
            _showToast("【筹伐】请指定一名有手牌的角色");
            return;
          }
          _sendResponse('CHOUFA:$target');
          return;
        case '篡权':
          _sendResponse('CUANQUAN:${_skillParam ?? '1'}');
          return;
        case '成务':
          final chengWuType = _skillParam ?? 'SHA';
          final chengWuSuffix = _chengWuCardId == null ? '' : ':$_chengWuCardId';
          if (chengWuType == 'NAN_MAN_RU_QIN' || chengWuType == 'WAN_JIAN_QI_FA') {
            _sendResponse('CHENGWU:$chengWuType$chengWuSuffix');
            return;
          }
          if (target == null) {
            _showToast("【成务】请指定一名目标角色");
            return;
          }
          _sendResponse('CHENGWU:$chengWuType:$target$chengWuSuffix');
          return;
        default:
          break;
      }
    }

    if (_isChuHaiMode) {
      if (_selectedTargetIds.isEmpty) {
        _showToast("【除害】请先在上方席位中点击指定一名拼点目标！");
        return;
      }
      _sendResponse('CHUHAI:${_selectedTargetIds.first}');
      return;
    }

    final list = _selectedIndices.toList()..sort();

    if (_isDiscardPhase) {
      final need = _discardRequired;
      if (need != null && list.length != need) {
        _showToast('【弃牌阶段】需弃置 $need 张手牌，当前已选 ${list.length} 张');
        return;
      }
      if (list.isEmpty) {
        _showToast('【弃牌阶段】请先勾选要弃置的手牌');
        return;
      }
      _sendResponse(list.join(','));
      return;
    }

    if (_selectedIndices.isEmpty) return;

    if (_askPrompt != null && _askPrompt!.contains("贯石斧")) {
      _sendResponse(list.join(','));
      return;
    }
    if (_isZhangBaMode) {
      if (list.length != 2) {
        _showToast("【丈八蛇矛】请恰好选择两张手牌");
        return;
      }
      if (_selectedTargetIds.isEmpty) {
        _showToast("【丈八蛇矛】请先在上方席位中点击指定出杀目标！");
        return;
      }
      _sendResponse('ZHANGBA:${_selectedTargetIds.first}:${list[0]},${list[1]}');
      return;
    }
    if (_isRenDeMode) {
      if (_selectedTargetIds.isEmpty) {
        _showToast("【仁德】请先点击一名要给予手牌的角色！");
        return;
      }
      _sendResponse('RENDE:${list.join(",")}:${_selectedTargetIds.first}');
      return;
    }
    if (_isZhiHengMode) {
      _sendResponse('ZHIHENG:${list.join(",")}');
      return;
    }
    // 响应阶段（【南蛮入侵】/【决斗】要【杀】）也能用【丈八蛇矛】：恰好选两张手牌即可
    if (_isResponding &&
        _askPrompt != null &&
        promptAsksSha(_askPrompt!) &&
        list.length == 2) {
      _sendResponse('ZHANGBA:${list[0]},${list[1]}');
      return;
    }
    if (_isResponding) {
      _sendResponse(list.first.toString());
      return;
    }

    final cIdx = list.first;
    final card = _handCards.firstWhere((c) => c.index == cIdx,
        orElse: () => CardModel(
            index: cIdx,
            typeKey: 'NONE',
            suitKey: 'SPADE',
            points: '1',
            cardId: 0,
            name: '未知'));

    if (card.typeKey == 'TIE_SUO_LIAN_HUAN') {
      if (_selectedTargetIds.isEmpty) {
        _sendResponse('TIESUO_RECAST:$cIdx');
      } else {
        _sendResponse('$cIdx:${_selectedTargetIds.join(",")}');
      }
    } else if (_isCardRequiringTarget(card)) {
      if (_selectedTargetIds.isEmpty) {
        _showToast("请先在圆桌上点击指定目标！");
        return;
      }
      _sendResponse('$cIdx:${_selectedTargetIds.first}');
    } else {
      _sendResponse(cIdx.toString());
    }
  }

  void _onCardDroppedToTarget(CardModel card, String targetId) {
    if (!_isMyTurn || _isResponding || _isDiscardPhase) return;
    _sendResponse('${card.index}:$targetId');
  }

  /// 结算音效：赢了放胜利语音，输了放败北
  void _playResultAudio(String data) {
    final audio = AudioService.instance;
    final win = data.contains('获胜');
    audio.playVoice(win ? 'shengli' : 'shibai');
    audio.playSfx(win ? 'win' : 'lose');
  }

  /// 把牌拖到出牌区：不需要指定目标的牌（装备、无中生有、南蛮…）直接打出，
  /// 需要目标的牌自动选中并提示去点/拖目标。
  void _playCardByDrop(CardModel card) {
    if (_isDiscardPhase) {
      _refresh(() => _selectedIndices
        ..clear()
        ..add(card.index));
      _showToast('已选择【${card.name}】，点「确定」弃置');
      return;
    }
    if (!_isMyTurn && !_isResponding) {
      _showToast('现在还轮不到你出牌');
      return;
    }
    if (_isCardRequiringTarget(card)) {
      _refresh(() => _selectedIndices
        ..clear()
        ..add(card.index));
      _showToast('【${card.name}】需要目标：点圆桌上的角色，或把牌拖到他身上');
      return;
    }
    if (AppSettings.instance.confirmDropPlay) {
      _confirmDropPlay(card);
      return;
    }
    _sendResponse(card.index.toString());
  }

  /// 设置里开了「拖拽出牌需要确认」时，弹一个轻量确认框
  Future<void> _confirmDropPlay(CardModel card) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF241D16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0x66FFC107)),
        ),
        title: const Text('确认出牌',
            style: TextStyle(fontSize: 16, color: Color(0xFFFFE0B2))),
        content: Text('确定要打出【${card.name}${card.suitSymbol}${card.points}】吗？',
            style: const TextStyle(fontSize: 13, color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('再想想', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('出牌',
                style: TextStyle(color: Color(0xFFFFC107))),
          ),
        ],
      ),
    );
    if (ok == true) _sendResponse(card.index.toString());
  }

  /// 手牌数量变化：别人摸牌 / 失去牌时，牌要从牌堆飞过去或从他的席位飞走
  void _handleCardFlow(String data) {
    final seg = data.split('|');
    if (seg.length < 3) return;
    final id = seg[0].trim();
    final delta = int.tryParse(seg[2].trim()) ?? 0;
    if (id.isEmpty || delta == 0 || id == widget.playerId) return;
    // 顺手牵羊 / 过河拆桥：CARD_REVEALED 已经把那张牌飞走了，这里屏蔽同帧的「手牌 -N 飞向牌堆」冗余动画
    if (delta < 0) {
      final until = _suppressFlowUntil[id];
      if (until != null && DateTime.now().isBefore(until)) return;
    }
    final n = delta.abs().clamp(1, 5);
    AudioService.instance
        .playSfx(delta > 0 ? 'draw' : 'play', volume: 0.6);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pos = _stageCenterOf(_seatKeyOf(id));
      if (pos == null) return;
      for (var i = 0; i < n; i++) {
        _spawnFlight(
          fromPos: delta < 0 ? pos : null,
          toPos: delta < 0 ? null : pos,
          dest: delta < 0 ? 'deck' : 'seat',
          width: 58,
          height: 82,
          delayMs: i * 60,
          arc: delta < 0 ? 22 : 30,
        );
      }
    });
  }

  /// 明牌事件（过河拆桥 / 顺手牵羊 / 火攻弃牌）
  /// payload: `原主ID|原主名|发起者ID|发起者名|typeKey|suitKey|point|牌名|action`
  /// 不再弹任何提示框，只在牌桌上显示这张牌 + 把它从一个人那里滑到另一个人那里。
  void _handleCardRevealed(String data) {
    final seg = data.split('|');
    if (seg.length < 9) return;
    final ownerId = seg[0].trim();
    final ownerName = seg[1].trim();
    final actorId = seg[2].trim();
    final actorName = seg[3].trim();
    final typeKey = seg[4].trim();
    final suitKey = seg[5].trim();
    final point = seg[6].trim();
    final cardName = seg[7].trim();
    final action = seg[8].trim();
    final gained = action == 'GAIN';
    final bool shownOnly = action == 'SHOW';

    // 只有「牌的主人」或「拿到牌的人」才有资格看到正面，其他人在牌桌上看到牌背。
    // 例外：火攻弃牌带 DISCARD_ALL —— 这张牌是被公开打出的，所有人都该看到正面（D7）。
    final me = widget.playerId;
    // 公开信息强制明置：过河拆桥（DISCARD）、火攻展示/弃牌（SHOW / DISCARD_ALL）、
    // 顺手牵羊等 GAIN 也人人可见牌面（V3 旁观视角同样能看到）。
    final faceUp = ownerId == me ||
        actorId == me ||
        actorId.isEmpty ||
        action == 'DISCARD' ||
        action == 'DISCARD_ALL' ||
        action == 'SHOW' ||
        action == 'GAIN';
    if (faceUp) {
      // 亮牌/展示/被拆牌只播「翻牌」轻音，不再播卡牌语音与出牌音效：
      // 语音只属于「真正打出这张牌」（由 _handleCardPlayed 负责）。
      AudioService.instance.playSfx('draw', volume: 0.5);
      final revealed = PlayedCard(
        name: cardName,
        typeKey: typeKey,
        sourceName: ownerName,
        targetNames: [
          gained
              ? (actorName.isEmpty ? '已被拿走' : '被 $actorName 拿走')
              : (shownOnly ? '公开展示' : '已被弃置')
        ],
        points: point,
        suit: suitKey,
      );
      _refresh(() {
        _shownCards.add(revealed);
        if (_shownCards.length > 5) _shownCards.removeAt(0);
      });
      Future.delayed(const Duration(milliseconds: 2600), () {
        if (!mounted) return;
        _refresh(() => _shownCards.remove(revealed));
      });
    } else {
      AudioService.instance.playSfx('play', volume: 0.5);
    }

    // 被弃置 / 被拿走的席位提示：暗紫「牌被弃置」、青色「被拿走 1 张」
    _suppressFlowUntil[ownerId] = DateTime.now().add(const Duration(milliseconds: 700));
    _spawnSeatFloat(
        ownerName,
        gained
            ? '被拿走 1 张'
            : (shownOnly ? '展示手牌' : '牌被弃置'),
        gained
            ? const Color(0xFF26C6DA)
            : (shownOnly ? const Color(0xFFFFB74D) : const Color(0xFF7E57C2)));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final from = _stageCenterOf(_seatKeyOf(ownerId));
      if (from == null) return;
      // 终点：拿到牌的人（就是发起者）→ 自己就飞向手牌区，别人就飞向他的席位；
      // 被弃置的牌则飞向弃牌堆。
      Offset? to;
      if (gained) {
        to = actorId == me ? _stageCenterOf(_handKey) : _stageCenterOf(_seatKeyOf(actorId));
        to ??= _deckCenter();
      } else if (shownOnly) {
        to = _stageCenterOf(_centerKey);
      }
      _spawnFlight(
        fromPos: from,
        toPos: to,
        dest: gained ? 'hand' : (shownOnly ? 'center' : 'deck'),
        typeKey: faceUp && CardFace.hasArt(typeKey) ? typeKey : null,
        suitSymbol: faceUp ? _suitSymbolOf(suitKey) : '',
        points: faceUp ? point : '',
        isRed: suitKey == 'HEART' || suitKey == 'DIAMOND',
        width: 80,
        height: 112,
        arc: 40,
      );
    });
  }


  /// 点击技能按钮：统一切到下一帧执行，避免鼠标悬停回调与 setState 在同一帧设备更新周期内冲突
  /// （Flutter Windows 桌面端 mouse_tracker 的 !_debugDuringDeviceUpdate 断言）。
  void _deferSkillAction(VoidCallback action) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      action();
    });
  }

  /// 「纯选目标」技能：点击后不需要选手牌，直接点亮场上合法目标。
  static const Set<String> pureTargetSkills = <String>{'解围', '行殇', '放逐'};

  bool get _isPureSkillTargetMode =>
      _activeSkill != null && pureTargetSkills.contains(_activeSkill);

  /// 纯选目标技能的合法目标判定（客户端预校验，服务端二次校验）。
  String? pureSkillTargetBlock(
    String skill, {
    required bool isMe,
    required bool alive,
    required int handCount,
  }) {
    if (!alive) return '该角色已阵亡';
    switch (skill) {
      case '解围':
        if (isMe) return '【解围】只能对其他角色发动';
        if (_myArmor < 1) return '护甲不足（需 ≥1）';
        if (handCount < 1) return '目标没有手牌';
        return null;
      case '行殇':
        if (_songCount < 2) return '「颂」不足（需 ≥2）';
        return null;
      case '放逐':
        if (isMe) return '【放逐】只能对其他角色发动';
        if (_songCount < 2) return '「颂」不足（需 ≥2）';
        return null;
      default:
        return null;
    }
  }

  /// 点击目标武将卡 → 直接发动纯选目标技能（无需底部【确定】）。
  void onPureSkillTargetTap(String targetId) {
    final String? skill = _activeSkill;
    if (skill == null || !pureTargetSkills.contains(skill)) return;
    _refresh(() {
      _activeSkill = null;
      _selectedIndices.clear();
      _selectedTargetIds.clear();
    });
    switch (skill) {
      case '解围':
        _sendResponse('JIEWEI:$targetId');
        break;
      case '行殇':
        _refresh(() => _xingShangTargetId = targetId);
        _showXingShangCost(targetId);
        break;
      case '放逐':
        _showFangZhuCost(targetId);
        break;
      default:
        break;
    }
  }

  void _onSkillTap(String name) {
    if (name == '扬威') {
      _sendResponse('YANGWEI');
      return;
    }
    if (name == '乱武') {
      _sendResponse('LUANWU');
      return;
    }
    if (name == '清正') {
      _pickSuit();
      return;
    }
    if (name == '颂') {
      _pickSongCost();
      return;
    }
    if (name == '篡权') {
      _pickCuanQuanAura();
      return;
    }
    if (name == '成务') {
      _pickChengWuType();
      return;
    }
    // 纯选目标技能：不进入手牌选牌，直接点亮场上合法目标
    if (pureTargetSkills.contains(name)) {
      _refresh(() {
        _activeSkill = _activeSkill == name ? null : name;
        _conversionOption = 0;
        _selectedIndices.clear();
        _selectedTargetIds.clear();
        _isZhangBaMode = false;
        _isRenDeMode = false;
        _isZhiHengMode = false;
        _isChuHaiMode = false;
      });
      return;
    }
    _refresh(() {
      _activeSkill = _activeSkill == name ? null : name;
      // 进入转化模式时回到默认声明（殺）
      _conversionOption = 0;
      _selectedIndices.clear();
      _selectedTargetIds.clear();
      _isZhangBaMode = false;
      _isRenDeMode = false;
      _isZhiHengMode = false;
      _isChuHaiMode = false;
    });
  }

  void _pickSuit() {
    const suits = ['♠ 黑桃', '♥ 红桃', '♣ 草花', '♦ 方片'];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF23242E),
        title: const Text('【清正】选择一种花色',
            style: TextStyle(color: Colors.amberAccent, fontSize: 15, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(suits.length, (i) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF343748)),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _refresh(() {
                      _skillParam = '$i';
                      _activeSkill = '清正';
                      _selectedIndices.clear();
                      _selectedTargetIds.clear();
                    });
                  },
                  child: Text(suits[i], style: const TextStyle(color: Colors.white)),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  /// 【篡权】：选择要开启的全局光环。
  void _pickCuanQuanAura() {
    const options = <List<String>>[
      ['0', '① 专政：全员体力调为 1、清空护盾；除司马昭外使用锦囊需额外弃一张手牌'],
      ['1', '② 群起：全员体力上限调为 1 并获得等量护盾；全场所有伤害 +1'],
    ];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF23242E),
        title: const Text('【篡权】开启哪一种光环？',
            style: TextStyle(
                color: Colors.amberAccent, fontSize: 15, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(options.length, (i) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: SizedBox(
                width: 420,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF343748),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _refresh(() {
                      _skillParam = options[i][0];
                      _activeSkill = '篡权';
                      _selectedIndices.clear();
                      _selectedTargetIds.clear();
                    });
                  },
                  child: Text(options[i][1],
                      style: const TextStyle(color: Colors.white, fontSize: 12.5)),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  /// 【成务】：先看武将牌上的扣置牌（可指定消耗哪一张），再选择当作哪一种伤害牌使用。
  void _pickChengWuType() {
    const types = <List<String>>[
      ['SHA', '普通【杀】'],
      ['FIRE_SHA', '【火杀】'],
      ['THUNDER_SHA', '【雷杀】'],
      ['DUEL', '【决斗】'],
      ['HUO_GONG', '【火攻】'],
      ['NAN_MAN_RU_QIN', '【南蛮入侵】（群体，无需指定目标）'],
      ['WAN_JIAN_QI_FA', '【万箭齐发】（群体，无需指定目标）'],
    ];
    final exiled = _exiledCards;
    int? picked = exiled.isEmpty ? null : exiled.first.cardId;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF23242E),
          title: const Text('【成务】动用武将牌上的扣置牌',
              style: TextStyle(
                  color: Colors.amberAccent, fontSize: 15, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exiled.isEmpty
                      ? '武将牌上没有扣置牌，无法发动【成务】。'
                      : '扣置于武将牌上的牌（点击选中要消耗的那张）：',
                  style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                ),
                if (exiled.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 10),
                    child: SizedBox(
                      height: 96,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: exiled.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final ec = exiled[i];
                          final bool on = picked == ec.cardId;
                          return GestureDetector(
                            onTap: () => setDialogState(() => picked = ec.cardId),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: on ? Colors.amber : Colors.transparent,
                                    width: 2),
                                boxShadow: on
                                    ? [
                                        const BoxShadow(
                                            color: Color(0x66FFC107),
                                            blurRadius: 12,
                                            spreadRadius: 1)
                                      ]
                                    : null,
                              ),
                              child: CardFace(
                                typeKey: ec.typeKey,
                                name: ec.name,
                                suitSymbol: _suitSymbolOf(ec.suitKey),
                                points: ec.point,
                                isRed: ec.suitKey == 'HEART' || ec.suitKey == 'DIAMOND',
                                index: i + 1,
                                showIndex: false,
                                width: 68,
                                height: 96,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                const Text('当作哪一种伤害牌使用？',
                    style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 250),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(types.length, (i) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: exiled.isEmpty
                                  ? null
                                  : () {
                                      Navigator.of(ctx).pop();
                                      _refresh(() {
                                        _skillParam = types[i][0];
                                        _chengWuCardId = picked;
                                        _activeSkill = '成务';
                                        _selectedIndices.clear();
                                        _selectedTargetIds.clear();
                                      });
                                    },
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF343748),
                                  disabledBackgroundColor: const Color(0xFF2A2A33)),
                              child: Text(types[i][1],
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 12.5)),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _pickSongCost() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF23242E),
        title: const Text('【颂】移去多少个标记？',
            style: TextStyle(color: Colors.amberAccent, fontSize: 15, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF343748)),
              onPressed: () {
                Navigator.of(ctx).pop();
                _refresh(() {
                  _skillParam = '2';
                  _activeSkill = '颂';
                  _selectedTargetIds.clear();
                });
              },
              child: const Text('2 个【颂】→ 令一名角色摸三张牌',
                  style: TextStyle(color: Colors.white)),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF343748)),
              onPressed: () {
                Navigator.of(ctx).pop();
                _refresh(() {
                  _skillParam = '3';
                  _activeSkill = '颂';
                  _selectedTargetIds.clear();
                });
              },
              child: const Text('3 个【颂】→ 令一名角色回复 1 点体力',
                  style: TextStyle(color: Colors.white)),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF343748)),
              onPressed: () {
                Navigator.of(ctx).pop();
                _pickZhuiSiTarget();
              },
              child: const Text('4 个【颂】→ 追思一名已阵亡角色的技能',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  /// 【颂·4个】追思：只能选择已阵亡的角色，追思其技能并失去【行殇】
  void _pickZhuiSiTarget() {
    final dead = _opponents.where((o) => !o.alive).toList();
    if (dead.isEmpty) {
      _showToast('【追思】当前没有已阵亡的角色可以追思');
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF23242E),
        title: const Text('【追思】选择一名已阵亡的角色',
            style: TextStyle(
                color: Colors.amberAccent,
                fontSize: 15,
                fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final o in dead)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF343748)),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _sendResponse('SONG:4:${o.id}');
                    },
                    child: Text(
                        '${o.hero.isNotEmpty ? o.hero : o.name}（已阵亡）',
                        style: const TextStyle(color: Colors.white)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _flash(String text, Color color) {
    // 五谷丰登选牌台在场时，中央大字会盖住展台 —— 改为在对应席位飘字
    if (_wuguVisible) {
      _spawnSeatFloat('', text, color);
      return;
    }
    _refresh(() {
      _flashText = text;
      _flashColor = color;
      _flashSeq++;
    });
    Timer(const Duration(milliseconds: 1100), () {
      if (mounted) _refresh(() => _flashText = null);
    });
  }

  // ==================== 【五谷丰登】共享选牌台 ====================

  /// 解析服务端下发的牌池：`pickerId#pickerName#ASK|PICK|SKIP|END#items`
  /// items 里 `t|主人|描述|typeKey|suitKey|point` 是已被拿走的牌，
  /// `idx=描述|typeKey|suitKey|point` 是还留在池里的牌。
  void _handleWuGuPool(String data) {
    final hash = data.split('#');
    if (hash.length < 4) return;
    final pickerId = hash[0].trim();
    final pickerName = hash[1].trim();
    final action = hash[2].trim();
    final items = hash.sublist(3).join('#');

    final takenTokens = <List<String>>[];
    final avail = <WuGuSlot>[];
    if (items.isNotEmpty) {
      for (final raw in items.split(';')) {
        if (raw.isEmpty) continue;
        if (raw.startsWith('t|')) {
          final seg = raw.split('|');
          if (seg.length >= 6) takenTokens.add(seg);
          continue;
        }
        final eq = raw.indexOf('=');
        if (eq <= 0) continue;
        final idx = int.tryParse(raw.substring(0, eq).trim());
        final seg = raw.substring(eq + 1).split('|');
        if (idx == null || seg.length < 4) continue;
        avail.add(WuGuSlot(
          idx: idx,
          desc: seg[0],
          typeKey: seg[1],
          suitKey: seg[2],
          point: seg[3],
        ));
      }
    }

    final prev = List<WuGuSlot>.of(_wuguSlots);
    // 服务端每次下发的 items 已经是「全部已拿走(t|) + 池内剩余(idx=)」的完整快照，
    // 因此展台必须按本次下发**重建**：在上一轮结果上继续叠加会让旧格位残留、
    // 同名牌被再追加一份，表现为「五谷丰登显示重复」。
    final next = <WuGuSlot>[];
    for (final t in takenTokens) {
      next.add(WuGuSlot(
        desc: t[2],
        typeKey: t[3],
        suitKey: t[4],
        point: t[5],
        owner: t[1],
      ));
    }
    next.addAll(avail);

    // 同名牌可能有多张：按「指纹 + 第几次出现」复用上一轮的 keyId，
    // 既保证 Key 唯一，又让牌不会因为重建而换位（飞牌起点仍然正确）。
    final Map<String, List<String>> prevKeysBySig = <String, List<String>>{};
    for (final s in prev) {
      prevKeysBySig.putIfAbsent(s.signature, () => <String>[]).add(s.keyId);
    }
    final Map<String, int> sigOccur = <String, int>{};
    for (var i = 0; i < next.length; i++) {
      final sig = next[i].signature;
      final n = sigOccur[sig] = (sigOccur[sig] ?? -1) + 1;
      final reused = prevKeysBySig[sig];
      final key = (reused != null && n < reused.length && reused[n].isNotEmpty)
          ? reused[n]
          : 'wugu-${_wuguSlotSeq++}';
      next[i] = next[i].copyWith(keyId: key);
    }
    for (final s in next) {
      _wuguSlotKeys.putIfAbsent(s.uniqueKey, () => GlobalKey());
    }

    // 找出这一轮刚被拿走的牌 → 播飞牌 + 席位飘字
    final newlyTaken = <WuGuSlot>[];
    for (final s in next) {
      if (!s.taken) continue;
      bool wasFree = false;
      for (final p in prev) {
        if (p.signature == s.signature && !p.taken) {
          wasFree = true;
          break;
        }
      }
      if (wasFree) newlyTaken.add(s);
    }

    _wuguCloseTimer?.cancel();
    _refresh(() {
      _wuguSlots = next;
      _wuguPickerId = pickerId;
      _wuguPickerName = pickerName;
      _wuguPhase = action;
    });

    if (action == 'PICK') {
      for (final s in newlyTaken) {
        _flyWuGuPick(s, pickerName);
      }
    }
    if (action == 'END') {
      // 全员选完后延迟 0.8s 自动收起
      _wuguCloseTimer = Timer(const Duration(milliseconds: 800), () {
        if (!mounted) return;
        _refresh(() {
          _wuguSlots = const [];
          _wuguPhase = '';
          _wuguPickerId = '';
          _wuguPickerName = '';
        });
      });
    }
  }

  void _onWuGuPick(WuGuSlot slot) {
    if (slot.idx == null) return;
    _sendResponse('${slot.idx}');
  }

  /// 被拿走的那张牌：从展台原位飞向拿牌者的席位，并在其席位飘「获得【X】」
  void _flyWuGuPick(WuGuSlot slot, String ownerName) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final from = _stageCenterOf(_wuguSlotKeys[slot.uniqueKey] ?? _centerKey) ??
          _stageCenterOf(_centerKey);
      final ownerId = _findPlayerIdByName(ownerName);
      final seatKey = ownerId == null ? null : _seatKeys[ownerId];
      final to = seatKey == null ? null : _stageCenterOf(seatKey);
      if (from != null) {
        _spawnFlight(
          fromPos: from,
          toPos: to,
          dest: 'seat',
          typeKey: slot.typeKey,
          name: slot.desc,
          suitSymbol: WuGuSlot.suitSymbol(slot.suitKey),
          points: slot.point,
          isRed: slot.isRed,
          width: 74,
          height: 104,
          arc: 42,
        );
      }
      // 五谷丰登是「亮牌 + 选牌」，不是出牌：只播轻音，不播卡牌语音
      AudioService.instance.playSfx('draw', volume: 0.5);
      if (ownerName.isNotEmpty) {
        _spawnSeatFloat(ownerName, '获得【${slot.desc}】', const Color(0xFFFFD54F));
      }
    });
  }

  Widget _buildWuGuStageLayer() {
    if (!_wuguVisible) return const SizedBox.shrink();
    // 展台上移到牌桌中上部，底部约 330px 全部让给手牌区与操作栏，
    // 这样五谷期间弹【无懈可击】询问时，玩家仍能点手牌并按【确定】。
    return Positioned.fill(
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(child: ColoredBox(color: Color(0x2A000000))),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 44,
            // 与底部区域（提示栏 + 手牌区，约 27% 屏高）之间保留 12px 安全间距
            bottom: MediaQuery.sizeOf(context).height * 0.27 + 12,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 8),
                child: WuGuStage(
                  slots: _wuguSlots,
                  statusText: _wuguStatusText,
                  canPick: _wuguCanPick,
                  slotKeys: _wuguSlotKeys,
                  onPick: _onWuGuPick,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 烈弓③：谋黄忠发动烈弓后，目标身上挂着「烈弓封锁」标记（说明里列出被封锁的花色符号），
  /// 该花色的牌在本次【杀】结算期间不能用来响应（这里只做置灰，服务端同样拦截）。
  bool _lieGongBlockedSuit(CardModel card) {
    final String sym = card.suitSymbol;
    if (sym.isEmpty) return false;
    for (final m in _myMarks) {
      if (m.name == '烈弓封锁' && m.desc.contains(sym)) return true;
    }
    return false;
  }

  /// 判断这张牌现在能不能用：不能用的一律置暗（响应阶段看能不能响应，出牌阶段看次数/条件）。
  bool _isCardPlayableNow(CardModel card) {
    // 纯选目标技能（解围/行殇/放逐）：只需点目标武将卡，手牌一律不可选
    if (_isPureSkillTargetMode) return false;
    // 【无懈可击】并发询问：只有【无懈可击】亮起可选，其余手牌压暗禁点
    if (_wuxieAskId != null) {
      return card.typeKey.toUpperCase() == 'WU_XIE_KE_JI';
    }
    // 【火攻】第二步：只有与展示牌同花色的手牌可选，其余压暗禁点
    if (_huoGongDiscardSuit != null) {
      return card.suitKey.toUpperCase() == _huoGongDiscardSuit!.toUpperCase();
    }
    // 弃牌阶段：所有手牌都能选（不要再把牌置暗）
    if (_isDiscardPhase) return true;
    // 烈弓③：被封锁花色的牌不能用来响应【杀】（含【闪】与各类转化响应）
    if (_isResponding &&
        _askPrompt != null &&
        (_askPrompt!.contains('【闪】') || _promptAsksSha(_askPrompt!)) &&
        _lieGongBlockedSuit(card)) {
      return false;
    }
    final prompt = _askPrompt;
    final bool isSha = card.typeKey == 'SHA' ||
        card.typeKey == 'FIRE_SHA' ||
        card.typeKey == 'THUNDER_SHA';

    // 选了主动技以后可以用任意牌当技能消耗（或由技能做转化），不做置暗
    if (_activeSkill != null) {
      // 【龙胆】只亮可转化的基本牌：常规只亮【闪】（当普通【杀】），积著强化后亮全部基本牌
      if (_activeSkill == '龙胆' && !_inResponseAsk) {
        if (_longDanUpgraded) {
          const basic = {'SHA', 'FIRE_SHA', 'THUNDER_SHA', 'SHAN', 'TAO', 'JIU'};
          return basic.contains(card.typeKey);
        }
        return card.typeKey == 'SHAN';
      }
      if (_isResponding) {
        if (prompt != null && prompt.contains('【闪】') && !prompt.contains('视为【杀】')) {
          // 武圣/龙胆/倾国 之类可以把某些牌当闪用
          if (_activeSkill == '武圣') return true;
          if (_activeSkill == '龙胆') {
            // 求【闪】：真【闪】本来就能直接打出（不走技能）；
            // 龙胆模式下只亮「可转化的源牌」—— 常规为【杀】类，积著强化为除【闪】外的基本牌。
            if (card.typeKey.toUpperCase() == 'SHAN') return false;
            if (_chargeCount < 1) return false;
            if (_longDanUpgraded) {
              const basic = {'SHA', 'FIRE_SHA', 'THUNDER_SHA', 'TAO', 'JIU'};
              return basic.contains(card.typeKey.toUpperCase());
            }
            return isSha;
          }
          if (_activeSkill == '倾国') return true;
          return card.typeKey == 'SHAN';
        }
        if (prompt != null && _promptAsksSha(prompt)) {
          if (isSha) return true;
          if (_activeSkill == '武圣') return true;
          if (_activeSkill == '龙胆') {
            // 求【杀】：真【杀】本来就能直接打出（上一行已 return true）；
            // 龙胆模式下只亮可转化的源牌 —— 常规为【闪】，积著强化为除杀类外的基本牌。
            if (_chargeCount < 1) return false;
            if (_longDanUpgraded) {
              const basic = {'SHAN', 'TAO', 'JIU'};
              return basic.contains(card.typeKey.toUpperCase());
            }
            return card.typeKey == 'SHAN';
          }
          return false;
        }
      }
      return true;
    }

    if (_isResponding && prompt != null && prompt.isNotEmpty) {
      // 「打出/使用一张【闪】」
      if (prompt.contains('【闪】') && !prompt.contains('视为【杀】')) {
        if (card.typeKey == 'SHAN') return true;
        // 龙胆：杀可当闪
        return isSha && _skills.any((s) => s.name == '龙胆');
      }
      // 「打出/使用【杀】」
      if (_promptAsksSha(prompt)) {
        if (isSha) return true;
        // 龙胆：闪可当杀
        if (card.typeKey == 'SHAN' && _skills.any((s) => s.name == '龙胆')) return true;
        return false;
      }
      // 「使用【桃】/【酒】」
      if (prompt.contains('【桃】')) {
        return card.typeKey == 'TAO' || (card.typeKey == 'JIU' && prompt.contains('【酒】'));
      }
      // 「使用【无懈可击】」
      if (prompt.contains('【无懈可击】')) {
        return card.typeKey == 'WU_XIE_KE_JI';
      }
      return true;
    }

    // ---- 自己出牌阶段：不能用的牌直接暗下去 ----
    if (!_isMyTurn) return true;
    if (card.typeKey == 'SHAN' || card.typeKey == 'WU_XIE_KE_JI') return false;
    if (card.typeKey == 'TAO') return _hp < _maxHp;
    if (isSha) return _shaLeft > 0;
    if (card.typeKey == 'JIU') return _shaLeft > 0 || _hp < _maxHp;
    return true;
  }

  /// 服务端「要求打出一张【杀】」的提示措辞不统一，统一交给 prompt_rules 判定（D1）
  bool _promptAsksSha(String prompt) => promptAsksSha(prompt);

  /// 出牌阶段剩余可出杀次数（从服务端提示里取，解析失败当作无限）
  int get _shaLeft => _shaLeftFromPrompt();

  /// 从出牌阶段提示里取「剩余可出杀」
  int _shaLeftFromPrompt() {
    final p = _askPrompt;
    if (p == null) return 99;
    if (p.contains('剩余可出杀:无限')) return 99;
    final m = RegExp(r'剩余可出杀:(\d+)').firstMatch(p);
    return m == null ? 99 : (int.tryParse(m.group(1)!) ?? 99);
  }

  /// 牌桌内的古风选项面板：以牌桌 Stack 顶层叠加层呈现，
  /// 不新建路由、不做过渡动画，点击技能即同一帧出现（零延迟瞬开）。
  /// 开关只让 _choiceLayer 这一个通知器变化，牌桌底面（席位/结算台/手牌）零重建。
  void _openChoice({
    required String title,
    required List<AncientChoiceOption> options,
    required ValueChanged<String> onPick,
    VoidCallback? onCancel,
    String? hint,
    bool twoColumn = false,
  }) {
    _choiceLayer.value = AncientChoiceOverlay.layer(
      title: title,
      options: options,
      twoColumn: twoColumn,
      hint: hint,
      onPick: (k) {
        _choiceLayer.value = null;
        onPick(k);
      },
      onCancel: onCancel == null
          ? null
          : () {
              _choiceLayer.value = null;
              onCancel();
            },
    );
  }

  /// 长按技能按钮：显示技能详情与当前是否可以发动。
  /// 【行殇】消耗「颂」的古风面板（2/3/4 枚，标记不足自动加锁）。
  void _showXingShangCost(String targetId) {
    final song = _songCount;
    final targetName = _playerNameById(targetId) ?? '该角色';
    final targetMaxHp = _playerMaxHpById(targetId) ?? 9;
    _openChoice(
      title: '行殇',
      hint: '当前「颂」$song / 9 —— 为目标「$targetName」消耗标记',
      options: [
        AncientChoiceOption(
          key: '2',
          label: '令其选择：摸 3 张牌，或复原武将牌',
          cost: '2 颂',
          locked: song < 2,
        ),
        AncientChoiceOption(
          key: '3',
          label: '令其回复 1 点体力并 +1 体力上限，随机恢复一个被废除的装备栏',
          cost: '3 颂',
          locked: song < 3 || targetMaxHp > 9,
        ),
        AncientChoiceOption(
          key: '4',
          label: '追思一名已阵亡角色，获得其全部技能（之后失去【行殇】【放逐】【颂威】）',
          cost: '4 颂',
          locked: song < 4,
        ),
      ],
      onPick: (v) {
        if (v == '4') {
          // 追思：记住目标，等服务端下发已阵亡角色池（XINGSHANG_POOL）
          _xingShangTargetId = targetId;
          _refresh(() {
            _activeSkill = null;
            _selectedTargetIds.clear();
          });
          _sendResponse('XINGSHANG:$targetId:4');
          return;
        }
        _refresh(() {
          _activeSkill = null;
          _selectedTargetIds.clear();
        });
        _sendResponse('XINGSHANG:$targetId:$v');
      },
      onCancel: () => _refresh(() => _activeSkill = null),
    );
  }

  /// 【放逐】消耗「颂」的双列竹简面板（2/4/6/8 枚，6/8 还需再选一项）。
  void _showFangZhuCost(String targetId) {
    final song = _songCount;
    final targetName = _playerNameById(targetId) ?? '该角色';
    _openChoice(
      title: '放逐',
      twoColumn: true,
      hint: '当前「颂」$song / 9 —— 对「$targetName」发动，直到其下回合结束',
      options: [
        AncientChoiceOption(
          key: '2',
          label: '其不能使用除基本牌以外的手牌',
          cost: '2 颂',
          locked: song < 2,
        ),
        AncientChoiceOption(
          key: '4',
          label: '其不可响应另一名角色使用的牌',
          cost: '4 颂',
          locked: song < 4,
        ),
        AncientChoiceOption(
          key: '6',
          label: '其武将技能失效，或其不能使用锦囊牌以外的手牌',
          cost: '6 颂',
          locked: song < 6,
        ),
        AncientChoiceOption(
          key: '8',
          label: '令其翻面，或其不能使用除装备牌以外的手牌',
          cost: '8 颂',
          locked: song < 8,
        ),
      ],
      onPick: (v) {
        if (v == '6' || v == '8') {
          final isSix = v == '6';
          _openChoice(
            title: '放逐',
            hint: '消耗 ${v} 枚「颂」，请选择具体效果',
            options: [
              AncientChoiceOption(
                key: '1',
                label: isSix ? '其武将技能失效' : '令其翻面',
                cost: '$v 颂',
              ),
              AncientChoiceOption(
                key: '2',
                label: isSix ? '其不能使用锦囊牌以外的手牌' : '其不能使用除装备牌以外的手牌',
                cost: '$v 颂',
              ),
            ],
            onPick: (sub) {
              _refresh(() {
                _activeSkill = null;
                _selectedTargetIds.clear();
              });
              _sendResponse('FANGZHU:$targetId:$v:$sub');
            },
            onCancel: () => _refresh(() => _activeSkill = null),
          );
          return;
        }
        _refresh(() {
          _activeSkill = null;
          _selectedTargetIds.clear();
        });
        _sendResponse('FANGZHU:$targetId:$v');
      },
      onCancel: () => _refresh(() => _activeSkill = null),
    );
  }

  /// 追思：已阵亡角色池（`playerId|玩家名|武将名;...`），选一名复制其技能。
  void _handleXingShangPool(String data) {
    final target = _xingShangTargetId;
    final items = data.split(';').where((s) => s.trim().isNotEmpty).toList();
    if (items.isEmpty) {
      _showToast('没有可以被追思的已阵亡角色（每名角色每局仅能追思一次）');
      _refresh(() => _xingShangTargetId = null);
      return;
    }
    final options = <AncientChoiceOption>[];
    for (final it in items) {
      final seg = it.split('|');
      final heroName = seg.length > 2 ? seg[2].trim() : seg.last.trim();
      final playerName = seg.length > 1 ? seg[1].trim() : '';
      options.add(AncientChoiceOption(
        key: heroName,
        label: heroName,
        cost: playerName.isEmpty ? null : playerName,
      ));
    }
    _openChoice(
      title: '行殇 · 追思',
      twoColumn: true,
      hint: '选择一名从未被追思过的已阵亡角色，获得其全部技能（不含主公技）',
      options: options,
      onPick: (heroName) {
        if (target != null) _sendResponse('XINGSHANG:$target:4:$heroName');
        _refresh(() => _xingShangTargetId = null);
      },
      onCancel: () => _refresh(() => _xingShangTargetId = null),
    );
  }

  /// 按 id 找对手席位名字（含自己）。
  String? _playerNameById(String id) {
    if (id == widget.playerId) return _heroName.isEmpty ? '你' : _heroName;
    for (final o in _opponents) {
      if (o.id == id) return o.name;
    }
    return null;
  }

  /// 按 id 找体力上限（对手用 maxHp，自己用 _maxHp）。
  int? _playerMaxHpById(String id) {
    if (id == widget.playerId) return _maxHp;
    for (final o in _opponents) {
      if (o.id == id) return o.maxHp;
    }
    return null;
  }

  void _showSkillDesc(SkillModel sk) {
    final typeLabel = switch (sk.type) {
      'ACTIVE' => '主动技',
      'TRIGGER' => '触发技',
      'LIMITED' => '限定技',
      _ => '锁定技',
    };
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF2B2118),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFFFFD54F), width: 1.2)),
        title: Row(
          children: [
            Text(sk.name,
                style: const TextStyle(
                    color: Color(0xFFFFD54F),
                    fontWeight: FontWeight.w900,
                    fontSize: 19)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0x33FFD54F),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: const Color(0x66FFD54F)),
              ),
              child: Text(typeLabel,
                  style: const TextStyle(fontSize: 11, color: Color(0xFFFFE082))),
            ),
            const Spacer(),
            Text(sk.usable ? '可以发动' : '本回合已发动',
                style: TextStyle(
                    fontSize: 11.5,
                    color: sk.usable ? Colors.greenAccent : Colors.white38)),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: Text(sk.desc.isEmpty ? '（暂无描述）' : sk.desc,
              style: const TextStyle(
                  color: Colors.white, fontSize: 13.5, height: 1.6)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  /// 长按对手武将牌：查看其技能（含被动/锁定技）
  void _showOpponentSkills(OpponentModel o) {
    final skills = _oppSkills[o.id] ?? const <SkillModel>[];
    _showSkillListDialog(
      title: o.hero.isNotEmpty ? o.hero : o.name,
      subtitle: '${o.name} 的技能',
      skills: skills,
    );
  }

  /// 技能总览弹窗：所有技能（含被动/锁定技）都可在这里读到完整描述
  void _showSkillListDialog({
    required String title,
    required String subtitle,
    required List<SkillModel> skills,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF2B2118),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFFFFD54F), width: 1.2)),
        title: Row(children: [
          const Icon(Icons.auto_awesome, color: Color(0xFFFFD54F), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(title,
                style: const TextStyle(
                    color: Color(0xFFFFD54F), fontWeight: FontWeight.w900, fontSize: 19)),
          ),
          Text(subtitle, style: const TextStyle(color: Colors.white38, fontSize: 11.5)),
        ]),
        content: SizedBox(
          width: 460,
          child: skills.isEmpty
              ? const Text('（没有可查看的技能）',
                  style: TextStyle(color: Colors.white54, fontSize: 13))
              : SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final sk in skills)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0x1AFFFFFF),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: sk.isManual
                                    ? const Color(0x66FFD54F)
                                    : Colors.white12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Text(sk.name,
                                    style: TextStyle(
                                        color: sk.isManual
                                            ? const Color(0xFFFFE082)
                                            : Colors.white70,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15)),
                                const SizedBox(width: 8),
                                Container(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: const Color(0x22FFD54F),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: const Color(0x44FFD54F)),
                                  ),
                                  child: Text(sk.typeLabel,
                                      style: const TextStyle(
                                          fontSize: 10.5, color: Color(0xFFFFE082))),
                                ),
                                // 技能品阶标签（普通不显示，避免噪音）
                                if (sk.rarity != SkillRarity.common) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: sk.rarity.deep.withValues(alpha: 0.55),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(
                                          color: sk.rarity.color, width: 1),
                                      boxShadow: sk.rarity.glowing
                                          ? [
                                              BoxShadow(
                                                  color: sk.rarity.color
                                                      .withValues(alpha: 0.5),
                                                  blurRadius: 8)
                                            ]
                                          : null,
                                    ),
                                    child: Text(sk.rarity.label,
                                        style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w900,
                                            color: sk.rarity.highlight)),
                                  ),
                                ],
                                const Spacer(),
                                if (sk.hasCounter)
                                  Text('${sk.remain}/${sk.cap}',
                                      style: const TextStyle(
                                          fontSize: 11, color: Colors.cyanAccent)),
                              ]),
                              const SizedBox(height: 6),
                              Text(sk.desc.isEmpty ? '（暂无描述）' : sk.desc,
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 12.5, height: 1.5)),
                            ],
                          ),
                        ),
                      // 武将插件提供的专属提示（lib/heroes/<武将>/）
                      if (HeroPlugins.noteOf(title) != null)
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0x1A4DD0E1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0x444DD0E1)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.info_outline,
                                  size: 14, color: Color(0xFF80DEEA)),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(HeroPlugins.noteOf(title)!,
                                    style: const TextStyle(
                                        color: Color(0xFFB2EBF2),
                                        fontSize: 12,
                                        height: 1.45)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  void _showBanner(String text) {    _refresh(() {
      _bannerText = text;
      _bannerVisible = true;
    });
    Timer(const Duration(milliseconds: 1400), () {
      if (mounted) _refresh(() => _bannerVisible = false);
    });
  }

  void _showToast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(fontWeight: FontWeight.bold)),
      backgroundColor: Colors.deepOrangeAccent,
      duration: const Duration(seconds: 2),
    ));
  }

  void _sendResponse(String text) {
    _stopCountdown();
    _socket.sendPacket(Packet(command: Command.RESPOND_CARD, senderId: widget.playerId, data: text));
    _refresh(() {
      _askPrompt = null;
      _isResponding = false;
      _selectedIndices.clear();
      _selectedTargetIds.clear();
      _isZhangBaMode = false;
      _isRenDeMode = false;
      _isZhiHengMode = false;
      _isChuHaiMode = false;
      _activeSkill = null;
      _skillParam = null;
      _chengWuCardId = null;
      _huoGongDiscardSuit = null;
      _huoGongShown = null;
      _huoGongExposeMine = false;
      _isDiscardPhase = false;
      _discardRequired = null;
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }


  /// 当前询问是否只需要指定目标（不需要选牌）
  bool get _isTargetOnlyPrompt {
    if (_askPrompt != null && _askPrompt!.contains('【选择目标】')) return true;
    const targetOnlySkills = {'解围', '雷击', '清正', '颂', '明策'};
    return _activeSkill != null && targetOnlySkills.contains(_activeSkill);
  }



}
