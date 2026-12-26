part of '../game_room_screen.dart';

/// 手机竖屏三段式牌桌：
///   1. 顶部对手区（身份徽章 + 迷你状态胶囊 + 对手网格）
///   2. 中部结算台（CenterStageView 等比缩放 + 阶段提示）
///   3. 底部主视角操控区（复用 `_bottomLayer`：迷你武将卡 + 技能条 + 手牌）
///
/// 仅在 [ScreenLayout.isPortraitMobile] 为真时启用；Windows 桌面端仍走原来的
/// `ScaledStage` 横屏布局。所有目标合法性判断沿用 `_buildBoard` 的同一套规则，
/// 避免桌面/手机出现「手机能点、桌面不能点」的分歧。
extension _GameRoomMobileExt on _GameRoomScreenState {
  Widget _buildMobileScaffold() {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFF0D0906),
      endDrawer: _buildLogDrawer(),
      body: SafeArea(
        child: Stack(
          key: _stageKey,
          children: [
            const GameBackground(),
            Positioned.fill(child: _MobileGameLayer(this)),
            Positioned.fill(child: _wuGuLayer),
            Positioned.fill(child: _effectsLayer),
            Positioned.fill(child: IgnorePointer(child: _buildAimLayer())),
            Positioned(left: 4, top: 44, child: DebugToolbarOverlay(host: this)),
            Positioned.fill(child: _conversionLayerWidget),
          ],
        ),
      ),
    );
  }

  // ==================== 顶部：身份徽章 + 状态胶囊 + 对手区 ====================

  Widget _buildMobileTopArea() {
    return Stack(
      children: [
        Positioned(
          left: 8,
          right: 8,
          top: 4,
          child: SizedBox(
            height: 40,
            child: Row(
              children: [
                _buildMobileIdentityBadge(),
                const SizedBox(width: 6),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      reverse: true,
                      child: Row(
                        children: [
                          _mobileStatusPill('$_deckInfo · 第$_roundNo轮'),
                          _buildMobileIconButton(
                            icon: AppSettings.instance.bgmEnabled
                                ? Icons.music_note
                                : Icons.music_off,
                            color: AppSettings.instance.bgmEnabled
                                ? const Color(0xFFFFD54F)
                                : Colors.white38,
                            tooltip: AppSettings.instance.bgmEnabled
                                ? '关闭背景音乐'
                                : '开启背景音乐',
                            onTap: _toggleBgm,
                          ),
                          _buildMobileIconButton(
                            icon: Icons.article_outlined,
                            tooltip: '战况日志',
                            onTap: () =>
                                _scaffoldKey.currentState?.openEndDrawer(),
                          ),
                          _buildMobileIconButton(
                            icon: Icons.power_settings_new,
                            color: const Color(0xFFEF9A9A),
                            tooltip: '退出对局',
                            onTap: _confirmExitFromMobile,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 8,
          right: 8,
          top: 48,
          bottom: 2,
          child: _buildMobileOpponentGrid(),
        ),
      ],
    );
  }

  Widget _buildMobileIdentityBadge() {
    final String seat = _seatCount > 0 ? '$_mySeat/$_seatCount号位' : '$_mySeat号位';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => GlobalOverlays.instance.info(
        title: '身份与局势',
        body:
            '身份：$_myRoleCn\n座次：$seat\n存活：$_aliveCount 人\n'
            '当前：第 $_roundNo 轮\n阶段：$_currentPhaseName\n'
            '${_isMyTurn ? '轮到你行动' : '等待其他角色行动'}',
      ),
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0x99000000),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x66FFD54F)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _isMyTurn
                  ? Icons.local_fire_department
                  : Icons.shield_outlined,
              size: 13,
              color: _isMyTurn
                  ? const Color(0xFFFFB74D)
                  : const Color(0xFFFFD54F),
            ),
            const SizedBox(width: 4),
            Text(
              '$_myRoleCn · $seat',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Color(0xFFFFE0B2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mobileStatusPill(String text) {
    return Container(
      margin: const EdgeInsets.only(right: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0x66000000),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x44FFD54F)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: Color(0xFF80DEEA),
        ),
      ),
    );
  }

  Widget _buildMobileIconButton({
    required IconData icon,
    required VoidCallback? onTap,
    String? tooltip,
    Color color = const Color(0xFFE8D7AE),
  }) {
    final Widget button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 40,
        height: 40,
        child: Icon(icon, size: 20, color: color),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }

  void _confirmExitFromMobile() {
    GlobalOverlays.instance
        .confirm(
      title: '退出对局',
      message: '退出后将离开房间并返回大厅。',
      confirmText: '退出',
      cancelText: '取消',
      danger: true,
    )
        .then((bool? ok) {
      if (ok == true && mounted) _safeExitToLobby();
    });
  }

  Widget _buildMobileOpponentGrid() {
    final List<OpponentModel> opps = _opponents;
    if (opps.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, box) {
        final int n = opps.length;
        final int cols = n <= 1 ? 1 : (n <= 4 ? 2 : 3);
        final int rows = (n / cols).ceil();
        final double ideal = n <= 1 ? 118.0 : (n <= 4 ? 104.0 : 88.0);
        final double availH = box.maxHeight.isFinite ? box.maxHeight : ideal;
        final double itemH = ((availH - 6.0 * (rows - 1)) / rows)
            .clamp(56.0, ideal)
            .toDouble();
        return GridView.builder(
          padding: EdgeInsets.zero,
          physics: const ClampingScrollPhysics(),
          itemCount: n,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisExtent: itemH,
            crossAxisSpacing: 6,
            mainAxisSpacing: 6,
          ),
          itemBuilder: (context, i) => _buildMobileOpponentCard(opps[i], itemH),
        );
      },
    );
  }

  Widget _buildMobileOpponentCard(OpponentModel o, double itemH) {
    final bool isTargetSelecting = _targetSelecting;
    final bool isOppTurn = _turnPlayerId == o.id;
    final String? selType = _selectedSingleTypeKey();
    final String oppHero = _changShiMain[o.id] ?? o.hero;
    final bool myFangZongInvalid =
        _myMarks.any((m) => m.name.contains('芳踪失效'));
    final bool oppFangZongInvalid =
        PlayerMark.parseList(o.marks).any((m) => m.name.contains('芳踪失效'));
    final int equipCount = (o.equips.isEmpty || o.equips == '-')
        ? 0
        : o.equips.split(',').length;
    final List<String> judgeNames = (o.judges.isEmpty || o.judges == '-')
        ? const <String>[]
        : o.judges.split(',');
    final TargetContext targetCtx = TargetContext(
      id: o.id,
      name: o.name,
      isMe: false,
      alive: o.alive,
      distance: o.distance,
      handCount: o.handCount,
      equipCount: equipCount,
      judgeCount: judgeNames.length,
      judgeNames: judgeNames,
      heroName: oppHero,
      fangZongInvalid: oppFangZongInvalid,
    );
    final bool pureSkillPick = _activeSkill == '破降' ||
        (_isTargetOnlyPrompt && _selectedSingleTypeKey() == null);
    final bool resting = _restingIds.contains(o.id);
    final String? restBlock =
        resting ? '该角色正在休整（下轮回归），无法成为目标' : null;
    final String? blockReason = restBlock ??
        ((isTargetSelecting && selType != null && !pureSkillPick)
            ? (_yiJueCancelled.contains(o.id)
                ? '受【义绝】影响，本回合不能对其使用牌'
                : targetBlockReason(
                    selType,
                    targetCtx,
                    attackRange: _attackRange,
                    wuShengLocked:
                        _activeSkill == '武圣' && _selectedTargetIds.isNotEmpty,
                    myHero: _heroName,
                    myFangZongInvalid: myFangZongInvalid,
                  ))
            : null);
    final bool selectable = isTargetSelecting &&
        (selType != null || pureSkillPick) &&
        blockReason == null;
    final String? pureSkill = _isPureSkillTargetMode ? _activeSkill : null;
    final String? pureBlock = pureSkill == null
        ? null
        : (restBlock ??
            pureSkillTargetBlock(
              pureSkill,
              isMe: false,
              alive: o.alive,
              handCount: o.handCount,
              equipCount: targetCtx.equipCount,
              judgeCount: targetCtx.judgeCount,
            ));
    final bool pureSelectable = pureSkill != null && pureBlock == null;
    final bool isSelected = _selectedTargetIds.contains(o.id);
    final bool outOfRange = (isTargetSelecting && blockReason != null) ||
        (pureSkill != null && pureBlock != null);
    final bool alive = o.alive;
    final double portraitH = (itemH - 10).clamp(36.0, 90.0).toDouble();
    final double portraitW = portraitH * 0.75;

    Color frame;
    if (isSelected) {
      frame = const Color(0xFFFFD54F);
    } else if (isOppTurn) {
      frame = const Color(0xFFFFB74D);
    } else if (o.dying) {
      frame = const Color(0xFFFF5252);
    } else if (!alive || resting) {
      frame = const Color(0x44FFFFFF);
    } else if (outOfRange) {
      frame = const Color(0x33FFFFFF);
    } else {
      frame = const Color(0x55FFD54F);
    }

    final String status = !alive
        ? '阵亡'
        : o.dying
            ? '濒死'
            : resting
                ? '休整'
                : o.flipped
                    ? '翻面'
                    : o.roleLabel;
    final String equipText = (o.equips.isEmpty || o.equips == '-')
        ? ''
        : o.equips;
    final String judgeText = judgeNames.isEmpty ? '' : '判 ${judgeNames.join(' ')}';

    return Opacity(
      opacity: (!alive || resting) ? 0.62 : 1.0,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _mobileTapOpponent(
          o,
          restBlock: restBlock,
          pureSkill: pureSkill,
          pureBlock: pureBlock,
          blockReason: blockReason,
          selType: selType,
        ),
        onLongPress: () => _showOpponentSkills(o),
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0x662F4B2C)
                : const Color(0xD914100A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: frame, width: isSelected ? 2 : 1.1),
          ),
          child: Stack(
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: SizedBox(
                      width: portraitW,
                      height: portraitH,
                      child: HeroPortrait(hero: oppHero, cacheWidth: 160),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                o.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFF0E3C2),
                                ),
                              ),
                            ),
                            if (o.seatNo > 0)
                              Text(
                                '${o.seatNo}号',
                                style: const TextStyle(
                                  fontSize: 9,
                                  color: Color(0x99FFE0B2),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              '♥ ${o.hp}/${o.maxHp}',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: o.hp <= 1
                                    ? const Color(0xFFFF8A80)
                                    : const Color(0xFFFFB74D),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '手 ${o.handCount}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xFFE0D3B8),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '距 ${o.distance}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xFF80DEEA),
                              ),
                            ),
                            if (o.armor > 0) ...[
                              const SizedBox(width: 6),
                              Text(
                                '甲 ${o.armor}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFFB0BEC5),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '$status${o.extraDefDistance > 0 ? ' · 防+${o.extraDefDistance}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 9.5,
                            color: Color(0xFFC9B99A),
                          ),
                        ),
                        if (equipText.isNotEmpty || judgeText.isNotEmpty)
                          Text(
                            [equipText, judgeText]
                                .where((e) => e.isNotEmpty)
                                .join(' | '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 9,
                              color: Color(0x88FFE0B2),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (selectable || pureSelectable)
                const Positioned(
                  right: 2,
                  bottom: 2,
                  child: Icon(
                    Icons.gps_fixed,
                    size: 14,
                    color: Color(0xFFFFD54F),
                  ),
                )
              else if (outOfRange)
                const Positioned(
                  right: 2,
                  bottom: 2,
                  child: Icon(
                    Icons.block,
                    size: 12,
                    color: Color(0x66FFFFFF),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _mobileTapOpponent(
    OpponentModel o, {
    required String? restBlock,
    required String? pureSkill,
    required String? pureBlock,
    required String? blockReason,
    required String? selType,
  }) {
    if (restBlock != null) {
      _flash('${o.name}：$restBlock', Colors.orangeAccent);
      return;
    }
    if (pureSkill != null) {
      if (pureBlock != null) {
        _flash('${o.name}：$pureBlock', Colors.orangeAccent);
        return;
      }
      onPureSkillTargetTap(o.id);
      return;
    }
    if (selType != null && blockReason != null) {
      _flash('${o.name}：$blockReason', Colors.orangeAccent);
      return;
    }
    _refresh(() {
      final isTieSuo = _selectedIndices.isNotEmpty &&
          _handCards.any((c) =>
              _selectedIndices.contains(c.index) &&
              c.typeKey == 'TIE_SUO_LIAN_HUAN');
      if (isTieSuo) {
        if (_selectedTargetIds.contains(o.id)) {
          _selectedTargetIds.remove(o.id);
        } else if (_selectedTargetIds.length < 2) {
          _selectedTargetIds.add(o.id);
        } else {
          _flash('【铁索连环】最多选择 2 名角色', Colors.orangeAccent);
        }
      } else if (_fangTianMultiTarget) {
        if (_selectedTargetIds.contains(o.id)) {
          _selectedTargetIds.remove(o.id);
        } else if (_selectedTargetIds.length < 3) {
          _selectedTargetIds.add(o.id);
        } else {
          _flash('【方天画戟】最多同时指定 3 名目标', Colors.orangeAccent);
        }
      } else {
        if (_selectedTargetIds.contains(o.id)) {
          _selectedTargetIds.clear();
        } else {
          _selectedTargetIds.clear();
          _selectedTargetIds.add(o.id);
        }
      }
    });
  }

  // ==================== 中部：结算台 ====================

  Widget _buildMobileCenterArea() {
    final List<PlayedCard> cards = <PlayedCard>[
      ..._shownCards,
      if (_huoGongShown != null)
        PlayedCard(
          name: _huoGongShown!['name'] ?? '展示牌',
          typeKey: _huoGongShown!['typeKey'],
          sourceName: _huoGongShown!['owner'] ?? '',
          points: _huoGongShown!['points'],
          watermark: '「${_huoGongShown!['owner'] ?? '目标'}」火攻展示',
        ),
    ];
    return Container(
      color: const Color(0x22000000),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CenterStageView(cards: cards),
                    if (_dodgedStamp) _buildDodgeStamp(),
                    if (_wuxieStampVisible) _buildWuxieStamp(),
                  ],
                ),
              ),
            ),
          ),
          if (_waitingForDodge)
            Text(
              '等待 ${_activeCardTargetNames.isEmpty ? '目标' : _activeCardTargetNames.join('、')} 响应【闪】…',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _natureColor(_activeNature),
              ),
            ),
          Text(
            '${_isMyTurn ? '你的回合' : '等待其他角色'} · $_currentPhaseName',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: Color(0xCCFFE0B2),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // ==================== 底部：主视角条 + 技能条 ====================

  Widget _buildMobileSelfStrip() {
    final String hero = _changShiMain[widget.playerId] ?? _heroName;
    final bool selected = _selectedTargetIds.contains(widget.playerId);
    final String marks =
        _myMarks.map((m) => m.name).where((n) => n.isNotEmpty).join(' · ');
    return SizedBox(
      height: 82,
      child: Row(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _mobileTapSelf,
            child: Container(
              width: 108,
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xCC15100A),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selected
                      ? const Color(0xFFFFD54F)
                      : const Color(0x66FFD54F),
                  width: selected ? 2 : 1.1,
                ),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: SizedBox(
                      width: 36,
                      height: 48,
                      child: HeroPortrait(hero: hero, cacheWidth: 160),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hero.isEmpty ? widget.playerName : hero,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFF0E3C2),
                          ),
                        ),
                        Text(
                          '♥ $_hp/$_maxHp',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFFFB74D),
                          ),
                        ),
                        Text(
                          _myRoleCn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 9.5,
                            color: Color(0xFFC9B99A),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Expanded(child: _buildMobileEquipSlots()),
                const SizedBox(height: 3),
                SizedBox(
                  height: 15,
                  child: Text(
                    marks.isEmpty ? '标记：无' : '标记：$marks',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: Color(0xFFC9B99A),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileEquipSlots() {
    String eq(String v) => (v.isEmpty || v == '无') ? '—' : v;
    String defHorse() {
      final String horse = eq(_defHorse);
      if (horse == '—') {
        return _extraDefDistance > 0 ? '+$_extraDefDistance' : '—';
      }
      return _extraDefDistance > 0
          ? '$horse +${_extraDefDistance + 1}'
          : horse;
    }

    final List<List<String>> slots = [
      ['武器', eq(_weapon)],
      ['防具', eq(_armor)],
      ['-1马', eq(_offHorse)],
      ['+1马', defHorse()],
    ];
    return Row(
      children: [
        for (final s in slots)
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(right: 4),
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0x9915100A),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0x33FFD54F)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    s[0],
                    style: const TextStyle(
                      fontSize: 8.5,
                      color: Color(0x99FFE0B2),
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    s[1],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: s[1] == '—'
                          ? Colors.white30
                          : const Color(0xFFE8D7AE),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMobileSkillBar() {
    final List<Widget> chips = <Widget>[
      if (_weapon.contains('丈八蛇矛'))
        SizedBox(width: 74, height: 44, child: _zhangBaChip(false)),
      for (final sk in _skills)
        SizedBox(width: 72, height: 44, child: _skillChip(sk, false)),
    ];
    return SizedBox(
      height: 44,
      child: chips.isEmpty
          ? const SizedBox.shrink()
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  for (final c in chips)
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: c,
                    ),
                ],
              ),
            ),
    );
  }

  void _mobileTapSelf() {
    final bool isTargetSelecting = _targetSelecting;
    if (_isPureSkillTargetMode) {
      final String? reason = pureSkillTargetBlock(
        _activeSkill!,
        isMe: true,
        alive: !_isDead,
        handCount: _handCards.length,
      );
      if (reason != null) {
        _flash('${widget.playerName}：$reason', Colors.orangeAccent);
        return;
      }
      onPureSkillTargetTap(widget.playerId);
      return;
    }
    final String? selType = _selectedSingleTypeKey();
    if (isTargetSelecting &&
        selType == null &&
        (_askPrompt?.contains('【选择目标】') ?? false)) {
      _refresh(() {
        if (_selectedTargetIds.contains(widget.playerId)) {
          _selectedTargetIds.remove(widget.playerId);
        } else {
          _selectedTargetIds
            ..clear()
            ..add(widget.playerId);
        }
      });
      return;
    }
    if (!isTargetSelecting || selType == null) return;
    final String? reason = _selfTargetBlockReason(selType);
    if (reason != null) {
      _flash('${widget.playerName}：$reason', Colors.orangeAccent);
      return;
    }
    _refresh(() {
      if (_selectedTargetIds.contains(widget.playerId)) {
        _selectedTargetIds.remove(widget.playerId);
      } else if (selType == 'HUO_GONG' || _selectedTargetIds.length < 2) {
        if (selType == 'HUO_GONG') {
          _selectedTargetIds.clear();
        }
        _selectedTargetIds.add(widget.playerId);
      } else {
        _flash('【铁索连环】最多选择 2 名角色', Colors.orangeAccent);
      }
    });
  }
}

/// 监听牌桌状态并重排三段式竖屏布局。各段仍复用原来的 `_boardLayer`/`_bottomLayer`
/// 等局部刷新层，避免把整棵桌面布局塞进手机屏幕。
class _MobileGameLayer extends StatefulWidget {
  const _MobileGameLayer(this.host);

  final _GameRoomScreenState host;

  @override
  State<_MobileGameLayer> createState() => _MobileGameLayerState();
}

class _MobileGameLayerState extends State<_MobileGameLayer> {
  late final Listenable _listenable = Listenable.merge(<Listenable>[
    widget.host._boardRev,
    widget.host._handRev,
    widget.host._promptRev,
    widget.host._fxRev,
  ]);

  @override
  void initState() {
    super.initState();
    _listenable.addListener(_onDirty);
  }

  void _onDirty() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _listenable.removeListener(_onDirty);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final double h = box.maxHeight;
        final double topH = h * 0.36;
        final double midH = h * 0.20;
        final double bottomH = h - topH - midH;
        return Stack(
          children: [
            Column(
              children: [
                SizedBox(
                  height: topH,
                  child: widget.host._buildMobileTopArea(),
                ),
                SizedBox(
                  height: midH,
                  child: widget.host._buildMobileCenterArea(),
                ),
                SizedBox(height: bottomH, child: widget.host._bottomLayer),
              ],
            ),
            // 提示条：悬浮在底部操作区上方（与桌面版语义一致，永不挤压手牌）
            Positioned(
              left: 0,
              right: 0,
              bottom: bottomH - 6,
              child: widget.host._promptLayer,
            ),
          ],
        );
      },
    );
  }
}
