// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_brace_in_string_interps
part of '../game_room_screen.dart';

extension _GameRoomActionsExt on _GameRoomScreenState {
  String _suitCn(String suitKey) => GameLogParser.suitCn(suitKey);

  /// 把装备区里存的花色点数文本（A/2..10/J/Q/K）转成整数点数（1..13）。
  int _pointTextValue(String text) {
    switch (text.trim().toUpperCase()) {
      case 'A':
        return 1;
      case 'J':
        return 11;
      case 'Q':
        return 12;
      case 'K':
        return 13;
    }
    return int.tryParse(text.trim()) ?? 0;
  }

  /// 底部提示栏要显示的文案：弃牌阶段动态显示「已选 Y / X 张」。
  String get _displayPrompt {
    // 神郭嘉确认型技能（慧识 / 辉逝 / 佐幸）：点技能只高亮，点【确定】才发指令
    if (_pendingSkill == '慧识' ||
        _pendingSkill == '辉逝' ||
        _pendingSkill == '佐幸' ||
        _pendingSkill == '酒诗' ||
        _pendingSkill == '决进' ||
        _pendingSkill == '败移' ||
        _pendingSkill == '绽火' ||
        _pendingSkill == '奋怨' ||
        _pendingSkill == '将贤' ||
        _pendingSkill == '显略' ||
        _pendingSkill == '豪贤' ||
        _pendingSkill == '义贤' ||
        _pendingSkill == '砥贤' ||
        _pendingSkill == '智哲' ||
        _pendingSkill == '屯田') {
      const Map<String, String> descs = {
        '慧识': '连续判定：花色不重复可加 1 点体力上限继续判定，最后把生效判定牌交给一名角色',
        '辉逝': '限定技：令有未触发觉醒技的角色视为满足觉醒条件，否则令其摸 4 张牌，然后减 2 点体力上限',
        '佐幸': '令神郭嘉减 1 点体力上限，然后视为使用一张普通锦囊牌',
        '酒诗': '翻面视为使用一张【酒】，翻面后从牌堆随机获得一张锦囊牌',
        '决进': '限定技：所有角色将体力调整为 1 点并获得护甲，然后令场上获得光环「向死存魏」',
        '败移': '限定技：令两名其他角色交换座次（你已受伤时才可发动）',
        '绽火': '限定技：移去所有「军略」，令至多等量已横置角色弃置装备区所有牌，然后对其中一名造成 1 点火焰伤害',
        '奋怨': '限定技：令【英才】对所有点数生效，直到你的下回合开始',
        '将贤': '限定技：本回合使用因【连捷】摸的牌造成伤害时，此伤害 +X（至多 5）',
        '显略': '观看本回合受到过伤害或失去过牌的一名其他角色的手牌，记录其中所有牌的点数',
        '豪贤': '限定技：将弃牌堆中所有点数为 3 的牌洗入牌堆，然后获得其他角色手牌中点数为 3 的牌',
        '义贤': '限定技：获得场上所有装备牌，或获得弃牌堆中所有装备牌',
        '砥贤': '限定技：选择点数，摸此点数张牌并令相应点数的牌本局无距离与次数限制',
        '智哲': '限定技：复制一张手牌，此牌进入弃牌堆时改为收回手牌',
        '屯田': '消耗蓄力点，令至多等量名角色从牌堆或弃牌堆中各获得一张红桃牌',
      };
      return '【$_pendingSkill】${descs[_pendingSkill] ?? ''}（点【确定】发动，点【取消】放弃）';
    }
    // 势·邓艾【屯田】消耗蓄力点（可配 [[COUNT:...]]）
    // 傅佥【破降】：原生点选，底部提示随选择进度实时更新
    if (_activeSkill == '破降') {
      final int n = _selectedIndices.length + _discardEquipKeys.length;
      final int t = _selectedTargetIds.length;
      return '【破降】请选择 1 张牌和 1 名其他角色，点击【确定】发动【破降】'
          '（已选 $n / 1 张牌，目标${t == 0 ? '未选' : '已选'}）';
    }
    // 【宵赂】给牌：手牌区选 2 张 + 点击牌桌一名其他角色 + 确定
    if (_isXiaoLuGive) {
      final int n = _selectedIndices.length;
      final int t = _selectedTargetIds.length;
      return '【宵赂】请选择 2 张手牌并点击一名其他角色，选好后点底部【确定】将手牌交给他'
          '（已选 $n / 2 张，目标${t == 0 ? '未选' : '已选'}）';
    }
    if (_isGuanShiFuDiscard) {
      final int n = _selectedIndices.length + _discardEquipKeys.length;
      return '【贯石斧】请点亮两张牌（手牌或除【贯石斧】以外的装备牌）'
          '令此【杀】强制命中：已选 $n / 2 张';
    }
    // 【爵制】多选弃牌：实时显示已选牌点数之和 mod 13 的余数（0 记为 13），便于凑点数
    if (_isJueZhiPick) {
      int sum = 0;
      for (final int i in _selectedIndices) {
        if (i >= 0 && i < _handCards.length) sum += _handCards[i].pointValue;
      }
      for (final String k in _discardEquipKeys) {
        sum += _pointTextValue(_equipPoint[k] ?? '');
      }
      final int n = _selectedIndices.length + _discardEquipKeys.length;
      final int mod = sum % 13;
      final String shown = n == 0 ? '—' : '${mod == 0 ? 13 : mod}';
      return '【爵制】请选择至少 2 张牌弃置（手牌或装备牌皆可，已选 $n 张，点数之和 $sum，余数 $shown）';
    }
    // 【神鲁肃·定州】交牌：手牌 / 装备牌皆可，恰好 X 张
    if (_isDingZhouPick) {
      final int n = _selectedIndices.length + _discardEquipKeys.length;
      return '【定州】请选择要交给目标的 $_dingZhouNeed 张牌（手牌或装备牌皆可，'
          '已选 $n / $_dingZhouNeed 张）';
    }
    // 【制衡】通用多区弃牌：手牌 + 装备区任意张牌一次性弃置后摸等量牌
    if (_isZhiHengMode) {
      final int n = _selectedIndices.length + _discardEquipKeys.length;
      return '【制衡】请选择要弃置的任意张牌（手牌或装备牌皆可），点【确定】弃置并摸等量的牌'
          '（已选 $n 张）';
    }
    // 【拼点】展台只展示对阵牌槽与规则，选牌直接在底部真实手牌区完成。
    if (_isPindianPick) {
      final int n = _selectedIndices.length;
      return n == 0
          ? '【$_pindianTitle】请在下方手牌区点选一张拼点牌（高亮上浮），再点上方展台的【确定】；'
              '点【取消】放弃拼点'
          : '【$_pindianTitle】已选好拼点牌，点上方展台或这里的【确定】出牌（点【取消】放弃拼点）';
    }
    // `|CAND|` 自己的手牌/装备选牌（【流离】【嬉战】【妙语】【却敌】【洛神】等）：
    // 统一走底部真实手牌区 / 主将卡装备栏点选，不再弹中央牌面浮层。
    if (_isCandOwnPick) {
      final int n = _selectedIndices.length + _discardEquipKeys.length;
      return n == 0
          ? '【$_candOwnTitle】请在下方手牌区（或主将卡装备栏）点选一张牌，再点【确定】'
          : '【$_candOwnTitle】已选好 1 张牌，点【确定】确认（点【取消】放弃）';
    }
    // 【通用多区弃牌协议】ASK_DISCARD：手牌区 + 装备区任意组合弃置 N 张
    if (_isAskDiscard) {
      final int need = _discardRequired ?? 0;
      final int n = _selectedIndices.length + _discardEquipKeys.length;
      final String title = _askPrompt == null ? '弃牌' : ChoicePromptDialog.titleOf(_askPrompt!);
      if (_askDiscardAllowEquip) {
        return '【$title】请选择并弃置 $need 张牌（手牌或装备牌皆可），点【确定】确认（已选 $n / $need 张）';
      }
      return '【$title】请选择 $need 张手牌弃置，点【确定】确认（已选 $n / $need 张）';
    }
    if (_isDiscardPhase && _discardRequired != null) {
      return '【弃牌阶段】你的手牌超过上限，请弃置 $_discardRequired 张手牌（已选 ${_selectedIndices.length} / $_discardRequired 张）';
    }
    // 技能转化（武圣 / 龙胆）：引导文案与【取消转化】统一放这里，中央浮层不再重复
    if (_isConverting) {
      if (_activeSkill == '妙语') {
        final n = _selectedIndices.length;
        if (n == 0) {
          return '【妙语】请选择 1 至 2 张同花色的手牌（再点一张同花色手牌可叠加 2 张，选好后点【确定】）';
        }
        final label = _conversionLabel;
        return n >= 2
            ? '【妙语】已选 2 张同花色手牌 → 视为【$label】（红色牌回复/伤害 +1，黑色牌额外弃置当前回合角色 1 张牌）'
            : '【妙语】已选 1 张手牌 → 视为【$label】；可再点一张同花色手牌强化';
      }
      final String target = _conversionLabel;
      final String tail = _isResponding ? '（点手牌后点【确定】）' : '（点手牌后选择目标）';
      final String srcWord = _activeSkill == '龙胆'
          ? '基本牌'
          : _activeSkill == '倾国'
              ? '黑色手牌'
              : _activeSkill == '国色'
                  ? '♦牌'
                  : '手牌';
      if (_conversionAllLocked) {
        // 本回合【杀】/【酒】次数已用尽：面板与手牌全部不可转化
        return '本回合的【杀】次数已用尽${_wineUsedThisTurn ? '、且【酒】已用' : ''}，'
            '无法再以此法转化（可点【取消转化】）';
      }
      if (_selectedIndices.isEmpty) {
        if (!_conversionNeedsPanel) {
          // 模式二：唯一可声明牌型 —— 不弹面板，直接引导选一张可转化的源牌
          return '请选择一张$srcWord转化为【$target】$tail';
        }
        final String charge = _activeSkill == '龙胆' ? '（已蓄力 $_chargeCount/3）' : '';
        if (_conversionSelfTarget) {
          // 【桃】【酒】是自用牌：选完手牌直接点【确定】，不提示选角色
          return _isResponding
              ? '你可发动$_activeSkill，将 1 张$srcWord当【$target】用在自己身上$charge（点手牌后点【确定】）'
              : '你可发动$_activeSkill，将 1 张$srcWord当【$target】使用$charge（点手牌后点【确定】，目标是自己）';
        }
        if (!_conversionNeedsTarget) {
          // 无目标牌（无中生有 / 南蛮 / 万箭 / 桃园 / 五谷 等）：点牌后直接点【确定】
          return _isResponding
              ? '你可发动$_activeSkill，将 1 张$srcWord当【$target】打出$charge（点手牌后点【确定】）'
              : '你可发动$_activeSkill，将 1 张$srcWord当【$target】使用$charge（点手牌后点【确定】）';
        }
        return _isResponding
            ? '你可发动$_activeSkill，将 1 张$srcWord当【$target】打出$charge（点手牌后点【确定】）'
            : '你可发动$_activeSkill，将 1 张$srcWord当【$target】使用$charge（点手牌后选择目标）';
      }
      if (_conversionSelfTarget) {
        return '已选定 1 张$srcWord，点【确定】把它当【$target】用在自己身上';
      }
      if (!_conversionNeedsTarget) {
        return '已选定 1 张$srcWord，点【确定】把它当【$target】使用';
      }
      return '选择 1 名角色，作为【$target】的目标';
    }
    if (_activeSkill == '天妒' && _tianDuTrick != null) {
      final String trick = _tianDuTrickName(_tianDuTrick!);
      final String tail = _tianDuNeedsTarget ? '，再点选目标角色' : '';
      return '【天妒·阳】请选择 2 张手牌弃置，视为使用【$trick】'
          '（已选 ${_selectedIndices.length} / 2 张$tail）';
    }
    if (_activeSkill == '据守') {
      final n = _selectedIndices.length + _juShouEquips.length;
      return '【据守】请选择 0 ~ 2 张手牌或装备牌弃置并翻面（已选 $n / 2 张）';
    }
    if (_activeSkill == '清正') {
      final int need = 3 - _zhiShiCount;
      if (_selectedTargetIds.isEmpty) {
        return '【清正】请先点选一名有手牌的其他角色，再点【确定】选择要弃置的花色（需 $need 种）';
      }
      final String targetName = _playerNameById(_selectedTargetIds.first) ?? '该角色';
      return '【清正】已选目标：$targetName，点【确定】后选择要弃置的 $need 种花色'
          '（将自动弃置该花色的全部手牌）';
    }
    if (_activeSkill == '辉逝') {
      return '【辉逝】请直接点击一名角色发动（可点自己）：目标有未触发觉醒技时视为满足觉醒条件'
          '（其下次准备阶段才正式觉醒），否则摸 4 张牌；之后神郭嘉减 2 点体力上限';
    }
    if (_activeSkill == '解围') {
      return _pureTargetHint('解围', '消耗 1 点护甲，观看并获得其一张手牌');
    }
    if (_activeSkill == '行殇') {
      return _pureTargetHint('行殇', '进入消耗「颂」为目标选择效果');
    }
    if (_activeSkill == '放逐') {
      if (_heroName == '曹髦') {
        return _pureTargetHint('放逐', '选择一项效果令其执行，直到其下回合结束');
      }
      return _pureTargetHint('放逐', '进入消耗「颂」对其发动放逐');
    }
    if (_activeSkill == '火计') {
      return _pureTargetHint(
          '火计', '对其同势力角色各造成 1 点火焰伤害（同势力角色数越多收益越大）');
    }
    if (_activeSkill == '定州') {
      return '【定州】请点击一名场上有牌（装备区 / 判定区）的其他角色（点击即发动）';
    }
    if (_activeSkill == '景略') {
      return '【景略】请点击一名有手牌的其他角色（点击即发动）';
    }
    if (_activeSkill == '谣诼') {
      return '【谣诼】请点击一名有手牌的其他角色（点击即发动拼点）';
    }
    if (_activeSkill == '窥机') {
      return '【窥机】请点击一名有手牌的其他角色（点击即发动观看其手牌）';
    }
    if (_activeSkill == '逆取') {
      return '【逆取】请点击一名角色（点击即对其造成 1 点火焰伤害）';
    }
    return _askPromptText;
  }

  /// 纯选目标技能提示（统一交互：先点亮目标，再点【确定】）。
  String _pureTargetHint(String skill, String effect) {
    final bool picked = _selectedTargetIds.isNotEmpty;
    return picked
        ? '【$skill】已选定 1 名目标，点【确定】$effect'
        : '【$skill】请点击一名合法目标角色（点亮后点【确定】）';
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
    _later(const Duration(milliseconds: 3200), () {
      if (gen != _cardGen) return;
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
    // 【宵赂】给牌：只按「一名其他角色」判定合法性，与手牌牌型无关
    if (_isXiaoLuGive) return null;
    // 【天妒】阳面：目标合法性按「印出来的锦囊」判定，而不是按被弃置的源手牌
    if (_activeSkill == '天妒' && _tianDuTrick != null) return _tianDuTrick;
    // 转化类技能（武圣 / 龙胆 / 滔乱 等）：目标合法性按「声明的牌型」判定，
    // 而不是按源手牌（否则源牌是【桃】时【武圣】宣称【杀】会绕过距离校验）。
    if (_isConverting) {
      final declared = _conversionDeclared;
      if (declared != null && declared.needsTarget) return declared.typeKey;
    }
    // 「星」牌（观星 / 看破 放在武将牌上的牌）被选中时，按星牌的类型判目标
    for (final c in _starCards) {
      if (_selectedStarIndices.contains(c.index)) return c.typeKey;
    }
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

    // 数量选择询问（提示里带 [[COUNT:min-max]]）：把 [-]数字[+] 的值回传即可
    final countRange = _promptCountRange;
    if (countRange != null) {
      _sendResponse('${_countValue.clamp(countRange.$1, countRange.$2)}');
      return;
    }

    // 【拼点】点【确定】：把底部真实手牌区选中的那张牌回包（cardId 或手牌下标）。
    if (_isPindianPick) {
      _confirmPindianPick();
      return;
    }

    // `|CAND|` 自己的手牌/装备选牌：把底部真实手牌区（或装备栏）选中的那张牌回包 cardId。
    if (_isCandOwnPick) {
      _confirmOwnCandPick();
      return;
    }

    // 非选择类（确认型）技能：选中高亮后必须再点【确定】才正式发动
    if (_pendingSkill != null) {
      final String skill = _pendingSkill!;
      // 神郭嘉三技能：慧识 / 辉逝（限定技）/ 佐幸（衍生技）发对应指令，规则在服务端插件里
      final String cmd = switch (skill) {
        '慧识' => 'HUISHI',
        '辉逝' => 'HUISHI_LIMITED',
        '佐幸' => 'ZUOXING',
        '扬威' => 'YANGWEI',
        '酒诗' => 'JIUSHI',
        '决进' => 'JUEJIN',
        '败移' => 'BAIYI',
        '绽火' => 'ZHANHUO',
        '奋怨' => 'FENYUAN',
        '将贤' => 'JIANGXIAN',
        '显略' => 'XIANLVE',
        '豪贤' => 'HAOXIAN',
        '义贤' => 'YIXIAN',
        '砥贤' => 'DIXIAN',
        '智哲' => 'ZHIZHE',
        '屯田' => 'TUNTIAN',
        _ => 'LUANWU',
      };
      _sendResponse(cmd);
      return;
    }

    // 「星」牌（观星 / 看破 放在武将牌上的牌）：与手牌同一套「点选 → 确定」流程，
    // 发 STAR:<星下标>[:目标]；服务端把它临时放到手牌末尾，走同一条普通牌结算链路。
    if (_selectedStarIndices.isNotEmpty) {
      final int sIdx = _selectedStarIndices.first;
      final CardModel? star = _starCards.cast<CardModel?>().firstWhere(
            (c) => c != null && c.index == sIdx,
            orElse: () => null,
          );
      if (star == null) {
        _showToast('选中的「星」已经不在武将牌上了');
        return;
      }
      final bool needsTarget = _isCardRequiringTarget(star);
      if (needsTarget && _selectedTargetIds.isEmpty) {
        _showToast('请先在上方席位点击一名目标角色！');
        return;
      }
      _sendResponse(
          'STAR:$sIdx${needsTarget ? ':${_selectedTargetIds.first}' : ''}');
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
          if (_conversionAllLocked) {
            _showToast('本回合的【杀】次数已用尽（锁定目标且对其出杀未满 3 张时可豁免）');
            return;
          }
          final wuShengCard = _handCards.firstWhere(
            (c) => c.index == list.first,
            orElse: () => _handCards.first,
          );
          // 声明的杀类型由 ConversionSpec.declaredOptions 统一给出（虚拟牌在服务端统一为无色）
          final declaredSha = _conversionDeclared?.typeKey ?? 'SHA';
          if (_isResponding || _inResponseAsk) {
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
        case '绝武':
          if (list.isEmpty) {
            _showToast("【绝武】请选择一张点数为 2 的手牌");
            return;
          }
          final jueWuCard = _handCards.firstWhere(
            (c) => c.index == list.first,
            orElse: () => _handCards.first,
          );
          final jueWuDeclared = _conversionDeclared?.typeKey ?? 'SHA';
          if (_isResponding || _inResponseAsk) {
            _sendResponse('CONVERT:JUEWU:${jueWuCard.cardId}:$jueWuDeclared:');
            _refresh(() {
              _activeSkill = null;
              _selectedIndices.clear();
              _selectedTargetIds.clear();
              _conversionOption = 0;
            });
            return;
          }
          final bool jueWuNeedsTarget = _conversionNeedsTarget;
          if (jueWuNeedsTarget && _selectedTargetIds.isEmpty) {
            _showToast('【绝武】请指定一名目标');
            return;
          }
          final String jueWuTarget = !jueWuNeedsTarget
              ? widget.playerId
              : _selectedTargetIds.join(',');
          _socket.sendPacket(Packet(
            command: Command.USE_SKILL_CONVERT,
            senderId: widget.playerId,
            data: 'JUEWU|${jueWuCard.cardId}|$jueWuDeclared|$jueWuTarget',
          ));
          if (kShaTypeKeys.contains(jueWuDeclared)) {
            _flashConvertBeam(_selectedTargetIds.isEmpty ? widget.playerId : _selectedTargetIds.first, jueWuDeclared);
          }
          _refresh(() {
            _activeSkill = null;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
            _conversionOption = 0;
          });
          return;
        case '滔乱':
          if (list.isEmpty) {
            _showToast('【滔乱】请选择一张手牌');
            return;
          }
          if (_conversionAllLocked) {
            _showToast('本回合的【杀】/【酒】次数已用尽，无法发动【滔乱】');
            return;
          }
          final taoLuanCard = _handCards.firstWhere(
            (c) => c.index == list.first,
            orElse: () => _handCards.first,
          );
          final taoLuanDeclared = _conversionDeclared?.typeKey ?? 'SHA';
          if (_isResponding || _inResponseAsk) {
            _sendResponse('CONVERT:TAOLUAN:${taoLuanCard.cardId}:$taoLuanDeclared:');
            _refresh(() {
              _activeSkill = null;
              _selectedIndices.clear();
              _selectedTargetIds.clear();
              _conversionOption = 0;
            });
            return;
          }
          if (taoLuanDeclared == 'SHAN') {
            _showToast('【滔乱】把牌当【闪】只能在需要打出【闪】时使用');
            return;
          }
          if (taoLuanDeclared == 'WU_XIE_KE_JI') {
            _showToast('【滔乱】把牌当【无懈可击】只能在响应锦囊时使用');
            return;
          }
          final bool taoLuanNeedsTarget = _conversionNeedsTarget;
          final bool taoLuanSelfUse = _conversionDeclared?.selfUse ?? false;
          if (taoLuanNeedsTarget && _selectedTargetIds.isEmpty) {
            _showToast('【滔乱】请指定一名目标');
            return;
          }
          // 无需目标的牌 / 自用牌（桃、酒）也要给非空 targetId：
          // 服务端 doSkillConvert 用 split(":") 解析，末尾空串会被丢弃导致「格式不正确」。
          final String taoLuanTarget = !taoLuanNeedsTarget || taoLuanSelfUse
              ? widget.playerId
              : (taoLuanDeclared == 'TIE_SUO_LIAN_HUAN'
                  ? _selectedTargetIds.join(',')
                  : _selectedTargetIds.first);
          _socket.sendPacket(Packet(
            command: Command.USE_SKILL_CONVERT,
            senderId: widget.playerId,
            data: 'TAOLUAN|${taoLuanCard.cardId}|$taoLuanDeclared|$taoLuanTarget',
          ));
          if (kShaTypeKeys.contains(taoLuanDeclared)) {
            _flashConvertBeam(taoLuanTarget, taoLuanDeclared);
          }
          _refresh(() {
            _activeSkill = null;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
            _conversionOption = 0;
          });
          return;
        case '克己':
          if (list.isEmpty) {
            _showToast("【克己】请选择一张要弃置的手牌");
            return;
          }
          final keJiCard = _handCards.firstWhere(
            (c) => c.index == list.first,
            orElse: () => _handCards.first,
          );
          _sendResponse('KEJI:1:${keJiCard.index}');
          return;
        case '天妒':
          if (list.length != 2) {
            _showToast("【天妒】需要恰好选择 2 张手牌");
            return;
          }
          final String trick = (_tianDuTrick ?? '').isEmpty
              ? 'WU_ZHONG_SHENG_YOU'
              : _tianDuTrick!;
          String targetPart = '';
          if (tianDuTargetTricks.contains(trick)) {
            if (_selectedTargetIds.isEmpty) {
              _showToast("【天妒】请点选目标角色");
              return;
            }
            targetPart = trick == 'TIE_SUO_LIAN_HUAN'
                ? _selectedTargetIds.join(',')
                : _selectedTargetIds.first;
          }
          _sendResponse(
              'TIANDU:0:${list[0]},${list[1]}:$trick:$targetPart');
          _refresh(() {
            _activeSkill = null;
            _tianDuTrick = null;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
          });
          return;
        case '龙胆':
          if (list.isEmpty) {
            _showToast("【龙胆】请选择一张要转化的手牌");
            return;
          }
          if (_conversionAllLocked) {
            _showToast('本回合的使用次数已用尽，无法转化');
            return;
          }
          final longDanCard = _handCards.firstWhere(
            (c) => c.index == list.first,
            orElse: () => _handCards.first,
          );
          // 声明牌名完全由 ConversionSpec 决定（响应期由询问文案锁定，出牌阶段按面板/源牌）：
          // 绝不能按源牌反推，否则求【闪】时会误声明成【殺】并要求选目标。
          final declared = _conversionDeclared?.typeKey ?? 'SHA';
          final bool selfUse = _conversionDeclared?.selfUse ?? false;
          final bool noTarget = !(_conversionDeclared?.needsTarget ?? true);
          if (_isResponding || _inResponseAsk) {
            // 响应需要【闪】/【杀】/【桃】的场合：直接回传转化指令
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
          if (!selfUse && !noTarget && target == null) {
            _showToast('【龙胆】请指定一名目标');
            return;
          }
          final String finalTarget =
              (selfUse || noTarget) ? widget.playerId : (target ?? widget.playerId);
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
          if (list.isEmpty) {
            _showToast('【国色】请选择一张♦牌');
            return;
          }
          final guoSeCard = _handCards.firstWhere(
            (c) => c.index == list.first,
            orElse: () => _handCards.first,
          );
          final guoSeDeclared = _conversionDeclared?.typeKey ?? 'LE_BU_SI_SHU';
          if (target == null) {
            _showToast('【国色】请指定一名目标角色');
            return;
          }
          _socket.sendPacket(Packet(
            command: Command.USE_SKILL_CONVERT,
            senderId: widget.playerId,
            data: 'GUOSE|${guoSeCard.cardId}|$guoSeDeclared|$target',
          ));
          _refresh(() {
            _activeSkill = null;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
            _conversionOption = 0;
          });
          return;
        case '倾国':
          if (list.isEmpty) {
            _showToast('【倾国】请选择一张黑色手牌');
            return;
          }
          if (!(_isResponding || _inResponseAsk)) {
            _showToast('【倾国】把黑色手牌当【闪】只能在需要打出【闪】时使用');
            return;
          }
          final qingGuoCard = _handCards.firstWhere(
            (c) => c.index == list.first,
            orElse: () => _handCards.first,
          );
          _sendResponse('CONVERT:QINGGUO:${qingGuoCard.cardId}:SHAN:');
          _refresh(() {
            _activeSkill = null;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
            _conversionOption = 0;
          });
          return;
        case '妙语':
          if (list.isEmpty || list.length > 2) {
            _showToast('【妙语】请选择 1 至 2 张同花色的手牌');
            return;
          }
          final miaoYuCards = <CardModel>[];
          for (final i in list) {
            for (final c in _handCards) {
              if (c.index == i) {
                miaoYuCards.add(c);
                break;
              }
            }
          }
          if (miaoYuCards.isEmpty) {
            _showToast('【妙语】手牌已失效，请重新选择');
            return;
          }
          final miaoYuSuit = miaoYuCards.first.suitKey.toUpperCase();
          if (miaoYuCards.any((c) => c.suitKey.toUpperCase() != miaoYuSuit)) {
            _showToast('【妙语】只能选择同花色的牌');
            return;
          }
          final String miaoYuDeclared = miaoYuSuit == 'HEART'
              ? 'TAO'
              : miaoYuSuit == 'DIAMOND'
                  ? 'FIRE_SHA'
                  : miaoYuSuit == 'CLUB'
                      ? 'SHAN'
                      : 'WU_XIE_KE_JI';
          final String miaoYuIds =
              miaoYuCards.map((c) => c.cardId).join(',');
          if (_isResponding || _inResponseAsk) {
            _sendResponse('CONVERT:MIAOYU:$miaoYuIds:$miaoYuDeclared:');
          } else {
            if (miaoYuDeclared == 'SHAN') {
              _showToast('【妙语】♣牌当【闪】只能在需要打出【闪】时使用');
              return;
            }
            if (miaoYuDeclared == 'WU_XIE_KE_JI') {
              _showToast('【妙语】♠牌当【无懈可击】只能在需要打出【无懈可击】时使用');
              return;
            }
            if (miaoYuDeclared == 'FIRE_SHA' && !_shaUsable) {
              _showToast('本回合使用【杀】的次数已用尽');
              return;
            }
            if (miaoYuDeclared == 'FIRE_SHA' && target == null) {
              _showToast('【妙语】请先点选火【杀】的目标角色');
              return;
            }
            final String miaoYuTarget =
                miaoYuDeclared == 'FIRE_SHA' ? (target ?? '') : widget.playerId;
            _socket.sendPacket(Packet(
              command: Command.USE_SKILL_CONVERT,
              senderId: widget.playerId,
              data: 'MIAOYU|$miaoYuIds|$miaoYuDeclared|$miaoYuTarget',
            ));
            if (miaoYuDeclared == 'FIRE_SHA') {
              _flashConvertBeam(miaoYuTarget, miaoYuDeclared);
            }
          }
          _refresh(() {
            _activeSkill = null;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
            _conversionOption = 0;
          });
          return;
        case '冲坚':
          if (list.isEmpty) {
            _showToast('【冲坚】请选择一张装备牌');
            return;
          }
          final chongJianCard = _handCards.firstWhere(
            (c) => c.index == list.first,
            orElse: () => _handCards.first,
          );
          final chongJianDeclared = _conversionDeclared?.typeKey ?? 'JIU';
          if (!isShaTypeKey(chongJianDeclared) && chongJianDeclared != 'JIU') {
            _showToast('【冲坚】请选择要转化的牌（酒或杀）');
            return;
          }
          final String chongJianTarget =
              chongJianDeclared == 'JIU' ? widget.playerId : (target ?? '');
          if (chongJianDeclared != 'JIU' && chongJianTarget.isEmpty) {
            _showToast('【冲坚】请指定一名目标角色');
            return;
          }
          _socket.sendPacket(Packet(
            command: Command.USE_SKILL_CONVERT,
            senderId: widget.playerId,
            data:
                'CHONGJIAN|${chongJianCard.cardId}|$chongJianDeclared|$chongJianTarget',
          ));
          if (chongJianDeclared != 'JIU') {
            _flashConvertBeam(chongJianTarget, chongJianDeclared);
          }
          _refresh(() {
            _activeSkill = null;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
            _conversionOption = 0;
          });
          return;
        case '骑射':
          if (list.isEmpty) {
            _showToast('【骑射】请选择一张装备牌');
            return;
          }
          final qiSheCard = _handCards.firstWhere(
            (c) => c.index == list.first,
            orElse: () => _handCards.first,
          );
          _socket.sendPacket(Packet(
            command: Command.USE_SKILL_CONVERT,
            senderId: widget.playerId,
            data: 'QISHE|${qiSheCard.cardId}|JIU|${widget.playerId}',
          ));
          _refresh(() {
            _activeSkill = null;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
            _conversionOption = 0;
          });
          return;
        case '立牧':
          if (list.isEmpty) {
            _showToast('【立牧】请选择一张♦（方块）牌');
            return;
          }
          final liMuCard = _handCards.firstWhere(
            (c) => c.index == list.first,
            orElse: () => _handCards.first,
          );
          _socket.sendPacket(Packet(
            command: Command.USE_SKILL_CONVERT,
            senderId: widget.playerId,
            data: 'LIMU|${liMuCard.cardId}|LE_BU_SI_SHU|${widget.playerId}',
          ));
          _refresh(() {
            _activeSkill = null;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
            _conversionOption = 0;
          });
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
        case '反间':
          if (list.isEmpty || target == null) {
            _showToast("【反间】请选择一张手牌并指定目标");
            return;
          }
          _sendResponse('FANJIAN:${list.first}:$target');
          return;
        case '破降':
          final int total = _selectedIndices.length + _discardEquipKeys.length;
          if (total != 1) {
            _showToast('【破降】请点亮 1 张牌（手牌或装备）');
            return;
          }
          if (_selectedTargetIds.length != 1) {
            _showToast('【破降】请点选 1 名其他角色');
            return;
          }
          final String cardToken = _selectedIndices.isNotEmpty
              ? 'H${_selectedIndices.first}'
              : 'E${_discardEquipKeys.first}';
          // 摸到的 3 张要打「破降」角标：等下一次 CARDS: 同步时做差集
          _pendingPoJiangBadge = true;
          _poJiangBadgeTurn = _turnPlayerId;
          _sendResponse('POJIANG:$cardToken:${_selectedTargetIds.first}');
          _refresh(() {
            _activeSkill = null;
            _skillParam = null;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
            _discardEquipKeys.clear();
          });
          return;
        case '清正':
          if (target == null) {
            _showToast('【清正】请先在上方点选一名有手牌的其他角色');
            return;
          }
          // 目标确定后改为中央弹窗选花色（不再要求在手牌区逐张勾选）
          _pickQingZhengSuits(target, const <String>[]);
          return;
        case '火计':
          if (target == null) {
            _showToast('【火计】请点选一名其他存活角色');
            return;
          }
          _sendResponse('HUOJI:$target');
          _refresh(() {
            _activeSkill = null;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
            _skillParam = null;
          });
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
          if (_heroName == '曹髦') {
            _showCaoMaoFangZhu(target);
          } else {
            _showFangZhuCost(target);
          }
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
        // ===== 纯选目标技能（全局统一：点目标只高亮，必须再点【确定】才发包）=====
        case '辉逝':
          if (target == null) {
            _showToast('【辉逝】请先点选一名目标角色');
            return;
          }
          _sendResponse('HUISHI_LIMITED:$target');
          return;
        case '定州':
          if (target == null) {
            _showToast('【定州】请先点选一名目标角色');
            return;
          }
          _sendResponse('DINGZHOU:$target');
          return;
        case '景略':
          if (target == null) {
            _showToast('【景略】请先点选一名目标角色');
            return;
          }
          _sendResponse('JINGLUE:$target');
          return;
        case '谣诼':
          if (target == null) {
            _showToast('【谣诼】请先点选一名目标角色');
            return;
          }
          _sendResponse('YAOZHUO:$target');
          return;
        case '窥机':
          if (target == null) {
            _showToast('【窥机】请先点选一名目标角色');
            return;
          }
          _sendResponse('KUIJI:$target');
          return;
        case '逆取':
          if (target == null) {
            _showToast('【逆取】请先点选一名目标角色');
            return;
          }
          _sendResponse('NIQU:$target');
          return;
        case '义争':
          if (target == null) {
            _showToast('【义争】请先点选一名目标角色');
            return;
          }
          _sendResponse('YIZHENG:$target');
          return;
        case '椎锋':
          if (target == null) {
            _showToast('【椎锋】请先点选一名目标角色');
            return;
          }
          _sendResponse('ZHUFENG:$target');
          return;
        case '魄袭':
          if (target == null) {
            _showToast('【魄袭】请先点选一名目标角色');
            return;
          }
          _sendResponse('POXI:$target');
          return;
        case '攻心':
          if (target == null) {
            _showToast('【攻心】请先点选一名目标角色');
            return;
          }
          _sendResponse('GONGXIN:$target');
          return;
        case '英霸':
          if (target == null) {
            _showToast('【英霸】请先点选一名目标角色');
            return;
          }
          _sendResponse('YINGBA:$target');
          return;
        case '克构':
          if (target == null) {
            _showToast('【克构】请先点选一名目标角色');
            return;
          }
          _sendResponse('KEGOU:$target');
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

    // 【神鲁肃·定州】交牌：手牌 + 装备牌，恰好 X 张；回答格式 `H<i>,E<槽名>`。
    if (_isDingZhouPick) {
      final tokens = <String>[
        for (final i in list) 'H$i',
        for (final k in _discardEquipKeys) 'E$k',
      ];
      if (tokens.length != _dingZhouNeed) {
        _showToast(
            '【定州】需恰好交给 $_dingZhouNeed 张牌，当前已选 ${tokens.length} 张');
        return;
      }
      _sendResponse(tokens.join(','));
      return;
    }

    // 【韩悝·宵赂】给牌：原生「手牌区选 2 张 + 点击牌桌一名其他角色 + 确定」
    if (_isXiaoLuGive) {
      if (list.length != 2) {
        _showToast('【宵赂】请选择恰好 2 张手牌');
        return;
      }
      if (_selectedTargetIds.isEmpty) {
        _showToast('【宵赂】请在上方席位点击一名其他角色');
        return;
      }
      _sendResponse(
          'XIAOLUGIVE:${_selectedTargetIds.first}:${list.join(',')}');
      return;
    }

    // 【贯石斧】：与弃牌阶段同一套多选状态机（手牌 + 其它装备合计 2 张），
    // 回答格式 `H<i>,E<槽名>`，服务端统一解析；不再有独立弹窗或特殊选牌逻辑。
    if (_isGuanShiFuDiscard) {
      final tokens = <String>[
        for (final i in list) 'H$i',
        for (final k in _discardEquipKeys) 'E$k',
      ];
      if (tokens.length != 2) {
        _showToast('【贯石斧】需恰好弃置 2 张牌，当前已选 ${tokens.length} 张');
        return;
      }
      _sendResponse(tokens.join(','));
      return;
    }

    if (_isJueZhiPick) {
      final tokens = <String>[
        for (final i in list) 'H$i',
        for (final k in _discardEquipKeys) 'E$k',
      ];
      if (tokens.length < 2) {
        _showToast('【爵制】至少需要弃置 2 张牌，当前已选 ${tokens.length} 张');
        return;
      }
      _sendResponse(tokens.join(','));
      return;
    }

    // 【通用多区弃牌协议】ASK_DISCARD：手牌 H<i> + 装备 E<槽名> 一起提交
    if (_isAskDiscard) {
      final int need = _discardRequired ?? 0;
      final tokens = <String>[
        for (final i in list) 'H$i',
        for (final k in _discardEquipKeys) 'E$k',
      ];
      if (tokens.length != need) {
        _showToast('【弃牌】需弃置 $need 张牌，当前已选 ${tokens.length} 张');
        return;
      }
      _sendResponse(tokens.join(','));
      return;
    }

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

    // 【制衡】通用多区弃牌协议：手牌 H<i> + 装备 E<槽名> 一起提交
    if (_isZhiHengMode) {
      final tokens = <String>[
        for (final i in list) 'H$i',
        for (final k in _discardEquipKeys) 'E$k',
      ];
      if (tokens.isEmpty) {
        _showToast('【制衡】请先选择要弃置的牌（手牌或装备）');
        return;
      }
      _sendResponse('ZHIHENG:${tokens.join(',')}');
      return;
    }

    if (_selectedIndices.isEmpty) return;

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
        _optimisticPlay(cIdx);
      }
    } else if (_isCardRequiringTarget(card)) {
      if (_selectedTargetIds.isEmpty) {
        _showToast("请先在圆桌上点击指定目标！");
        return;
      }
      // 【方天画戟】：最后一张手牌【杀】可同时指向最多 3 名目标（逗号分隔交给服务端）
      _sendResponse(_fangTianMultiTarget
          ? '$cIdx:${_selectedTargetIds.join(",")}'
          : '$cIdx:${_selectedTargetIds.first}');
      _optimisticPlay(cIdx);
    } else {
      _sendResponse(cIdx.toString());
      _optimisticPlay(cIdx);
    }
  }

  /// 出牌瞬时离手：本地立刻把这张牌从手牌区移走，并抛一张飞向中央结算台，
  /// 不等服务端把伤害/响应/结算链跑完。服务端随后的 SYNC_STATE 会以服务端手牌
  /// 为准再覆盖一次，因此即使这一手被判定无效也不会残留。
  void _optimisticPlay(int cardIndex) {
    if (!FeatureFlags.instance.isFeatureEnabled('instant_play_hand')) return;
    final int pos = _handCards.indexWhere((c) => c.index == cardIndex);
    if (pos < 0) return;
    final CardModel card = _handCards[pos];
    _refresh(() {
      _handCards.removeAt(pos);
      _selectedIndices.clear();
    });
    _spawnFlight(
      fromPos: _stageCenterOf(_handKey),
      dest: 'center',
      typeKey: card.typeKey,
      name: card.name,
      points: card.points,
      isRed: card.suitKey == 'HEART' || card.suitKey == 'DIAMOND',
      width: 84,
      height: 118,
    );
  }

  void _onCardDroppedToTarget(CardModel card, String targetId) {
    if (!_isMyTurn ||
        _isResponding ||
        _isDiscardPhase ||
        _isJueZhiPick ||
        _isDingZhouPick) {
      return;
    }
    final bool isStar = _starCards.any((CardModel c) => identical(c, card));
    // 「星」牌走同一条出牌链路，只是协议前缀带 STAR（服务端把它临时视作手牌结算）
    _sendResponse(isStar ? 'STAR:${card.index}:$targetId' : '${card.index}:$targetId');
    if (!isStar) _optimisticPlay(card.index);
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
    final bool isStar = _starCards.any((CardModel c) => identical(c, card));
    if (_isDiscardPhase || _isJueZhiPick || _isDingZhouPick) {
      if (isStar) return;
      _refresh(() {
        if (_isJueZhiPick || _isDingZhouPick) {
          // 爵制 / 定州可多选：再点一次同一张即取消，其余累加
          if (!_selectedIndices.add(card.index)) {
            _selectedIndices.remove(card.index);
          }
        } else {
          _selectedIndices
            ..clear()
            ..add(card.index);
        }
      });
      _showToast(_isJueZhiPick || _isDingZhouPick
          ? '已选 ${_selectedIndices.length} 张，点「确定」'
          : '已选择【${card.name}】，点「确定」弃置');
      return;
    }
    if (!_isMyTurn && !_isResponding) {
      _showToast('现在还轮不到你出牌');
      return;
    }
    if (_isCardRequiringTarget(card)) {
      _refresh(() {
        if (isStar) {
          _selectedStarIndices
            ..clear()
            ..add(card.index);
          _selectedIndices.clear();
        } else {
          _selectedIndices
            ..clear()
            ..add(card.index);
          _selectedStarIndices.clear();
        }
      });
      _showToast('【${card.name}】需要目标：点圆桌上的角色，或把牌拖到他身上');
      return;
    }
    if (isStar) {
      // 星牌不弹设置里的拖拽确认，直接走 STAR 协议
      _sendResponse('STAR:${card.index}');
      return;
    }
    if (AppSettings.instance.confirmDropPlay) {
      _confirmDropPlay(card);
      return;
    }
    _sendResponse(card.index.toString());
  }

  /// 设置里开了「拖拽出牌需要确认」时，弹一个轻量确认框（全局浮层，非路由）
  Future<void> _confirmDropPlay(CardModel card) async {
    final bool? ok = await GlobalOverlays.instance.confirm(
      title: '确认出牌',
      message: '确定要打出【${card.name}${card.suitSymbol}${card.points}】吗？',
      confirmText: '出牌',
      cancelText: '再想想',
    );
    if (!mounted) return;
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
    // 必须显式 scheduleFrame：没有帧驱动时（对手思考、等待响应）postFrameCallback
    // 会一直挂到下一次无关重绘才执行 —— 这就是「第一次点技能要卡一会才弹窗、
    // 再点一次很快」的根因。补上这一行，回调必定在下一帧立刻执行。
    WidgetsBinding.instance.scheduleFrame();
  }

  /// 「纯选目标」技能：点击后不需要选手牌，直接点亮场上合法目标。
  /// 谋诸葛亮【火计】出牌阶段限一次，只需指定一名其他存活角色；
  /// 神郭嘉【辉逝】、神鲁肃【定州】、司马师【景略】、十常侍【谣诼/窥机/逆取】等同样只选目标。
  ///
  /// 全局统一交互（防误触）：点击目标卡**只**高亮锁定（画光束）并点亮底部【确定】，
  /// 必须再点一次【确定】才向服务端发包；任何情况下都不允许「点目标即发包」。
  static const Set<String> pureTargetSkills = <String>{
    '解围',
    '行殇',
    '放逐',
    '火计',
    '辉逝',
    '定州',
    '景略',
    '谣诼',
    '窥机',
    '逆取',
    '义争',
    '椎锋',
    '魄袭',
    '攻心',
    '英霸',
    '克构',
  };

  bool get _isPureSkillTargetMode =>
      _activeSkill != null && pureTargetSkills.contains(_activeSkill);

  /// 纯选目标技能的合法目标判定（客户端预校验，服务端二次校验）。
  String? pureSkillTargetBlock(
    String skill, {
    required bool isMe,
    required bool alive,
    required int handCount,
    int equipCount = 0,
    int judgeCount = 0,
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
        // 谋曹丕的【放逐】消耗「颂」；曹髦的【放逐】由【潜龙】解锁，不消耗颂
        if (_heroName != '曹髦' && _songCount < 2) return '「颂」不足（需 ≥2）';
        return null;
      case '定州':
        if (isMe) return '【定州】只能对其他角色发动';
        if (equipCount + judgeCount < 1) return '目标场上没有牌';
        return null;
      case '景略':
        if (isMe) return '【景略】只能对其他角色发动';
        if (handCount < 1) return '目标没有手牌';
        return null;
      case '攻心':
        if (isMe) return '【攻心】只能对其他角色发动';
        if (handCount < 1) return '目标没有手牌';
        return null;
      case '英霸':
        if (isMe) return '【英霸】只能对其他角色发动';
        return null;
      case '克构':
        if (isMe) return '【克构】只能对其他角色发动';
        if (handCount < 1) return '目标没有手牌';
        return null;
      case '谣诼':
        if (isMe) return '【谣诼】只能对其他角色发动';
        if (handCount < 1) return '目标没有手牌';
        return null;
      case '窥机':
        if (isMe) return '【窥机】只能对其他角色发动';
        if (handCount < 1) return '目标没有手牌';
        return null;
      case '逆取':
        // 【逆取】可对任意存活角色（含自己）造成 1 点火焰伤害
        return null;
      case '义争':
        if (isMe) return '【义争】只能对其他角色发动';
        if (handCount < 1) return '目标没有手牌';
        if (_handCards.isEmpty) return '你没有手牌可用于拼点';
        return null;
      case '椎锋':
        if (isMe) return '【椎锋】只能对其他角色发动';
        return null;
      case '魄袭':
        if (isMe) return '【魄袭】只能对其他角色发动';
        if (handCount < 1) return '目标没有手牌';
        return null;
      default:
        return null;
    }
  }

  /// 点击目标武将卡（纯选目标技能：解围 / 行殇 / 放逐 / 火计 / 辉逝 / 定州 / 景略 / 谣诼 / 窥机 / 逆取）。
  ///
  /// 统一交互约定（防误触，全技能一致）：点击目标**只**进入「已选目标」高亮态并点亮底部【确定】，
  /// 必须再点一次【确定】才由 `_onConfirmAction` 正式向服务端发包；
  /// 再点同一名角色可取消选择。任何技能都不允许「点目标即发包」。
  void onPureSkillTargetTap(String targetId) {
    final String? skill = _activeSkill;
    if (skill == null || !pureTargetSkills.contains(skill)) return;
    _refresh(() {
      if (_selectedTargetIds.length == 1 && _selectedTargetIds.first == targetId) {
        _selectedTargetIds.clear();
      } else {
        _selectedTargetIds
          ..clear()
          ..add(targetId);
      }
    });
  }

  /// 记录「进入技能选择之前」的本阶段基准提示与确认态（只在不在技能态时记一次）。
  /// 用于退出技能态时把底部操作栏恢复成原本的样子（出牌阶段 = 【确定】/【结束出牌】）。
  void _snapshotPhasePrompt() {
    if (_activeSkill == null && _pendingSkill == null) {
      _phasePrompt = _askPrompt;
      _phaseConfirmAsk = _isConfirmAsk;
    }
  }

  /// 退出技能选择态的唯一入口：再次点击技能取消、点底部【取消】、取消转化 全部走这里。
  /// 只清技能态字段，并把 `_askPrompt` 恢复为进入前的基准提示，
  /// 绝不把 `_askPrompt` 置 null 让 `_buildPromptBar` 整条隐藏（按钮栏消失卡死）。
  void _cancelSkillSelection() {
    _refresh(() {
      _pendingSkill = null;
      _activeSkill = null;
      _skillParam = null;
      _conversionOption = 0;
      _selectedIndices.clear();
      _selectedTargetIds.clear();
      _isZhangBaMode = false;
      _isRenDeMode = false;
      _isZhiHengMode = false;
      _isChuHaiMode = false;
      final String? base = _phasePrompt;
      if (base != null) _askPrompt = base;
      _isConfirmAsk = _phaseConfirmAsk;
    });
  }

  void _onSkillTap(String name) {
    // 非选择类（确认型）技能：点技能只进入「高亮选中待确认」态并点亮底部【确定】，
    // 必须再点一次【确定】才发包，避免手滑一碰就发动。
    // 【辉逝】等纯选人技能不在确认型里，走下方 pureTargetSkills 分支（选目标 → 点【确定】才发包）。
    if (name == '扬威' ||
        name == '乱武' ||
        name == '慧识' ||
        name == '佐幸' ||
        name == '酒诗' ||
        name == '决进' ||
        name == '败移' ||
        name == '绽火' ||
        name == '奋怨' ||
        name == '将贤' ||
        name == '显略' ||
        name == '豪贤' ||
        name == '义贤' ||
        name == '砥贤' ||
        name == '智哲' ||
        name == '屯田') {
      if (_pendingSkill == name) {
        // 再次点击 = 取消（与底部【取消】同一复位入口）
        _cancelSkillSelection();
        return;
      }
      _snapshotPhasePrompt();
      _refresh(() {
        _pendingSkill = name;
        _activeSkill = name;
        _askPrompt = '【$name】';
        _isConfirmAsk = false;
        _selectedIndices.clear();
        _selectedTargetIds.clear();
      });
      return;
    }
    if (name == '清正') {
      // 曹髦的【清正】只在出牌阶段开始时由服务端自动询问（底部【确定】/【取消】），
      // 此技能按钮仅用于显示「可发动/不可发动」状态，不走谋曹操的手牌选花色流程。
      if (_heroName == '曹髦') return;
      _startQingZheng();
      return;
    }
    // 孙权【制衡】：手牌 + 装备区多选，底部【确定】提交 ZHIHENG 指令；
    // 点技能按钮等价于切换制衡模式（与提示条上的「制衡」胶囊一致）。
    if (name == '制衡') {
      _refresh(() {
        _isZhiHengMode = !_isZhiHengMode;
        _activeSkill = null;
        _isConfirmAsk = false;
        _selectedIndices.clear();
        _selectedTargetIds.clear();
        _discardEquipKeys.clear();
      });
      return;
    }
    // 裴秀【爵制】：点击技能直接请求服务端进入「选牌弃置」询问（手牌 / 装备牌均可点选）
    if (name == '爵制') {
      _sendResponse('JUEZHI');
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
    if (name == '克己') {
      _pickKeJiOption();
      return;
    }
    // 傅佥【破降】：原生点选 —— 技能按钮高亮后，直接在底部手牌区 / 装备区点亮 1 张牌，
    // 再点选 1 名其他角色，底部【确定】即可发动；不再弹任何中央选择面板。
    if (name == '破降') {
      if (_activeSkill == '破降') {
        _cancelSkillSelection();
        return;
      }
      _snapshotPhasePrompt();
      _refresh(() {
        _activeSkill = '破降';
        _skillParam = null;
        // 只留一句占位提示，让底部提示条出现；具体文案由 _displayPrompt 动态生成
        _askPrompt = '【破降】';
        _isResponding = false;
        _isConfirmAsk = false;
        _selectedIndices.clear();
        _selectedTargetIds.clear();
        _discardEquipKeys.clear();
      });
      return;
    }
    if (name == '天妒') {
      _pickTianDu();
      return;
    }
    // 谋诸葛亮【观星】：技能按钮同时也是「星」扩展栏的展开 / 收起开关。
    // 点一次 → 所有「星」牌从手牌区右侧平滑滑入（带醒目「星」标，可与手牌一样点选使用）；
    // 再点一次 → 平滑收回右侧；打出/结算完之后由 _sendResponse 自动收起。
    if (name == '观星') {
      _refresh(() {
        // 【观星】只是「星」牌扩展栏的查看开关：不进入 _activeSkill 状态，
        // 否则会被当成一个待选目标的技能（亮红线 / 屏蔽手牌）。
        _starExpanded = !_starExpanded;
        _activeSkill = null;
        _conversionOption = 0;
        _selectedIndices.clear();
        _selectedTargetIds.clear();
        _isZhangBaMode = false;
        _isRenDeMode = false;
        _isZhiHengMode = false;
        _isChuHaiMode = false;
        if (!_starExpanded) _selectedStarIndices.clear();
      });
      return;
    }
    // 十常侍常侍牌：点技能按钮即发指令，由服务端依次发起后续询问
    // （广材：判定循环后选接牌人；宵赂：摸 2 后二选一；妙语：选牌转化）。
    if (name == '广材') {
      _sendResponse('GUANGCAI');
      return;
    }
    if (name == '宵赂') {
      _sendResponse('XIAOLU');
      return;
    }
    // 【妙语】走通用转化引擎（ConversionRegistry 的 MiaoYuSpec），按选中手牌花色自动声明牌型
    // 谋大乔【国色】：二选一 —— ♦牌当【乐不思蜀】使用（转化），或弃置场上的一张【乐不思蜀】
    if (name == '国色') {
      _pickGuoSeOption();
      return;
    }
    // 纯选目标技能：不进入手牌选牌，直接点亮场上合法目标
    if (pureTargetSkills.contains(name)) {
      if (_activeSkill == name) {
        _cancelSkillSelection();
        return;
      }
      _snapshotPhasePrompt();
      _refresh(() {
        _activeSkill = name;
        // 统一确认约定：点技能先进入选目标态并弹出底部提示条，选完目标再点【确定】发包
        _askPrompt = '【$name】';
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
    if (_activeSkill == name) {
      _cancelSkillSelection();
      return;
    }
    _snapshotPhasePrompt();
    _refresh(() {
      _activeSkill = name;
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

  /// 【国色】二选一：1) ♦牌当【乐不思蜀】使用（接入通用转化引擎）；
  /// 2) 弃置场上一张【乐不思蜀】。两者结算后各摸 1 张牌（服务端负责）。
  void _pickGuoSeOption() {
    _refresh(() => _isConfirmAsk = false);
    _openChoice(
      title: '国色',
      hint: '选择一项发动【国色】（结算后摸 1 张牌）',
      twoColumn: true,
      options: const <AncientChoiceOption>[
        AncientChoiceOption(
            key: 'convert',
            label: '♦当【乐不思蜀】',
            subtitle: '将一张♦牌当【乐不思蜀】使用'),
        AncientChoiceOption(
            key: 'clear',
            label: '弃置【乐不思蜀】',
            subtitle: '弃置场上一张【乐不思蜀】，然后摸 1 张牌'),
      ],
      onPick: (k) {
        if (k == 'clear') {
          _sendResponse('GUOSECLEAR');
          return;
        }
        _snapshotPhasePrompt();
        _refresh(() {
          _activeSkill = '国色';
          _askPrompt = '【国色】';
          _conversionOption = 0;
          _selectedIndices.clear();
          _selectedTargetIds.clear();
        });
      },
    );
  }

  /// 【克己】本阶段是否已发动过：直接读服务端公开标记「克己 X」的说明文案。
  /// 标记由 MarkDisplay 在每次状态同步时按回合重新生成（觉醒后每回合仅限一次），
  /// 因此不会再出现「本地掩码永不重置 → 永久锁死」的问题。
  bool _keJiUsed(int option) {
    for (final m in _myMarks) {
      if (m.name == '克己') {
        final String d = m.desc;
        // 觉醒后二选一：服务端只挂一个统一标记，两项同时锁
        if (d.contains('已发动过一次')) return true;
        // 觉醒前两项互不干扰：各自只锁自己那项
        return option == 1 ? d.contains('弃牌叠甲') : d.contains('失血叠甲');
      }
    }
    return false;
  }

  /// 【治世】标记数（谋曹操）：服务端公开标记「治世 N」，决定奸雄摸牌数与清正弃牌种数。
  int get _zhiShiCount {
    for (final m in _myMarks) {
      if (m.name == '治世') {
        final int? n = int.tryParse(m.count.split('/').first.trim());
        if (n != null) return n;
      }
    }
    return 0;
  }

  /// 选项是否不可点：护甲满 / 次数已用 / 没有可弃的手牌 / 体力不足。
  bool _keJiLocked(int option) {
    if (_myArmor >= 5) return true;
    final bool awakened = _skills.any((s) => s.name == '夺荆');
    if (awakened ? (_keJiUsed(1) || _keJiUsed(2)) : _keJiUsed(option)) return true;
    if (option == 1 && _handCards.isEmpty) return true;
    // 选项2（失去 1 点体力换 2 点护甲）：即使只剩 1 点体力也可发动——
    // 先结算濒死（此时可以出【桃】自救），再拿到护甲。
    return false;
  }

  /// 【克己】出牌阶段二选一（AncientChoiceOverlay，禁止自造居中弹窗）。
  void _pickKeJiOption() {
    final bool awakened = _skills.any((s) => s.name == '夺荆');
    _openChoice(
      title: '克己',
      hint: awakened
          ? '已觉醒：每回合出牌阶段仅限发动一项（护甲 $_myArmor / 5）'
          : '未觉醒：两项各限一次（护甲 $_myArmor / 5）',
      options: [
        AncientChoiceOption(
          key: '1',
          label: '弃 1 手牌',
          cost: '+1 护甲',
          locked: _keJiLocked(1),
        ),
        AncientChoiceOption(
          key: '2',
          label: '失 1 体力',
          cost: '+2 护甲',
          locked: _keJiLocked(2),
        ),
      ],
      onPick: (v) {
        if (v == '1') {
          _refresh(() {
            _activeSkill = '克己';
            _conversionOption = 0;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
          });
          _showToast('【克己】请选择一张要弃置的手牌，然后点【确定】');
          return;
        }
        _sendResponse('KEJI:2');
      },
      onCancel: () => _refresh(() => _activeSkill = null),
    );
  }

  // ==================== 谋郭嘉 ====================

  /// 【天妒】当前是否阴面：读服务端公开标记「天妒·状态」的说明。
  bool get _tianDuYin {
    for (final m in _myMarks) {
      if (m.name == '天妒·阴') return true;
    }
    return false;
  }

  /// 【天妒】阳面印出的锦囊里，哪些需要点选目标角色。
  static const Set<String> tianDuTargetTricks = <String>{    'GUO_HE_CHAI_QIAO',
    'SHUN_SHOU_QIAN_YANG',
    'DUEL',
    'HUO_GONG',
    'TIE_SUO_LIAN_HUAN',
  };

  /// 【天妒】本阶段是否已发动：服务端在公开标记「天妒」的说明里追加「本回合已发动」。
  bool get _tianDuUsed {
    for (final m in _myMarks) {
      if (m.name.startsWith('天妒·') && m.desc.contains('本回合已发动')) {
        return true;
      }
    }
    return false;
  }

  bool get _tianDuNeedsTarget => _activeSkill == '天妒' &&
      _tianDuTrick != null &&
      tianDuTargetTricks.contains(_tianDuTrick);

  /// 【天妒】印出的锦囊中文名（提示栏用）。
  String _tianDuTrickName(String key) {
    switch (key) {
      case 'WU_ZHONG_SHENG_YOU':
        return '无中生有';
      case 'GUO_HE_CHAI_QIAO':
        return '过河拆桥';
      case 'SHUN_SHOU_QIAN_YANG':
        return '顺手牵羊';
      case 'DUEL':
        return '决斗';
      case 'HUO_GONG':
        return '火攻';
      case 'TIE_SUO_LIAN_HUAN':
        return '铁索连环';
      case 'NAN_MAN_RU_QIN':
        return '南蛮入侵';
      case 'WAN_JIAN_QI_FA':
        return '万箭齐发';
      case 'TAO_YUAN_JIE_YI':
        return '桃园结义';
      case 'WU_GU_FENG_DENG':
        return '五谷丰登';
      default:
        return key;
    }
  }

  /// 【天妒】入口：阴面直接判定拿牌；阳面先选要印的普通锦囊。
  void _pickTianDu() {
    if (_tianDuYin) {
      _sendResponse('TIANDU:1');
      return;
    }
    _openChoice(
      title: '天妒 · 阳',
      hint: '弃置 2 张手牌，视为使用一张普通锦囊（虚拟锦囊可被【无懈可击】响应）',
      twoColumn: true,
      options: const [
        AncientChoiceOption(key: 'WU_ZHONG_SHENG_YOU', label: '无中生有'),
        AncientChoiceOption(key: 'GUO_HE_CHAI_QIAO', label: '过河拆桥'),
        AncientChoiceOption(key: 'SHUN_SHOU_QIAN_YANG', label: '顺手牵羊'),
        AncientChoiceOption(key: 'DUEL', label: '决斗'),
        AncientChoiceOption(key: 'HUO_GONG', label: '火攻'),
        AncientChoiceOption(key: 'TIE_SUO_LIAN_HUAN', label: '铁索连环'),
        AncientChoiceOption(key: 'NAN_MAN_RU_QIN', label: '南蛮入侵'),
        AncientChoiceOption(key: 'WAN_JIAN_QI_FA', label: '万箭齐发'),
        AncientChoiceOption(key: 'TAO_YUAN_JIE_YI', label: '桃园结义'),
        AncientChoiceOption(key: 'WU_GU_FENG_DENG', label: '五谷丰登'),
      ],
      onPick: (String v) {
        _refresh(() {
          _activeSkill = '天妒';
          _tianDuTrick = v;
          _selectedIndices.clear();
          _selectedTargetIds.clear();
        });
        _showToast(
          '【天妒】请选择 2 张手牌${_tianDuNeedsTarget ? '，并点选目标角色' : ''}，然后点【确定】',
        );
      },
      onCancel: () => _refresh(() => _activeSkill = null),
    );
  }

  /// 【遗计】分配：可分配的牌 / 其他存活角色（由服务端提示解析而来，状态挂在 screen 上）。
  void _startYiJiDistribute(String prompt) {
    final parts = prompt.split('|');
    if (parts.length < 4) {
      _sendResponse('YIJI:');
      return;
    }
    final String mode = parts[1].trim();
    _yiJiCards = parts[2]
        .split(',')
        .where((s) => s.contains('~'))
        .map((s) => s.split('~'))
        .toList();
    _yiJiOthers = parts[3]
        .split(',')
        .where((s) => s.contains('~'))
        .map((s) => s.split('~'))
        .toList();
    _yiJiSingle = mode == 'SINGLE';
    _yiJiAnswer.clear();
    _yiJiForcedTarget = null;
    _yiJiStep(_yiJiSingle ? '【遗计·濒死】' : '【遗计】', _yiJiCards);
  }

  void _yiJiStep(String title, List<List<String>> remaining) {
    if (remaining.isEmpty) {
      _finishYiJi();
      return;
    }
    _openChoice(
      title: title,
      hint: '选择要交给他人的牌；不想再给就点「结束分配」（其余自留）',
      options: <AncientChoiceOption>[
        for (final c in remaining)
          AncientChoiceOption(key: c[0], label: c.length > 1 ? c[1] : c[0]),
        if (_yiJiAnswer.isNotEmpty)
          const AncientChoiceOption(key: 'DONE', label: '结束分配'),
      ],
      onPick: (String v) {
        if (v == 'DONE') {
          _finishYiJi();
          return;
        }
        _yiJiPickReceiver(title, v, remaining);
      },
      onCancel: _finishYiJi,
    );
  }

  void _yiJiPickReceiver(String title, String cardIdx, List<List<String>> remaining) {
    String cardLabel = cardIdx;
    for (final c in remaining) {
      if (c[0] == cardIdx && c.length > 1) cardLabel = c[1];
    }
    _openChoice(
      title: '$title · $cardLabel',
      hint: _yiJiSingle ? '团战：两牌须交给同一名其他角色' : '可以交给任意一名其他存活角色，或自留',
      options: <AncientChoiceOption>[
        const AncientChoiceOption(key: '0', label: '自留'),
        for (final o in _yiJiOthers)
          if (!_yiJiSingle ||
              _yiJiForcedTarget == null ||
              _yiJiForcedTarget == o[0])
            AncientChoiceOption(key: o[0], label: o.length > 1 ? o[1] : o[0]),
      ],
      onPick: (String t) {
        _yiJiAnswer.add(cardIdx);
        _yiJiAnswer.add(t);
        if (t != '0' && _yiJiSingle) _yiJiForcedTarget = t;
        final rest = remaining.where((c) => c[0] != cardIdx).toList();
        _yiJiStep(title, rest);
      },
      onCancel: _finishYiJi,
    );
  }

  void _finishYiJi() {
    final sb = StringBuffer('YIJI:');
    for (int i = 0; i + 1 < _yiJiAnswer.length; i += 2) {
      sb.write('${_yiJiAnswer[i]}:${_yiJiAnswer[i + 1]}:');
    }
    final String text = sb.toString();
    _refresh(() {
      _yiJiCards = const <List<String>>[];
      _yiJiOthers = const <List<String>>[];
      _yiJiAnswer.clear();
      _yiJiForcedTarget = null;
    });
    _sendResponse(text);
  }

  /// 【清正】第一步：点技能后只进入「选目标」态（手牌区不再逐张勾选），
  /// 点选一名有手牌的其他角色并点【确定】后，再由中央弹窗选择要弃置的花色。
  void _startQingZheng() {
    final int need = 3 - _zhiShiCount;
    if (need <= 0) {
      _showToast('【治世】已使需要弃置的花色数为 0，无法发动【清正】');
      return;
    }
    final Set<String> suits = <String>{
      for (final c in _handCards) c.suitKey,
    };
    if (suits.length < need) {
      _showToast('手牌花色不足（需 $need 种）');
      return;
    }
    _refresh(() {
      _activeSkill = '清正';
      _skillParam = null;
      _askPrompt = '【清正】';
      _selectedIndices.clear();
      _selectedTargetIds.clear();
    });
  }

  /// 【清正】第二步：中央弹窗选择要弃置的花色（只列出当前手牌中拥有的花色，附带张数）。
  /// 需要正好（3－治世）种；每选一种自动累积，选满后一次性提交
  /// `QINGZHENG:<花色,花色>:<目标id>`（服务端弃置所选花色的全部手牌并进入看牌对比）。
  void _pickQingZhengSuits(String targetId, List<String> picked) {
    final int need = 3 - _zhiShiCount;
    if (picked.length >= need) {
      _sendResponse('QINGZHENG:${picked.join(',')}:$targetId');
      return;
    }
    final Map<String, int> counts = <String, int>{};
    for (final c in _handCards) {
      counts[c.suitKey] = (counts[c.suitKey] ?? 0) + 1;
    }
    const List<String> order = <String>['SPADE', 'HEART', 'CLUB', 'DIAMOND'];
    final List<String> suitKeys = <String>[
      ...order.where((s) => (counts[s] ?? 0) > 0 && !picked.contains(s)),
      ...counts.keys.where((s) => !order.contains(s) && !picked.contains(s)),
    ];
    if (suitKeys.isEmpty) {
      _refresh(() {
        _activeSkill = null;
        _askPrompt = null;
        _selectedTargetIds.clear();
      });
      return;
    }
    _openChoice(
      title: '清正 · 选择弃置花色',
      hint: '还需选择 ${need - picked.length} 种花色的全部手牌',
      twoColumn: true,
      options: <AncientChoiceOption>[
        for (final String s in suitKeys)
          AncientChoiceOption(
            key: s,
            label: '${_suitSymbolOf(s)} ${_suitCn(s)} · ${counts[s]} 张',
          ),
      ],
      onPick: (String s) => _pickQingZhengSuits(targetId, <String>[...picked, s]),
      onCancel: () => _refresh(() {
        _activeSkill = null;
        _askPrompt = null;
        _selectedTargetIds.clear();
      }),
    );
  }

  /// 【篡权】：选择要开启的全局光环。
  void _pickCuanQuanAura() {
    const options = <List<String>>[
      ['0', '① 专政：全员体力调为 1、清空护盾；除司马昭外使用锦囊需额外弃一张手牌'],
      ['1', '② 群起：全员体力上限调为 1 并获得等量护盾；全场所有伤害 +1'],
    ];
    _openChoice(
      title: '篡权',
      hint: '开启哪一种光环？',
      options: <AncientChoiceOption>[
        for (final List<String> o in options)
          AncientChoiceOption(key: o[0], label: o[1]),
      ],
      onPick: (String v) {
        _refresh(() {
          _skillParam = v;
          _activeSkill = '篡权';
          _selectedIndices.clear();
          _selectedTargetIds.clear();
        });
      },
      onCancel: () => _refresh(() => _activeSkill = null),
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
    GlobalOverlays.instance.push<void>(
      (ctx) {
        int? picked = exiled.isEmpty ? null : exiled.first.cardId;
        return StatefulBuilder(
          builder: (ctx2, setLocal) {
            return OverlayShell(
              title: '成务',
              subtitle: '动用武将牌上的扣置牌',
              width: 620,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    exiled.isEmpty
                        ? '武将牌上没有扣置牌，无法发动【成务】。'
                        : '扣置于武将牌上的牌（点击选中要消耗的那张）：',
                    style: const TextStyle(color: kOverlayMuted, fontSize: 11.5),
                  ),
                  if (exiled.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 100,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: exiled.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final ec = exiled[i];
                          final bool on = picked == ec.cardId;
                          return GestureDetector(
                            onTap: () => setLocal(() => picked = ec.cardId),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: on ? kOverlayGold : const Color(0x22FFFFFF),
                                  width: 2,
                                ),
                              ),
                              child: CardFace(
                                typeKey: ec.typeKey,
                                name: ec.name,
                                suitSymbol: _suitSymbolOf(ec.suitKey),
                                points: ec.point,
                                isRed:
                                    ec.suitKey == 'HEART' || ec.suitKey == 'DIAMOND',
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
                  ],
                  const SizedBox(height: 10),
                  const Text('当作哪一种伤害牌使用？',
                      style: TextStyle(color: kOverlayMuted, fontSize: 11.5)),
                  const SizedBox(height: 6),
                  // 单一滚动区（禁止在浮层里再嵌套第二个滚动容器）
                  Expanded(
                    child: ListView.builder(
                      itemCount: types.length,
                      itemBuilder: (_, i) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: OverlayButton(
                            label: types[i][1],
                            width: double.infinity,
                            onTap: exiled.isEmpty
                                ? null
                                : () {
                                    GlobalOverlays.instance.pop<void>();
                                    _refresh(() {
                                      _skillParam = types[i][0];
                                      _chengWuCardId = picked;
                                      _activeSkill = '成务';
                                      _selectedIndices.clear();
                                      _selectedTargetIds.clear();
                                    });
                                  },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              actions: <Widget>[
                OverlayButton(
                  label: '取消',
                  onTap: () => GlobalOverlays.instance.pop<void>(),
                ),
              ],
            );
          },
        );
      },
      name: 'skill:成务',
    );
  }

  /// 把服务端 `|CAND|` 的牌名标签（如「青釭剑【黑桃6】」）匹配到自己的装备槽；
  /// 匹配不到返回 null（说明该候选不在自己装备栏里）。
  String? _ownEquipKeyForCandidateLabel(String rawLabel) {
    final String label = rawLabel.trim();
    String? matchSlot(String eqKey, String name) {
      final String n = name.trim();
      if (n.isEmpty || n == '无') return null;
      final String suit = _equipSuit[eqKey] ?? '';
      final String point = _equipPoint[eqKey] ?? '';
      final String suitCn = switch (suit) {
        'SPADE' => '黑桃',
        'HEART' => '红桃',
        'CLUB' => '草花',
        'DIAMOND' => '方片',
        _ => '',
      };
      if (suitCn.isEmpty || point.isEmpty) return null;
      return '$n【$suitCn$point】' == label ? eqKey : null;
    }

    return matchSlot('WEAPON', _weapon) ??
        matchSlot('ARMOR', _armor) ??
        matchSlot('OFFENSIVE_HORSE', _offHorse) ??
        matchSlot('DEFENSIVE_HORSE', _defHorse);
  }

  /// 尝试以「底部真实手牌区 / 装备栏」承载 `|CAND|` 牌候选。
  ///
  /// 返回 true 表示所有候选都来自自己手牌或自己的装备（进入 [_isCandOwnPick] 选牌态）；
  /// 返回 false 表示含他人手牌 / 场上牌等，保留原中央牌面浮层（如【景略】）。
  bool _tryStartOwnCandPick(List<List<String>> cands, String title) {
    final Set<int> handIds = <int>{
      for (final CardModel c in _handCards) c.cardId,
    };
    final Set<int> handCand = <int>{};
    final Map<String, String> equipCand = <String, String>{};
    for (final List<String> cand in cands) {
      if (cand.length < 2) return false;
      final String id = cand[0].trim();
      final int? intId = int.tryParse(id);
      if (intId != null && handIds.contains(intId)) {
        handCand.add(intId);
        continue;
      }
      final String? eqKey = _ownEquipKeyForCandidateLabel(cand[1]);
      if (eqKey != null) {
        equipCand[eqKey] = id;
        continue;
      }
      return false; // 有非自己手牌/装备的候选 → 保留原牌面浮层
    }
    if (handCand.isEmpty && equipCand.isEmpty) return false;
    _refresh(() {
      _isCandOwnPick = true;
      _candOwnTitle = title;
      _candOwnHandCardIds = handCand;
      _candOwnEquipIds = equipCand;
      _selectedIndices.clear();
      _discardEquipKeys.clear();
      _selectedTargetIds.clear();
      _isConfirmAsk = false;
    });
    return true;
  }

  /// 点【确定】提交自己手牌/装备选牌：回包所选的 cardId。
  void _confirmOwnCandPick() {
    if (!_isCandOwnPick) return;
    String? id;
    if (_discardEquipKeys.isNotEmpty) {
      id = _candOwnEquipIds[_discardEquipKeys.first];
    } else if (_selectedIndices.isNotEmpty) {
      final int idx = _selectedIndices.first;
      for (final CardModel c in _handCards) {
        if (c.index == idx) {
          id = '${c.cardId}';
          break;
        }
      }
    }
    if (id == null) {
      _showToast('请先在下方手牌区（或装备栏）点选一张牌');
      return;
    }
    _sendResponse(id);
  }

  /// 【景略 · 选择「死士」牌】：把目标手牌的真实 5:7 牌面渲染出来，
  /// 玩家看清牌画 / 花色 / 点数后点选 + 【确定】，不再走纯文字按钮条。
  /// 确定回包所选牌 id；取消 / 关闭回空串（服务端收到空串 = 取消发动）。
  /// 通用「真实牌面选牌」浮层：给 `|CAND|` 返回的手牌候选（`cardId~牌名标签`）
  /// 渲染 5:7 牌面。【景略】「死士」牌等共用；自己手牌/装备的候选改走底部真实手牌区。
  void _pickCandCard(List<List<String>> cands, String title) {
    // 候选牌全部属于自己（手牌 / 已装备牌）时，直接走底部真实手牌区（+ 主将卡装备栏）：
    // 【流离】【嬉战】【妙语】【却敌】【洛神】等服务端 `|CAND|` 选自己牌的询问全部在此收口，
    // 中央不再重画/遮挡底部手牌区。
    if (_tryStartOwnCandPick(cands, title)) return;
    const String overlayName = 'skill:牌面选牌';
    _pinnedOverlay = overlayName;
    GlobalOverlays.instance.push<void>(
      (ctx) => _JingLueCardPicker(
        cands: cands,
        title: title,
        subtitle: '看清牌面后点击一张牌，再点【确定】（取消则不发动）',
        onPick: (id) {
          _pinnedOverlay = null;
          GlobalOverlays.instance.pop<void>();
          _sendResponse(id);
        },
        onCancel: () {
          _pinnedOverlay = null;
          GlobalOverlays.instance.pop<void>();
          _sendResponse('');
        },
      ),
      name: overlayName,
      scrim: true,
      barrierDismissible: false,
    ).then<void>((_) {
      if (_pinnedOverlay == overlayName) _pinnedOverlay = null;
    });
  }

  void _pickJingLueCard(List<List<String>> cands) {
    const String overlayName = 'skill:景略·死士牌';
    _pinnedOverlay = overlayName;
    GlobalOverlays.instance.push<void>(
      (ctx) => _JingLueCardPicker(
        cands: cands,
        title: '景略 · 选择「死士」牌',
        subtitle: '看清牌面后点击一张牌标记为「死士」，再点【确定】',
        onPick: (id) {
          _pinnedOverlay = null;
          GlobalOverlays.instance.pop<void>();
          _sendResponse(id);
        },
        onCancel: () {
          _pinnedOverlay = null;
          GlobalOverlays.instance.pop<void>();
          _sendResponse('');
        },
      ),
      name: overlayName,
      scrim: true,
      barrierDismissible: false,
    ).then<void>((_) {
      if (_pinnedOverlay == overlayName) _pinnedOverlay = null;
    });
  }

  void _pickSongCost() {
    _openChoice(
      title: '颂',
      hint: '移去多少个【颂】标记？',
      options: const <AncientChoiceOption>[
        AncientChoiceOption(key: '2', label: '2 个【颂】→ 令一名角色摸三张牌'),
        AncientChoiceOption(key: '3', label: '3 个【颂】→ 令一名角色回复 1 点体力'),
        AncientChoiceOption(key: '4', label: '4 个【颂】→ 追思一名已阵亡角色的技能'),
      ],
      onPick: (String v) {
        if (v == '4') {
          _pickZhuiSiTarget();
          return;
        }
        _refresh(() {
          _skillParam = v;
          _activeSkill = '颂';
          _selectedTargetIds.clear();
        });
      },
      onCancel: () => _refresh(() => _activeSkill = null),
    );
  }

  /// 【颂·4个】追思：只能选择已阵亡的角色，追思其技能并失去【行殇】
  void _pickZhuiSiTarget() {
    final dead = _opponents.where((o) => !o.alive).toList();
    if (dead.isEmpty) {
      _showToast('【追思】当前没有已阵亡的角色可以追思');
      return;
    }
    _openChoice(
      title: '追思',
      hint: '选择一名已阵亡的角色，追思其技能',
      options: <AncientChoiceOption>[
        for (final o in dead)
          AncientChoiceOption(
            key: o.id,
            label: '${o.hero.isNotEmpty ? o.hero : o.name}（已阵亡）',
          ),
      ],
      onPick: (String v) => _sendResponse('SONG:4:$v'),
      onCancel: () => _refresh(() => _activeSkill = null),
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
    _later(const Duration(milliseconds: 1100), () {
      _refresh(() => _flashText = null);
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
    //
    // 重要：底部留白必须按**本层逻辑高度**（LayoutBuilder）计算。
    // 之前用 MediaQuery.sizeOf(context).height 的窗口像素来算，在 UI 缩放 / Windows
    // DPI 补偿后，缩放后的逻辑高度远小于窗口像素，留白会吃掉过多高度，
    // 把展台挤到只剩一半 —— 亮出的卡牌下半截（含底部印章）被直接裁切。
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, box) {
          final double reserve = box.maxHeight * 0.30 + 12;
          return Stack(
            children: [
              const Positioned.fill(
                child: IgnorePointer(child: ColoredBox(color: Color(0x2A000000))),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 44,
                bottom: reserve,
                // 用 FittedBox(scaleDown) 承载整块展台：内容放不下时等比缩小，
                // 保证整张 5:7 卡牌 + 底部印章 + 外框阴影永远完整可见（绝不裁切）。
                // （不能用「带裁剪的滚动视口」—— 内容比视口高时卡牌下半截会被直接切掉。）
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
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
          );
        },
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
    // 【拼点】选牌：所有手牌保持亮起，直接在底部真实手牌区任选一张。
    if (_isPindianPick) return true;
    // `|CAND|` 自己的手牌选牌：只亮起候选手牌，其余压暗（仍由点击逻辑拦截）。
    if (_isCandOwnPick) return _candOwnHandCardIds.contains(card.cardId);
    // 纯选目标技能（解围/行殇/放逐）：只需点目标武将卡，手牌一律不可选
    if (_isPureSkillTargetMode) return false;
    // 神郭嘉/曹髦确认型技能：等待点【确定】发指令，期间手牌不可用
    if (_pendingSkill == '慧识' ||
        _pendingSkill == '辉逝' ||
        _pendingSkill == '佐幸' ||
        _pendingSkill == '酒诗' ||
        _pendingSkill == '决进' ||
        _pendingSkill == '败移' ||
        _pendingSkill == '绽火' ||
        _pendingSkill == '奋怨' ||
        _pendingSkill == '将贤' ||
        _pendingSkill == '显略' ||
        _pendingSkill == '豪贤' ||
        _pendingSkill == '义贤' ||
        _pendingSkill == '砥贤' ||
        _pendingSkill == '智哲' ||
        _pendingSkill == '屯田') {
      return false;
    }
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
    // 【爵制】多选弃牌：所有手牌保持亮起，由【确定】的「至少 2 张」校验兜底
    if (_isJueZhiPick) return true;
    // 【定州】多选交牌：所有手牌保持亮起，由【确定】的「恰好 X 张」校验兜底
    if (_isDingZhouPick) return true;
    // 【宵赂】给牌：手牌任意选 2 张，选满后点击牌桌角色再确定
    if (_isXiaoLuGive) return true;
    // 【制衡】通用多区弃牌：所有手牌（以及装备栏）任意点选
    if (_isZhiHengMode) return true;
    // 【妙语】标准转化：按选中手牌的花色自动推导声明牌型（♥桃 / ♦火杀 / ♣闪 / ♠无懈可击）
    if (_activeSkill == '妙语') {
      final mp = _askPrompt ?? '';
      final s = card.suitKey.toUpperCase();
      final respondingNow = _isResponding ||
          _inResponseAsk ||
          mp.contains('【闪】') ||
          _promptAsksSha(mp) ||
          mp.contains('【桃】') ||
          mp.contains('【无懈可击】');
      if (respondingNow) {
        if (mp.contains('【闪】') && !mp.contains('视为【杀】')) {
          return s == 'CLUB' || card.typeKey.toUpperCase() == 'SHAN';
        }
        if (_promptAsksSha(mp)) {
          return s == 'DIAMOND' || isShaTypeKey(card.typeKey);
        }
        if (mp.contains('【桃】') || mp.contains('濒死')) {
          return s == 'HEART' ||
              card.typeKey.toUpperCase() == 'TAO' ||
              card.typeKey.toUpperCase() == 'JIU';
        }
        if (mp.contains('【无懈可击】')) {
          return s == 'SPADE' || card.typeKey.toUpperCase() == 'WU_XIE_KE_JI';
        }
        return false;
      }
      if (_selectedIndices.contains(card.index)) return true;
      if (_selectedIndices.length >= 2) return false;
      if (_selectedIndices.isEmpty) {
        return s == 'DIAMOND' ? _shaUsable : true;
      }
      for (final c in _handCards) {
        if (_selectedIndices.contains(c.index)) {
          return c.suitKey.toUpperCase() == s;
        }
      }
      return false;
    }
    // 【天妒·阳】：与弃牌阶段同款多选，所有手牌保持亮起，靠【确定】按钮的 2/2 计数兜底
    if (_activeSkill == '天妒' && _tianDuTrick != null) return true;
    // 【清正】：点技能后只选目标，花色改由中央弹窗选择 —— 手牌区不再点选
    if (_activeSkill == '清正') return false;
    // 【破降】原生点选：手牌全部保持亮起（只允许点亮 1 张，由点击逻辑自己限制）
    if (_activeSkill == '破降') return true;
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

    // 【奇正相生】目标盲出：【杀】或【闪】都可以打（提示里两者同时出现，
    // 不能走下面「求闪只亮闪」的单一口径）
    if (_isResponding &&
        _askPrompt != null &&
        _askPrompt!.contains('【奇正相生】') &&
        _askPrompt!.contains('打出一张')) {
      return isSha || card.typeKey.toUpperCase() == 'SHAN';
    }

    // 选了主动技以后可以用任意牌当技能消耗（或由技能做转化），不做置暗
    if (_activeSkill != null) {
      // 主动出牌阶段：转化源牌过滤统一由 ConversionSpec.canConvert 决定
      // （【武圣】任意牌可当杀；【龙胆】只亮可转化的基本牌）。
      // 响应期保留下面更细的口径：真【杀】/真【闪】本身就能直接打出，不该被技能置暗。
      final spec = _conversionSpec;
      final declared = _conversionDeclared;
      if (spec != null && declared != null && !_inResponseAsk && !_isResponding) {
        return spec.canConvert(card, declared, _conversionState);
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
          if (_activeSkill == '倾国') {
            final s = card.suitKey.toUpperCase();
            return s == 'SPADE' || s == 'CLUB';
          }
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
    if (card.typeKey == 'TAO') {
      // 【克己③】：谋吕蒙的【桃】只能用于自身濒死自救——非濒死询问时一律置灰
      final bool hasKeJi = _skills.any((s) => s.name == '克己');
      if (hasKeJi && !(_isResponding && (_askPrompt?.contains('濒死') ?? false))) {
        return false;
      }
      return _hp < _maxHp;
    }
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

  /// 牌桌内的古风选项面板：统一 push 到全局浮层层（GlobalOverlays），
  /// 不新建路由、不做过渡动画，点击技能即同一帧出现（零延迟瞬开）。
  /// 开关只让 GlobalOverlays 这一个通知器变化，牌桌底面（席位/结算台/手牌）零重建。
  /// 只允许整块中央面板的选项（【谋弈】博弈、谋曹丕专属的【行殇】/【放逐】/【追思】、
  /// 【颂威】、以及多选项的选牌型分配）——其余「分支二选一 / 三选一」一律走底部横排按钮条。
  static const Set<String> _centralOnlyChoiceTitles = <String>{
    '谋弈',
    '行殇',
    '行殇 · 追思',
    '放逐',
    '颂威',
    '追思',
    '讨灭',
  };

  bool _prefersBottomBar(String title, List<AncientChoiceOption> options, bool twoColumn) {
    if (twoColumn) return false;
    if (options.length > 4) return false;
    if (!FeatureFlags.instance.isFeatureEnabled('bottom_option_bar')) return false;
    for (final k in _centralOnlyChoiceTitles) {
      if (title.contains(k)) return false;
    }
    // 选牌 / 分配类（标题里带「遗计」「分配」）不属于技能分支，保持中央面板
    if (title.contains('遗计') || title.contains('分配')) return false;
    return true;
  }

  void _openChoice({
    required String title,
    required List<AncientChoiceOption> options,
    required ValueChanged<String> onPick,
    VoidCallback? onCancel,
    String? hint,
    bool twoColumn = false,
  }) {
    // 技能分支选择：走底部手牌区上方的横排古风按钮条（与倒计时同一条悬浮层），
    // 不再弹中央大面板；【谋弈】与谋曹丕专属面板保留原交互。
    if (_prefersBottomBar(title, options, twoColumn)) {
      _refresh(() {
        _bottomOptionTitle = title;
        _bottomOptionHint = hint ?? '';
        _bottomOptions = List<AncientChoiceOption>.of(options);
        _bottomOptionPick = onPick;
        _bottomOptionCancel = onCancel;
      });
      return;
    }
    GlobalOverlays.instance
        .choose(
          title: title,
          options: options,
          hint: hint,
          twoColumn: twoColumn,
          cancellable: onCancel != null,
          name: 'skill:$title',
        )
        .then<void>((String? key) {
          if (key == null) {
            onCancel?.call();
          } else {
            onPick(key);
          }
        });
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

  /// 曹髦【放逐】（【潜龙】解锁，不消耗「颂」）：两项效果二选一（AncientChoiceOverlay 双列面板）。
  void _showCaoMaoFangZhu(String targetId) {
    final targetName = _playerNameById(targetId) ?? '该角色';
    _openChoice(
      title: '放逐',
      twoColumn: true,
      hint: '对「$targetName」发动，效果持续到其下回合结束',
      options: const [
        AncientChoiceOption(
          key: '1',
          label: '所有技能失效',
          subtitle: '其全部武将技能失效（主动、被动与触发技）',
        ),
        AncientChoiceOption(
          key: '2',
          label: '不能使用除锦囊牌以外的手牌',
          subtitle: '其只能使用锦囊牌',
        ),
      ],
      onPick: (v) {
        _refresh(() {
          _activeSkill = null;
          _selectedTargetIds.clear();
        });
        _sendResponse('FANGZHU_CM:$targetId:$v');
      },
      onCancel: () => _refresh(() => _activeSkill = null),
    );
  }

  /// 通用原语①：座次调整 `[[SEATSWAP:...]]`（【神鲁肃·榻谟】【司马师·败移】等复用）。
  ///
  /// payload 形如 `1~p1~张三~谋关羽~魏~1;2~p2~李四~谋曹丕~魏~0`
  /// （位次号 ~ 玩家 id ~ 玩家名 ~ 武将名 ~ 势力 ~ 锁定 1/0）。后 4 段可省略，
  /// 省略时按当前对局状态自动补全；3 段形式 `位次~id~0/1` 只给锁定标记。
  /// 确定后回包 `SEAT_ORDER:id1,id2,...`（第 1 项即 1 号位）或双人互换 `SWAP_SEATS:a,b`。
  void _openSeatSwap(String raw) {
    final seats = <SeatSwapSeat>[];
    for (final chunk in raw.split(';')) {
      final t = chunk.trim();
      if (t.isEmpty) continue;
      final f = t.split('~').map((e) => e.trim()).toList();
      if (f.length < 2) continue;
      final int seatNo = int.tryParse(f[0]) ?? (seats.length + 1);
      final String id = f[1];
      if (id.isEmpty) continue;
      String name = f.length > 2 ? f[2] : '';
      String hero = f.length > 3 ? f[3] : '';
      String force = f.length > 4 ? f[4] : '';
      bool locked = false;
      if (f.length >= 6) {
        locked = f[5] == '1' || f[5].toLowerCase() == 'true' || f[5] == '锁定';
      } else if (f.length == 3 && (f[2] == '0' || f[2] == '1')) {
        locked = f[2] == '1';
        name = '';
      }
      // 缺省字段按当前对局状态补全：服务端只发「位次 + id」也能正常显示立绘与名字。
      if (id == widget.playerId) {
        if (name.isEmpty) name = widget.playerName;
        if (hero.isEmpty) hero = _heroName;
        if (force.isEmpty) force = _myFaction;
      } else {
        for (final o in _opponents) {
          if (o.id != id) continue;
          if (name.isEmpty) name = o.name;
          if (hero.isEmpty) hero = o.hero;
          if (force.isEmpty) force = o.faction;
          break;
        }
      }
      seats.add(SeatSwapSeat(
        seat: seatNo,
        id: id,
        name: name,
        hero: hero,
        force: force,
        locked: locked,
      ));
    }
    if (seats.length < 2) {
      _showToast('座次信息不完整，无法打开调整面板');
      return;
    }
    _refresh(() => _isConfirmAsk = false);
    _pinnedOverlay = SeatSwapOverlay.overlayName;
    SeatSwapOverlay.show(
      context,
      seats: seats,
      hint: '拖动武将卡到另一张武将卡上交换座次，锁定席位不可调整',
    ).then<void>((SeatSwapResult? r) {
      if (_pinnedOverlay == SeatSwapOverlay.overlayName) _pinnedOverlay = null;
      if (!mounted) return;
      _sendResponse(r?.payload ?? '');
    });
  }

  /// 通用原语②：选武将 / 选技能 `[[HEROPICK:...]]`（【追思】【司马师·擅立】【十常侍·结党】等复用）。
  ///
  /// payload 形如 `HERO|追思|选择一名已阵亡角色|<key>~<武将>~<副标题>~<技能1,技能2>;...`
  /// 依次为：模式（HERO / SKILL）、标题、提示、候选列表（`;` 分候选、`~` 分字段）。
  /// 双将（【结党】）时 title/hint 里可带 `主将：张让（滔乱）`，
  /// 顶部会展示主将将面与技能，下方是副将候选（最多 4 张）。
  /// 确定后回包：HERO → 候选 key；SKILL → 选中的技能名。
  void _openHeroSkillPicker(String raw) {
    final HeroPickPayload? payload = parseHeroPickPayload(raw);
    if (payload == null || payload.candidates.isEmpty) {
      _showToast('没有可选择的武将');
      return;
    }
    final HeroPickMode mode = payload.mode;
    final String title = payload.title;
    final String hint = payload.hint;
    final String mainHero = payload.mainHero;
    final bool dual = payload.isDualPick;
    final String effectiveTitle =
        title.isNotEmpty ? title : (dual ? '双将 · 选择副将' : '');
    _refresh(() => _isConfirmAsk = false);
    final String overlayName = HeroSkillPickerOverlay.overlayNameFor(
      mode: mode,
      title: effectiveTitle.isEmpty ? null : effectiveTitle,
    );
    _pinnedOverlay = overlayName;
    HeroSkillPickerOverlay.show(
      context,
      mode: mode,
      candidates: payload.candidates,
      title: effectiveTitle.isEmpty ? null : effectiveTitle,
      hint: hint.isEmpty ? null : hint,
      mainHero: mainHero,
      mainHeroSkills: payload.mainHeroSkills,
    ).then<void>((HeroPickResult? r) {
      if (_pinnedOverlay == overlayName) _pinnedOverlay = null;
      if (!mounted) return;
      _sendResponse(r?.payload ?? '');
    });
  }

  /// 通用原语③：移动场上牌 `[[MOVEFIELD:...]]`（【杨彪·让节】等复用）。
  ///
  /// 玩家已在牌桌上依次点选「源牌所在角色 → 目标角色」后，由服务端发本询问。
  /// 弹窗内双行槽位（上行源角色、下行目标角色），点击或拖拽把有牌槽位移到
  /// 另一行的对应空槽位；【确定】回包 `MOVE_CARD:cardId:fromPlayerId:toPlayerId:zone`，
  /// 取消回空串。`zone` 取目标槽位名（`WEAPON / ARMOR / OFFENSIVE_HORSE /
  /// DEFENSIVE_HORSE / JUDGE1..3`，延时锦囊槽按 1..3 编号）。
  void _openMoveFieldCard(String raw) {
    final MoveFieldPayload? payload = parseMoveFieldPayload(raw);
    if (payload == null || payload.rows.length < 2) {
      _showToast('场上牌信息不完整，无法打开移动面板');
      return;
    }
    _refresh(() => _isConfirmAsk = false);
    const String overlayName = MoveFieldCardOverlay.overlayName;
    _pinnedOverlay = overlayName;
    MoveFieldCardOverlay.show(
      context,
      title: payload.title,
      rows: payload.rows,
      hint: payload.hint,
      seconds: _secondsVN,
      totalSeconds: _countdownTotal,
    ).then<void>((MoveFieldResult? r) {
      if (_pinnedOverlay == overlayName) _pinnedOverlay = null;
      if (!mounted) return;
      _sendResponse(r?.payload ?? '');
    });
  }

  /// 通用原语④：双人看手牌 · 选 4 张不同花色弃置 `[[FOURSUIT:...]]`
  /// （【神甘宁·魄袭】【栗嵩·窥机】等复用）。
  ///
  /// 上行显示目标手牌、下行显示自己手牌；【确定】回包
  /// `FOURSUIT:ownerId:cardId,ownerId:cardId,...`（0 张 = `FOURSUIT:` 放弃），
  /// 取消回空串。
  void _openFourSuitDiscard(String raw) {
    final FourSuitPayload? payload = parseFourSuitPayload(raw);
    if (payload == null || payload.rows.length < 2) {
      _showToast('手牌信息不完整，无法打开选牌面板');
      return;
    }
    _refresh(() => _isConfirmAsk = false);
    const String overlayName = FourSuitDiscardOverlay.overlayName;
    _pinnedOverlay = overlayName;
    FourSuitDiscardOverlay.show(
      context,
      title: payload.title,
      rows: payload.rows,
      hint: payload.hint,
      rule: payload.rule,
      seconds: _secondsVN,
      totalSeconds: _countdownTotal,
      requireExactFour: payload.exact,
    ).then<void>((FourSuitResult? r) {
      if (_pinnedOverlay == overlayName) _pinnedOverlay = null;
      if (!mounted) return;
      _sendResponse(r?.payload ?? '');
    });
  }

  /// 通用原语⑤：拼点选牌展台（【义争】【谣诼】【除害】【推弑】【筹伐】等共用）。
  ///
  /// 出牌等待（可选自己的手牌，听到揭牌广播后自动进阶段）→ 同步揭牌 → 赢/没赢盖章 →
  /// 收进中央弃牌区。回包格式按服务端各技能的既有解析约定：
  /// - 【义争】【谣诼】：服务端按 cardId 匹配手牌（义争另支持下标兜底），回 `cardId`；
  /// - 【除害】【推弑】【筹伐】：`takeHandCard` 按手牌下标读取，回 `card.index`。
  /// 放弃统一回 `PASS`（服务端 `HandlerUtil.isPass` 视为不出牌 / 拼点取消）。
  void _handlePindianPrompt(String prompt) {
    final String skill = pindianSkillOf(prompt);
    final bool wantsCardId = prompt.contains('【义争】') || prompt.contains('谣诼');
    _refresh(() {
      _isConfirmAsk = false;
      _isPindianPick = true;
      _pindianWantsCardId = wantsCardId;
      _pindianTitle = skill;
      _selectedIndices.clear();
    });
    const String overlayName = PindianOverlay.overlayName;
    _pinnedOverlay = overlayName;
    PindianOverlay.show(
      context,
      title: skill,
      prompt: prompt,
      rule: pindianRuleOf(skill),
      myName: widget.playerName,
      seconds: _secondsVN,
      totalSeconds: _countdownTotal,
      onConfirm: _confirmPindianPick,
      onCancel: _cancelPindianPick,
    ).then<void>((_) {
      if (_pinnedOverlay == overlayName) _pinnedOverlay = null;
      // 展台被服务端取消 / 超时自动收起时，同步退出拼点选牌态，避免手牌区卡在选牌模式。
      if (_isPindianPick) {
        _refresh(() {
          _isPindianPick = false;
          _selectedIndices.clear();
        });
      }
    });
  }

  /// 【拼点】点【确定】：回包底部真实手牌区选中的那张牌（card.index 即手牌下标）。
  void _confirmPindianPick() {
    if (!_isPindianPick || _selectedIndices.isEmpty) return;
    final int idx = _selectedIndices.first;
    CardModel? picked;
    for (final CardModel c in _handCards) {
      if (c.index == idx) {
        picked = c;
        break;
      }
    }
    if (picked == null) return;
    final String answer = _pindianWantsCardId ? '${picked.cardId}' : '${picked.index}';
    PindianStage.instance.markSubmitted();
    _sendResponse(answer);
  }

  /// 【拼点】取消 / 放弃：回 PASS 并收起展台（展台【取消】与底部提示条共用）。
  void _cancelPindianPick() {
    if (!_isPindianPick) return;
    _isPindianPick = false;
    _sendResponse('PASS');
    if (GlobalOverlays.instance.topName == PindianOverlay.overlayName) {
      GlobalOverlays.instance.pop<void>();
    }
  }

  /// 服务端 `Command.ASK_PICK_HERO`（【十常侍·结党】等双将选副将）：
  /// 与 `[[HEROPICK:...]]` 同一套浮层与回包（key / 武将名）。
  void _onAskPickHero(String raw) {
    final HeroPickPayload? payload = parseHeroPickPayload(raw);
    if (payload == null || payload.candidates.isEmpty) {
      _showToast('没有可选择的武将');
      return;
    }
    final String title = payload.title.isNotEmpty
        ? payload.title
        : (payload.isDualPick ? '双将 · 选择副将' : '选择武将');
    final String hint = payload.hint;
    _refresh(() {
      _isResponding = true;
      _isConfirmAsk = false;
      _isDiscardPhase = false;
      _discardRequired = null;
      _isGuanShiFuDiscard = false;
      _isJueZhiPick = false;
      _isDingZhouPick = false;
      _isXiaoLuGive = false;
      _isPindianPick = false;
      _isCandOwnPick = false;
      _isAskDiscard = false;
      _askDiscardAllowEquip = false;
      _candOwnHandCardIds = <int>{};
      _candOwnEquipIds = <String, String>{};
      _dingZhouNeed = 0;
      _discardEquipKeys.clear();
      _askPrompt = hint.isEmpty ? '【$title】' : '【$title】$hint';
      _phasePrompt = _askPrompt;
      _phaseConfirmAsk = false;
      _selectedIndices.clear();
      _selectedTargetIds.clear();
      _isZhangBaMode = false;
      _isRenDeMode = false;
      _isZhiHengMode = false;
      _isChuHaiMode = false;
    });
    _startCountdown();
    _purgeStaleOverlays();
    _openHeroSkillPicker(raw);
  }

  /// 追思：已阵亡角色池（`playerId|玩家名|武将名;...`），选一名复制其技能。
  ///
  /// 改走通用【选武将】原语 [HeroSkillPickerOverlay]（与【司马师·擅立】同一套交互）：
  /// 立绘 / 势力 / 体力一眼可辨，确定后回包 `XINGSHANG:目标:4:阵亡者id`。
  /// 用阵亡者 id 而不是武将名作为第 4 段 —— 服务端 doZhuiSi 三种键都认，
  /// 而 id 唯一，场上出现同名武将时不会追思错人。
  void _handleXingShangPool(String data) {
    final target = _xingShangTargetId;
    final items = data.split(';').where((s) => s.trim().isNotEmpty).toList();
    if (items.isEmpty) {
      _showToast('没有可以被追思的已阵亡角色（每名角色每局仅能追思一次）');
      _refresh(() => _xingShangTargetId = null);
      return;
    }
    final candidates = <HeroPickCandidate>[];
    for (final it in items) {
      final seg = it.split('|').map((e) => e.trim()).toList();
      final String id = seg.isNotEmpty ? seg[0] : '';
      final String playerName = seg.length > 1 ? seg[1] : '';
      final String heroName = seg.length > 2 ? seg[2] : (seg.length > 1 ? seg.last : '');
      if (id.isEmpty && heroName.isEmpty) continue;
      candidates.add(HeroPickCandidate(
        key: id.isNotEmpty ? id : heroName,
        hero: heroName,
        extra: playerName,
      ));
    }
    if (candidates.isEmpty) {
      _showToast('没有可以被追思的已阵亡角色（每名角色每局仅能追思一次）');
      _refresh(() => _xingShangTargetId = null);
      return;
    }
    _refresh(() => _isConfirmAsk = false);
    final String overlayName = HeroSkillPickerOverlay.overlayNameFor(
      mode: HeroPickMode.hero,
      title: '行殇 · 追思',
    );
    _pinnedOverlay = overlayName;
    HeroSkillPickerOverlay.show(
      context,
      mode: HeroPickMode.hero,
      candidates: candidates,
      title: '行殇 · 追思',
      hint: '选择一名从未被追思过的已阵亡角色，获得其全部技能（不含主公技）',
    ).then<void>((HeroPickResult? r) {
      if (_pinnedOverlay == overlayName) _pinnedOverlay = null;
      if (!mounted) return;
      final String dead = r?.payload ?? '';
      if (dead.isNotEmpty) {
        if (target != null) {
          _sendResponse('XINGSHANG:$target:4:$dead');
        } else {
          _showToast('未找到【行殇】的发动目标，请重新选择目标');
        }
      }
      _refresh(() => _xingShangTargetId = null);
    });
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
    // 服务端按发动时机/条件下发 usable：非手动（被动/锁定）技能不再显示「本回合已发动」。
    final status = sk.sealText ??
        (sk.isManual
            ? (sk.usable ? '可以发动' : '当前不可发动')
            : '常驻生效');
    GlobalOverlays.instance.push<void>(
      (ctx) => OverlayShell(
        title: sk.name,
        subtitle: '$typeLabel · $status',
        // 技能标题旁渲染品阶徽章（七阶古风牌匾）
        headerTrailing: RankBadge(rarity: sk.rarity),
        width: 560,
        height: 340,
        child: SingleChildScrollView(
          child: Text(
            sk.desc.isEmpty ? '（暂无描述）' : sk.desc,
            style: const TextStyle(
                color: kOverlayText, fontSize: 13.5, height: 1.6),
          ),
        ),
        actions: <Widget>[
          OverlayButton(
            label: '知道了',
            primary: true,
            onTap: () => GlobalOverlays.instance.pop<void>(),
          ),
        ],
      ),
      name: 'skill:desc',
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
    GlobalOverlays.instance.push<void>(
      (ctx) => OverlayShell(
        title: title,
        subtitle: subtitle,
        width: 660,
        height: 560,
        child: skills.isEmpty
            ? const Center(
                child: Text('（没有可查看的技能）',
                    style: TextStyle(color: kOverlayMuted, fontSize: 13)),
              )
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final sk in skills)
                      _skillCardBlock(sk),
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
        actions: <Widget>[
          OverlayButton(
            label: '知道了',
            primary: true,
            onTap: () => GlobalOverlays.instance.pop<void>(),
          ),
        ],
      ),
      name: 'skill:list',
    );
  }

  /// 技能总览里的单张技能卡（纯色底 + 细边框，无阴影/无内层滚动）
  Widget _skillCardBlock(SkillModel sk) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: kOverlayInkRaised,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
            color: sk.isManual ? kOverlayGoldDim : const Color(0x22FFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Text(sk.name,
                style: TextStyle(
                    color: sk.isManual ? kOverlayGold : kOverlayText,
                    fontWeight: FontWeight.bold,
                    fontSize: 15)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0x22FFD54F),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0x44FFD54F)),
              ),
              child: Text(sk.typeLabel,
                  style:
                      const TextStyle(fontSize: 10.5, color: Color(0xFFFFE082))),
            ),
            // 技能品阶徽章（古风牌匾，七阶各具材质；普通也显示但最克制）
            const SizedBox(width: 6),
            RankBadge(rarity: sk.rarity, compact: true),
            const Spacer(),
            if (sk.hasCounter)
              Text('${sk.remain}/${sk.cap}',
                  style: const TextStyle(
                      fontSize: 11, color: Colors.cyanAccent)),
          ]),
          const SizedBox(height: 6),
          Text(sk.desc.isEmpty ? '（暂无描述）' : sk.desc,
              style: const TextStyle(
                  color: kOverlayMuted, fontSize: 12.5, height: 1.5)),
        ],
      ),
    );
  }

  void _showBanner(String text) {    _refresh(() {
      _bannerText = text;
      _bannerVisible = true;
    });
    _later(const Duration(milliseconds: 1400), () {
      _refresh(() => _bannerVisible = false);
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
      _selectedStarIndices.clear();
      _starExpanded = false;
      _activeSkill = null;
      _pendingSkill = null;
      _skillParam = null;
      _chengWuCardId = null;
      _huoGongDiscardSuit = null;
      _huoGongShown = null;
      _huoGongExposeMine = false;
      _isDiscardPhase = false;
      _discardRequired = null;
      _isGuanShiFuDiscard = false;
      _isJueZhiPick = false;
      _isDingZhouPick = false;
      _isXiaoLuGive = false;
      _isPindianPick = false;
      _isCandOwnPick = false;
      _isAskDiscard = false;
      _askDiscardAllowEquip = false;
      _candOwnHandCardIds = <int>{};
      _candOwnEquipIds = <String, String>{};
      _dingZhouNeed = 0;
      _discardEquipKeys.clear();
      _bottomOptions = const <AncientChoiceOption>[];
      _bottomOptionHint = '';
      _bottomOptionPick = null;
      _bottomOptionCancel = null;
      _phasePrompt = null;
      _phaseConfirmAsk = false;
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
    if (_isXiaoLuGive) return true;
    if (_askPrompt != null && _askPrompt!.contains('【选择目标】')) return true;
    const targetOnlySkills = {'解围', '雷击', '清正', '颂', '明策'};
    return _activeSkill != null && targetOnlySkills.contains(_activeSkill);
  }
}

/// 【景略 · 选择「死士」牌】看牌选牌面板：真实 5:7 牌面 + 点选金边高亮 + 【确定】。
class _JingLueCardPicker extends StatefulWidget {
  /// 每项 `[牌 id, 文字标签]`（服务端 `|CAND|` 的 `id~label` 解析结果）。
  final List<List<String>> cands;
  final String title;
  final String subtitle;
  final void Function(String id) onPick;
  final VoidCallback onCancel;

  const _JingLueCardPicker({
    required this.cands,
    required this.title,
    required this.subtitle,
    required this.onPick,
    required this.onCancel,
  });

  @override
  State<_JingLueCardPicker> createState() => _JingLueCardPickerState();
}

class _JingLueCardPickerState extends State<_JingLueCardPicker> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final List<Widget> cards = <Widget>[];
    for (int i = 0; i < widget.cands.length; i++) {
      final String id = widget.cands[i][0];
      String label = widget.cands[i][1];
      // 服务端手牌候选标签会带「（持有者名）」后缀：先剥掉再解析牌名/花色/点数。
      final int paren = label.lastIndexOf('（');
      if (paren > 0) label = label.substring(0, paren).trim();
      final parsed = parseCardLabel(label);
      // 只渲染能解析出真实牌名/花色/点数的候选；协议异常时绝不伪造 ♠ / ? 假牌。
      if (parsed == null) continue;
      final String name = parsed.$1;
      final String suit = parsed.$2;
      final String point = parsed.$3;
      final bool red = parsed.$4;
      final bool on = _picked == id;
      cards.add(
        GestureDetector(
          key: ValueKey<String>('jinglue-card-$id'),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _picked = id),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: on ? const Color(0x33FFC107) : Colors.transparent,
              border: Border.all(
                color: on ? const Color(0xFFFFD54F) : const Color(0x22FFFFFF),
                width: on ? 2.4 : 1,
              ),
              boxShadow: on
                  ? const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x66FFC107),
                        blurRadius: 14,
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // 5:7 比例：86 × 120.4
                CardFace(
                  typeKey: CardCatalog.typeKeyOfName(name) ?? name,
                  name: name,
                  suitSymbol: suit,
                  points: point,
                  isRed: red,
                  index: i + 1,
                  showIndex: false,
                  selected: on,
                  width: 86,
                  height: 86 * 7 / 5,
                ),
                const SizedBox(height: 4),
                Text(
                  name,
                  style: TextStyle(
                    color: on ? const Color(0xFFFFE082) : kOverlayMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return OverlayShell(
      title: widget.title,
      subtitle: widget.subtitle,
      width: 760,
      height: 520,
      child: cards.isEmpty
          ? const Center(
              child: Text(
                '候选牌数据格式异常，无法渲染牌面',
                style: TextStyle(color: kOverlayMuted, fontSize: 13),
              ),
            )
          : Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 14,
              children: cards,
            ),
      actions: <Widget>[
        OverlayButton(label: '取消', onTap: widget.onCancel),
        OverlayButton(
          label: '确定',
          icon: Icons.check,
          primary: true,
          onTap: _picked == null ? null : () => widget.onPick(_picked!),
        ),
      ],
    );
  }
}
