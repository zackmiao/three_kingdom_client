// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_brace_in_string_interps
part of '../game_room_screen.dart';

extension _GameRoomStateExt on _GameRoomScreenState {
  /// 背景音乐：自己 1 血时切「鏖战」，其余时候用「经典」
  void _syncBgm() {
    if (_isDead) return;
    AudioService.instance.playBgm(_hp <= 1 ? 'fierce' : 'classic');
  }

  void _startCountdown() {
    // 测试模式：服务端下发 TIMEOUT:0，表示完全不限时。倒计时与自动收起都不启动。
    if (_timeoutSeconds <= 0) {
      _countdownTimer?.cancel();
      _countdownTimer = null;
      _refresh(() {
        _countdownTotal = 0;
        _secondsLeft = 0;
      });
      return;
    }
    // 无懈可击是并发询问，服务端只等 5 秒，倒计时要与之一致
    final total = (_askPrompt != null && _askPrompt!.contains("无懈可击")) ? 5 : _timeoutSeconds;
    _refresh(() {
      _countdownTotal = total;
      _secondsLeft = total;
    });
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      // 只更新倒计时通知器：不触发整张牌桌/手牌重建
      final int next = _secondsLeft - 1;
      _secondsLeft = next < 0 ? 0 : next;
      if (next <= 0) {
        timer.cancel();
        // 超时由服务端自动 PASS，这里只收起界面
        _refresh(() {
          _askPrompt = null;
          _isResponding = false;
          _selectedIndices.clear();
          _selectedTargetIds.clear();
        });
      }
    });
  }

  void _stopCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    if (mounted) _refresh(() => _secondsLeft = 0);
  }

  void _showGameOverDialog(String detail) {
    if (_gameOverShown) return;
    _gameOverShown = true;
    _refresh(() {
      _askPrompt = null;
      _isResponding = false;
    });
    GlobalOverlays.instance.push<void>(
      (ctx) => OverlayShell(
        title: '对局结算',
        subtitle: '本局已结束',
        width: 640,
        height: 460,
        child: SingleChildScrollView(
          child: Text(
            detail,
            style: const TextStyle(
                color: kOverlayText, fontSize: 15, height: 1.5),
          ),
        ),
        actions: <Widget>[
          OverlayButton(
            label: '退出到大厅',
            onTap: () {
              GlobalOverlays.instance.pop<void>();
              _safeExitToLobby();
            },
          ),
          OverlayButton(
            label: '返回房间',
            primary: true,
            onTap: () {
              GlobalOverlays.instance.pop<void>();
              _backToRoom();
            },
          ),
        ],
      ),
      barrierDismissible: false,
      name: 'game:over',
    );
  }

  void _backToRoom() {
    if (_leaving) return;
    final raw = _latestRoomRaw;
    if (raw == null) {
      _safeExitToLobby();
      return;
    }
    _leaving = true;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => RoomScreen(
        playerId: widget.playerId,
        playerName: widget.playerName,
        initialRoomRaw: raw,
      ),
    ));
  }

  void _safeExitToLobby() {
    if (_leaving) return;
    _leaving = true;
    _stopCountdown();
    _socket.sendPacket(Packet(command: Command.LEAVE_ROOM, senderId: widget.playerId, data: "SURRENDER"));
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => LobbyScreen(playerId: widget.playerId, playerName: widget.playerName),
      ),
      (route) => false,
    );
  }

  // ==================== 状态解析 ====================

  void _parseBroadcastLog(String log) {
    final audio = AudioService.instance;
    // 拼点三阶段展台（【义争】【谣诼】【除害】【推弑】【筹伐】共用）：
    // 揭牌广播 → 推进到「同步揭牌 → 赢/没赢盖章」；拼点取消广播 → 收起展台。
    final PindianReveal? pindianReveal = parsePindianReveal(log);
    if (pindianReveal != null) {
      PindianStage.instance.applyReveal(pindianReveal);
      return;
    }
    if (log.contains('拼点取消')) {
      PindianStage.instance.cancelRound();
      return;
    }
    // 【决斗】轮流出杀：每次有人打出【杀】，从该玩家席位飞一张【杀】到中央
    final duelPlay = RegExp(r'^(.+?)\s*打出\s*(.+?)继续决斗。').firstMatch(log);
    if (duelPlay != null) {
      final who = duelPlay.group(1)!.trim();
      final label = duelPlay.group(2)!.trim();
      audio.playSfx('play', volume: 0.8);
      _spawnSeatFloat(who, '斩！', const Color(0xFFFFAB40));
      final id = _playerMentioned(who);
      final seatKey = id == null ? null : _seatKeys[id];
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final from = seatKey == null ? null : _stageCenterOf(seatKey);
        _spawnFlight(
          fromPos: from,
          dest: 'center',
          typeKey: _typeKeyOfLabel(label),
          name: label.replaceAll(RegExp(r'【.*?】'), ''),
          width: 72,
          height: 102,
          arc: 40,
        );
      });
    }

    // 防具触发提示：八卦阵 / 仁王盾 / 藤甲 / 白银狮子
    for (final entry in const {
      '【八卦阵】': '八卦阵判定',
      '【仁王盾】': '仁王盾生效',
      '【藤甲】': '藤甲生效',
      '【白银狮子】': '白银狮子',
    }.entries) {
      if (log.contains(entry.key)) {
        final who = _playerMentioned(log);
        audio.playSfx('shield', volume: 0.7);
        if (who != null) {
          _spawnSeatFloat(who, entry.value, const Color(0xFF90CAF9));
        }
        break;
      }
    }

    // 【闪】抵消：中央盖「已抵消」印章，攻击光束同时消散
    // 万箭齐发的「躲过了万箭齐发」在语义上也是抵消，同样盖章（D2）
    if (log.contains('躲避了攻击') || log.contains('躲过了万箭齐发') || log.contains('借助【八卦阵】')) {
      final who = _playerMentioned(log);
      audio.playSfx('shield');
      _refresh(() {
        _dodgedStamp = true;
        _waitingForDodge = false;
        _activeCardTargetIds.clear();
      });
      if (who != null) {
        _spawnSeatFloat(who, '已抵消', const Color(0xFF80DEEA));
      }
      _later(const Duration(milliseconds: 1400), () {
        _refresh(() => _dodgedStamp = false);
      });
    }
    // 义绝：触发时给被保护的角色套一圈金色护体脉冲并飘「义绝·免伤」，同时刷新谋关羽的义绝记录
    if (log.contains('义绝') && log.contains('防止')) {
      final m = RegExp(r'防止了\s*(\S+?)\s*即将进入濒死').firstMatch(log);
      final who = m != null ? m.group(1) : _playerMentioned(log);
      if (who != null && _findPlayerIdByName(who) != null) {
        _spawnBurst(who, const Color(0xFFFFD54F));
        _spawnSeatFloat(who, '义绝·免伤', const Color(0xFFFFD54F));
        audio.playSfx('shield');
      }
    }
    if (log.contains('伤害') || log.contains('防止')) {
      if (_waitingForDodge && mounted) {
        _refresh(() => _waitingForDodge = false);
      }
    }
    // 伤害 / 回复 / 护甲 飘字：落在当事人武将卡头上（找不到人再退回屏幕中央）
    final dmg = RegExp(r'受到\s*(\d+)\s*点(?:传导)?伤害').firstMatch(log);
    if (dmg != null) {
      audio.playSfx('damage');
      // 官方「自残」音效 + 高伤害时的播报（无双 / 癫狂屠戮）
      audio.playHurt();
      final amount = int.tryParse(dmg.group(1) ?? '0') ?? 0;
      // 属性杀音效只在「真实扣血」时播（掉 0 血不会走到这里）：
      //   火焰伤害 → 05/06 火杀；雷电伤害 → 03/04 雷杀；普通伤害 → 01/02 普杀。
      if (log.contains('火焰') || log.contains('火杀') || log.contains('火攻')) {
        audio.playHandle(
            '卡牌音效/${amount >= 2 ? '06【音效】火杀-2' : '05【音效】火杀-1'}.mp3',
            volume: 0.9);
      } else if (log.contains('雷杀') || log.contains('雷电') || log.contains('雷')) {
        audio.playHandle(
            '卡牌音效/${amount >= 2 ? '04【音效】雷杀-2' : '03【音效】雷杀-1'}.mp3',
            volume: 0.9);
      } else if (amount == 1) {
        audio.playHandle('卡牌音效/01【音效】普杀-1.mp3', volume: 0.9);
      } else if (amount >= 2) {
        audio.playHandle('卡牌音效/02【音效】普杀-2.mp3', volume: 0.9);
      }
      // 播报按「单次伤害」判定：==3 → 09 癫狂屠戮；>=4 → 08 无双 万军取首
      if (amount >= 3) AudioService.instance.playBroadcast(damage: amount);
      final who = _playerMentioned(log);
      final color = log.contains('传导') ? const Color(0xFFB39DDB) : Colors.redAccent;
      if (who != null) {
        _flashSeat(who);
        _spawnSeatFloat(who, '-${dmg.group(1)}', color);
        // 属性爆点：火焰（火杀/火攻）橙红爆团，雷电紫蓝，铁索传导淡紫
        if (log.contains('火焰') || log.contains('火攻')) {
          _spawnBurst(who, const Color(0xFFFF6D00));
        } else if (log.contains('雷')) {
          _spawnBurst(who, const Color(0xFF7C4DFF));
        } else if (log.contains('传导')) {
          _spawnBurst(who, const Color(0xFFB39DDB));
        }
      } else {
        _flash('-${dmg.group(1)}', color);
      }
    }
    final heal = RegExp(r'回复\s*(\d+)\s*点体力').firstMatch(log);
    if (heal != null) {
      audio.playSfx('heal');
      // 官方「加血」音效；一次回 2 点以上触发“妙手回春 / 医术高超”播报
      audio.playHandle('卡牌音效/07【音效】加血.mp3', volume: 0.9);
      final healAmount = int.tryParse(heal.group(1) ?? '0') ?? 0;
      if (healAmount >= 2) audio.playBroadcast(heal: healAmount);
      // 濒死救援播报是「❤ A 使用了 桃，为 B 回复 1 点体力」：
      // 飘字与「桃飞回」必须落在被救的 B 身上，而不是施救者 A（D4）
      final rescued = RegExp(r'使用了\s*【?桃】?\s*[，,]?\s*为\s*(\S+?)\s*回复').firstMatch(log);
      final who = rescued != null ? rescued.group(1) : _playerMentioned(log);
      if (who != null) {
        _spawnSeatFloat(who, '+${heal.group(1)}', Colors.greenAccent);
        // 【桃园结义】等群体回血：服务端已按座次逐个结算并留出演出节奏，
        // 这里不再为每人生成【桃】飞牌动画（否则多人同时飞桃，与逐个回血演出冲突、画面杂乱）。
        if (!log.contains('【桃园结义】')) {
          // 治愈光点：从中央结算区飞回被治疗者的武将卡
          final hid = _findPlayerIdByName(who);
          final seatKey = hid == null ? null : _seatKeys[hid];
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _spawnFlight(
              dest: 'seat',
              toPos: seatKey == null ? null : _stageCenterOf(seatKey),
              fromPos: _stageCenterOf(_centerKey),
              typeKey: 'TAO',
              name: '桃',
              width: 60,
              height: 85,
              arc: 26,
            );
          });
        }
      } else {
        _flash('+${heal.group(1)}', Colors.greenAccent);
      }
    }
    // 【桃园结义】轮询到满血角色：灰白「满血跳过」飘字
    final fullHp = RegExp(r'(\S+?)\s*满血跳过').firstMatch(log);
    if (fullHp != null) {
      final who = fullHp.group(1);
      if (who != null && _findPlayerIdByName(who) != null) {
        _spawnSeatFloat(who, '满血跳过', const Color(0xFFBDBDBD));
      }
    }
    final shield = RegExp(r'抵消了\s*(\d+)\s*点伤害').firstMatch(log);
    if (shield != null) {
      audio.playSfx('shield');
      // 按属性播雷盾 / 火盾 / 普通盾破
      audio.playShieldAbsorb(
        nature: log.contains('雷')
            ? 'THUNDER'
            : (log.contains('火焰') || log.contains('火攻') ? 'FIRE' : 'NORMAL'),
      );
      final who = _playerMentioned(log);
      if (who != null) {
        _spawnSeatFloat(who, '🛡${shield.group(1)}', Colors.lightBlueAccent);
      } else {
        _flash('🛡${shield.group(1)}', Colors.lightBlueAccent);
      }
    }
    final armorGain = RegExp(r'获得\s*(\d+)\s*点【护甲】').firstMatch(log);
    if (armorGain != null) {
      audio.playSfx('shield');
      final who = _playerMentioned(log);
      if (who != null) {
        _spawnSeatFloat(who, '+🛡${armorGain.group(1)}', const Color(0xFF64B5F6));
      } else {
        _flash('+🛡${armorGain.group(1)}', const Color(0xFF64B5F6));
      }
    }
    // 护甲吸满全部伤害时服务端文案不含数字（D3），单独给一次视听反馈
    if (log.contains('护甲吸收了全部伤害')) {
      audio.playSfx('shield');
      audio.playShieldAbsorb(broken: true);
      final who = _playerMentioned(log);
      if (who != null) {
        _spawnSeatFloat(who, '护甲抵消', const Color(0xFF4DD0E1));
      } else {
        _flash('护甲抵消', const Color(0xFF4DD0E1));
      }
    }
    // 藤甲「受到火焰伤害 +1」不含「N 点伤害」结构（D5），补一次火焰爆点
    if (log.contains('受到火焰伤害 +1')) {
      final who = _playerMentioned(log);
      if (who != null) {
        _spawnBurst(who, const Color(0xFFFF6D00));
        _spawnSeatFloat(who, '火焰 +1', const Color(0xFFFF9540));
      }
    }
    // 阵亡播报：按本局累计阵亡数递增（一破 → 双连 → …），对应官方「文字播报」素材
    if (log.contains('【角色阵亡】')) {
      _deathBroadcastCount++;
      audio.playBroadcast(kills: _deathBroadcastCount);
    }
    _animateCardFeel(log);

    // 五谷丰登：别人选走了哪张牌（旁观者也能看到「谁拿了什么」）
    final wuguPick = RegExp(r'^(.+?)\s*挑选了\s*(.+?)$').firstMatch(log.trim());
    if (wuguPick != null) {
      final picker = wuguPick.group(1)!.trim();
      final what = wuguPick.group(2)!.trim();
      audio.playSfx('draw', volume: 0.5);
      // 选牌台在场时中央大字会挡住展台，只在席位上方飘字
      if (!_wuguVisible) {
        _flash('$picker 选走了 $what', const Color(0xFFFFC94D));
      }
      _spawnSeatFloat(picker, what, const Color(0xFFFFC94D));
    }

    // 铁索连环重铸：服务端不发 CARD_PLAYED（D8），这里补一张中央牌并标注「重铸」
    if (log.contains('重铸') && log.contains('铁索连环')) {
      final who = _playerMentioned(log) ?? '';
      final recastCard = PlayedCard(
        name: '铁索连环',
        typeKey: 'TIE_SUO_LIAN_HUAN',
        sourceName: who,
        targetNames: const ['重铸'],
      );
      audio.playSfx('play', volume: 0.9);
      _refresh(() {
        _shownCards.add(recastCard);
        while (_shownCards.length > 5) {
          _shownCards.removeAt(0);
        }
      });
      _later(const Duration(milliseconds: 2400), () {
        _refresh(() => _shownCards.remove(recastCard));
      });
    }

    if (log.contains("使用了") || log.contains("打出") || log.contains("装备了")) {
      String? cardName;
      const allCardTypes = [
        "火杀", "雷杀", "杀", "闪", "桃", "酒", "过河拆桥", "顺手牵羊", "无中生有", "决斗",
        "南蛮入侵", "万箭齐发", "桃园结义", "五谷丰登", "火攻", "铁索连环", "兵粮寸断", "乐不思蜀", "闪电",
        "无懈可击",
        "诸葛连弩", "丈八蛇矛", "青釭剑", "贯石斧", "八卦阵", "仁王盾", "白银狮子", "藤甲", "+1马", "-1马"
      ];

      for (final type in allCardTypes) {
        if (log.contains(type)) {
          cardName = type;
          break;
        }
      }

      if (cardName != null) {
        // 提取发起者名字：去掉前缀符号后，截到「对 / 使用了 / 打出 / 装备了」之前
        String srcName = log
            .replaceAll(RegExp(r'^[^【]*?(?=[\u4e00-\u9fa5A-Za-z0-9(（])'), '')
            .split(RegExp(r'\s*(?:对\s|使用了|打出|装备了)'))[0]
            .replaceAll(RegExp(r'^[★⚔🍶📢🏹🌸🌾🔥⛓🈲🛡⚡💀❤🏅⚖🔮🔄☠\s]+'), '')
            .trim();
        List<String> tgNames = [];
        final tgMatch = RegExp(r'对 (.*?) (使用|发起)').firstMatch(log);
        if (tgMatch != null && tgMatch.group(1) != null) {
          tgNames.add(tgMatch.group(1)!.trim());
        }

        _cardDisplayTimer?.cancel();
        final String cardNameStr = cardName;
        // 从播报里解析牌的花色与点数（如「杀【黑桃K】」）
        String? playedSuit;
        String? playedPoints;
        final labelMatch =
            RegExp(r'【(黑桃|红桃|草花|方片)(A|2|3|4|5|6|7|8|9|10|J|Q|K)】').firstMatch(log);
        if (labelMatch != null) {
          playedSuit = switch (labelMatch.group(1)!) {
            '黑桃' => 'SPADE',
            '红桃' => 'HEART',
            '草花' => 'CLUB',
            _ => 'DIAMOND',
          };
          playedPoints = labelMatch.group(2);
        }
        final playedCard = PlayedCard(
          name: cardNameStr,
          typeKey: CardCatalog.typeKeyOfName(cardNameStr),
          sourceName: srcName,
          targetNames: List<String>.from(tgNames),
          suit: playedSuit,
          points: playedPoints,
        );
        // 已经收到服务端的结构化 CARD_PLAYED（含真实牌名/花色/点数）时，不再用播报文本猜牌
        // 窗口从 800ms 收紧到 250ms：响应阶段打出的【闪】/【无懈可击】没有结构化包，
        // 太长的窗口会把它们整段吞掉（D12）
        if (DateTime.now().difference(_lastCardPlayedAt).inMilliseconds < 250) {
          return;
        }
        _lastTextPlayed = playedCard;
        _lastTextPlayedAt = DateTime.now();
        _refresh(() {
          _activeCardTargetNames = tgNames;
          _activeCardSourceId = _findPlayerIdByName(srcName);
          _activeCardTargetIds =
              tgNames.map((n) => _findPlayerIdByName(n)).whereType<String>().toList();
          _shownCards.add(playedCard);
          while (_shownCards.length > 5) {
            _shownCards.removeAt(0);
          }
        });
        // 展示 3.4 秒后移出结算区
        _later(const Duration(milliseconds: 3400), () {
          _refresh(() => _shownCards.remove(playedCard));
        });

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
    }

    // 技能发动：播报「★ X 发动了技能【Y】」时放技能音效 + 语音
    if (log.contains('发动了技能') || log.contains('发动了【')) {
      audio.playSfx('skill');
      audio.playVoice('jineng');
    }
  }

  String _suitSymbolOf(String suitKey) {
    switch (suitKey) {
      case 'SPADE':
        return '♠';
      case 'HEART':
        return '♥';
      case 'CLUB':
        return '♣';
      case 'DIAMOND':
        return '♦';
      default:
        return '';
    }
  }

  String? _findPlayerIdByName(String name) {
    if (name.contains(widget.playerName)) return widget.playerId;
    for (final opp in _opponents) {
      if (name.contains(opp.name)) return opp.id;
    }
    return null;
  }

  /// 播报里出现的角色名（取最先出现的那一个）
  String? _playerMentioned(String log) {
    final candidates = <String>[
      _heroName,
      widget.playerName,
      for (final o in _opponents) o.name,
      for (final o in _opponents) o.hero,
    ].where((s) => s.isNotEmpty && s != '未选将').toSet().toList();
    String? best;
    var bestIdx = 1 << 30;
    for (final c in candidates) {
      final i = log.indexOf(c);
      if (i >= 0 && i < bestIdx) {
        bestIdx = i;
        best = c;
      }
    }
    return best;
  }

  /// 记录一个席位的技能名基线，并把「开局之后新出现」的白名单技能记为衍生技铭牌
  /// （如曹髦【潜龙】动态获得的 清正 / 酒诗 / 放逐 / 决进 —— 只显示技能名）。
  ///
  /// 基线只在该席位第一次同步技能表时建立，所以 曹植 的初始【酒诗】、曹丕 的初始【放逐】
  /// 不会被误当成「后获得」；只有中途新增的技能才会出现在身份徽章正下方。
  void _noteGainedSkills(String seatId, List<SkillModel> list) {
    if (seatId.isEmpty) return;
    final Set<String> names = <String>{
      for (final s in list)
        if (s.name.trim().isNotEmpty) s.name.trim(),
    };
    final Set<String>? base = _skillBaseline[seatId];
    if (base == null) {
      _skillBaseline[seatId] = names;
      return;
    }
    for (final String n in names) {
      if (base.contains(n)) continue;
      if (!TableSeatCard.gainedSkillNames.contains(n)) continue;
      final List<String> tags =
          _gainedSkillTags.putIfAbsent(seatId, () => <String>[]);
      if (!tags.contains(n)) tags.add(n);
    }
  }

  /// 十常侍【党锢】：从技能表反推当前亮出的主 / 副将常侍人名。
  ///
  /// 服务端 SUBHERO 段只带副将名，主将只体现在技能表里（主将技能在前、副将技能在后），
  /// 所以这里按技能顺序提取常侍人名并区分主/副，供牌桌切换将面立绘与双将名。
  void _syncChangShiSeats() {
    _changShiMain.clear();
    _changShiSub.clear();

    bool isChangShiSeat(String seatHero) => seatHero.trim() == '十常侍';

    void apply(String seatId, String seatHero, Iterable<String> skills) {
      if (seatId.isEmpty) return;
      // 只有【十常侍】才有主 / 副常侍：其它武将绝不生成常侍缓存（防止串台）
      if (!isChangShiSeat(seatHero)) return;
      final List<String> persons = changShiPersonsFromSkills(skills);
      if (persons.isEmpty) {
        // 技能表还没下发常侍技能时，仅凭 SUBHERO 段也能亮出副将名
        final String sub = _subHeroes[seatId] ?? '';
        if (sub.isNotEmpty) _changShiSub[seatId] = changShiPersonOf(sub);
        return;
      }
      _changShiMain[seatId] = persons.first;
      if (persons.length > 1) {
        _changShiSub[seatId] = persons[1];
        return;
      }
      final String sub = _subHeroes[seatId] ?? '';
      if (sub.isEmpty) return;
      final String person = changShiPersonOf(sub);
      if (person != persons.first) _changShiSub[seatId] = person;
    }

    apply(widget.playerId, _heroName, _skills.map((s) => s.name));
    for (final o in _opponents) {
      apply(
        o.id,
        o.hero,
        (_oppSkills[o.id] ?? const <SkillModel>[]).map((s) => s.name),
      );
    }
    // 防串台：非十常侍席位残留的 SUBHERO 缓存一律丢弃 —— 单将卡面绝不显示副将。
    if (!isChangShiSeat(_heroName)) _subHeroes.remove(widget.playerId);
    for (final o in _opponents) {
      if (!isChangShiSeat(o.hero)) _subHeroes.remove(o.id);
    }
  }

  /// 让「摸牌 / 弃牌 / 装备」这些播报也飞牌（不只自己，所有人都有）
  void _parseState(String raw) {
    final prevHandCount = _handCards.length;
    final Map<String, int> prevOppHand = {
      for (final o in _opponents) o.id: o.handCount
    };
    final prevWeapon = _weapon;
    final prevArmor = _armor;
    final prevDefHorse = _defHorse;
    final prevOffHorse = _offHorse;
    // 全局光环每次同步都以服务端为准重新下发（没有 AURAS 段即视为已清空）
    _auras = <GlobalAura>[];
    _restingIds.clear();
    _subHeroes.clear();
    _failedMissions = <String>[];
    _extraDefDistance = 0;
    final parts = raw.split('|');
    for (String part in parts) {
      if (part.startsWith('武将:')) {
        final String incoming = part.substring(3).trim();
        // 换将 / 新开一局：旧武将的主副常侍与副将缓存立即作废，避免串到新武将身上
        if (_heroName.isNotEmpty && _heroName != incoming) {
          _subHeroes.clear();
          _changShiMain.clear();
          _changShiSub.clear();
        }
        _heroName = incoming;
      }
      if (part.startsWith('HP:')) {
        final hpParts = part.substring(3).split('/');
        _hp = int.tryParse(hpParts[0]) ?? 4;
        _maxHp = int.tryParse(hpParts.length > 1 ? hpParts[1] : "4") ?? 4;
      }
      if (part.startsWith('DECK:')) _deckInfo = part.substring(5);
      if (part.startsWith('AURAS:')) {
        _auras = GlobalAura.parseList(part.substring(6));
      }
      if (part.startsWith('SKILLS:')) {
        final skStr = part.substring(7);
        _skills = skStr.isEmpty
            ? []
            : skStr.split(';').map((sk) {
                // 新格式：名字#类型#可用性(1/0)#剩余#上限#描述[#品阶] ；兼容旧格式 名字:类型:描述
                if (sk.contains('#')) {
                  final sp = sk.split('#');
                  final hasCounter = sp.length > 5;
                  String rarityKey = '';
                  String descText = '';
                  int sealedRounds = 0;
                  int immuneCooldown = 0;
                  bool lord = false;
                  bool disabled = false;
                  if (hasCounter) {
                    final tail = List<String>.from(sp.sublist(5));
                    // 末尾可选标记位（顺序：品阶之后依次为封印态 / LORD / DISABLED，按 token 逐项剥离）
                    var changed = true;
                    while (changed && tail.isNotEmpty) {
                      changed = false;
                      final token = tail.last;
                      if (token == 'LORD') {
                        lord = true;
                        tail.removeLast();
                        changed = true;
                      } else if (token == 'DISABLED' || token == 'LOCKED') {
                        disabled = true;
                        tail.removeLast();
                        changed = true;
                      } else if (token.startsWith('SEALED:') ||
                          token.startsWith('IMMUNE:')) {
                        tail.removeLast();
                        final value = token.contains(':')
                            ? token.substring(token.indexOf(':') + 1).toUpperCase()
                            : '';
                        if (token.startsWith('SEALED:')) {
                          sealedRounds =
                              value == 'INF' ? -1 : (int.tryParse(value) ?? 0);
                        } else {
                          immuneCooldown = int.tryParse(value) ?? 0;
                        }
                        changed = true;
                      }
                    }
                    if (tail.isNotEmpty && SkillRarity.isKey(tail.last)) {
                      rarityKey = tail.removeLast();
                    }
                    descText = tail.join('#');
                  } else {
                    descText = sp.length > 3 ? sp.sublist(3).join('#') : '';
                  }
                  return SkillModel(
                      name: sp[0],
                      type: sp.length > 1 ? sp[1] : 'PASSIVE',
                      usable: sp.length > 2 ? sp[2] != '0' : true,
                      remain: hasCounter ? (int.tryParse(sp[3]) ?? 0) : 0,
                      cap: hasCounter ? (int.tryParse(sp[4]) ?? 0) : 0,
                      rarity: AdminConfigStore.instance.rarityOf(sp[0]) ??
                          SkillRarity.parse(rarityKey),
                      sealedRounds: sealedRounds,
                      immuneCooldown: immuneCooldown,
                      lord: lord,
                      disabledThisTurn: disabled,
                      desc: descText);
                }
                final sp = sk.split(':');
                return SkillModel(
                    name: sp[0],
                    type: sp.length > 1 ? sp[1] : 'PASSIVE',
                    desc: sp.length > 2 ? sp[2] : '');
              }).toList();
        _noteGainedSkills(widget.playerId, _skills);
      }
      if (part.startsWith('EQUIP:')) {
        final eqStr = part.substring(6);
        _weapon = "无";
        _armor = "无";
        _defHorse = "无";
        _offHorse = "无";
        _equipSuit.clear();
        _equipPoint.clear();
        if (eqStr.isNotEmpty) {
          for (String eq in eqStr.split(',')) {
            final ep = eq.split(':');
            if (ep.length >= 2) {
              if (ep[0] == 'WEAPON') _weapon = ep[1];
              if (ep[0] == 'ARMOR') _armor = ep[1];
              if (ep[0] == 'DEFENSIVE_HORSE') _defHorse = ep[1];
              if (ep[0] == 'OFFENSIVE_HORSE') _offHorse = ep[1];
              if (ep.length >= 4) {
                _equipSuit[ep[0]] = ep[2];
                _equipPoint[ep[0]] = ep[3];
              }
            }
          }
        }
      }
      if (part.startsWith('JUDGE:')) {
        final jStr = part.substring(6);
        _judgeAreaCards = jStr.isEmpty ? [] : jStr.split(',').toList();
      }
      if (part.startsWith('MARKS:')) {
        final mStr = part.substring(6);
        _myMarks = PlayerMark.parseList(mStr);
        // 休整也可以公开标记「休整」下发（对手段 / 本段都认）
        if (_myMarks.any((m) => m.name.contains('休整'))) {
          _restingIds.add(widget.playerId);
        }
      }
      if (part.startsWith('REST:') || part.startsWith('RESTING:')) {
        final String body = part.startsWith('REST:')
            ? part.substring(5)
            : part.substring(8);
        for (final String id in body.split(RegExp(r'[,，;；]'))) {
          final String t = id.trim();
          if (t.isNotEmpty) _restingIds.add(t);
        }
      }
      if (part.startsWith('SUBHERO:') || part.startsWith('SUB:')) {
        final String body = part.startsWith('SUBHERO:')
            ? part.substring(8)
            : part.substring(4);
        for (final String item in body.split(RegExp(r'[,，;；]'))) {
          final String t = item.trim();
          if (t.isEmpty) continue;
          final RegExpMatch? m =
              RegExp(r'^([^~=^:]+)[~=^:](.+)$').firstMatch(t);
          if (m == null) continue;
          final String id = m.group(1)!.trim();
          final String sub = m.group(2)!.trim();
          if (id.isNotEmpty && sub.isNotEmpty) _subHeroes[id] = sub;
        }
      }
      if (part.startsWith('EXTRA_DEF:')) {
        final int v = int.tryParse(part.substring('EXTRA_DEF:'.length).trim()) ?? 0;
        _extraDefDistance = v < 0 ? 0 : v;
      }
      if (part.startsWith('FAILEDMISSIONS:')) {
        final String body = part.substring('FAILEDMISSIONS:'.length).trim();
        if (body.isNotEmpty && body != '-') {
          _failedMissions = [
            for (final String t in body.split(RegExp(r'[,，;；]')))
              if (t.trim().isNotEmpty) t.trim()
          ];
        }
      }
      if (part.startsWith('OPPONENTS:')) {
        final oppContent = part.substring(10).trim();
        _opponents = oppContent.isEmpty
            ? []
            : oppContent
                .split(';')
                .map((t) => OpponentModel.parse(t))
                .whereType<OpponentModel>()
                .toList();
        for (final o in _opponents) {
          if (o.resting) _restingIds.add(o.id);
          if (o.subHero.isNotEmpty) _subHeroes[o.id] = o.subHero;
          if (o.marks.contains('休整')) _restingIds.add(o.id);
        }
      }
      if (part.startsWith('CARDS:')) {
        final cardsContent = part.substring(6).trim();
        final prevIds = _handCards.map((c) => c.cardId).toSet();
        _handCards = cardsContent.isEmpty
            ? []
            : cardsContent
                .split(';')
                .map((t) => CardModel.parse(t))
                .whereType<CardModel>()
                .toList();
        // 傅佥【破降】：刚发动过就取差集，把新摸到的牌打上「不计上限」角标
        if (_pendingPoJiangBadge) {
          _pendingPoJiangBadge = false;
          _poJiangBadgeIds = _handCards
              .where((c) => !prevIds.contains(c.cardId))
              .map((c) => c.cardId)
              .toSet();
        } else {
          final nowIds = _handCards.map((c) => c.cardId).toSet();
          _poJiangBadgeIds = _poJiangBadgeIds.where(nowIds.contains).toSet();
        }
        // 设置里开了「手牌自动排序」就按点数从大到小（A 最大）重排
        if (AppSettings.instance.autoSortHand) {
          _handCards.sort((a, b) => b.pointValue.compareTo(a.pointValue));
        }
        // 本地顺序锚定：保留玩家手动排好的旧牌相对位置，新摸到的牌追加到右侧，
        // 已打出的牌自动移除（绝不直接按服务端顺序覆盖）。
        _reconcileLocalOrder(_handCards, _localCardOrder);
      }
      if (part.startsWith('STAR:')) {
        final starContent = part.substring(5).trim();
        _starCards = starContent.isEmpty
            ? <CardModel>[]
            : starContent
                .split(';')
                .map((t) => CardModel.parse(t))
                .whereType<CardModel>()
                .toList();
        // 选中的星牌若已不在「星」里，清掉过期选中，避免确定键发空指令
        final Set<int> aliveIdx = _starCards.map((c) => c.index).toSet();
        _selectedStarIndices.removeWhere((i) => !aliveIdx.contains(i));
        // 星牌同样走本地顺序锚定（右侧滑入的新星牌追加到末尾）。
        _reconcileLocalOrder(_starCards, _localStarOrder);
        // 「星」全部用完 / 被移走后，扩展栏自动收回
        if (_starCards.isEmpty) _starExpanded = false;
      }

      if (part.startsWith('TURN:')) _turnPlayerId = part.substring(5);
      if (part.startsWith('PHASE:')) {
        final nextPhase = part.substring(6);
        // 任意角色进入新的【出牌阶段】时，清空上一回合残留的中央结算牌，
        // 避免上一轮的【闪】一直卡在牌桌正中央。
        if (nextPhase == '出牌阶段' && _currentPhaseName != '出牌阶段') {
          _shownCards.clear();
        }
        _currentPhaseName = nextPhase;
      }
      if (part.startsWith('ROLE:')) _myRole = part.substring(5);
      if (part.startsWith('ROLECN:')) _myRoleCn = part.substring(7);
      if (part.startsWith('MODE:')) _gameMode = part.substring(5);
      if (part.startsWith('WINE:')) _wineBonus = int.tryParse(part.substring(5)) ?? 0;
      if (part.startsWith('OPPSKILLS:')) {
        final raw = part.substring(10).trim();
        _oppSkills = {};
        if (raw.isNotEmpty) {
          for (final seg in raw.split(';')) {
            final idx = seg.indexOf(':');
            if (idx <= 0) continue;
            final id = seg.substring(0, idx);
            final list = seg.substring(idx + 1);
            _oppSkills[id] = list.isEmpty
                ? <SkillModel>[]
                : list.split(',').map((s) {
                    final sp = s.split('#');
                    return SkillModel(
                      name: sp.isNotEmpty ? sp[0] : '',
                      type: sp.length > 1 ? sp[1] : 'PASSIVE',
                      desc: sp.length > 2 ? sp.sublist(2).join('#') : '',
                    );
                  }).toList();
          }
        }
        // 对手侧动态获得的衍生技（如潜龙给的清正/酒诗/放逐/决进）也要亮铭牌
        _oppSkills.forEach(_noteGainedSkills);
      }
      if (part.startsWith('ALIVE:')) _aliveCount = int.tryParse(part.substring(6)) ?? 1;
      if (part.startsWith('ROUND:')) _roundNo = int.tryParse(part.substring(6)) ?? 1;
      if (part.startsWith('TIMEOUT:')) _timeoutSeconds = int.tryParse(part.substring(8)) ?? 25;
      if (part.startsWith('MAXHAND:')) _maxHandCards = int.tryParse(part.substring(8)) ?? 0;
      if (part.startsWith('RANGE:')) _attackRange = int.tryParse(part.substring(6)) ?? 1;
      if (part.startsWith('ARMOR:')) _myArmor = int.tryParse(part.substring(6)) ?? 0;
      if (part.startsWith('FLIP:')) _myFlipped = part.substring(5) == '1';
      if (part.startsWith('ABOLISHED:')) {
        final rawAbolished = part.substring(10).trim();
        _abolishedSlots
          ..clear()
          ..addAll(rawAbolished.split(',').where((e) => e.trim().isNotEmpty));
      }
      if (part.startsWith('FACTION:')) _myFaction = part.substring(8).trim();
      if (part.startsWith('LONGDANUP:')) {
        // 【积著】强化期：服务端显式下发（「协力成功」徽章名不带后缀，客户端不靠解标记猜）
        _longDanUpgradedFlag = part.substring(11).trim() == '1';
      }
      if (part.startsWith('SHAOK:')) _shaUsable = part.substring(6).trim() == '1';
      if (part.startsWith('WINEUSED:')) _wineUsedThisTurn = part.substring(9).trim() == '1';
      // 座位：自己在 1~N 号位中的位置，牌桌据此把上家摆到右边、下家摆到左边
      if (part.startsWith('SEAT:')) _mySeat = int.tryParse(part.substring(5).trim()) ?? 1;
      if (part.startsWith('SEATN:')) _seatCount = int.tryParse(part.substring(6).trim()) ?? 0;
      if (part.startsWith('EXILE:')) _myExileCount = int.tryParse(part.substring(6)) ?? 0;
      if (part.startsWith('YIJUECANCEL:')) {
        // 义绝：本回合被保护的角色，谋关羽不能对其使用任何牌
        final raw = part.substring(12).trim();
        _yiJueCancelled = raw.isEmpty
            ? <String>{}
            : raw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();
      }
      if (part.startsWith('EXILECARDS:')) {
        final raw = part.substring(11).trim();
        _exiledCards = <_ExiledCardInfo>[];
        if (raw.isNotEmpty && raw != '-') {
          for (final seg in raw.split(';')) {
            final sp = seg.split('#');
            if (sp.length < 6) continue;
            _exiledCards.add(_ExiledCardInfo(
              ownerId: sp[0],
              typeKey: sp[1],
              name: sp[2],
              suitKey: sp[3],
              point: sp[4],
              cardId: int.tryParse(sp[5]) ?? 0,
            ));
          }
        }
      }
    }
    // 兼容：服务端若把全局光环以公开标记（MARKS 里的「向死存魏」）下发，同样在顶部亮徽章
    for (final m in _myMarks) {
      if (!GlobalAura.defaultDescs.containsKey(m.name)) continue;
      if (_auras.any((a) => a.name == m.name)) continue;
      _auras = <GlobalAura>[
        ..._auras,
        GlobalAura(name: m.name, desc: m.desc),
      ];
    }
    _syncChangShiSeats();
    _isDead = _hp <= 0;
    _isMyTurn = _turnPlayerId == widget.playerId;
    // 背景音乐：自己濒死（1 血）切鏖战曲，恢复后回到经典曲
    _syncBgm();
    // 选好将后念一次出场语音（每位武将一句）
    if (_heroName.isNotEmpty && _heroName != '未选将' && _heroName != _introPlayedHero) {
      _introPlayedHero = _heroName;
      AudioService.instance.playHeroIntro(_heroName);
    }
    if (_turnPlayerId != _lastTurnId) {
      _lastTurnId = _turnPlayerId;
      if (_turnPlayerId == widget.playerId && _turnPlayerId.isNotEmpty) {
        _showBanner('你的回合');
        AudioService.instance.playSfx('turn');
        AudioService.instance.playVoice('wodehuibe');
      }
      // 回合切换即清除【破降】的「不计上限」角标（本回合有效）
      if (_poJiangBadgeTurn != _turnPlayerId) _poJiangBadgeIds = <int>{};
    }
    // 注意：刷新由调用方 _refresh(() => _parseState(...)) 统一负责，
    // 这里不能再自己 _refresh，否则签名比对发生在改动之后，等于永远检测不到变化。

    // 摸牌 / 装备的滑动动画（首帧同步不播，避免开局一堆牌乱飞）
    if (_hasSynced) {
      final gained = _handCards.length - prevHandCount;
      if (gained > 0) {
        final n = math.min(gained, 5);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          for (int i = 0; i < n; i++) {
            _spawnFlight(dest: 'hand', delayMs: i * 65, arc: 34);
          }
        });
      } else if (_handCards.length < prevHandCount) {
        // 弃牌：牌从手牌区飞到弃牌堆（刚打出过牌时不播，避免和出牌动画打架）
        final bool justPlayed =
            DateTime.now().difference(_lastCardPlayedAt).inMilliseconds < 700;
        if (!justPlayed) {
          final n = math.min(prevHandCount - _handCards.length, 4);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final from = _stageCenterOf(_handKey);
            if (from == null) return;
            for (int i = 0; i < n; i++) {
              _spawnFlight(
                fromPos: from,
                dest: 'deck',
                delayMs: i * 60,
                arc: 22,
                width: 58,
                height: 82,
              );
            }
          });
        }
      }
      // 其他玩家摸牌：同样要有「牌飞过去」的感觉
      for (final o in _opponents) {
        final before = prevOppHand[o.id];
        if (before == null) continue;
        final gained = o.handCount - before;
        if (gained <= 0) continue;
        final n = math.min(gained, 3);
        final seatKey = _seatKeys[o.id];
        if (seatKey == null) continue;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final to = _stageCenterOf(seatKey);
          for (int i = 0; i < n; i++) {
            _spawnFlight(
              dest: 'seat',
              toPos: to,
              delayMs: 40 + i * 70,
              arc: 30,
              width: 62,
              height: 88,
            );
          }
        });
      }
      final equipNow = <String, String>{
        'WEAPON': _weapon,
        'ARMOR': _armor,
        'DEF': _defHorse,
        'OFF': _offHorse,
      };
      final equipPrev = <String, String>{
        'WEAPON': prevWeapon,
        'ARMOR': prevArmor,
        'DEF': prevDefHorse,
        'OFF': prevOffHorse,
      };
      equipNow.forEach((slot, name) {
        if (name != '无' && name != equipPrev[slot]) {
          final key = CardCatalog.typeKeyOfName(name);
          final old = equipPrev[slot];
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            // 旧装备被替换：从装备区飞向弃牌堆
            if (old != null && old != '无' && old.isNotEmpty) {
              _spawnFlight(
                dest: 'deck',
                fromPos: _stageCenterOf(_equipKey),
                typeKey: CardCatalog.typeKeyOfName(old),
                name: old,
                arc: 22,
                width: 62,
                height: 88,
              );
            }
            _spawnFlight(
              dest: 'equip',
              fromPos: _stageCenterOf(_stageKey),
              typeKey: key,
              name: name,
              delayMs: 60,
              arc: 18,
              width: 68,
              height: 96,
            );
          });
        }
      });
    }
    _hasSynced = true;
  }

  // ==================== 交互 ====================

  /// 花色中文名（解析逻辑见 game/game_log_parser.dart）
}
