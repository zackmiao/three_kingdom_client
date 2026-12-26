// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_brace_in_string_interps
part of '../game_room_screen.dart';

extension _GameRoomPanelsExt on _GameRoomScreenState {
  /// 底部操作区：这块高度 100% 专属于手牌区 / 左下工具栏 / 右下武将装备区。
  /// 提示条（提示文案 + 放大版【确定】/【取消】）已抽成悬浮图层，见 _buildPromptBar。
  Widget _buildBottomBar() {
    final overLimit = _maxHandCards > 0 && _handCards.length > _maxHandCards;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xCC150E09), const Color(0xFF0A0705)],
        ),
        border: const Border(top: BorderSide(color: Color(0x55FFC94D), width: 1.2)),
      ),
      child: LayoutBuilder(
        builder: (context, bottomBox) {
          // 右下角「技能列 + 主视角武将卡」宽度：桌面 1500 基准下 =400，
          // 手机/窄舞台自动按 34% 收窄（不小于 300），避免把中段手牌区挤没。
          final double rightWidth =
              (bottomBox.maxWidth * 0.34).clamp(300.0, 400.0).toDouble();
          final bool mobile = ScreenLayout.isPortraitMobile(context);
          final Widget board = Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!mobile) _buildLeftTools(),
                // 手牌
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: HandCardArea(
                          key: _handKey,
                          handCards: _visibleHandCards,
                          emptyText: _handFiltering ? '没有符合条件的手牌' : '手牌区空空如也',
                          selectedIndices: _selectedIndices,
                          maxHandCards: _maxHandCards,
                          enabled: _askPrompt != null,
                          isPlayable: _isCardPlayableNow,
                          // 过滤模式只显示匹配项，此时禁止拖动理牌（隐藏牌不能被重排丢掉）
                          onReorderCards: _handFiltering ? null : _onHandReorder,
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
                          // 傅佥【破降】摸到的 3 张：右下角贴「破降」角标（本回合不计上限）
                          limitFreeCardIds: _poJiangBadgeIds,
                          limitFreeLabel: '破降',
                          // 拖拽画线：按住可指定目标的牌向外拖动才出现指示线，
                          // 松手落在合法席位即直接打出（DragTarget 已挂在席位卡上）。
                          onCardDragStart: _beginCardDrag,
                          onCardDragging: (pos, card) => _updateCardDrag(pos),
                          onCardDragEnd: _endCardDrag,
                          // 弃牌阶段 / 爵制 / 定州 多选：按住横向滑动即可连续勾选，不必一张张点
                          onSlideSelect:
                              (_isDiscardPhase ||
                                      _isJueZhiPick ||
                                      _isDingZhouPick)
                                  ? (idx) {
                                      if (!_selectedIndices.contains(idx)) {
                                        _refresh(
                                            () => _selectedIndices.add(idx));
                                      }
                                    }
                                  : null,
                          onCardTap: (card) {
                            // 选牌 / 取消选牌：轻点音
                            AudioService.instance
                                .playSfx('click', volume: 0.5);
                            // 点手牌即取消「星」牌上的选中，避免两处同时亮确定
                            if (_selectedStarIndices.isNotEmpty) {
                              _selectedStarIndices.clear();
                            }
                            // 无懈可击询问：点【无懈可击】只进入高亮选中态，
                            // 必须再点【确定打出】才发包（防误触直接打出关键牌）。
                            if (_wuxieAskId != null) {
                              if (card.typeKey.toUpperCase() == 'WU_XIE_KE_JI') {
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
                              } else {
                                _showToast('现在只能打出【无懈可击】，或点【放弃】跳过');
                              }
                              return;
                            }
                            if (_askPrompt == null) return;
                            // 【拼点】选牌：直接在底部真实手牌区点一张（高亮上浮），
                            // 上方展台只展示对阵牌槽 / 规则 /【确定】【取消】，绝不内嵌手牌。
                            if (_isPindianPick) {
                              _refresh(() {
                                if (_selectedIndices.length == 1 &&
                                    _selectedIndices.contains(card.index)) {
                                  _selectedIndices.clear();
                                  PindianStage.instance.setPicked(null);
                                } else {
                                  _selectedIndices
                                    ..clear()
                                    ..add(card.index);
                                  _selectedTargetIds.clear();
                                  PindianStage.instance.setPicked(card);
                                }
                              });
                              return;
                            }
                            // `|CAND|` 自己的手牌选牌（【流离】【嬉战】【妙语】【却敌】【洛神】等）：
                            // 直接在底部真实手牌区点选（选中上浮），点【确定】回包 cardId。
                            if (_isCandOwnPick) {
                              if (!_candOwnHandCardIds.contains(card.cardId)) {
                                _showToast('这张牌不在本次可选范围内');
                                return;
                              }
                              _refresh(() {
                                if (_selectedIndices.length == 1 &&
                                    _selectedIndices.contains(card.index)) {
                                  _selectedIndices.clear();
                                } else {
                                  _selectedIndices
                                    ..clear()
                                    ..add(card.index);
                                  _discardEquipKeys.clear();
                                }
                                _selectedTargetIds.clear();
                              });
                              return;
                            }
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
                              // 【破降】：原生点选，只能点亮 1 张牌（手牌或装备二选一）
                              if (_activeSkill == '破降') {
                                _refresh(() {
                                  if (_selectedIndices.contains(card.index)) {
                                    _selectedIndices.remove(card.index);
                                  } else {
                                    _selectedIndices
                                      ..clear()
                                      ..add(card.index);
                                    _discardEquipKeys.clear();
                                  }
                                });
                                return;
                              }
                              // 【贯石斧】：与弃牌阶段同一套多选，但总张数固定为 2（手牌 + 其它装备）
                              if (_isGuanShiFuDiscard) {
                                if (_selectedIndices.contains(card.index)) {
                                  _selectedIndices.remove(card.index);
                                } else if (_selectedIndices.length +
                                        _discardEquipKeys.length <
                                    2) {
                                  _selectedIndices.add(card.index);
                                } else {
                                  _showToast(
                                      '【贯石斧】最多只能弃置 2 张牌，请先取消已选的一张');
                                }
                                return;
                              }
                              // 【宵赂】给牌：手牌区原生多选，恰好 2 张
                              if (_isXiaoLuGive) {
                                if (_selectedIndices.contains(card.index)) {
                                  _selectedIndices.remove(card.index);
                                } else if (_selectedIndices.length < 2) {
                                  _selectedIndices.add(card.index);
                                } else {
                                  _showToast('【宵赂】最多只能选择 2 张手牌');
                                }
                                return;
                              }
                              // 【妙语】标准转化：点手牌即选，最多 2 张且必须同花色
                              if (_activeSkill == '妙语') {
                                if (_selectedIndices.contains(card.index)) {
                                  _selectedIndices.remove(card.index);
                                  return;
                                }
                                if (_selectedIndices.length >= 2) {
                                  _showToast('【妙语】最多只能选择 2 张同花色手牌');
                                  return;
                                }
                                if (_selectedIndices.isNotEmpty) {
                                  String? firstSuit;
                                  for (final c in _handCards) {
                                    if (_selectedIndices.contains(c.index)) {
                                      firstSuit = c.suitKey.toUpperCase();
                                      break;
                                    }
                                  }
                                  if (firstSuit != null &&
                                      firstSuit != card.suitKey.toUpperCase()) {
                                    _showToast('【妙语】只能选择同花色的牌');
                                    return;
                                  }
                                }
                                _selectedIndices.add(card.index);
                                return;
                              }
                              final canMultiSelect = _isDiscardPhase ||
                                  _isJueZhiPick ||
                                  _isDingZhouPick ||
                                  _isRenDeMode ||
                                  _isZhiHengMode ||
                                  isJuShou ||
                                  _activeSkill == '天妒' ||
                                  _activeSkill == '乱击';
                              if (canMultiSelect) {
                                if (_selectedIndices.contains(card.index)) {
                                  _selectedIndices.remove(card.index);
                                } else if (_activeSkill != '天妒' &&
                                    (!isJuShou ||
                                        _selectedIndices.length +
                                                _juShouEquips.length <
                                            2)) {
                                  _selectedIndices.add(card.index);
                                } else if (_activeSkill == '天妒' &&
                                    _selectedIndices.length < 2) {
                                  // 【天妒·阳】：固定弃置 2 张，与弃牌阶段同样的多选交互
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
                      // 「星」扩展栏：观星 / 看破 放在武将牌上的牌，与手牌一样点选使用
                      _buildStarBar(),
                      // 自己手牌 + 装备区混合选牌：装备区牌从右侧滑入手牌区（左上角标注原装备区域）
                      _buildEquipSlideIn(),
                    ],
                  ),
                ),
                if (!mobile) _buildRightZone(rightWidth),
              ],
            );
          if (!mobile) return board;
          // 手机竖屏：上排「我的迷你武将卡 + 技能横条」，下排是等比缩放的
          // 横向手牌区（仍复用整套手牌点选/滑动多选/装备滑入交互）。
          return Column(
            children: [
              _buildMobileSelfStrip(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                color: const Color(0x33000000),
                child: _buildMobileSkillBar(),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (ctx, box) => Align(
                    alignment: Alignment.bottomCenter,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: box.maxWidth,
                        height: 182,
                        child: board,
                      ),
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

  /// 当前是否处于「自己手牌 + 装备区」混合选牌态：
  /// 进入选牌态时，装备区里的牌从右侧平滑滑入手牌区，左上角标注原装备区域；
  /// 结束后未被选中的装备牌再滑回装备区。
  bool get _equipSlideAllowed {
    if (_isAskDiscard) return _askDiscardAllowEquip;
    if (_isZhiHengMode ||
        _isGuanShiFuDiscard ||
        _isJueZhiPick ||
        _isDingZhouPick) {
      return true;
    }
    if (_activeSkill == '破降') return true;
    if (_isCandOwnPick && _candOwnEquipIds.isNotEmpty) return true;
    return false;
  }

  void _toggleSlideEquipPick(String eqKey) {
    _refresh(() {
      if (_isGuanShiFuDiscard) {
        if (_discardEquipKeys.contains(eqKey)) {
          _discardEquipKeys.remove(eqKey);
        } else if (_selectedIndices.length + _discardEquipKeys.length < 2) {
          _discardEquipKeys.add(eqKey);
        } else {
          _showToast('【贯石斧】最多只能弃置 2 张牌，请先取消已选的一张');
        }
        return;
      }
      if (_activeSkill == '破降') {
        if (_discardEquipKeys.contains(eqKey)) {
          _discardEquipKeys.clear();
        } else {
          _discardEquipKeys
            ..clear()
            ..add(eqKey);
          _selectedIndices.clear();
        }
        return;
      }
      if (_isCandOwnPick) {
        if (!_candOwnEquipIds.containsKey(eqKey)) return;
        if (_discardEquipKeys.contains(eqKey)) {
          _discardEquipKeys.clear();
        } else {
          _discardEquipKeys
            ..clear()
            ..add(eqKey);
          _selectedIndices.clear();
        }
        return;
      }
      if (_isAskDiscard) {
        final int need = _discardRequired ?? 0;
        if (_discardEquipKeys.contains(eqKey)) {
          _discardEquipKeys.remove(eqKey);
        } else if (_selectedIndices.length + _discardEquipKeys.length < need) {
          _discardEquipKeys.add(eqKey);
        } else {
          _showToast('【弃牌】最多只能弃置 $need 张牌，请先取消已选的一张');
        }
        return;
      }
      // 制衡 / 爵制 / 定州：手牌区与装备区任意张混合选择
      if (_discardEquipKeys.contains(eqKey)) {
        _discardEquipKeys.remove(eqKey);
      } else {
        _discardEquipKeys.add(eqKey);
      }
    });
  }

  Widget _buildEquipSlideIn() {
    final List<(String, String, String)> items = <(String, String, String)>[
      ('WEAPON', '武器', _weapon),
      ('ARMOR', '防具', _armor),
      ('OFFENSIVE_HORSE', '-1马', _offHorse),
      ('DEFENSIVE_HORSE', '+1马', _defHorse),
    ].where((e) => e.$3 != '无' && e.$3.isNotEmpty).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    final bool show = _equipSlideAllowed;
    return Positioned(
      right: 2,
      top: 0,
      bottom: 0,
      child: IgnorePointer(
        ignoring: !show,
        child: AnimatedSlide(
          offset: show ? Offset.zero : const Offset(0.35, 0),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: show ? 1 : 0,
            duration: const Duration(milliseconds: 160),
            child: Center(child: _buildEquipSlideStrip(items)),
          ),
        ),
      ),
    );
  }

  Widget _buildEquipSlideStrip(List<(String, String, String)> items) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: BoxDecoration(
        color: const Color(0xE6100C08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x88D4AF37)),
        boxShadow: const [
          BoxShadow(color: Color(0x66000000), blurRadius: 10),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final (String eqKey, String zoneLabel, String name) in items)
            _equipSlideCard(eqKey, zoneLabel, name),
        ],
      ),
    );
  }

  Widget _equipSlideCard(String eqKey, String zoneLabel, String name) {
    final bool picked = _discardEquipKeys.contains(eqKey);
    final bool canPick = _equipSlideAllowed &&
        (!_isCandOwnPick || _candOwnEquipIds.containsKey(eqKey));
    final String suit = _equipSuit[eqKey] ?? '';
    final String point = _equipPoint[eqKey] ?? '';
    final String symbol = switch (suit) {
      'SPADE' => '♠',
      'HEART' => '♥',
      'CLUB' => '♣',
      'DIAMOND' => '♦',
      _ => '',
    };
    final bool red = suit == 'HEART' || suit == 'DIAMOND';
    final String? typeKey = CardCatalog.typeKeyOfName(name);
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: MouseRegion(
        cursor: canPick ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          onTap: canPick ? () => _toggleSlideEquipPick(eqKey) : null,
          child: Transform.translate(
            offset: Offset(0, picked ? -10 : 0),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                boxShadow: picked
                    ? const [
                        BoxShadow(color: Color(0xCCFFD54F), blurRadius: 12),
                      ]
                    : null,
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (typeKey != null && CardFace.hasArt(typeKey))
                    CardFace(
                      typeKey: typeKey,
                      name: name,
                      suitSymbol: symbol,
                      points: point,
                      isRed: red,
                      index: 0,
                      showIndex: false,
                      width: 60,
                      height: 84,
                    )
                  else
                    Container(
                      width: 60,
                      height: 84,
                      decoration: BoxDecoration(
                        color: kOverlayInkRaised,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                            color: picked
                                ? const Color(0xFFFFD54F)
                                : const Color(0x66FFD9A0),
                            width: picked ? 1.6 : 1),
                      ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Text(name,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: kOverlayMuted, fontSize: 10)),
                        ),
                      ),
                    ),
                  Positioned(
                    left: 2,
                    top: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xE60C0906),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0x99D4AF37)),
                      ),
                      child: Text(zoneLabel,
                          style: const TextStyle(
                              color: Color(0xFFFFD54F),
                              fontSize: 9,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
                  if (picked)
                    const Positioned(
                      right: 2,
                      top: 2,
                      child: Icon(Icons.check_circle,
                          size: 16, color: Color(0xFFFFD54F)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 「星」扩展栏（谋诸葛亮【观星】/【看破】放在武将牌上的牌）：
  /// 默认**收起**；点右侧【观星】技能按钮平滑滑入（从手牌区右侧滑出），
  /// 展开后**直接复用 [HandCardArea]** —— 点击 / 上浮 / 高亮 / 拖拽 / 指定目标 / 出牌 / 响应
  /// 与普通手牌完全是同一套代码，唯一视觉差别是每张牌左上角多一枚醒目的「星」字铭牌。
  Widget _buildStarBar() {
    if (_starCards.isEmpty) return const SizedBox.shrink();
    final double areaW = math.min(
        620.0, 26 + _starCards.length * (HandCardArea.cardW + 6.0));
    return Positioned(
      right: 0,
      top: 0,
      bottom: 0,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: _starExpanded ? 1.0 : 0.0),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        builder: (BuildContext context, double t, Widget? child) {
          final double k = t.clamp(0.0, 1.0);
          if (k <= 0.001) {
            return const SizedBox(width: 0, height: double.infinity);
          }
          return SizedBox(
            width: areaW * k,
            height: double.infinity,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.centerRight,
                minWidth: areaW,
                maxWidth: areaW,
                child: Opacity(opacity: k, child: child),
              ),
            ),
          );
        },
        child: HandCardArea(
          key: const ValueKey<String>('star-hand-area'),
          handCards: _orderedStarCards,
          selectedIndices: _selectedStarIndices,
          maxHandCards: _maxHandCards,
          enabled: _starUsableNow,
          isPlayable: _isStarCardPlayable,
          starBadge: true,
          onReorderCards: _onStarReorder,
          shaBonus: _myMarks.any((m) => m.name.contains('酒')),
          onCardTap: _onStarCardTap,
          onCardDragStart: _beginCardDrag,
          onCardDragging: (Offset pos, CardModel card) => _updateCardDrag(pos),
          onCardDragEnd: _endCardDrag,
        ),
      ),
    );
  }

  /// 「星」牌的可点性：与普通手牌共用 _isCardPlayableNow，只在当前不是选择类流程时放开。
  bool _isStarCardPlayable(CardModel card) =>
      _starUsableNow && _isCardPlayableNow(card);

  /// 「星」牌点击：与手牌区完全一致的单选 / 取消（点亮 → 底部【确定】），只是选中集合是 _selectedStarIndices。
  void _onStarCardTap(CardModel card) {
    AudioService.instance.playSfx('click', volume: 0.5);
    if (_askPrompt == null) return;
    if (!_starUsableNow) {
      _showToast('「星」牌现在不能使用：请先结束当前的选择 / 弃牌流程');
      return;
    }
    _refresh(() {
      if (_selectedStarIndices.contains(card.index)) {
        _selectedStarIndices.remove(card.index);
        _selectedTargetIds.clear();
      } else {
        _selectedStarIndices
          ..clear()
          ..add(card.index);
        _selectedIndices.clear();
        _selectedTargetIds.clear();
      }
    });
  }

  /// 悬浮提示条（提示文案 + 放大版【确定】/【取消】+ 倒计时）：
  /// 独立图层，悬在手牌区正上方，不再占用底部手牌区的高度。
  /// 开启搜牌 / 分类视图时，检索面板叠在提示条上方（同一图层内 Column 向上生长，不挤压手牌）。
  Widget _buildPromptBar() {
    final prompt = _buildPromptBarInner();
    if (!_handSearchOpen) return prompt;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 轻量展开动画（淡入 + 上滑），不重建手牌区
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          builder: (context, t, child) => Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, (1 - t) * 10),
              child: child,
            ),
          ),
          child: _buildHandSearchPanel(),
        ),
        prompt,
      ],
    );
  }

  /// 搜牌 / 分类视图面板：分类胶囊 + 关键字搜索框，实时过滤高亮手牌。
  Widget _buildHandSearchPanel() {
    final total = _handCards.length;
    final visible = _visibleHandCards.length;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        constraints: const BoxConstraints(maxWidth: 980),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: const Color(0xF2140E09),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x88D4AF37)),
          boxShadow: const [
            BoxShadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 2)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              const Icon(Icons.search, size: 15, color: Color(0xFFFFE082)),
              const SizedBox(width: 6),
              const Text('搜牌 · 分类视图',
                  style: TextStyle(
                      color: Color(0xFFFFE082), fontSize: 12, fontWeight: FontWeight.w800)),
              const SizedBox(width: 8),
              Text('显示 $visible / $total 张',
                  style: const TextStyle(color: Colors.white54, fontSize: 11)),
              const Spacer(),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _closeHandSearch,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('退出检索',
                        style: TextStyle(color: Color(0xFFFFD9A0), fontSize: 11)),
                    SizedBox(width: 2),
                    Icon(Icons.close, size: 13, color: Color(0xFFFFD9A0)),
                  ]),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final k in HandFilterKind.values) _handFilterChip(k),
                ],
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 32,
              child: TextField(
                controller: _handQueryCtrl,
                onChanged: _setHandQuery,
                style: const TextStyle(color: Color(0xFFF3E6D0), fontSize: 12),
                cursorColor: const Color(0xFFFFD98A),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: '搜索牌名 / 点数 / 花色（如：无懈、火杀、黑桃7、♠K）',
                  hintStyle: const TextStyle(color: Color(0x88FFFFFF), fontSize: 11),
                  prefixIcon: const Icon(Icons.filter_alt_outlined,
                      size: 15, color: Color(0xAAFFE0B2)),
                  prefixIconConstraints:
                      const BoxConstraints(minWidth: 28, minHeight: 28),
                  suffixIcon: _handQuery.isEmpty
                      ? null
                      : GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            _handQueryCtrl.clear();
                            _setHandQuery('');
                          },
                          child: const Icon(Icons.clear,
                              size: 15, color: Color(0xCCFFFFFF)),
                        ),
                  suffixIconConstraints:
                      const BoxConstraints(minWidth: 28, minHeight: 28),
                  filled: true,
                  fillColor: const Color(0x22FFFFFF),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0x55D4AF37)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 1.2),
                  ),
                ),
              ),
            ),
            if (_handFiltering) ...[
              const SizedBox(height: 4),
              const Text('仅显示匹配手牌（可正常选中 / 打出 / 拖拽）；点左侧「搜牌」或右上「退出检索」恢复完整手牌。',
                  style: TextStyle(color: Color(0x99FFFFFF), fontSize: 10)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _handFilterChip(HandFilterKind kind) {
    final selected = _handFilter == kind;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _setHandFilter(kind),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF5A3E12) : const Color(0x22FFFFFF),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? const Color(0xFFE0B655) : const Color(0x33FFFFFF),
            ),
          ),
          child: Text(
            kind.label,
            style: TextStyle(
              color: selected ? const Color(0xFFFFE08A) : Colors.white70,
              fontSize: 11,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPromptBarInner() {
    if (_askPrompt == null && !_isConverting) return const SizedBox.shrink();
    final Widget bar = ActionPromptBar(
      prompt: _displayPrompt,
      allowZeroSelection: _activeSkill == '据守',
      exactCount: _isCandOwnPick
          ? 1
          : (_isXiaoLuGive
              ? 2
              : (_isDingZhouPick
                  ? _dingZhouNeed
                  : (_isDiscardPhase
                      ? _discardRequired
                      : (_activeSkill == '天妒' ? 2 : null)))),
      // 【爵制】至少弃 2 张：不足时【确定】置灰
      minCount: _isJueZhiPick ? 2 : null,
      isResponding: _isResponding,
      // 【贯石斧】多选与弃牌阶段共用同一套「已选 n / X 张」计数（手牌 + 装备合计）
      selectedCount: _selectedIndices.length +
          _selectedStarIndices.length +
          ((_isGuanShiFuDiscard ||
                  _isCandOwnPick ||
                  _isAskDiscard ||
                  _activeSkill == '破降' ||
                  _isJueZhiPick ||
                  _isDingZhouPick ||
                  _isZhiHengMode)
              ? _discardEquipKeys.length
              : 0),
      isZhangBaMode: _isZhangBaMode,
      isRenDeMode: _isRenDeMode,
      isZhiHengMode: _isZhiHengMode,
      isChuHaiMode: _isChuHaiMode,
      hasZhangBaWeapon: false, // 丈八蛇矛已改为技能栏主动技，底部不再提供切换按钮
      hasRenDeSkill: _skills.any((s) => s.name == '仁德'),
      hasZhiHengSkill: _skills.any((s) => s.name == '制衡'),
      hasChuHaiSkill: _skills.any((s) => s.name == '除害'),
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
      secondsLeft: _secondsLeft,
      totalSeconds: _countdownTotal,
      // 纯选目标技能（解围/行殇/放逐）同样要走「先选目标高亮 → 再点【确定】」的确认约定
      isTargetOnly: _isTargetOnlyPrompt || _isPureSkillTargetMode,
      hasTarget: _selectedTargetIds.isNotEmpty,
      // 确认型主动技（慧识/佐幸/扬威/乱武）与「是否发动」询问共用同一套底部交互：
      // 【发动】/【取消】，取消只退出待确认态、不会结束出牌阶段。
      isConfirmAsk: _isConfirmAsk || _pendingSkill != null,
      // 无懈并发询问：点手牌只进高亮选中，必须点【确定打出】才发包（防误触）
      isWuxieAsk: _wuxieAskId != null,
      // 濒死求桃：横幅里额外显示「还需 N 张【桃】」，随服务端每次新询问递减
      dyingNeed: _dyingNeed,
      // 数量选择器：仅当服务端在询问文案里附了 `[[COUNT:min-max]]` 标记时显示
      countMin: _promptCountRange?.$1,
      countMax: _promptCountRange?.$2,
      countValue: _promptCountRange == null
          ? 0
          : _countValue.clamp(_promptCountRange!.$1, _promptCountRange!.$2),
      onCountChanged: (v) {
        final range = _promptCountRange;
        if (range == null) return;
        _refresh(() => _countValue = v.clamp(range.$1, range.$2));
      },
      isSkillConvert: _isConverting,
      onCancelSkill: _cancelSkillSelection,
      onConfirm: _isConfirmAsk ? () => _sendResponse('1') : _onConfirmAction,
      onCancelSelection: () {
        _refresh(() {
          _selectedIndices.clear();
          _selectedTargetIds.clear();
          _discardEquipKeys.clear();
          _isZhangBaMode = false;
          _isRenDeMode = false;
          _isZhiHengMode = false;
          _isChuHaiMode = false;
          // 拼点选牌：清空底部选区时，上方展台的我方牌槽也要同步清空。
          if (_isPindianPick) PindianStage.instance.setPicked(null);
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
          _discardEquipKeys.clear();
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
        // 【拼点】：放弃 = 回 PASS 并收起上方展台
        if (_isPindianPick) {
          _cancelPindianPick();
          return;
        }
        // 待确认的主动技（慧识/佐幸/扬威/乱武…）：点【取消】只退出待确认态，
        // 绝不发送 PASS（那会直接结束自己的出牌阶段）。
        // 与「再次点击技能取消」共用同一个复位入口，恢复本阶段原本的操作栏。
        if (_pendingSkill != null && !_isConfirmAsk) {
          _cancelSkillSelection();
          return;
        }
        _sendResponse(_isConfirmAsk ? '0' : 'PASS');
      },
    );

    // 选择性技能的底部横排古风按钮条：**直接替换**原本的【确定 / 结束出牌】那一行，
    // 二者绝不同时出现（上下叠放会出现两排重复操作栏）。
    // 仍有可选选项时只渲染按钮条：它自带技能名、说明、选项、取消与倒计时进度条。
    if (_bottomOptions.isNotEmpty) {
      return BottomOptionBar(
        title: _bottomOptionTitle,
        hint: _bottomOptionHint.isEmpty ? null : _bottomOptionHint,
        options: _bottomOptions,
        secondsLeft: _secondsLeft,
        totalSeconds: _countdownTotal,
        onPick: (key) {
          final pick = _bottomOptionPick;
          _refresh(() {
            _bottomOptions = const <AncientChoiceOption>[];
            _bottomOptionPick = null;
            _bottomOptionCancel = null;
          });
          if (pick != null) {
            pick(key);
          } else {
            _sendResponse(key);
          }
        },
        onCancel: () {
          final cancel = _bottomOptionCancel;
          _refresh(() {
            _bottomOptions = const <AncientChoiceOption>[];
            _bottomOptionPick = null;
            _bottomOptionCancel = null;
          });
          if (cancel != null) {
            cancel();
          } else {
            _sendResponse('PASS');
          }
        },
      );
    }
    return bar;
  }

  /// 技能转化浮层：可声明牌型 ≥2 时弹中央古风面板（模式一），唯一时只用手牌铭牌（模式二）。
  Widget _buildConversionLayer() {
    if (!_isConverting || !_conversionNeedsPanel) return const SizedBox.shrink();
    final spec = _conversionSpec;
    final bool mobile = ScreenLayout.isPortraitMobile(context);
    final bool multiColumn = !mobile && _conversionOptions.length > 8;
    return Stack(
      children: [
        if (_selectedIndices.isEmpty) const Positioned.fill(child: ConversionVignette()),
        Positioned.fill(
          child: Align(
            alignment: const Alignment(0, -0.34),
            child: SkillConversionOverlay(
              title: spec?.skillName ?? (_activeSkill ?? ''),
              options: _conversionOptions,
              selectedIndex: _conversionOption,
              collapsed: _selectedIndices.isNotEmpty,
              // 多牌型转化（如【滔乱】18 项）用三列网格 + 可滚动，避免压到操作栏与手牌区；
              // 手机竖屏宽度不足，统一单列并交给 SkillConversionOverlay 内部 clamp。
              columns: multiColumn ? 3 : 1,
              width: multiColumn
                  ? 660
                  : (mobile ? MediaQuery.sizeOf(context).width - 28 : 560),
              // 次数用尽的声明项灰化并加锁（杀/雷杀/火杀 用尽、酒已喝过）
              lockedOptions:
                  _conversionOptions.where(_conversionOptionLocked).toSet(),
              onSelect: (i) => _refresh(() => _conversionOption = i),
              onCancel: _cancelSkillSelection,
            ),
          ),
        ),
      ],
    );
  }

  /// 拖拽准星线图层：只在「按住可指定目标的牌向外拖动」时出现。
  /// 订阅两个 ValueNotifier（起点 / 指针），拖拽过程中仅这一层重绘。
  Widget _buildAimLayer() {
    return AnimatedBuilder(
      animation: Listenable.merge([_aimFromVN, _aimPosVN]),
      builder: (context, _) {
        final card = _dragCard;
        final from = _aimFromVN.value;
        final to = _aimPosVN.value;
        if (card == null || from == null || to == null) {
          return const SizedBox.shrink();
        }
        // 只有需要指定目标的牌（杀 / 锦囊 / 铁索）才画线；【闪】【桃】【酒】等自用牌不画
        final bool needsTarget = _isCardRequiringTarget(card) ||
            card.typeKey == 'TIE_SUO_LIAN_HUAN';
        if (!needsTarget) return const SizedBox.shrink();
        return CustomPaint(
          size: Size.infinite,
          painter: _AimLinePainter(
            from: from,
            to: to,
            color: _natureColor(_natureOf(card.typeKey)),
          ),
        );
      },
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
            _sortHandBy((a, b) => a.typePriority.compareTo(b.typePriority));
          }),
          // 搜牌 / 分类视图：替代原先的「按点数」按钮（按类型排序保留）
          tool(_handSearchOpen ? Icons.manage_search : Icons.search, '搜牌', _toggleHandSearch,
              active: _handSearchOpen),
          // 根 build 不再随 _refresh 重建：打开战况抽屉前主动重建一次，
          // 让抽屉拿到最新的战报日志列表。
          if (AppSettings.instance.showBattleLog)
            tool(Icons.receipt_long, '战况', () {
              _rebuildRoot();
              _scaffoldKey.currentState?.openEndDrawer();
            }),
          // 设置里可改 UI 缩放 / 动画速度 / 音效开关，关闭后重建根层让改动生效。
          tool(Icons.settings, '设置', () {
            SettingsDialog.show(context).then((_) => _rebuildRoot());
          }),
        ],
      ),
    );
  }

  /// 按给定比较器重排手牌：写入本地顺序（cardId 左→右），
  /// 手牌区用 AnimatedPositioned 让每张牌各自平滑滑到新槽位，并配一声轻快的理牌音。
  void _sortHandBy(int Function(CardModel, CardModel) compare) {
    final List<CardModel> sorted = List<CardModel>.of(_orderedHandCards)
      ..sort(compare);
    final List<int> newIds = sorted.map((c) => c.cardId).toList();
    if (_sameIds(newIds, _orderedHandCards.map((c) => c.cardId).toList())) {
      AudioService.instance.playSfx('click', volume: 0.35);
      return;
    }
    AudioService.instance.playSfx('click', volume: 0.35);
    _refresh(() {
      _localCardOrder
        ..clear()
        ..addAll(newIds);
    });
  }

  /// 主视角席位作为目标时的拦截原因（null = 可以指定，例如【火攻】对自己 /【铁索】连环自己）
  String? _selfTargetBlockReason(String selType) {
    if (_restingIds.contains(widget.playerId)) {
      return '该角色正在休整（下轮回归），无法成为目标';
    }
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

  /// 是否处于「正在给手牌指定目标」的状态（全卡牌目标校验 / 跳动宝剑用）。
  /// 统一由 _computeTargetSelecting() 判定：閃 / 桃 / 酒 / 無懈可擊 的转化永不进入选目标态。
  bool get _targetSelecting => _computeTargetSelecting();

  Widget _buildRightZone([double width = 400]) {
    final bool isTargetSelecting = _targetSelecting;
    // 展示全部技能（含锁定/被动技），被动技点击只能查看描述
    final manualSkills = _skills;
    // 技能多的武将（如司马昭 13 技）改用更紧凑的按钮，避免横向挤爆右栏
    final bool compactSkills = manualSkills.length > 6;

    final chips = <Widget>[
      if (_weapon.contains('丈八蛇矛')) _zhangBaChip(compactSkills),
      for (final sk in manualSkills) _skillChip(sk, compactSkills),
    ];

    return SizedBox(
      width: width,
      child: LayoutBuilder(
        builder: (context, cardBox) {
          final double cardH = cardBox.maxHeight.isFinite && cardBox.maxHeight > 120
              // 留 2px 余量：卡片内部 1px 描边与 22px 状态气泡的取整差，
              // 精确等高时会出现 BOTTOM OVERFLOWED BY 1.5 PIXELS
              ? cardBox.maxHeight - 2.0
              : 240.0;
          final double cardW = cardH * 0.75;
          return Row(
            // 整组贴右：技能列紧贴主将卡左边缘（不再固定占最左一列、中间留大空白）
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (chips.isNotEmpty) ...[
                SizedBox(
                  width: compactSkills ? 58 : 64,
                  child: SingleChildScrollView(
                    reverse: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final c in chips)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: c,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              KeyedSubtree(
                          key: _seatKeyOf(widget.playerId),
                          child: SizedBox(
                            width: cardW,
                            height: cardH,
                            child: TableSeatCard(
                        id: widget.playerId,
                        // 装备浓缩条：交给 TableSeatCard 画在卡面底部内侧（与对手同一套 EquipStrip）
                        seatNo: _mySeat,
                        isHitFlash: _hitSeats.contains(widget.playerId),
                        isDying: _hp <= 0,
                        isWaitingResponse: _waitingSeatId == widget.playerId,
                        wuxieBadge:
                            _wuxieTargetId == widget.playerId ? _wuxieBadgeState : '',
                        wuxieTrick: _wuxieTrickName,
                        lordTags: _gameMode == 'LANDLORD' && _myRole == 'LORD'
                            ? const ['飞扬', '跋扈']
                            : const [],
                        // 衍生技铭牌：开局后新获得的技能（如【潜龙】的清正/酒诗/放逐/决进）
                        gainedSkills: _gainedSkillTags[widget.playerId] ?? const <String>[],
                        failedMissions: _failedMissions,
                        name: widget.playerName,
                        hero: _changShiMain[widget.playerId] ?? _heroName,
                        // 双将副将 / 休整（移出游戏）状态：卡面并排主副立绘 + 蒙灰印章
                        subHero: _changShiSub[widget.playerId] ??
                            (_subHeroes[widget.playerId] ?? ''),
                        resting: _restingIds.contains(widget.playerId),
                        hp: _hp,
                        maxHp: _maxHp,
                        handCount: _handCards.length,
                        // 装备统一由卡片底部的 _buildEquipOverlay 浓缩条渲染（不再在卡面里重复画一行）
                        equipOverlay: _buildEquipOverlay(),
                        // 装备栏实际行数：席位卡据此把手牌数菱形/昵称上移到安全区
                        equipRowCount: _myEquipRowCount,
                        extraDefDistance: _extraDefDistance,
                        equips: '',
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
                        compact: true,
                        // 与右侧可用高度等高，宽度由外层按 0.75 比例锁定
                        fillHeight: cardH,
                        isCurrentTurn: _turnPlayerId == widget.playerId,
          turnSeconds: _turnPlayerId == widget.playerId ? _secondsVN : null,
          turnTotalSeconds: _countdownTotal,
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
                            // 服务端【选择目标】纯点选（如【慧识】交牌对象）：自己也可以是合法目标
                            (isTargetSelecting &&
                                _selectedSingleTypeKey() == null &&
                                (_askPrompt?.contains('【选择目标】') ?? false)) ||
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
                          // 服务端【选择目标】纯点选（如【慧识】交牌对象）：点自己即选中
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
                ],
              );
        },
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
    String? hint,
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
    // 紧凑横条：高度再收一档（36/42 → 30/34），贴合主将卡左边缘
    // 手机竖屏：技能键满足 44dp 最小触控热区。
    final double chipH =
        ScreenLayout.isPortraitMobile(context) ? 44 : (compact ? 30 : 34);
    final Widget plaque = GestureDetector(
      onTap: () {
        // 技能按钮点击音（主动技切换转化模式 / 被动技看描述都会响）
        AudioService.instance.playSfx('skill', volume: 0.7);
        onTap();
      },
      onLongPress: onLongPress,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ——— 古风牌匾：外层暗金细框 + 内层材质渐变 + 左右菱形角饰 + 顶部釉光 ———
          Container(
            height: chipH,
            width: double.infinity,
            padding: const EdgeInsets.all(1.2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dim
                    ? const [Color(0xFF3B352C), Color(0xFF1E1A14)]
                    : [effBorder, const Color(0xFF5E4610)],
              ),
              boxShadow: glow,
            ),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4.6),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: gradient,
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 顶部釉光：牌匾的漆面反光
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: chipH * 0.46,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius:
                              const BorderRadius.vertical(top: Radius.circular(4.6)),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(alpha: dim ? 0.05 : 0.16),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(badge,
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: compact ? 6.2 : 6.9,
                                letterSpacing: 0.5,
                                color: dim
                                    ? Colors.white38
                                    : const Color(0xFFFFE082))),
                        const SizedBox(height: 1),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(name,
                              style: TextStyle(
                                  fontSize: compact ? 10.5 : 11.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.8,
                                  color: dim ? Colors.white38 : Colors.white,
                                  shadows: const [
                                    Shadow(
                                        offset: Offset(0, 1),
                                        blurRadius: 2,
                                        color: Color(0xCC000000)),
                                  ])),
                        ),
                      ],
                    ),
                  ),
                  // 左右对称菱形角饰（去矩形化）
                  Positioned(
                    left: 3,
                    top: 0,
                    bottom: 0,
                    child: Center(
                        child: _plaqueGem(dim ? Colors.white24 : effBorder)),
                  ),
                  Positioned(
                    right: 3,
                    top: 0,
                    bottom: 0,
                    child: Center(
                        child: _plaqueGem(dim ? Colors.white24 : effBorder)),
                  ),
                ],
              ),
            ),
          ),
          // 不可发动的技能：右下角挂金色/暗铁色小锁
          if (lockReason != null)
            Positioned(
              right: -2,
              bottom: -2,
              child: Tooltip(
                message: hint ?? '已锁定：$lockReason',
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
    // 【封印系统】破封免疫期（未封印）只给悬停提示，不压暗、不挂锁
    if (hint != null && lockReason == null) {
      return Tooltip(message: hint, child: plaque);
    }
    return plaque;
  }

  /// 牌匾左右两侧的菱形角饰（48 度旋转的小方块）。
  Widget _plaqueGem(Color color) {
    return Transform.rotate(
      angle: 0.7854,
      child: Container(
        width: 4.4,
        height: 4.4,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(1),
          boxShadow: const [
            BoxShadow(color: Color(0x66000000), blurRadius: 2),
          ],
        ),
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
    // 谋诸葛亮【观星】：触发技，但它是「星」牌扩展栏的展开 / 收起开关。
    // 只要武将有【观星】且武将牌上有「星」，无论出牌阶段还是回合外响应阶段都保持亮起可点；
    // 没有「星」时才按普通触发技置灰。
    final bool isGuanXing = sk.name == '观星';
    final bool guanXingLit = isGuanXing && _starCards.isNotEmpty;
    final bool active =
        isGuanXing ? (guanXingLit && _starExpanded) : _activeSkill == sk.name;
    // 「锁」只在技能被外部效果封印时出现；条件不满足（次数用完/背面朝上/护甲或颂不足…）只置灰
    // 【封印系统】品阶封印：复用暗铁灰置灰 + 锁头，文案「已封印（无限 / 剩 N 回合）」
    final String? sealReason = isGuanXing || !sk.isSealed ? null : sk.sealText;
    final String? immuneHint =
        isGuanXing || sealReason != null || !sk.isSealImmune ? null : sk.sealText;
    // 【回合内禁用】通用禁技标记（如谋周瑜【反间】）：自动显示锁头，回合结束服务端自动恢复
    final String? disabledReason =
        isGuanXing || !sk.disabledThisTurn ? null : '本回合内已失效';
    final String? lockReason = isGuanXing
        ? null
        : (sealReason ?? disabledReason ?? _skillSealedReason(sk));
    final String? condReason = isGuanXing ? null : _skillConditionReason(sk);
    final bool lordInactive = sk.lord && !(_gameMode == 'IDENTITY' && _myRole == 'MAIN');
    final bool dim = isGuanXing
        ? !guanXingLit
        : (!sk.isManual || !sk.usable || lockReason != null || condReason != null);
    // 转换技（如【天妒】）的阳 / 阴状态不再写在按钮上：
    // 统一由身份徽章正下方的黑白双色铭牌展示，按钮只保留技能名与常规「发动 / 已用」角标。
    final String chipName = sk.name;
    final String badge = isGuanXing
        ? (_starCards.isEmpty
            ? '无星'
            : (_starExpanded ? '收起' : '星 ${_starCards.length}'))
        : (!sk.isManual
            ? (sk.hasCounter ? '${sk.remain}/${sk.cap}' : '被动')
            : (!sk.usable
                ? (sk.hasCounter ? '${sk.remain}/${sk.cap}' : '已用')
                : (sk.hasCounter
                    ? '${sk.remain}/${sk.cap}'
                    : (_isResponding ? '可用' : '发动'))));
    return _skillChipBase(
      name: chipName,
      badge: sealReason != null
          ? '已封印'
          : (disabledReason != null ? '已禁用' : (lordInactive ? '主公技' : badge)),
      rarity: sk.rarity,
      lockReason: lockReason,
      hint: sealReason ?? disabledReason ?? immuneHint,
      gradient: isGuanXing
          ? (guanXingLit
              ? (active
                  ? const [Color(0xFFFFB300), Color(0xFFE65100)]
                  : const [Color(0xFFB8860B), Color(0xFF6D4C00)])
              : const [Color(0xFF3E3E3E), Color(0xFF1F1F1F)])
          : (!sk.isManual
              ? const [Color(0xFF3A3A3A), Color(0xFF232323)]
              : (!sk.usable || lockReason != null || condReason != null
                  ? const [Color(0xFF3E3E3E), Color(0xFF1F1F1F)]
                  : active
                      ? const [Color(0xFFFFB300), Color(0xFFE65100)]
                      : const [Color(0xFFB8860B), Color(0xFF6D4C00)])),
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
          // 观星：不问阶段，只要武将牌上有「星」就能展开 / 收起星牌扩展栏
          if (isGuanXing) {
            if (_starCards.isEmpty) {
              _showToast('当前没有「星」牌（发动【观星】后将牌置于武将牌上才可操作）');
              return;
            }
            _onSkillTap('观星');
            return;
          }
          // 被动/锁定技不可发动，点一下只看完整描述
          if (!sk.isManual) {
            _showSkillDesc(sk);
            return;
          }
          if (sealReason != null) {
            _showToast('【${sk.name}】$sealReason');
            return;
          }
          if (lockReason != null) {
            _showToast(disabledReason != null
                ? '【${sk.name}】$disabledReason'
                : '【${sk.name}】已被封印：$lockReason');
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

  /// 技能是否被外部效果封印（【放逐·封技】所有技能失效 /【非锁定技失效】）。
  String? _skillSealedReason(SkillModel sk) {
    // 【放逐·封技】「所有技能失效」：最高优先级，锁定技/被动技同样叠加锁图标
    if (_myMarks.any((m) => m.name.contains('放逐·封技'))) {
      return '所有技能失效';
    }
    if (!sk.isManual) return null;
    final bool sealed = _myMarks.any(
        (m) => m.name.contains('非锁定技失效') || m.name == '铁骑封技');
    return sealed ? '非锁定技失效' : null;
  }

  /// 技能「条件不满足」的原因（只置灰压暗，不挂锁）：返回 null 表示条件满足。
  String? _skillConditionReason(SkillModel sk) {
    // 主公技闸门：仅身份场且自己为主公时生效（2v2 / 斗地主 / 忠反内一律置灰）
    if (sk.lord && !(_gameMode == 'IDENTITY' && _myRole == 'MAIN')) {
      return '主公技仅在身份场且你为主公时生效';
    }
    if (!sk.isManual) return null; // 被动/锁定技常驻生效
    // 响应期转化技（武圣 / 龙胆）：服务端把技能标成「不可发动」，
    // 但只要手里还有可转化的基本牌，这一手就该保持可点。
    if ((sk.name == '龙胆' || sk.name == '武圣') && _isResponding) {
      const basic = {'SHA', 'FIRE_SHA', 'THUNDER_SHA', 'SHAN', 'TAO', 'JIU'};
      if (_handCards.any((c) => basic.contains(c.typeKey))) return null;
    }
    if (!sk.usable) {
      return (sk.hasCounter && sk.remain <= 0) ? '本阶段次数已用完' : '当前不可发动';
    }
    switch (sk.name) {
      case '清正':
        // 曹髦的【清正】只在出牌阶段开始时由服务端自动询问（不由「3－治世」花色规则校验）。
        if (_heroName == '曹髦') break;
        // 只压暗置灰、不挂锁：需弃置（3－治世数）种花色，手牌花色不够就不能发动
        if (_handCards.isEmpty) return '没有手牌';
        // ignore: unnecessary_this
        if (_handCards.map((c) => c.suitKey).toSet().length < 3 - this._zhiShiCount) {
          // ignore: unnecessary_this
          return '手牌花色不足（需 ${3 - this._zhiShiCount} 种）';
        }
        break;
      case '天妒':
        if (_tianDuUsed) return '本回合已发动';
        if (!_tianDuYin && _handCards.length < 2) return '手牌不足（需 2 张）';
        break;
      case '克己':
        // 只压暗置灰、不挂锁：觉醒后二选一，觉醒前两项各自独立
        if (_myArmor >= 5) return '护甲已满';
        if (_skills.any((s) => s.name == '夺荆')) {
          if (_keJiUsed(1) || _keJiUsed(2)) return '本阶段已发动';
        } else if (_keJiUsed(1) && _keJiUsed(2)) {
          return '本阶段两项均已发动';
        }
        break;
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
        // 谋曹丕的【放逐】依赖【行殇】与「颂」；曹髦的【放逐】由【潜龙】解锁，不消耗颂
        if (_heroName != '曹髦') {
          if (!_skills.any((s) => s.name == '行殇')) return '已失去【行殇】';
          if (_songCount < 2) return '「颂」不足（需 ≥2）';
        }
        break;
      case '酒诗':
        if (_myFlipped) return '武将牌背面朝上';
        break;
      case '爵制':
        final equipCount = [_weapon, _armor, _offHorse, _defHorse]
            .where((n) => n.isNotEmpty && n != '无')
            .length;
        if (_handCards.length + equipCount < 2) return '没有足够的牌（需 ≥2 张）';
        break;
      case '倾国':
        // 只能在需要打出【闪】的响应窗口使用/打出（黑色手牌当【闪】）
        if (!(_isResponding || _inResponseAsk) ||
            !(_askPrompt?.contains('【闪】') ?? false) ||
            (_askPrompt?.contains('视为【杀】') ?? true)) {
          return '只能在需要打出【闪】时使用';
        }
        if (!_handCards.any((c) {
          final s = c.suitKey.toUpperCase();
          return s == 'SPADE' || s == 'CLUB';
        })) {
          return '没有黑色手牌';
        }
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

  /// 【贯石斧】弃牌多选：点亮 / 取消一个装备槽。
  /// 与手牌区的点选共用「合计 2 张」的同一套计数，凑齐后底部【确定】自动亮起。
  void _toggleGuanShiFuEquipPick(String eqKey) {
    _refresh(() {
      if (_discardEquipKeys.contains(eqKey)) {
        _discardEquipKeys.remove(eqKey);
      } else if (_selectedIndices.length + _discardEquipKeys.length < 2) {
        _discardEquipKeys.add(eqKey);
      } else {
        _showToast('【贯石斧】最多只能弃置 2 张牌，请先取消已选的一张');
      }
    });
  }

  /// 主视角装备栏实际渲染的行数（有装备 / 已废除的槽位才算一行；
  /// 未装备防御马但技能提供额外防御距离 +X 时，+1 马槽位也占一行）。
  int get _myEquipRowCount {
    bool row(String name, String key) =>
        (name != '无' && name.isNotEmpty) || _abolishedSlots.contains(key);
    final bool defRow = row(_defHorse, 'DEFENSIVE_HORSE');
    final bool extraDefRow = !defRow && _extraDefDistance > 0;
    return (row(_weapon, 'WEAPON') ? 1 : 0) +
        (row(_armor, 'ARMOR') ? 1 : 0) +
        (row(_offHorse, 'OFFENSIVE_HORSE') ? 1 : 0) +
        (defRow ? 1 : 0) +
        (extraDefRow ? 1 : 0);
  }

  /// 主视角装备浓缩条：直接叠在主将卡底部半透明深色区（参照官方参考图）。
  /// 只显示**已装备**的槽位（有装备才出现对应行），每行
  /// 「图标 + 花色点数 + 牌名」，例如 ⚔ ♣A 诸葛连弩 / 🛡 ♣2 仁王盾 / 🐎 -1 ♥5 谋。
  /// 【据守】【贯石斧】【破降】的点选逻辑与原装备格完全一致（点这一行即可）。
  /// 与对手席位卡共用同一套 [EquipStrip]（半透明黑底，嵌在武将卡底部内侧）。
  Widget _buildEquipOverlay() {
    final List<EquipStripRow> rows = <EquipStripRow>[];
    void add(String icon, String label, String name, String eqKey) {
      final bool has = name != '无' && name.isNotEmpty;
      final bool abolished = _abolishedSlots.contains(eqKey);
      // 未装备防御马但技能提供额外防御距离 +X（据辽 / 势敌·阴等）时，+1 马槽位显示 +X
      final bool skillDefRow = eqKey == 'DEFENSIVE_HORSE' &&
          !has &&
          !abolished &&
          _extraDefDistance > 0;
      if (!has && !abolished && !skillDefRow) return;
      // 已装备防御马时，把技能 +x 与马自身 +1 合并显示为 +(x+1)
      final bool mergeDefHorse =
          eqKey == 'DEFENSIVE_HORSE' && has && _extraDefDistance > 0;
      final String displayName = mergeDefHorse
          ? '$name +${_extraDefDistance + 1}'
          : (skillDefRow ? '+$_extraDefDistance' : name);
      final bool picking = _activeSkill == '据守';
      final bool picked = _juShouEquips.contains(eqKey);
      // 【贯石斧】：与弃牌阶段同一套多选状态机 —— 除【贯石斧】本身以外的已装备牌都可点亮
      final bool gsfPicking = _isGuanShiFuDiscard && has && name != '贯石斧';
      final bool gsfPicked = _discardEquipKeys.contains(eqKey);
      // 【破降】：原生点选，已装备的牌可点亮（最多 1 张，与手牌互斥）
      final bool poJiangPicking = _activeSkill == '破降' && has;
      final bool poJiangPicked = poJiangPicking && _discardEquipKeys.contains(eqKey);
      // 【爵制】/【定州】：手牌与装备牌皆可弃置 / 交出
      final bool jueZhiPicking = (_isJueZhiPick || _isDingZhouPick) && has;
      final bool jueZhiPicked = jueZhiPicking && _discardEquipKeys.contains(eqKey);
      // 【制衡】：通用多区弃牌协议 —— 手牌区 + 装备区任意张牌一次性弃置
      final bool zhiHengPicking = _isZhiHengMode && has;
      final bool zhiHengPicked =
          zhiHengPicking && _discardEquipKeys.contains(eqKey);
      // `|CAND|` 自己的装备选牌（【流离】【嬉战】等）：只有候选装备槽可点亮
      final bool candEquipPicking =
          _isCandOwnPick && has && _candOwnEquipIds.containsKey(eqKey);
      final bool candEquipPicked =
          candEquipPicking && _discardEquipKeys.contains(eqKey);
      // 通用【多区弃牌协议】ASK_DISCARD：允许手牌区 + 装备区任意组合
      final bool askDiscardPicking = _isAskDiscard && _askDiscardAllowEquip && has;
      final bool askDiscardPicked =
          askDiscardPicking && _discardEquipKeys.contains(eqKey);
      final bool lit = picked ||
          gsfPicked ||
          poJiangPicked ||
          jueZhiPicked ||
          zhiHengPicked ||
          candEquipPicked ||
          askDiscardPicked;
      final String suit = _equipSuit[eqKey] ?? '';
      final String point = _equipPoint[eqKey] ?? '';
      final String symbol = switch (suit) {
        'SPADE' => '♠',
        'HEART' => '♥',
        'CLUB' => '♣',
        'DIAMOND' => '♦',
        _ => '',
      };
      final bool red = suit == 'HEART' || suit == 'DIAMOND';
      VoidCallback? onTap;
      if (picking && has) {
        onTap = () => _refresh(() {
              if (_juShouEquips.contains(eqKey)) {
                _juShouEquips.remove(eqKey);
              } else if (_selectedIndices.length + _juShouEquips.length < 2) {
                _juShouEquips.add(eqKey);
              } else {
                _showToast('【据守】最多只能弃置 2 张牌');
              }
            });
      } else if (gsfPicking) {
        onTap = () => _toggleGuanShiFuEquipPick(eqKey);
      } else if (poJiangPicking) {
        onTap = () => _refresh(() {
              if (_discardEquipKeys.contains(eqKey)) {
                _discardEquipKeys.remove(eqKey);
              } else {
                _discardEquipKeys
                  ..clear()
                  ..add(eqKey);
                _selectedIndices.clear();
              }
            });
      } else if (candEquipPicking) {
        onTap = () => _refresh(() {
              if (_discardEquipKeys.contains(eqKey)) {
                _discardEquipKeys.clear();
              } else {
                _discardEquipKeys
                  ..clear()
                  ..add(eqKey);
                _selectedIndices.clear();
              }
            });
      } else if (jueZhiPicking) {
        onTap = () => _refresh(() {
              if (_discardEquipKeys.contains(eqKey)) {
                _discardEquipKeys.remove(eqKey);
              } else {
                _discardEquipKeys.add(eqKey);
              }
            });
      } else if (zhiHengPicking) {
        onTap = () => _refresh(() {
              if (_discardEquipKeys.contains(eqKey)) {
                _discardEquipKeys.remove(eqKey);
              } else {
                _discardEquipKeys.add(eqKey);
              }
            });
      } else if (askDiscardPicking) {
        onTap = () => _refresh(() {
              final int need = _discardRequired ?? 0;
              if (_discardEquipKeys.contains(eqKey)) {
                _discardEquipKeys.remove(eqKey);
              } else if (_selectedIndices.length + _discardEquipKeys.length <
                  need) {
                _discardEquipKeys.add(eqKey);
              } else {
                _showToast('【弃牌】最多只能弃置 $need 张牌，请先取消已选的一张');
              }
            });
      }
      rows.add(
        EquipStripRow(
          icon: icon,
          slotKey: eqKey,
          name: displayName,
          suitSymbol: has ? symbol : '',
          point: has ? point : '',
          isRed: red,
          highlighted: lit,
          abolished: abolished,
          onTap: onTap,
          tooltip: has
              ? (mergeDefHorse
                  ? '$label：$name（防御距离 +${_extraDefDistance + 1}）'
                  : '$label：$name')
              : (skillDefRow
                  ? '$label：防御距离 +$_extraDefDistance（技能加成）'
                  : '$label：已废除'),
        ),
      );
    }

    add('⚔', '武器', _weapon, 'WEAPON');
    add('🛡', '防具', _armor, 'ARMOR');
    add('🐎', '-1 马', _offHorse, 'OFFENSIVE_HORSE');
    add('🐴', '+1 马', _defHorse, 'DEFENSIVE_HORSE');
    if (rows.isEmpty) return const SizedBox.shrink();
    // 定位由 TableSeatCard 统一负责（Positioned(left: stripW, right: 0, bottom: 0)），
    // 这里只返回装备条本身；scale 与席位卡 equipOverlayScale 一致（0.85），
    // 字号/行高收小后给标记条让出空间。
    return KeyedSubtree(
      key: _equipKey,
      child: EquipStrip(rows: rows, scale: 0.85),
    );
  }

  // ---------- 特效与日志 ----------

  List<Widget> _buildEffects() {
    return [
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
      // 五谷丰登共享选牌台已移入牌桌区域（Expanded 内、手牌区之上），
      // 这里不再放在特效层，避免遮罩压住手牌区与提示条。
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
