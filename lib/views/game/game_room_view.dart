// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_brace_in_string_interps
part of '../game_room_screen.dart';

extension _GameRoomViewExt on _GameRoomScreenState {

  // ---------- 顶部胶囊 ----------

  Widget _buildIdentityPanel() {
    int main = 0, loyal = 0, rebel = 0, traitor = 0;
    int warm = 0, cold = 0, lord = 0, farmer = 0;
    void count(String role) {
      switch (role) {
        case 'MAIN':
          main++;
          break;
        case 'LOYAL':
          loyal++;
          break;
        case 'REBEL':
          rebel++;
          break;
        case 'TRAITOR':
          traitor++;
          break;
        case 'WARM':
          warm++;
          break;
        case 'COLD':
          cold++;
          break;
        case 'LORD':
          lord++;
          break;
        case 'FARMER':
          farmer++;
          break;
      }
    }

    count(_myRole);
    for (final o in _opponents) {
      if (o.alive || o.role != 'HIDDEN') count(o.role);
    }

    Widget pill(String label, int n, Color color) => Container(
          margin: const EdgeInsets.only(right: 5),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: color.withValues(alpha: 0.85), width: 0.8),
          ),
          child: Text('$label$n',
              style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.bold)),
        );

    late final List<Widget> pills;
    late final String hint;
    if (_gameMode == 'TEAM_2V2') {
      pills = [
        pill('暖方', warm, const Color(0xFFFFC94D)),
        pill('冷方', cold, const Color(0xFF79C7FF)),
      ];
      hint = '一方全员阵亡则另一方获胜';
    } else if (_gameMode == 'LANDLORD') {
      pills = [
        pill('地主', lord, const Color(0xFFFFC94D)),
        pill('农民', farmer, const Color(0xFF79C7FF)),
      ];
      hint = '地主阵亡则农民获胜';
    } else {
      pills = [
        pill('主', main, const Color(0xFFFFC94D)),
        pill('忠', loyal, const Color(0xFF79C7FF)),
        pill('反', rebel, const Color(0xFFFF6B6B)),
        pill('内', traitor, const Color(0xFFC08BFF)),
      ];
      hint = '反贼与内奸全灭则主公方获胜';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x55FFD9A0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: pills),
          const SizedBox(height: 3),
          Text(hint, style: const TextStyle(fontSize: 8.5, color: Color(0x99FFE0B2))),
        ],
      ),
    );
  }

  Widget _buildStatusCapsule(bool isDrunk) {
    Widget sep() => Container(
        width: 1, height: 12, margin: const EdgeInsets.symmetric(horizontal: 7),
        color: const Color(0x44FFD9A0));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x55FFD9A0)),
      ),
      child: Row(children: [
        const Icon(Icons.layers, size: 13, color: Color(0xFF80DEEA)),
        const SizedBox(width: 4),
        Text(_deckInfo, key: _deckKey, style: const TextStyle(fontSize: 11.5, color: Color(0xFF80DEEA))),
        sep(),
        const Icon(Icons.autorenew, size: 13, color: Color(0xFFFFD54F)),
        const SizedBox(width: 4),
        Text('第 $_roundNo 轮', style: const TextStyle(fontSize: 11.5, color: Color(0xFFFFD54F))),
        sep(),
        const Icon(Icons.people, size: 13, color: Color(0xFFA5D6A7)),
        const SizedBox(width: 3),
        Text('存活 $_aliveCount · 射程 $_attackRange',
            style: const TextStyle(fontSize: 11, color: Color(0xFFA5D6A7))),
        sep(),
        Icon(Icons.favorite, size: 13, color: const Color(0xFFFF6B6B)),
        const SizedBox(width: 3),
        Text('$_hp/$_maxHp',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        if (_myArmor > 0) ...[
          const SizedBox(width: 5),
          const Icon(Icons.shield, size: 12, color: Color(0xFF64B5F6)),
          Text('$_myArmor',
              style: const TextStyle(fontSize: 11, color: Color(0xFF64B5F6))),
        ],
        if (isDrunk) ...[
          const SizedBox(width: 5),
          const Icon(Icons.local_bar, size: 12, color: Color(0xFFFFB74D)),
        ],
        if (_secondsLeft > 0) ...[
          sep(),
          SizedBox(
            width: 18,
            height: 18,
            child: Stack(alignment: Alignment.center, children: [
              CircularProgressIndicator(
                value: _countdownTotal <= 0
                    ? 0
                    : (_secondsLeft / _countdownTotal).clamp(0.0, 1.0),
                strokeWidth: 2.4,
                backgroundColor: Colors.white12,
                valueColor: AlwaysStoppedAnimation<Color>(
                    _secondsLeft <= 5 ? Colors.redAccent : Colors.cyanAccent),
              ),
              Text('$_secondsLeft',
                  style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold)),
            ]),
          ),
        ],
        const SizedBox(width: 4),
        InkWell(
          onTap: () {
            showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                backgroundColor: const Color(0xFF262732),
                title: const Text('退出对局？',
                    style: TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold)),
                content: const Text('退出后将离开房间并返回大厅。',
                    style: TextStyle(color: Colors.white70)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('取消', style: TextStyle(color: Colors.white54))),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red[800]),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _safeExitToLobby();
                    },
                    child: const Text('退出', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            );
          },
          child: const Icon(Icons.power_settings_new, size: 15, color: Color(0xFFEF9A9A)),
        ),
      ]),
    );
  }

  // ---------- 牌桌 ----------

  Widget _buildBoard(bool isTargetSelecting) {
    return LayoutBuilder(builder: (context, c) {
      final double sw = TableSeatCard.w;
      final double sh = TableSeatCard.h;
      final double boardW = c.maxWidth;
      final double boardH = c.maxHeight;

      // 席位划分：左 1 / 上 若干 / 右 1
      final others = _opponents;
      final leftSeat = others.isNotEmpty && others.length >= 2 ? others.first : null;
      final rightSeat = others.length >= 2 ? others.last : null;
      final topSeats = others.length >= 3
          ? others.sublist(1, others.length - 1)
          : (others.length == 1 ? others : <OpponentModel>[]);

      final Map<String, Offset> pos = {};
      if (leftSeat != null) {
        pos[leftSeat.id] = Offset(10, math.max(0, (boardH - sh) / 2));
      }
      if (rightSeat != null) {
        pos[rightSeat.id] = Offset(boardW - sw - 10, math.max(0, (boardH - sh) / 2));
      }
      for (int i = 0; i < topSeats.length; i++) {
        final double x0 = sw + 24;
        final double x1 = boardW - sw - 24 - sw;
        double x;
        if (topSeats.length == 1) {
          x = boardW / 2 - sw / 2;
        } else {
          final double span = math.max(0, x1 - x0);
          x = x0 + span * i / (topSeats.length - 1);
        }
        pos[topSeats[i].id] = Offset(x.clamp(0, math.max(0, boardW - sw)), 2);
      }

      Offset centerOf(String id) {
        final p = pos[id];
        if (p == null) return Offset(boardW / 2, boardH / 2);
        return p + Offset(sw / 2, TableSeatCard.cardH / 2);
      }

      // 攻击光束
      Offset? beamFrom;
      final List<Offset> beamTo = [];
      if (_activeCardSourceId != null && _activeCardTargetIds.isNotEmpty) {
        beamFrom = _activeCardSourceId == widget.playerId
            ? Offset(boardW - sw / 2 - 12, boardH - 6)
            : centerOf(_activeCardSourceId!);
        for (final id in _activeCardTargetIds) {
          if (id == widget.playerId) {
            beamTo.add(Offset(boardW - sw / 2 - 12, boardH - 6));
          } else {
            beamTo.add(centerOf(id));
          }
        }
      } else if (isTargetSelecting && _selectedTargetIds.isNotEmpty) {
        beamFrom = Offset(boardW - sw / 2 - 12, boardH - 6);
        for (final id in _selectedTargetIds) {
          beamTo.add(centerOf(id));
        }
      }

      Widget seatWidget(OpponentModel o) {
        final isOppTurn = _turnPlayerId == o.id;
        // 选中的牌 → 目标合法性（与服务端 CardPlayDispatcher 一致）
        final String? selType = _selectedSingleTypeKey();
        final TargetContext targetCtx = TargetContext(
          id: o.id,
          name: o.name,
          isMe: false,
          alive: o.alive,
          distance: o.distance,
          handCount: o.handCount,
          equipCount: (o.equips.isEmpty || o.equips == '-') ? 0 : o.equips.split(',').length,
          judgeCount: (o.judges.isEmpty || o.judges == '-') ? 0 : o.judges.split(',').length,
          judgeNames: (o.judges.isEmpty || o.judges == '-') ? const <String>[] : o.judges.split(','),
        );
        final String? blockReason = (isTargetSelecting && selType != null)
            ? targetBlockReason(
                selType,
                targetCtx,
                attackRange: _attackRange,
                wuShengLocked: _activeSkill == '武圣' && _selectedTargetIds.isNotEmpty,
              )
            : null;
        final bool selectable = isTargetSelecting && selType != null && blockReason == null;
        return TableSeatCard(
          cardKey: ValueKey(o.id),
          id: o.id,
          isOutOfRange: isTargetSelecting && blockReason != null,
          showTargetSword: selectable,
          isHitFlash: _hitSeats.contains(o.id),
          isDying: o.alive && o.hp <= 0,
          isWaitingResponse: _waitingSeatId == o.id,
          wuxieBadge: _wuxieTargetId == o.id ? _wuxieBadgeState : '',
          wuxieTrick: _wuxieTrickName,
          lordTags: _gameMode == 'LANDLORD' && o.role == 'LORD'
              ? const ['飞扬', '跋扈']
              : const [],
          name: o.name,
          hero: o.hero,
          hp: o.hp,
          maxHp: o.maxHp,
          handCount: o.handCount,
          equips: o.equips,
          judges: o.judges.isNotEmpty ? o.judges.split(',') : [],
          marks: o.marks.isNotEmpty ? o.marks.split(',') : [],
          isMe: false,
          role: o.role,
          roleLabel: o.roleLabel,
          roleMark: _roleMarks[o.id] ?? '',
          onRoleTap: o.role == 'HIDDEN' ? () => _cycleRoleMark(o.id) : null,
          alive: o.alive,
          distance: o.distance,
          armor: o.armor,
          flipped: 0 > 1 ? false : o.flipped,
          wineBonus: o.wineBonus,
          faction: o.faction,
          exileCount: o.exileCount,
          onLongPress: () => _showOpponentSkills(o),
          seatNo: _opponents.indexOf(o) + 2,
          isCurrentTurn: isOppTurn,
          currentPhaseName: isOppTurn ? _currentPhaseName : null,
          isSelectedAsTarget: _selectedTargetIds.contains(o.id),
          isTargetSelectionMode: isTargetSelecting,
          onCardDropped: (card, targetId) => _onCardDroppedToTarget(card, targetId),
          onTap: () {
            // 客户端目标合法性预校验（与服务端 CardPlayDispatcher 保持一致）
            if (selType != null && blockReason != null) {
              _flash('${o.name}：$blockReason', Colors.orangeAccent);
              return;
            }
            _refresh(() {
              final isTieSuo = _selectedIndices.isNotEmpty &&
                  _handCards.any((c) =>
                      _selectedIndices.contains(c.index) && c.typeKey == 'TIE_SUO_LIAN_HUAN');
              if (isTieSuo) {
                if (_selectedTargetIds.contains(o.id)) {
                  _selectedTargetIds.remove(o.id);
                } else if (_selectedTargetIds.length < 2) {
                  _selectedTargetIds.add(o.id);
                } else {
                  _flash('【铁索连环】最多选择 2 名角色', Colors.orangeAccent);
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
          },
        );
      }

      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: TargetArrowPainter(
                fromOffset: beamFrom,
                toOffsets: beamTo,
                nature: _activeNature,
              ),
            ),
          ),
          for (final e in pos.entries)
            if (_opponents.any((o) => o.id == e.key))
              Positioned(
                left: e.value.dx,
                top: e.value.dy,
                child: KeyedSubtree(
                  key: _seatKeyOf(e.key),
                  child: seatWidget(_opponents.firstWhere((o) => o.id == e.key)),
                ),
              ),
          // 出牌结算区：放到窗口的视觉正中心略偏下
          // （牌桌可用区在窗口上部 46..~557，居中用 0.5 会偏高，故用 0.70
          //   使卡牌中心落在窗口纵向中心下方约 10px）
          // 这里同时是「拖牌到前面直接打出」的放置目标
          Align(
            alignment: const Alignment(0, 0.70),
            child: DragTarget<CardModel>(
              onWillAcceptWithDetails: (d) =>
                  _isMyTurn || _isResponding || _isDiscardPhase,
              onAcceptWithDetails: (d) => _playCardByDrop(d.data),
              builder: (ctx, candidates, rejected) {
                final hot = candidates.isNotEmpty;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: hot ? const Color(0xFFFFC107) : Colors.transparent,
                        width: 2),
                    boxShadow: hot
                        ? const [
                            BoxShadow(color: Color(0x66FFC107), blurRadius: 22)
                          ]
                        : null,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          KeyedSubtree(
                            key: _centerKey,
                            child: CenterStageView(cards: [
                              ..._shownCards,
                              // 【火攻】目标亮出的那张牌：并排展示在火攻牌右侧，带水印
                              if (_huoGongShown != null)
                                PlayedCard(
                                  name: _huoGongShown!['name'] ?? '展示牌',
                                  typeKey: _huoGongShown!['typeKey'],
                                  sourceName: _huoGongShown!['owner'] ?? '',
                                  points: _huoGongShown!['points'],
                                  watermark:
                                      '「${_huoGongShown!['owner'] ?? '目标'}」火攻展示',
                                ),
                            ]),
                          ),
                          if (_dodgedStamp) _buildDodgeStamp(),
                          if (_wuxieStampVisible) _buildWuxieStamp(),
                          if (_responseCard != null)
                            Positioned(
                              right: 2,
                              bottom: 2,
                              child: _buildResponseCard(_responseCard!),
                            ),
                        ],
                      ),
                      if (_waitingForDodge) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xCC2B2118),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: _natureColor(_activeNature)
                                    .withValues(alpha: 0.7)),
                          ),
                          child: Text(
                            '等待 ${_activeCardTargetNames.isEmpty ? '目标' : _activeCardTargetNames.join('、')} 响应【闪】…',
                            style: TextStyle(
                              color: _natureColor(_activeNature),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
          // 顶部独立无懈抢答浮条（不占用底部主操作栏）
          if (_wuxieAskId != null)
            Positioned(
              top: 6,
              left: 0,
              right: 0,
              child: Center(child: _buildWuxieAskBar()),
            ),
          // 群体锦囊横幅
          if (_aoeBanner != null)
            Positioned(
              top: 34,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [Color(0xCC8D6E1F), Color(0xCC3E2723)]),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: const Color(0xFFFFD54F), width: 1.6),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x99FFB300),
                            blurRadius: 24,
                            spreadRadius: 2),
                      ],
                    ),
                    child: Text(
                      _aoeBanner!,
                      style: const TextStyle(
                        color: Color(0xFFFFF3CD),
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // 他人对我出牌时的红框警示
          if (_activeCardTargetIds.contains(widget.playerId))
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                        color: Colors.redAccent.withValues(alpha: 0.75), width: 5),
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }

  // ---------- 底部操作区 ----------

  /// 中央结算区的「已抵消」印章（青白描边、微倾）
  /// 「谁在思考响应」：服务端在向某玩家询问出闪/出杀/无懈前广播，respond 完再发空串清空。
  void _handleWaitingResponse(String data) {
    final id = data.trim();
    _waitingTimer?.cancel();
    if (!mounted) return;
    _refresh(() {
      _waitingSeatId = id.isEmpty ? null : id;
    });
    if (id.isEmpty) return;
    // 兜底：8 秒内没收到清空就自己复位，避免边框一直闪
    _waitingTimer = Timer(const Duration(seconds: 8), () {
      if (!mounted) return;
      _refresh(() => _waitingSeatId = null);
    });
  }

  /// `targetId|targetName|trickName|state`：state = ACTIVE / NEGATED / DONE
  void _handleWuxieStatus(String data) {
    final parts = data.split('|');
    if (parts.length < 3) return;
    final targetId = parts[0].trim();
    final trick = parts[2].trim();
    final state = (parts.length > 3 ? parts[3] : 'DONE').trim().toUpperCase();

    if (!mounted) return;
    _refresh(() {
      // 印章动态联动：NEGATED 盖红「已抵消」，翻回 ACTIVE 或 DONE 时移除
      _wuxieStampVisible = state == 'NEGATED';
      if (state == 'DONE' || state.isEmpty) {
        _wuxieTargetId = null;
        _wuxieBadgeState = '';
        _wuxieTrickName = '';
      } else {
        _wuxieTargetId = targetId.isEmpty ? null : targetId;
        _wuxieBadgeState = state == 'NEGATED' ? 'NEGATED' : 'ACTIVE';
        _wuxieTrickName = trick;
      }
    });
  }

  /// 服务端独立无懈抢答询问：`askId|秒数|已抵消标记|锦囊名|目标名|提示文本`
  void _handleWuxieAsk(String data) {
    final p = data.split('|');
    if (p.length < 6) return;
    final askId = p[0].trim();
    final secs = int.tryParse(p[1].trim()) ?? 5;
    if (!mounted) return;
    _wuxieAskTimer?.cancel();
    _refresh(() {
      _wuxieAskId = askId;
      _wuxieAskNegated = p[2].trim() == '1';
      _wuxieAskTrick = p[3].trim();
      _wuxieAskTarget = p[4].trim();
      _wuxieAskTotal = secs;
      _wuxieAskLeft = secs;
    });
    _wuxieAskTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_wuxieAskLeft <= 1) {
        t.cancel();
        _refresh(() => _wuxieAskId = null); // 超时由服务端收尾，这里只收起浮条
      } else {
        _refresh(() => _wuxieAskLeft -= 1);
      }
    });
  }

  /// 该次无懈抢答已结束（有人抢答 / 全员放弃 / 超时）：关闭浮条。
  void _handleWuxieAskClose(String askId) {
    if (_wuxieAskId == null) return;
    if (askId.trim() != _wuxieAskId) return;
    _wuxieAskTimer?.cancel();
    if (!mounted) return;
    _refresh(() => _wuxieAskId = null);
  }

  void _answerWuXie(bool useIt) {
    final askId = _wuxieAskId;
    if (askId == null) return;
    String answer = 'PASS';
    if (useIt) {
      final card = _handCards.cast<CardModel?>().firstWhere(
            (c) => c != null && c.typeKey.toUpperCase() == 'WU_XIE_KE_JI',
            orElse: () => null,
          );
      if (card == null) {
        _showToast('手里没有【无懈可击】');
        return;
      }
      answer = '${card.cardId}'; // 手牌实例 UID，不用下标
    }
    _socket.sendPacket(Packet(
        command: Command.RESPOND_WUXIE,
        senderId: widget.playerId,
        data: '$askId:$answer'));
    _wuxieAskTimer?.cancel();
    _refresh(() => _wuxieAskId = null);
  }

  /// 顶部独立无懈抢答浮条（金色=可打出、红色=反无懈局面），不覆盖底部主操作栏
  Widget _buildWuxieAskBar() {
    final neg = _wuxieAskNegated;
    final accent = neg ? const Color(0xFFEF5350) : const Color(0xFFFFC107);
    final ratio = _wuxieAskTotal <= 0
        ? 0.0
        : (_wuxieAskLeft / _wuxieAskTotal).clamp(0.0, 1.0);
    final hasWuXie = _handCards
        .any((c) => c.typeKey.toUpperCase() == 'WU_XIE_KE_JI');
    final prompt = neg
        ? '「$_wuxieAskTarget」的【$_wuxieAskTrick】已被抵消，是否反无懈保住它？'
        : '是否对「$_wuxieAskTarget」的【$_wuxieAskTrick】使用【无懈可击】？';

    return Material(
      type: MaterialType.transparency,
      child: Container(
        width: 560,
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 9),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: neg
                ? const [Color(0xF2B71C1C), Color(0xF23B0808)]
                : const [Color(0xF2B8860B), Color(0xF23E2723)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent, width: 1.8),
          boxShadow: [
            BoxShadow(
                color: accent.withValues(alpha: 0.55),
                blurRadius: 18,
                spreadRadius: 2),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(neg ? Icons.shield_moon : Icons.block, color: accent, size: 19),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    prompt,
                    style: const TextStyle(
                      color: Color(0xFFFFF3CD),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${_wuxieAskLeft}s',
                  style: TextStyle(
                      color: accent, fontSize: 13, fontWeight: FontWeight.w900),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 4,
                backgroundColor: const Color(0x33FFFFFF),
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            ),
            const SizedBox(height: 7),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: hasWuXie ? () => _answerWuXie(true) : null,
                  icon: const Icon(Icons.auto_awesome, size: 16),
                  label: Text(hasWuXie ? '使用无懈' : '无【无懈可击】'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: const Color(0xFF2B1E00),
                    disabledBackgroundColor: const Color(0x33FFFFFF),
                    elevation: 0,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    textStyle: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w900),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: () => _answerWuXie(false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFE0E0E0),
                    side: const BorderSide(color: Color(0x66FFFFFF)),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    textStyle: const TextStyle(fontSize: 13),
                  ),
                  child: const Text('放弃'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 中央结算台的红「已抵消」印章（无懈抵消锦囊）
  Widget _buildWuxieStamp() {
    return IgnorePointer(
      child: Transform.translate(
        offset: const Offset(46, 34),
        child: Transform.rotate(
          angle: -0.14,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0x22FF1744),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFFF5252), width: 2.4),
            ),
            child: const Text(
              '已抵消',
              style: TextStyle(
                color: Color(0xFFFF5252),
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 5,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 响应牌微缩卡片：叠压在中央主牌右下角，不挤占主卡槽。
  Widget _buildResponseCard(PlayedCard card) {
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.fromLTRB(3, 3, 3, 2),
        decoration: BoxDecoration(
          color: const Color(0xE6140F0B),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFF4DD0E1), width: 1.2),
          boxShadow: const [
            BoxShadow(color: Color(0x884DD0E1), blurRadius: 10),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CardFace(
              typeKey: card.typeKey ?? '',
              name: card.name,
              suitSymbol: '',
              points: card.points ?? '',
              isRed: card.suit == 'HEART' || card.suit == 'DIAMOND',
              index: 0,
              showIndex: false,
              width: 46,
            ),
            const SizedBox(height: 1),
            Text(
              '响应 · ${card.sourceName}',
              style: const TextStyle(
                fontSize: 7.4,
                fontWeight: FontWeight.w800,
                color: Color(0xFFB2EBF2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDodgeStamp() {
    return IgnorePointer(
      child: Transform.rotate(
        angle: -0.18,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFF80DEEA), width: 3),
            borderRadius: BorderRadius.circular(8),
            color: const Color(0x3300BCD4),
            boxShadow: const [
              BoxShadow(color: Color(0x6600BCD4), blurRadius: 18),
            ],
          ),
          child: const Text(
            '已 抵 消',
            style: TextStyle(
              color: Color(0xFF80DEEA),
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: 4,
            ),
          ),
        ),
      ),
    );
  }

}
