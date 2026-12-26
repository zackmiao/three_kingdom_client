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
        // 全局光环（如【向死存魏】）：暗红/金小徽章，悬停或点击查看效果说明
        for (final aura in _auras) ...[
          const SizedBox(width: 5),
          _AuraBadge(aura: aura),
        ],
        if (isDrunk) ...[
          const SizedBox(width: 5),
          const Icon(Icons.local_bar, size: 12, color: Color(0xFFFFB74D)),
        ],
        // 倒计时圆环只订阅 _secondsVN：秒数跳动不重建牌桌与手牌
        ValueListenableBuilder<int>(
          valueListenable: _secondsVN,
          builder: (context, secs, _) {
            if (secs <= 0) return const SizedBox.shrink();
            return Row(mainAxisSize: MainAxisSize.min, children: [
              sep(),
              SizedBox(
                width: 18,
                height: 18,
                child: Stack(alignment: Alignment.center, children: [
                  CircularProgressIndicator(
                    value: _countdownTotal <= 0
                        ? 0
                        : (secs / _countdownTotal).clamp(0.0, 1.0),
                    strokeWidth: 2.4,
                    backgroundColor: Colors.white12,
                    valueColor: AlwaysStoppedAnimation<Color>(
                        secs <= 5 ? Colors.redAccent : Colors.cyanAccent),
                  ),
                  Text('$secs',
                      style: const TextStyle(
                          fontSize: 9, fontWeight: FontWeight.bold)),
                ]),
              ),
            ]);
          },
        ),
        const SizedBox(width: 4),
                sep(),
        // 背景音乐快捷开关：对局中随时一键停/启（同步 AppSettings + MCI）
        // 触控热区兜底：手机端舞台会被缩小，图标外扩到 ≥40dp（桌面端略增到 35~40）
        _capsuleTap(
          onTap: _toggleBgm,
          tooltip: AppSettings.instance.bgmEnabled ? '关闭背景音乐' : '开启背景音乐',
          child: Icon(
            AppSettings.instance.bgmEnabled ? Icons.music_note : Icons.music_off,
            size: 15,
            color: AppSettings.instance.bgmEnabled
                ? const Color(0xFFFFD54F)
                : Colors.white38,
          ),
        ),
        _capsuleTap(
          onTap: () {
            // 全局浮层（非路由弹窗）：底层牌桌/席位/手牌零重建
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
          },
          tooltip: '退出对局',
          child: const Icon(Icons.power_settings_new, size: 15, color: Color(0xFFEF9A9A)),
        ),
      ]),
    );
  }

  /// 顶部胶囊里的小图标按钮：透明热区固定 ≥40dp（长按/点按均可命中），
  /// 图标本身保持原尺寸，只放大可点范围（桌面端不会显得突兀）。
  Widget _capsuleTap({
    required VoidCallback onTap,
    required Widget child,
    String? tooltip,
  }) {
    final double side = touchTargetMin(22);
    final Widget body = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(width: side, height: side, child: Center(child: child)),
    );
    return tooltip == null ? body : Tooltip(message: tooltip, child: body);
  }

  /// 对局内一键开/关背景音乐（与设置页共用 AppSettings，立即写入并作用于 MCI）
  ///
  /// 只操作 BGM 通道：关掉音乐绝不触碰预热好的音效别名（卡牌 / 技能 / 按钮），
  /// 重新打开时按当前场景（1 血 → 鏖战，否则经典）立即恢复播放。
  void _toggleBgm() {
    final s = AppSettings.instance;
    s.bgmEnabled = !s.bgmEnabled;
    s.save();
    if (s.bgmEnabled) {
      _syncBgm();
      AudioService.instance.applyBgmSettings();
    } else {
      AudioService.instance.stopBgm();
    }
    _refresh(() {});
    _showToast(s.bgmEnabled ? '背景音乐已开启' : '背景音乐已关闭');
  }
  // ---------- 牌桌 ----------

  Widget _buildBoard(bool isTargetSelecting) {
    return LayoutBuilder(builder: (context, c) {
      final double sw = TableSeatCard.w;
      final double sh = TableSeatCard.h;
      final double boardW = c.maxWidth;
      final double boardH = c.maxHeight;

      // 座位拓扑（《三国杀》行动顺序）：自己固定在屏幕最下；
      // 屏幕右侧 = 上家（我的座位 -1，1 号位的上家是 N 号位），
      // 屏幕左侧 = 下家（我的座位 +1，N 号位的下家是 1 号位），
      // 其余对手按座位号从左到右排在上排。行动顺时针 1→2→…→N→1。
      final others = _opponents;
      final int total = math.max(_seatCount > 0 ? _seatCount : others.length + 1,
          others.length + 1);
      int seatOf(OpponentModel o) =>
          o.seatNo > 0 ? o.seatNo : (others.indexOf(o) + 2);
      OpponentModel? bySeat(int seat) {
        for (final o in others) {
          if (seatOf(o) == seat) return o;
        }
        return null;
      }

      int wrapSeat(int s) => ((s - 1) % total + total) % total + 1;

      // 环绕排布：按「实际参战人数」等分，自己固定在最下方正中，
      // 对手从「下家」开始顺时针（屏幕左侧 → 上方 → 屏幕右侧）依次就座，
      // 因此无论 2 人还是 8 人都不会有席位被甩到角落或中间空出一大段。
      final List<OpponentModel> ordered = <OpponentModel>[];
      for (int k = 1; k < total; k++) {
        final o = bySeat(wrapSeat(_mySeat + k)); // +1 = 下家（我左手边）
        if (o != null) ordered.add(o);
      }
      for (final o in others) {
        if (!ordered.contains(o)) ordered.add(o); // 座位号缺失时兜底
      }

      /// 生成 [count] 个席位左上角坐标（count = 对手人数，不含自己）。
      List<Offset> ringSlots(int count) {
        const double margin = 10;
        final double leftX = margin;
        final double rightX = math.max(0, boardW - sw - margin);
        final double midY = math.max(0, (boardH - sh) / 2);
        final double topY = 2;
        if (count <= 0) return const <Offset>[];
        if (count == 1) {
          // 2 人局：唯一的对手正对坐在正上方
          return <Offset>[Offset((boardW - sw) / 2, topY)];
        }
        if (count == 2) {
          // 3 人局：下家在左上、上家在右上
          final double y = math.max(topY, boardH * 0.10);
          return <Offset>[
            Offset(boardW * 0.24 - sw / 2, y),
            Offset(boardW * 0.76 - sw / 2, y),
          ];
        }
        final List<Offset> out = <Offset>[Offset(leftX, midY)];
        final int midCount = count - 2;
        final double x0 = leftX + sw + 26;
        final double x1 = math.max(x0, rightX - sw - 26);
        for (int i = 0; i < midCount; i++) {
          final double t = midCount == 1 ? 0.5 : i / (midCount - 1);
          final double x = x0 + (x1 - x0) * t;
          // 轻微弧线：正中最高，向两侧缓缓下落，视觉上围成一圈
          final double y = topY + (1 - math.sin(math.pi * t)) * boardH * 0.06;
          out.add(Offset(x.clamp(0, math.max(0, boardW - sw)), y));
        }
        out.add(Offset(rightX, midY)); // 上家在右侧
        return out;
      }

      final Map<String, Offset> pos = {};
      final List<Offset> slots = ringSlots(ordered.length);
      for (int i = 0; i < ordered.length && i < slots.length; i++) {
        pos[ordered[i].id] = slots[i];
      }

      Offset centerOf(String id) {
        final p = pos[id];
        if (p == null) return Offset(boardW / 2, boardH / 2);
        return p + Offset(sw / 2, TableSeatCard.cardH / 2);
      }

      // 攻击光束：只有【杀】类牌（含武圣/丈八转化的虚拟【杀】）才画线，
      // 锦囊、装备、【据守】弃牌等一律不画，避免满屏红线。
      final String? beamSelType = _selectedSingleTypeKey();
      final bool beamSelectionIsSha = (_activeSkill == '武圣' && _selectedIndices.isNotEmpty)
          || _isZhangBaMode
          || (beamSelType != null && _isShaNature(_natureOf(beamSelType)));
      Offset? beamFrom;
      final List<Offset> beamTo = [];
      if (_isShaNature(_activeNature) && _activeCardSourceId != null && _activeCardTargetIds.isNotEmpty) {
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
      } else if (isTargetSelecting && beamSelectionIsSha && _selectedTargetIds.isNotEmpty) {
        beamFrom = Offset(boardW - sw / 2 - 12, boardH - 6);
        for (final id in _selectedTargetIds) {
          beamTo.add(centerOf(id));
        }
      } else if (_isPureSkillTargetMode && _selectedTargetIds.isNotEmpty) {
        // 纯选目标技能（辉逝 / 定州 / 景略 / 谣诼 / 窥机 / 逆取…）：
        // 点目标只高亮锁定并画金色光束，必须再点【确定】才发包（全局统一防误触）。
        beamFrom = Offset(boardW - sw / 2 - 12, boardH - 6);
        for (final id in _selectedTargetIds) {
          beamTo.add(id == widget.playerId
              ? Offset(boardW - sw / 2 - 12, boardH - 6)
              : centerOf(id));
        }
      }
      final bool pureSkillBeam = _isPureSkillTargetMode && _selectedTargetIds.isNotEmpty;

      // 技能指定目标的光效线（【武圣】【协力】等）：复用【杀】的贝塞尔渲染，
      // 从发动者席位指向目标席位，服务端下发后 1.2 秒自动淡出。
      Offset? skillLineFrom;
      Offset? skillLineTo;
      if (_skillLineFromId != null && _skillLineToId != null) {
        final Offset meAnchor = Offset(boardW - sw / 2 - 12, boardH - 6);
        skillLineFrom = _skillLineFromId == widget.playerId
            ? meAnchor
            : centerOf(_skillLineFromId!);
        skillLineTo = _skillLineToId == widget.playerId
            ? meAnchor
            : centerOf(_skillLineToId!);
      }

      Widget seatWidget(OpponentModel o) {
        final isOppTurn = _turnPlayerId == o.id;
        // 选中的牌 → 目标合法性（与服务端 CardPlayDispatcher 一致）
        final String? selType = _selectedSingleTypeKey();
        final String oppHero = _changShiMain[o.id] ?? o.hero;
        final bool myFangZongInvalid =
            _myMarks.any((m) => m.name.contains('芳踪失效'));
        final bool oppFangZongInvalid = PlayerMark.parseList(o.marks)
            .any((m) => m.name.contains('芳踪失效'));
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
          heroName: oppHero,
          fangZongInvalid: oppFangZongInvalid,
        );
        // 【破降】/ 服务端【选择目标】类提示（佐幸 · 锦囊等）：只需一名合法角色，与所点亮牌的牌型无关，
        // 因此不套用牌型的合法性预校验，避免点亮【杀】时远处角色被误判不可选。
        final bool pureSkillPick = _activeSkill == '破降' ||
            (_isTargetOnlyPrompt && _selectedSingleTypeKey() == null);
        // 【休整】（移出游戏，下轮回归）：既不能成为牌的目标，也不能成为技能目标；
        // 卡面由 TableSeatCard 蒙灰并盖「休整中（下轮回归）」印章。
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
                        wuShengLocked: _activeSkill == '武圣' && _selectedTargetIds.isNotEmpty,
                        myHero: _heroName,
                        myFangZongInvalid: myFangZongInvalid,
                      ))
                : null);
        final bool selectable =
            isTargetSelecting && (selType != null || pureSkillPick) && blockReason == null;
        // 纯选目标技能（解围/行殇/放逐）：点技能后直接点亮合法目标
        final String? pureSkill = _isPureSkillTargetMode ? _activeSkill : null;
        final String? pureBlock = pureSkill == null
            ? null
            : (restBlock ??
                pureSkillTargetBlock(pureSkill,
                    isMe: false,
                    alive: o.alive,
                    handCount: o.handCount,
                    equipCount: targetCtx.equipCount,
                    judgeCount: targetCtx.judgeCount));
        final bool pureSelectable = pureSkill != null && pureBlock == null;
        return TableSeatCard(
          cardKey: ValueKey(o.id),
          id: o.id,
          isOutOfRange: (isTargetSelecting && blockReason != null) ||
              (pureSkill != null && pureBlock != null),
          showTargetSword: selectable || pureSelectable,
          isHitFlash: _hitSeats.contains(o.id),
          isDying: o.dying,
          isWaitingResponse: _waitingSeatId == o.id,
          wuxieBadge: _wuxieTargetId == o.id ? _wuxieBadgeState : '',
          wuxieTrick: _wuxieTrickName,
          lordTags: _gameMode == 'LANDLORD' && o.role == 'LORD'
              ? const ['飞扬', '跋扈']
              : const [],
          // 衍生技铭牌：开局后新获得的技能（如【潜龙】的清正/酒诗/放逐/决进）
          // 以公开标记或技能表新增形式下发，由 _noteGainedSkills 维护
          gainedSkills: _gainedSkillTags[o.id] ?? const <String>[],
          failedMissions: o.failedMissions,
          extraDefDistance: o.extraDefDistance,
          name: o.name,
          hero: _changShiMain[o.id] ?? o.hero,
          hp: o.hp,
          maxHp: o.maxHp,
          handCount: o.handCount,
          equips: o.equips,
          judges: o.judges.isNotEmpty ? o.judges.split(',') : [],
          marks: const <String>[],
          markList: PlayerMark.parseList(o.marks),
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
          seatNo: o.seatNo > 0 ? o.seatNo : (_opponents.indexOf(o) + 2),
          subHero: _changShiSub[o.id] ?? (_subHeroes[o.id] ?? ''),
          resting: resting,
          isCurrentTurn: isOppTurn,
          turnSeconds: isOppTurn ? _secondsVN : null,
          turnTotalSeconds: _countdownTotal,
          currentPhaseName: isOppTurn ? _currentPhaseName : null,
          isSelectedAsTarget: _selectedTargetIds.contains(o.id),
          isTargetSelectionMode: isTargetSelecting,
          onCardDropped: (card, targetId) => _onCardDroppedToTarget(card, targetId),
          onTap: () {
            // 休整（移出游戏）角色：任何选目标 / 技能点选都拒绝，并给出原因提示
            if (restBlock != null) {
              _flash('${o.name}：$restBlock', Colors.orangeAccent);
              return;
            }
            // 纯选目标技能：点目标即发动
            if (pureSkill != null) {
              if (pureBlock != null) {
                _flash('${o.name}：$pureBlock', Colors.orangeAccent);
                return;
              }
              onPureSkillTargetTap(o.id);
              return;
            }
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
              } else if (_fangTianMultiTarget) {
                // 【方天画戟】：此【杀】是最后一张手牌时可同时指定至多 3 名目标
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
          },
        );
      }

      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            // 攻击指示线是纯绘制层：必须挡住命中测试，否则无命中区域会触发
            // 「Cannot hit test a render box with no size」与 mouse_tracker 断言
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: TargetArrowPainter(
                    fromOffset: beamFrom,
                    toOffsets: beamTo,
                    nature: pureSkillBeam ? 'SKILL' : _activeNature,
                  ),
                ),
              ),
            ),
          ),
          // 技能指定目标光效线（【武圣】【协力】）：与【杀】同一套贝塞尔曲线
          if (skillLineFrom != null && skillLineTo != null)
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: TargetArrowPainter(
                      fromOffset: skillLineFrom,
                      toOffsets: <Offset>[skillLineTo],
                      nature: 'SHA',
                    ),
                  ),
                ),
              ),
            ),
          // 线尾小牌匾：明确写出是哪个技能连了谁
          if (skillLineTo != null && _skillLineName.isNotEmpty)
            Positioned(
              left: (skillLineTo.dx - 34).clamp(0.0, boardW - 76),
              top: (skillLineTo.dy - 30).clamp(0.0, boardH - 24),
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xE60C0905),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: kOverlayGoldDim, width: 1),
                  ),
                  child: Text(
                    '【$_skillLineName】',
                    style: const TextStyle(
                      color: kOverlayText,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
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
          // 虚拟牌堆锚点（不可见）：所有摸牌/弃牌/重铸的飞行起终点都从这里放射，
          // 之前用的是右上角信息栏里的「剩余牌数」文本坐标，飞牌会斜穿半个屏幕。
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: SizedBox(key: _deckAnchorKey, width: 2, height: 2),
              ),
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
                  _isMyTurn || _isResponding || _isDiscardPhase || _isJueZhiPick || _isDingZhouPick,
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
                            child: RepaintBoundary(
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
                            ),
                          if (_dodgedStamp) _buildDodgeStamp(),
                          if (_wuxieStampVisible) _buildWuxieStamp(),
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
          // 无懈可击询问已统一走底部 ActionPromptBar（不再有顶部独立浮条）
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
  /// 走底部统一操作栏：底部提示 + 红色倒计时 + 手牌只亮【无懈可击】，点【确定】打出、【放弃】跳过。
  void _handleWuxieAsk(String data) {
    final p = data.split('|');
    if (p.length < 6) return;
    final askId = p[0].trim();
    final secs = int.tryParse(p[1].trim()) ?? 5;
    final negated = p[2].trim() == '1';
    final trick = p[3].trim();
    final targetName = p[4].trim();
    if (!mounted) return;
    _wuxieAskTimer?.cancel();
    _countdownTimer?.cancel();
    _refresh(() {
      _wuxieAskId = askId;
      _wuxieAskLeft = secs;
      _askPrompt = negated
          ? '【无懈可击】「$targetName」的【$trick】已被抵消，是否反无懈保住它？（点手牌中的【无懈可击】后按确定）'
          : '【无懈可击】是否对「$targetName」的【$trick】使用【无懈可击】？（点手牌中的【无懈可击】后按确定，不用则点【跳过】）';
      _isResponding = true;
      _isConfirmAsk = false;
      _selectedIndices.clear();
      _selectedTargetIds.clear();
      _countdownTotal = secs;
      _secondsLeft = secs;
    });
    _wuxieAskTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_wuxieAskLeft <= 1) {
        t.cancel();
        // 超时由服务端收尾，这里只收起底部提示
        _refresh(() {
          _wuxieAskId = null;
          _wuxieAskLeft = 0;
          _secondsLeft = 0;
          _countdownTotal = 0;
          _askPrompt = null;
          _isResponding = false;
        });
      } else {
        _refresh(() {
          _wuxieAskLeft -= 1;
          _secondsLeft = _wuxieAskLeft;
        });
      }
    });
  }

  /// 该次无懈抢答已结束（有人抢答 / 全员放弃 / 超时）：收起底部提示。
  void _handleWuxieAskClose(String askId) {
    if (_wuxieAskId == null) return;
    if (askId.trim() != _wuxieAskId) return;
    _wuxieAskTimer?.cancel();
    if (!mounted) return;
    _refresh(() {
      _wuxieAskId = null;
      _wuxieAskLeft = 0;
      _secondsLeft = 0;
      _countdownTotal = 0;
      _askPrompt = null;
      _isResponding = false;
    });
  }

  void _answerWuXie(bool useIt) {
    final askId = _wuxieAskId;
    if (askId == null) return;
    String answer = 'PASS';
    if (useIt) {
      // 防误触：必须先在手里点选一张【无懈可击】（高亮），再点【确定打出】。
      // 不再自动挑第一张无懈，避免点一下就误打出关键牌。
      CardModel? card;
      for (final c in _handCards) {
        if (_selectedIndices.contains(c.index) &&
            c.typeKey.toUpperCase() == 'WU_XIE_KE_JI') {
          card = c;
          break;
        }
      }
      if (card == null) {
        _showToast('请先点选手牌里的【无懈可击】，再点【确定打出】');
        return;
      }
      answer = '${card.cardId}'; // 手牌实例 UID，不用下标
    }
    _socket.sendPacket(Packet(
        command: Command.RESPOND_WUXIE,
        senderId: widget.playerId,
        data: '$askId:$answer'));
    _wuxieAskTimer?.cancel();
    _refresh(() {
      _wuxieAskId = null;
      _wuxieAskLeft = 0;
      _secondsLeft = 0;
      _countdownTotal = 0;
      _askPrompt = null;
      _isResponding = false;
      _selectedIndices.clear();
    });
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

/// 顶部全局状态栏的「全局光环」小徽章（如【向死存魏】）。
/// 暗红/暗金渐变底 + 金色描边 + 暖色光晕；悬停显示说明，点击弹出详情浮层。
class _AuraBadge extends StatelessWidget {
  const _AuraBadge({required this.aura});

  final GlobalAura aura;

  @override
  Widget build(BuildContext context) {
    final String desc = aura.description;
    final Widget badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF4A1010), Color(0xFF2A0A0A), Color(0xFF1A0505)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0xFFD4AF37), width: 1),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x66FF5722), blurRadius: 6),
          BoxShadow(color: Color(0x44FFC107), blurRadius: 12, spreadRadius: 1),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.brightness_7, size: 12, color: Color(0xFFFFD54F)),
          const SizedBox(width: 3),
          Text(
            aura.name,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFFFFE082),
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
    final Widget tappable = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => GlobalOverlays.instance.info(
        title: aura.name,
        body: desc.isEmpty ? '全场生效的全局光环。' : desc,
        width: 460,
      ),
      child: MouseRegion(cursor: SystemMouseCursors.click, child: badge),
    );
    return desc.isEmpty ? tappable : Tooltip(message: desc, child: tappable);
  }
}
