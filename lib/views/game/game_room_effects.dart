// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_brace_in_string_interps
part of '../game_room_screen.dart';

extension _GameRoomEffectsExt on _GameRoomScreenState {
  void _removeFlight(_FlyingCard f) {
    if (!mounted) return;
    _refresh(() => _flying.remove(f));
  }

  /// 判定：一张牌从牌堆飞向被判定的角色（payload `玩家|锦囊|牌描述|typeKey|suitKey|point|effect`）
  /// 在某个角色头顶飘一条数字（掉血 -1 / 回复 +1 / 护甲 🛡）。找不到人就退回屏幕中央。
  /// 受击时让该玩家的武将卡边框闪红 520ms
  void _flashSeat(String playerName) {    final id = _findPlayerIdByName(playerName);
    if (id == null || !mounted) return;
    _refresh(() => _hitSeats.add(id));
    Timer(const Duration(milliseconds: 520), () {
      if (mounted) _refresh(() => _hitSeats.remove(id));
    });
  }

  /// 在指定玩家的武将卡位置炸开一个光团（火攻命中 / 属性传导）
  void _spawnBurst(String playerName, Color color) {
    final id = _findPlayerIdByName(playerName);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pos = id == null
          ? _stageCenterOf(_seatKeyOf(widget.playerId))
          : _stageCenterOf(_seatKeyOf(id));
      if (pos == null) return;
      final b = _Burst(seq: _burstSeq++, pos: pos, color: color);
      _refresh(() => _bursts.add(b));
    });
  }

  /// 通用【伤害免疫】护体特效：金色六边形护盾 + 涟漪 +「技能名 · 伤害免疫」飘字。
  /// 由服务端 `SHOW_EFFECT|IMMUNE|<目标id>|<技能名>` 触发（如谋关羽【义绝】拦截伤害成功）。
  void _spawnImmune(String playerId, String label) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Offset? pos = playerId.isEmpty ? null : _stageCenterOf(_seatKeyOf(playerId));
      pos ??= _stageCenterOf(_seatKeyOf(widget.playerId));
      if (pos == null) return;
      final fx = _ImmuneFx(seq: _immuneSeq++, pos: pos, label: label);
      _refresh(() => _immuneFx.add(fx));
      AudioService.instance.playHandle('卡牌音效/其他/11【音效】盾破-1.mp3', volume: 0.9);
      Timer(const Duration(milliseconds: 1250), () {
        if (mounted) _refresh(() => _immuneFx.remove(fx));
      });
    });
  }

  Widget _buildImmuneFx(_ImmuneFx f) {
    return Positioned(
      left: f.pos.dx - 54,
      top: f.pos.dy - 54,
      child: DamageImmuneOverlay(
        key: ValueKey('immune-${f.seq}'),
        label: f.label,
        size: 108,
      ),
    );
  }

  Widget _buildBurst(_Burst b) {
    return Positioned(
      left: b.pos.dx - 48,
      top: b.pos.dy - 48,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 620),
          curve: Curves.easeOut,
          onEnd: () {
            if (mounted) _refresh(() => _bursts.remove(b));
          },
          builder: (ctx, p, child) {
            return Opacity(
              opacity: (1.0 - p).clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.35 + p * 1.75,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [
                      b.color.withValues(alpha: 0.95),
                      b.color.withValues(alpha: 0.25),
                      Colors.transparent,
                    ], stops: const [0.0, 0.55, 1.0]),
                    boxShadow: [
                      BoxShadow(
                        color: b.color.withValues(alpha: 0.65 * (1.0 - p)),
                        blurRadius: 34,
                        spreadRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _spawnSeatFloat(String playerName, String text, Color color) {    final id = _findPlayerIdByName(playerName);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Offset? pos;
      if (id != null) pos = _stageCenterOf(_seatKeyOf(id));
      pos ??= _stageCenterOf(_seatKeyOf(widget.playerId));
      if (pos == null) {
        _flash(text, color);
        return;
      }
      final f = _SeatFloat(seq: _seatFloatSeq++, pos: pos, text: text, color: color);
      _refresh(() => _seatFloats.add(f));
      Timer(const Duration(milliseconds: 1150), () {
        if (mounted) _refresh(() => _seatFloats.remove(f));
      });
    });
  }

  Widget _buildFlight(_FlyingCard f) {
    // 设置里的「动画速度」直接作用在飞行时长上（2.0 = 快一倍）
    final speed = AppSettings.instance.animSpeed.clamp(0.5, 2.0);
    final moveMs = 460.0 / speed;
    final delayMs = f.delayMs / speed;
    final total = moveMs + delayMs;
    final card = f.typeKey == null
        ? _FlightCardBack(width: f.width, height: f.height)
        : CardFace(
            typeKey: f.typeKey!,
            name: f.name,
            suitSymbol: f.suitSymbol,
            points: f.points,
            isRed: f.isRed,
            index: 0,
            showIndex: false,
            width: f.width,
            height: f.height,
          );
    return TweenAnimationBuilder<double>(
      key: ValueKey(f.seq),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: total.round()),
      curve: Curves.linear,
      onEnd: () => _removeFlight(f),
      builder: (_, raw, child) {
        final p = ((raw * total - delayMs) / moveMs).clamp(0.0, 1.0);
        final eased = Curves.easeOutCubic.transform(p);
        final pos = Offset.lerp(f.from, f.to, eased)!;
        final lift = -math.sin(eased * math.pi) * f.arc;
        final scale = 1.15 - 0.35 * eased;
        final opacity = p < 0.88 ? 1.0 : (1.0 - (p - 0.88) / 0.12).clamp(0.0, 1.0);
        return Positioned(
          left: pos.dx - f.width / 2,
          top: pos.dy - f.height / 2 + lift,
          child: IgnorePointer(
            child: Opacity(
              opacity: opacity,
              child: Transform.scale(scale: scale, child: child),
            ),
          ),
        );
      },
      child: card,
    );
  }

  void _animateCardFeel(String log) {
    final who = _playerMentioned(log);
    final whoId = who == null ? null : _findPlayerIdByName(who);
    final isSelf = whoId != null && whoId == widget.playerId;

    // ---- 摸牌 ----
    final draw = RegExp(r'摸了\s*(\d+)\s*张牌').firstMatch(log);
    if (draw != null && !isSelf) {
      final n = (int.tryParse(draw.group(1)!) ?? 1).clamp(1, 5);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || whoId == null) return;
        final pos = _stageCenterOf(_seatKeyOf(whoId));
        if (pos == null) return;
        for (var i = 0; i < n; i++) {
          _spawnFlight(
            toPos: pos,
            dest: 'seat',
            width: 58,
            height: 82,
            delayMs: i * 70,
            arc: 30,
          );
        }
      });
    }

    // ---- 弃牌 ----
    final discard = RegExp(r'弃置(?:了)?\s*(\d+)\s*张').firstMatch(log);
    if (discard != null && !isSelf) {
      final n = (int.tryParse(discard.group(1)!) ?? 1).clamp(1, 4);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || whoId == null) return;
        final pos = _stageCenterOf(_seatKeyOf(whoId));
        if (pos == null) return;
        for (var i = 0; i < n; i++) {
          _spawnFlight(
            fromPos: pos,
            dest: 'deck',
            width: 58,
            height: 82,
            delayMs: i * 60,
            arc: 22,
          );
        }
      });
    }

    // ---- 装备（别人的装备也要看得见：牌从他席位飞起来 + 席位卡底部条同步） ----
    final equip = RegExp(r'装备了\s*(?:【(.+?)】|(\S+))').firstMatch(log);
    if (equip != null && !isSelf) {
      final name = (equip.group(1) ?? equip.group(2) ?? '').trim();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || whoId == null) return;
        final pos = _stageCenterOf(_seatKeyOf(whoId));
        if (pos == null) return;
        _spawnFlight(
          fromPos: pos,
          toPos: Offset(pos.dx, pos.dy + 40),
          dest: 'seat',
          typeKey: CardCatalog.typeKeyOfName(name),
          name: name,
          width: 62,
          height: 88,
          arc: 12,
        );
      });
    }
  }

}
