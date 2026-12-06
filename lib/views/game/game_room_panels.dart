// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_brace_in_string_interps
part of '../game_room_screen.dart';

extension _GameRoomPanelsExt on _GameRoomScreenState {
  Widget _buildBottomBar(bool hasZhangBa, bool hasRenDe, bool hasZhiHeng,
      bool hasChuHai, {required double height}) {
    final overLimit = _maxHandCards > 0 && _handCards.length > _maxHandCards;

    return SizedBox(
      height: height,
      child: Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xCC150E09), const Color(0xFF0A0705)],
        ),
        border: const Border(top: BorderSide(color: Color(0x55FFC94D), width: 1.2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_askPrompt != null || _isConverting)
            // 只有倒计时秒数变化时重建这一个提示条，牌桌与手牌不受影响
            ValueListenableBuilder<int>(
              valueListenable: _secondsVN,
              builder: (context, secs, _) => ActionPromptBar(
              prompt: _displayPrompt,
              allowZeroSelection: _activeSkill == '据守',
              exactCount: _isDiscardPhase ? _discardRequired : null,
              isResponding: _isResponding,
              selectedCount: _selectedIndices.length,
              isZhangBaMode: _isZhangBaMode,
              isRenDeMode: _isRenDeMode,
              isZhiHengMode: _isZhiHengMode,
              isChuHaiMode: _isChuHaiMode,
              hasZhangBaWeapon: false, // 丈八蛇矛已改为技能栏主动技，底部不再提供切换按钮
              hasRenDeSkill: hasRenDe,
              hasZhiHengSkill: hasZhiHeng,
              hasChuHaiSkill: hasChuHai,
              hasTieSuoSelected: _selectedIndices.any((i) => _handCards
                  .any((c) => c.index == i && c.typeKey == 'TIE_SUO_LIAN_HUAN')),
              onRecastTieSuo: () {
                // 铁索连环没选目标时点这里 = 重铸（弃置此牌摸一张），带两段飞牌动画
                final c = _handCards.firstWhere(
                  (x) =>
                      x.typeKey == 'TIE_SUO_LIAN_HUAN' &&
                      _selectedIndices.contains(x.index),
                  orElse: () => _handCards.firstWhere(
                      (x) => x.typeKey == 'TIE_SUO_LIAN_HUAN',
                      orElse: () => _handCards.first),
                );
                _recastTieSuo(c);
              },
              secondsLeft: secs,
              totalSeconds: _countdownTotal,
              isTargetOnly: _isTargetOnlyPrompt,
              hasTarget: _selectedTargetIds.isNotEmpty,
              isConfirmAsk: _isConfirmAsk,
              isSkillConvert: _isConverting,
              onCancelSkill: () => _refresh(() {
                _activeSkill = null;
                _selectedIndices.clear();
                _selectedTargetIds.clear();
              }),
              onConfirm: _isConfirmAsk
                  ? () => _sendResponse('1')
                  : _onConfirmAction,
              onCancelSelection: () {
                _refresh(() {
                  _selectedIndices.clear();
                  _selectedTargetIds.clear();
                  _isZhangBaMode = false;
                  _isRenDeMode = false;
                  _isZhiHengMode = false;
                  _isChuHaiMode = false;
                });
              },
              onToggleZhangBa: () {
                _refresh(() {
                  _isZhangBaMode = !_isZhangBaMode;
                  _isRenDeMode = false;
                  _isZhiHengMode = false;
                  _isChuHaiMode = false;
                  _activeSkill = null;
                  _selectedIndices.clear();
                  _selectedTargetIds.clear();
                });
              },
              onToggleRenDe: () {
                _refresh(() {
                  _isRenDeMode = !_isRenDeMode;
                  _isZhangBaMode = false;
                  _isZhiHengMode = false;
                  _isChuHaiMode = false;
                  _activeSkill = null;
                  _selectedIndices.clear();
                  _selectedTargetIds.clear();
                });
              },
              onToggleZhiHeng: () {
                _refresh(() {
                  _isZhiHengMode = !_isZhiHengMode;
                  _isZhangBaMode = false;
                  _isRenDeMode = false;
                  _isChuHaiMode = false;
                  _activeSkill = null;
                  _selectedIndices.clear();
                  _selectedTargetIds.clear();
                });
              },
              onToggleChuHai: () {
                _refresh(() {
                  _isChuHaiMode = !_isChuHaiMode;
                  _isZhangBaMode = false;
                  _isRenDeMode = false;
                  _isZhiHengMode = false;
                  _activeSkill = null;
                  _selectedIndices.clear();
                  _selectedTargetIds.clear();
                });
              },
              onPass: () {
                // 取消 / 放弃：统一的 UI 点击音
                AudioService.instance.playSfx('click', volume: 0.55);
                // 【无懈可击】并发询问：放弃 = 告知服务端 PASS
                if (_wuxieAskId != null) {
                  _answerWuXie(false);
                  return;
                }
                _sendResponse(_isConfirmAsk ? '0' : 'PASS');
              },
            ),
            ),
          // 手牌 + 左右两侧：吃掉剩余高度（总高由外层 LayoutBuilder 按 26%~28% 分配）
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildLeftTools(),
                // 手牌
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: HandCardArea(
                          key: _handKey,
                          handCards: _handCards,
                          selectedIndices: _selectedIndices,
                          maxHandCards: _maxHandCards,
                          enabled: _askPrompt != null,
                          isPlayable: _isCardPlayableNow,
                          shaBonus: _myMarks.any((m) => m.name.contains('酒')),
                          // 技能转化：模式一（多选声明）在选中牌中央贴铭牌；
                          // 模式二（唯一声明）改为给所有可转化手牌贴下半部横向铭牌
                          conversionLabel: _isConverting && _conversionNeedsPanel
                              ? _conversionLabel
                              : null,
                          conversionBadge: _isConverting && !_conversionNeedsPanel
                              ? _conversionLabel
                              : null,
                          // 谋黄忠【烈弓①】：无武器时手牌里的【雷杀】/【火杀】按普通【杀】结算，
                          // 卡面中央常驻淡黄「殺」铭牌（出处：烈弓 · 谋黄忠）
                          passiveConversionLabel:
                              _lieGongNormalizesSha ? '殺' : null,
                          passiveConversionSource: '烈弓 · 谋黄忠',
                          passiveConversionTest: _lieGongNormalizesSha
                              ? (CardModel c) =>
                                  c.typeKey == 'FIRE_SHA' ||
                                  c.typeKey == 'THUNDER_SHA'
                              : null,
                          // 弃牌阶段：按住横向滑动即可连续勾选，不必一张张点
                          onSlideSelect: _isDiscardPhase
                              ? (idx) {
                                  if (!_selectedIndices.contains(idx)) {
                                    _refresh(() => _selectedIndices.add(idx));
                                  }
                                }
                              : null,
                          onCardTap: (card) {
                            // 选牌 / 取消选牌：轻点音
                            AudioService.instance
                                .playSfx('click', volume: 0.5);
                            // 无懈并发询问：点【无懈可击】直接应答，无需再按【确定】
                            if (_wuxieAskId != null) {
                              if (card.typeKey.toUpperCase() == 'WU_XIE_KE_JI') {
                                _answerWuXie(true);
                              } else {
                                _showToast('现在只能打出【无懈可击】，或点【放弃】跳过');
                              }
                              return;
                            }
                            if (_askPrompt == null) return;
                            // 【火攻】两步（展示 / 弃同花色）都是「只选一张」，点新牌即替换
                            if (_huoGongExposeMine || _huoGongDiscardSuit != null) {
                              _refresh(() {
                                if (_selectedIndices.length == 1 &&
                                    _selectedIndices.contains(card.index)) {
                                  _selectedIndices.clear();
                                } else {
                                  _selectedIndices
                                    ..clear()
                                    ..add(card.index);
                                }
                              });
                              return;
                            }
                            _refresh(() {
                              final isJuShou = _activeSkill == '据守';
                              final canMultiSelect = _isDiscardPhase ||
                                  _isRenDeMode ||
                                  _isZhiHengMode ||
                                  isJuShou ||
                                  _activeSkill == '乱击' ||
                                  _activeSkill == '突袭' ||
                                  (_askPrompt != null && _askPrompt!.contains("贯石斧"));
                              if (canMultiSelect) {
                                if (_selectedIndices.contains(card.index)) {
                                  _selectedIndices.remove(card.index);
                                } else if (!isJuShou ||
                                    _selectedIndices.length + _juShouEquips.length <
                                        2) {
                                  _selectedIndices.add(card.index);
                                }
                              } else if (_isZhangBaMode) {
                                if (_selectedIndices.contains(card.index)) {
                                  _selectedIndices.remove(card.index);
                                } else if (_selectedIndices.length < 2) {
                                  _selectedIndices.add(card.index);
                                }
                              } else {
                                if (_selectedIndices.contains(card.index)) {
                                  _selectedIndices.clear();
                                  _selectedTargetIds.clear();
                                } else {
                                  _selectedIndices.clear();
                                  _selectedIndices.add(card.index);
                                  _selectedTargetIds.clear();
                                }
                              }
                            });
                          },
                        ),
                      ),
                      // 手牌上限指示
                      Positioned(
                        left: 8,
                        bottom: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: overLimit
                                    ? const Color(0xFFFF6B6B)
                                    : const Color(0x55FFD9A0)),
                          ),
                          child: Text(
                            '手牌 ${_handCards.length}/${_maxHandCards}',
                            style: TextStyle(
                                fontSize: 10,
                                color: overLimit
                                    ? const Color(0xFFFF6B6B)
                                    : const Color(0xCCFFE0B2),
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _buildRightZone(),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildLeftTools() {
    Widget tool(IconData icon, String label, VoidCallback onTap, {bool active = false}) {
      // 用 GestureDetector 取代 InkWell：InkWell 自带 MouseRegion，
      // 桌面端在指针设备更新周期内被销毁会触发 mouse_tracker 断言
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 52, minHeight: 42),
          child: Container(
            width: 52,
            // 每项总高 ≈ 46px（vertical margin 1 + padding 4）：4 个按钮约 186px，
            // 在底部 262~392 的可用高度里永不溢出（此前 margin 4+padding 6 会顶出 18px）
            margin: const EdgeInsets.symmetric(vertical: 1),
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: active
                ? const Color(0x66B8860B)
                : Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
                color: active ? const Color(0xFFFFD54F) : const Color(0x33FFD9A0)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 14, color: const Color(0xFFFFE082)),
            const SizedBox(height: 1),
            Text(label,
                style: const TextStyle(fontSize: 9, color: Color(0xCCFFE0B2))),
          ]),
          ),
        ),
      );
    }

    return Container(
      width: 58,
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          tool(Icons.sort, '按类型', () {
            _refresh(() => _handCards.sort((a, b) => a.typePriority.compareTo(b.typePriority)));
          }),
          tool(Icons.sort_by_alpha, '按点数', () {
            _refresh(() => _handCards.sort((a, b) => a.pointValue.compareTo(b.pointValue)));
          }),
          if (AppSettings.instance.showBattleLog)
            tool(Icons.receipt_long, '战况', () => _scaffoldKey.currentState?.openEndDrawer()),
          tool(Icons.settings, '设置', () => SettingsDialog.show(context)),
        ],
      ),
    );
  }

  /// 主视角席位作为目标时的拦截原因（null = 可以指定，例如【火攻】对自己 /【铁索】连环自己）
  String? _selfTargetBlockReason(String selType) {
    return targetBlockReason(
      selType,
      TargetContext(
        id: widget.playerId,
        name: widget.playerName,
        isMe: true,
        alive: !_isDead,
        distance: 0,
        handCount: _handCards.length,
        equipCount: [_weapon, _armor, _defHorse, _offHorse]
            .where((e) => e != '无' && e.isNotEmpty)
            .length,
        judgeCount: _judgeAreaCards.length,
        judgeNames: _judgeAreaCards,
      ),
      attackRange: _attackRange,
    );
  }

  /// 是否处于「正在给手牌指定目标」的状态（全卡牌目标校验 / 跳动宝剑用）
  bool get _targetSelecting =>
      _isChuHaiMode ||
      _isZhangBaMode ||
      _isRenDeMode ||
      _activeSkill != null ||
      (_askPrompt != null && _askPrompt!.contains('【选择目标】')) ||
      (_selectedIndices.isNotEmpty &&
          !_isResponding &&
          !_isDiscardPhase &&
          _handCards.any((c) =>
              _selectedIndices.contains(c.index) &&
              (_isCardRequiringTarget(c) || c.typeKey == 'TIE_SUO_LIAN_HUAN')));

  Widget _buildRightZone() {
    final bool isTargetSelecting = _targetSelecting;
    // 展示全部技能（含锁定/被动技），被动技点击只能查看描述
    final manualSkills = _skills;
    // 技能多的武将（如司马昭 13 技）改用更紧凑的按钮，避免横向挤爆右栏
    final bool compactSkills = manualSkills.length > 6;

    final chips = <Widget>[
      if (_weapon.contains('丈八蛇矛')) _zhangBaChip(compactSkills),
      for (final sk in manualSkills) _skillChip(sk, compactSkills),
      if (manualSkills.any((s) => s.name == '国色')) _guoSeChip(),
    ];

    return SizedBox(
      width: 400,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // 技能按钮：竖排在主视角武将卡左侧（不压卡片、互不遮挡）
          if (chips.isNotEmpty)
            Container(
              width: 96,
              padding: const EdgeInsets.only(right: 8, bottom: 10),
              child: SingleChildScrollView(
                reverse: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final c in chips)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: c,
                      ),
                  ],
                ),
              ),
            ),
          // 装备栏（卡片左侧竖排 4 格）+ 主视角武将卡
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  key: _equipKey,
                  width: 104,
                  padding: const EdgeInsets.only(right: 8, bottom: 10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _buildEquipSlot('⚔', '武器', _weapon, 'WEAPON'),
                      _buildEquipSlot('🛡', '防具', _armor, 'ARMOR'),
                      _buildEquipSlot('🐎', '-1 马', _offHorse, 'OFFENSIVE_HORSE'),
                      _buildEquipSlot('🐴', '+1 马', _defHorse, 'DEFENSIVE_HORSE'),
                    ],
                  ),
                ),
                Expanded(
                  // 主视角武将卡按标准卡面比例（宽高 0.75）锁定尺寸，
                  // 不再随底部区域无限纵向拉伸；技能列/装备列随之等高对齐
                  child: LayoutBuilder(
                    builder: (context, cardBox) {
                      final double cardH = cardBox.maxHeight.isFinite &&
                              cardBox.maxHeight > 120
                          // 留 2px 余量：卡片内部有 1px 描边与 22px 状态气泡的取整差，
                          // 精确等高时会出现 BOTTOM OVERFLOWED BY 1.5 PIXELS
                          ? cardBox.maxHeight - 2.0
                          : 240.0;
                      final double cardW = cardH * 0.75;
                      return Align(
                        alignment: Alignment.bottomCenter,
                        child: KeyedSubtree(
                          key: _seatKeyOf(widget.playerId),
                          child: SizedBox(
                            width: cardW,
                            height: cardH,
                            child: TableSeatCard(
                        id: widget.playerId,
                        isHitFlash: _hitSeats.contains(widget.playerId),
                        isDying: _hp <= 0,
                        isWaitingResponse: _waitingSeatId == widget.playerId,
                        wuxieBadge:
                            _wuxieTargetId == widget.playerId ? _wuxieBadgeState : '',
                        wuxieTrick: _wuxieTrickName,
                        lordTags: _gameMode == 'LANDLORD' && _myRole == 'LORD'
                            ? const ['飞扬', '跋扈']
                            : const [],
                        name: widget.playerName,
                        hero: _heroName,
                        hp: _hp,
                        maxHp: _maxHp,
                        handCount: _handCards.length,
                        equips: [_weapon, _armor, _defHorse, _offHorse].join(','),
                        judges: _judgeAreaCards,
                        marks: const <String>[],
                        markList: _myMarks,
                        isMe: true,
                        role: _myRole,
                        roleLabel: _myRoleCn,
                        alive: !_isDead,
                        armor: _myArmor,
                        flipped: _myFlipped,
                        wineBonus: _wineBonus,
                        faction: _myFaction,
                        exileCount: _myExileCount,
                        onLongPress: () => _showSkillListDialog(
                            title: _heroName.isEmpty ? '我的技能' : _heroName,
                            skills: _skills,
                            subtitle: '我的技能'),
                        seatNo: 1,
                        compact: true,
                        // 与右侧可用高度等高，宽度由外层按 0.75 比例锁定
                        fillHeight: cardH,
                        isCurrentTurn: _turnPlayerId == widget.playerId,
                        currentPhaseName:
                            _turnPlayerId == widget.playerId ? _currentPhaseName : null,
                        isSelectedAsTarget:
                            _selectedTargetIds.contains(widget.playerId),
                        // 合法可选目标（如【火攻】对自己、【铁索连环】含自己）显示跳动宝剑；
                        // 纯选目标技能里【行殇】也可以选自己
                        showTargetSword: (_isPureSkillTargetMode &&
                                pureSkillTargetBlock(_activeSkill!,
                                        isMe: true,
                                        alive: !_isDead,
                                        handCount: _handCards.length) ==
                                    null) ||
                            (isTargetSelecting &&
                                _selectedSingleTypeKey() != null &&
                                _selfTargetBlockReason(_selectedSingleTypeKey()!) == null),
                        isOutOfRange: (_isPureSkillTargetMode &&
                                pureSkillTargetBlock(_activeSkill!,
                                        isMe: true,
                                        alive: !_isDead,
                                        handCount: _handCards.length) !=
                                    null) ||
                            (isTargetSelecting &&
                                _selectedSingleTypeKey() != null &&
                                _selfTargetBlockReason(_selectedSingleTypeKey()!) != null),
                        // 【铁索连环】可以选自己（1~2 名，可含使用者）；【火攻】也可以对自己使用
                        onTap: () {
                          // 纯选目标技能（行殇可对自己）
                          if (_isPureSkillTargetMode) {
                            final String? reason = pureSkillTargetBlock(_activeSkill!,
                                isMe: true,
                                alive: !_isDead,
                                handCount: _handCards.length);
                            if (reason != null) {
                              _flash('${widget.playerName}：$reason', Colors.orangeAccent);
                              return;
                            }
                            onPureSkillTargetTap(widget.playerId);
                            return;
                          }
                          final String? selType = _selectedSingleTypeKey();
                          if (!isTargetSelecting || selType == null) return;
                          final String? reason = _selfTargetBlockReason(selType);
                          if (reason != null) {
                            _flash('${widget.playerName}：$reason', Colors.orangeAccent);
                            return;
                          }
                          _refresh(() {
                            if (_selectedTargetIds.contains(widget.playerId)) {
                              _selectedTargetIds.remove(widget.playerId);
                            } else if (selType == 'HUO_GONG' ||
                                _selectedTargetIds.length < 2) {
                              if (selType == 'HUO_GONG') {
                                _selectedTargetIds.clear();
                              }
                              _selectedTargetIds.add(widget.playerId);
                            } else {
                              _flash('【铁索连环】最多选择 2 名角色', Colors.orangeAccent);
                            }
                          });
                        },
                      ),
                            ),
                          ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===== 技能按钮（每行 3 个）=====

  Widget _skillChipBase({
    required String name,
    required String badge,
    required List<Color> gradient,
    required Color borderColor,
    required bool dim,
    required bool active,
    required VoidCallback onTap,
    required VoidCallback onLongPress,
    required bool compact,
    SkillRarity rarity = SkillRarity.common,
    String? lockReason,
  }) {
    // 品阶：非普通技能用品阶色描边、高阶带微光，右上角挂品阶角标。
    // 置灰/锁定态也要保留品阶描边与角标（只是整体变暗），否则改版后会「丢品阶」
    final bool useRarity = rarity != SkillRarity.common;
    final Color effBorder = useRarity
        ? (active ? rarity.highlight : rarity.color)
        : borderColor;
    final List<BoxShadow>? glow = (dim || !active)
        ? (useRarity && rarity.glowing
            ? [BoxShadow(color: rarity.color.withValues(alpha: 0.45), blurRadius: 11)]
            : null)
        : (useRarity
            ? [
                BoxShadow(color: rarity.color.withValues(alpha: 0.62), blurRadius: 12),
                const BoxShadow(color: Color(0x66FFB300), blurRadius: 8),
              ]
            : const [BoxShadow(color: Color(0x66FFB300), blurRadius: 8)]);
    return GestureDetector(
      onTap: () {
        // 技能按钮点击音（主动技切换转化模式 / 被动技看描述都会响）
        AudioService.instance.playSfx('skill', volume: 0.7);
        onTap();
      },
      onLongPress: onLongPress,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            height: compact ? 44 : 50,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: gradient),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: effBorder, width: active ? 2 : (useRarity ? 1.4 : 1)),
              boxShadow: glow,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(badge,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: compact ? 7.5 : 8.5,
                        color: dim ? Colors.white38 : Colors.amber[100])),
                const SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(name,
                      style: TextStyle(
                          fontSize: compact ? 12.5 : 14,
                          fontWeight: FontWeight.w900,
                          color: dim ? Colors.white38 : Colors.white)),
                ),
              ],
            ),
          ),
          if (useRarity)
            Positioned(
              top: -6,
              right: -3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 0.5),
                decoration: BoxDecoration(
                  color: rarity.deep,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: rarity.color, width: 0.8),
                ),
                child: Text(rarity.label,
                    style: TextStyle(
                        fontSize: 6.5,
                        fontWeight: FontWeight.w900,
                        color: rarity.highlight,
                        height: 1.15)),
              ),
            ),
          // 不可发动的技能：右下角挂金色/暗铁色小锁
          if (lockReason != null)
            Positioned(
              right: -2,
              bottom: -2,
              child: Tooltip(
                message: '已锁定：$lockReason',
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFD54F), Color(0xFF8D6E63)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: const Color(0xFF2B1A08), width: 0.9),
                    boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 4)],
                  ),
                  child: const Icon(Icons.lock, size: 10, color: Color(0xFF2B1A08)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _zhangBaChip(bool compact) {
    final bool on = _isZhangBaMode;
    return _skillChipBase(
      name: '丈八蛇矛',
      badge: on ? '请选两张手牌' : '两牌当杀',
      gradient: on
          ? const [Color(0xFFFFD54F), Color(0xFFC9A227)]
          : const [Color(0xFF4A3B2A), Color(0xFF2E2418)],
      borderColor: on ? const Color(0xFFFFF59D) : const Color(0xFF8A6D3B),
      dim: false,
      active: on,
      compact: compact,
      onLongPress: () {},
      onTap: () {
        _deferSkillAction(() {
          _refresh(() {
            _isZhangBaMode = !_isZhangBaMode;
            _isRenDeMode = false;
            _isZhiHengMode = false;
            _isChuHaiMode = false;
            _activeSkill = null;
            _selectedIndices.clear();
            _selectedTargetIds.clear();
          });
        });
      },
    );
  }

  Widget _skillChip(SkillModel sk, bool compact) {
    final bool active = _activeSkill == sk.name;
    // 「锁」只在技能被外部效果封印时出现；条件不满足（次数用完/背面朝上/护甲或颂不足…）只置灰
    final String? lockReason = _skillSealedReason(sk);
    final String? condReason = _skillConditionReason(sk);
    final bool dim = !sk.isManual || !sk.usable || lockReason != null || condReason != null;
    final String badge = !sk.isManual
        ? (sk.hasCounter ? '${sk.remain}/${sk.cap}' : '被动')
        : (!sk.usable
            ? (sk.hasCounter ? '${sk.remain}/${sk.cap}' : '已用')
            : (sk.hasCounter
                ? '${sk.remain}/${sk.cap}'
                : (_isResponding ? '可用' : '发动')));
    return _skillChipBase(
      name: sk.name,
      badge: badge,
      rarity: sk.rarity,
      lockReason: lockReason,
      gradient: !sk.isManual
          ? const [Color(0xFF3A3A3A), Color(0xFF232323)]
          : (!sk.usable || lockReason != null || condReason != null
              ? const [Color(0xFF3E3E3E), Color(0xFF1F1F1F)]
              : active
                  ? const [Color(0xFFFFB300), Color(0xFFE65100)]
                  : const [Color(0xFFB8860B), Color(0xFF6D4C00)]),
      borderColor: dim
          ? Colors.white24
          : (active ? Colors.yellowAccent : const Color(0xFFFFD54F)),
      dim: dim,
      active: active,
      compact: compact,
      onLongPress: () => _showSkillDesc(sk),
      onTap: () {
        // 统一切到下一帧执行：避免鼠标悬停回调与 setState 落在同一帧设备更新周期
        _deferSkillAction(() {
          // 被动/锁定技不可发动，点一下只看完整描述
          if (!sk.isManual) {
            _showSkillDesc(sk);
            return;
          }
          if (lockReason != null) {
            _showToast('【${sk.name}】已被封印：$lockReason');
            return;
          }
          if (condReason != null) {
            _showToast('【${sk.name}】暂不可发动：$condReason');
            return;
          }
          if (!sk.usable) return;
          _onSkillTap(sk.name);
        });
      },
    );
  }

  /// 技能是否被外部效果封印（【放逐·封技】/【咆哮·非锁定技失效】）。
  String? _skillSealedReason(SkillModel sk) {
    if (!sk.isManual) return null;
    final bool sealed = _myMarks.any(
        (m) => m.name.contains('非锁定技失效') || m.name.contains('放逐·封技'));
    return sealed ? '非锁定技失效' : null;
  }

  /// 技能「条件不满足」的原因（只置灰压暗，不挂锁）：返回 null 表示条件满足。
  String? _skillConditionReason(SkillModel sk) {
    if (!sk.isManual) return null; // 被动/锁定技常驻生效
    // 响应期转化技（武圣 / 龙胆）：服务端把技能标成「不可发动」，
    // 但只要手里还有可转化的基本牌，这一手就该保持可点。
    if ((sk.name == '龙胆' || sk.name == '武圣') && _isResponding) {
      const basic = {'SHA', 'FIRE_SHA', 'THUNDER_SHA', 'SHAN', 'TAO', 'JIU'};
      if (_handCards.any((c) => basic.contains(c.typeKey))) return null;
    }
    if (!sk.usable) {
      return sk.hasCounter ? '本阶段次数已用完' : '当前不可发动';
    }
    switch (sk.name) {
      case '据守':
        if (_myFlipped) return '武将牌背面朝上';
        break;
      case '解围':
        if (_myArmor < 1) return '护甲不足（需 ≥1）';
        break;
      case '行殇':
        if (_songCount < 2) return '「颂」不足（需 ≥2）';
        break;
      case '放逐':
        if (!_skills.any((s) => s.name == '行殇')) return '已失去【行殇】';
        if (_songCount < 2) return '「颂」不足（需 ≥2）';
        break;
      case '龙胆':
        if (_chargeCount < 1) return '蓄力点不足（需 ≥1）';
        if (_longDanUpgraded) {
          const basic = {'SHA', 'FIRE_SHA', 'THUNDER_SHA', 'SHAN', 'TAO', 'JIU'};
          if (!_handCards.any((c) => basic.contains(c.typeKey))) {
            return '没有可转化的基本牌';
          }
        } else if (!_handCards.any((c) => c.typeKey == 'SHAN')) {
          // 常规【龙胆】只能把【闪】当普通【杀】
          return '没有可转化的【闪】';
        }
        break;
      case '协击':
      case '积著':
        if (_myMarks.any((m) => m.name.startsWith('协力'))) {
          return '本回合已处于协力状态';
        }
        break;
      default:
        break;
    }
    return null;
  }

  /// 当前「颂」标记数量（谋曹丕）。
  int get _songCount {
    for (final m in _myMarks) {
      if (m.name == '颂') return int.tryParse(m.count) ?? 0;
    }
    return 0;
  }

  Widget _guoSeChip() {
    return GestureDetector(
      onTap: () => _sendResponse('GUOSECLEAR'),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFF5D4037),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: const Color(0xFFFFD54F)),
        ),
        child: const Center(
          child: Text('弃乐',
              style: TextStyle(fontSize: 13, color: Colors.white)),
        ),
      ),
    );
  }

  /// 主视角装备栏的一格（图标 + 槽位名 + 装备名）
  Widget _buildEquipSlot(String icon, String label, String name, String eqKey) {
    final bool has = name != '无' && name.isNotEmpty;
    final bool picking = _activeSkill == '据守';
    final bool picked = _juShouEquips.contains(eqKey);
    final bool abolished = _abolishedSlots.contains(eqKey);
    return Tooltip(
      message: has ? '$label：$name' : '$label：未装备',
      child: GestureDetector(
        onTap: picking && has
            ? () => _refresh(() {
                  if (_juShouEquips.contains(eqKey)) {
                    _juShouEquips.remove(eqKey);
                  } else if (_selectedIndices.length + _juShouEquips.length < 2) {
                    _juShouEquips.add(eqKey);
                  } else {
                    _showToast('【据守】最多只能弃置 2 张牌');
                  }
                })
            : null,
        child: Container(
        height: 40,
        margin: const EdgeInsets.only(bottom: 5),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: has
                ? [const Color(0x66B8860B), const Color(0x33150E09)]
                : [Colors.black.withValues(alpha: 0.4), Colors.black.withValues(alpha: 0.25)],
          ),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
              color: abolished
                  ? const Color(0xFFFF5252)
                  : (picked
                      ? const Color(0xFFFF5252)
                      : (has ? const Color(0xFFFFD54F) : const Color(0x33FFD9A0))),
              width: abolished ? 1.6 : (picked ? 2.0 : (has ? 1.1 : 0.8))),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              child: Center(
                child: () {
                  final String? key =
                      has ? CardCatalog.typeKeyOfName(name) : null;
                  if (key != null) {
                    // 已装备：直接显示该装备的真实牌面缩略图
                    return CardFace(
                      typeKey: key,
                      name: name,
                      index: 0,
                      isRed: false,
                      suitSymbol: '',
                      points: '',
                      width: 17,
                      showIndex: false,
                    );
                  }
                  return Text(icon,
                      style: TextStyle(
                          fontSize: 14,
                          color: has ? Colors.white : Colors.white24));
                }(),
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(label,
                          style: const TextStyle(fontSize: 8, color: Color(0x99FFE0B2))),
                      Text(has ? name : '未装备',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 10.5,
                              color: has ? const Color(0xFFFFF3C4) : Colors.white24,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                  // 被【放逐】废除的装备栏：红色「已废除」印章
                  if (abolished)
                    Positioned(
                      right: 0,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: Transform.rotate(
                          angle: -0.22,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xCC7F1D1D),
                              borderRadius: BorderRadius.circular(3),
                              border: Border.all(color: const Color(0xFFFF8A80), width: 0.8),
                            ),
                            child: const Text('已废除',
                                style: TextStyle(
                                    fontSize: 7,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFFFFEBEE),
                                    height: 1.1)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  // ---------- 特效与日志 ----------

  List<Widget> _buildEffects() {
    final aimCard = _aimShaCard();
    return [
      // 拖动/选中【杀】时的动态准星线：从主武将卡拉向鼠标
      if (aimCard != null && _aimPos != null)
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _AimLinePainter(
                from: _stageCenterOf(_seatKeyOf(widget.playerId)) ??
                    const Offset(1180, 720),
                to: _aimPos!,
                color: _natureColor(_natureOf(aimCard.typeKey)),
              ),
            ),
          ),
        ),
      if (_bannerVisible)
        Positioned(
          top: 52,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [Color(0xFFB87400), Color(0xFF7A3E00)]),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.amberAccent, width: 2),
                  boxShadow: const [
                    BoxShadow(color: Color(0x88FFB300), blurRadius: 24)
                  ],
                ),
                child: Text(_bannerText,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 4)),
              ),
            ),
          ),
        ),
      if (_flashText != null)
        Positioned.fill(
          child: IgnorePointer(
            child: Center(
              child: TweenAnimationBuilder<double>(
                key: ValueKey(_flashSeq),
                tween: Tween(begin: 0.7, end: 1.7),
                duration: const Duration(milliseconds: 900),
                builder: (_, v, child) => Opacity(
                  opacity: (2.0 - v).clamp(0.0, 1.0),
                  child: Transform.scale(scale: v, child: child),
                ),
                child: Text(
                  _flashText!,
                  style: TextStyle(
                    fontSize: 56,
                    fontWeight: FontWeight.w900,
                    color: _flashColor,
                    shadows: const [Shadow(color: Colors.black87, blurRadius: 12)],
                  ),
                ),
              ),
            ),
          ),
        ),
      // 五谷丰登共享选牌台（盖住整桌中央，所有玩家同步看到同一份牌池）
      _buildWuGuStageLayer(),
      // 牌滑动层（摸牌 / 出牌 / 弃牌 / 装备）
      for (final f in _flying) _buildFlight(f),
      // 席位飘字层（掉血 -1 / 回复 +1 / 护甲 🛡，落在对应武将头上）
      for (final f in _seatFloats) _buildSeatFloat(f),
      // 爆点层（火攻命中 / 属性传导）
      for (final b in _bursts) _buildBurst(b),
      // 通用伤害免疫护体层（义绝等免伤技能）
      for (final f in _immuneFx) _buildImmuneFx(f),
    ];
  }

  Widget _buildSeatFloat(_SeatFloat f) {
    return Positioned(
      left: f.pos.dx - 40,
      top: f.pos.dy - 52,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(f.seq),
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 1100),
          builder: (_, v, child) => Opacity(
            opacity: v < 0.75 ? 1.0 : (1.0 - (v - 0.75) / 0.25).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, -26 * v),
              child: Transform.scale(scale: 0.9 + 0.5 * v.clamp(0.0, 0.6), child: child),
            ),
          ),
          child: SizedBox(
            width: 80,
            child: Text(
              f.text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: f.color,
                shadows: const [Shadow(color: Colors.black87, blurRadius: 10)],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogDrawer() {
    return Drawer(
      backgroundColor: const Color(0xFF14100C),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 40, 16, 12),
            color: const Color(0xFF231A12),
            child: const Row(
              children: [
                Icon(Icons.history_edu, color: Colors.amberAccent),
                SizedBox(width: 8),
                Text('战况记录',
                    style: TextStyle(
                        color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          Expanded(child: BattleLogView(logs: _logs, scrollController: _scrollController)),
        ],
      ),
    );
  }
}
