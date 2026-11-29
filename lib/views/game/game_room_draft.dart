// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_brace_in_string_interps
part of '../game_room_screen.dart';

/// 选将阶段 / 抢地主阶段 / 未知身份标记。
extension _GameRoomDraftExt on _GameRoomScreenState {
  // ==================== 选将 / 抢地主（服务端状态机） ====================

  /// DRAFT_PHASE：`阶段key|说明|时限秒`
  void _handleDraftPhase(String data) {
    final parts = data.split('|');
    final phase = parts.isNotEmpty ? parts[0].trim() : '';
    final hint = parts.length > 1 ? parts[1].trim() : '';
    final secs = parts.length > 2 ? (int.tryParse(parts[2].trim()) ?? 0) : 0;
    _draftTimer?.cancel();
    _refresh(() {
      _draftPhase = phase;
      _draftHint = hint;
      _draftTotal = secs;
      _draftSecondsLeft = secs;
      if (phase != 'BID') {
        _bidHighest = 0;
        _bidLeader = '';
      }
    });
    if (secs > 0) {
      _draftTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        final left = _draftSecondsLeft - 1;
        if (left <= 0) {
          t.cancel();
          _refresh(() => _draftSecondsLeft = 0);
        } else {
          _refresh(() => _draftSecondsLeft = left);
        }
      });
    }
    // 选将阶段不再是「我的出牌回合」，清掉底部提示避免误操作
    if (phase == 'MAIN_PICK' || phase == 'OTHERS_PICK' || phase == 'ALL_PICK') {
      _refresh(() {
        _askPrompt = null;
        // 进入真正的选将阶段后，预览条让位给 HeroDrawDialog
        _previewHeroes = const <HeroModel>[];
      });
    }
  }

  /// DRAFT_PICK：`玩家id|玩家名|武将名|阵营key`（主公亮将 / 2v2 队友预选）
  void _handleDraftPick(String data) {
    final parts = data.split('|');
    if (parts.length < 3) return;
    final id = parts[0].trim();
    final name = parts[1].trim();
    final hero = parts[2].trim();
    final camp = parts.length > 3 ? parts[3].trim() : '';
    _refresh(() => _draftPicks[id] = '$name|$hero|$camp');
    if (id != widget.playerId) {
      _spawnSeatFloat(name, '预选 $hero', const Color(0xFF7FD1FF));
    }
  }

  /// LANDLORD_BID：服务端询问当前叫分者（倒计时按房间设置）
  Future<void> _handleLandlordBid(String prompt) async {
    _refresh(() => _askPrompt = prompt);
    final bid = await LandlordBidDialog.show(
      context,
      prompt: prompt,
      currentHighest: _bidHighest,
    );
    _refresh(() => _askPrompt = null);
    _sendResponse(bid?.toString() ?? '0');
  }

  /// BID_STATE：`座位号|玩家id|玩家名|叫分|当前最高叫分|最高叫分者名`
  void _handleBidState(String data) {
    final parts = data.split('|');
    if (parts.length < 6) return;
    final seat = parts[0].trim();
    final name = parts[2].trim();
    final bid = int.tryParse(parts[3].trim()) ?? 0;
    final highest = int.tryParse(parts[4].trim()) ?? 0;
    final leader = parts[5].trim();
    _refresh(() {
      _bidHighest = highest;
      _bidLeader = leader == '-' ? '' : leader;
    });
    final text = bid <= 0 ? '不叫' : '$bid 分';
    _flash('$seat 号位 $name 叫分：$text（当前最高 $highest 分${leader == '-' ? '' : ' · $leader'}）',
        const Color(0xFFE0A93B));
  }

  /// LANDLORD_CHOSEN：`玩家id|玩家名|叫分`
  void _handleLandlordChosen(String data) {
    final parts = data.split('|');
    if (parts.length < 2) return;
    final id = parts[0].trim();
    final name = parts[1].trim();
    final bid = parts.length > 2 ? parts[2].trim() : '';
    _refresh(() {
      _draftPhase = '';
      _draftHint = '';
      _draftTotal = 0;
      _draftSecondsLeft = 0;
    });
    _flash(
        id == widget.playerId
            ? '👑 你成为地主${bid.isEmpty ? '' : '（$bid 分）'}，随后进入选将'
            : '👑 地主：$name${bid.isEmpty ? '' : '（$bid 分）'}，随后进入选将',
        const Color(0xFFFFC94D));
    _spawnSeatFloat(name, '地主', const Color(0xFFFFC94D));
  }

  /// 本地身份标记：HIDDEN 的玩家点击角标在 未知 → 忠 → 反 → 内 之间循环
  void _cycleRoleMark(String playerId) {
    const order = ['', '忠', '反', '内'];
    final cur = _roleMarks[playerId] ?? '';
    final next = order[(order.indexOf(cur) + 1) % order.length];
    _refresh(() {
      if (next.isEmpty) {
        _roleMarks.remove(playerId);
      } else {
        _roleMarks[playerId] = next;
      }
    });
  }

  /// 斗地主第一阶段：先发 3 名候选武将让玩家先看将面，随后才叫分。
  /// payload 为 `;` 连接的候选序列化串（无 DRAW| 前缀）。
  void _handleHeroPreview(String data) {
    final heroes = HeroModel.parseAll(data);
    if (heroes.isEmpty) return;
    _refresh(() => _previewHeroes = heroes);
    _flash('📜 已发放 ${heroes.length} 名候选武将（先看将面，稍后叫分）', const Color(0xFF9FD3FF));
  }

  /// 顶部非模态预览条：斗地主叫分前展示自己的候选将框
  Widget _buildHeroPreviewStrip() {
    return Container(
      key: const ValueKey('hero-preview-strip'),
      margin: const EdgeInsets.only(top: 6),
      constraints: const BoxConstraints(maxWidth: 720),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xCC141821),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x669FD3FF), width: 1.1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.visibility, size: 14, color: Color(0xFF9FD3FF)),
          const SizedBox(width: 6),
          const Text('候选将框',
              style: TextStyle(fontSize: 11.5, color: Color(0xFF9FD3FF), fontWeight: FontWeight.w700)),
          const SizedBox(width: 10),
          for (final h in _previewHeroes)
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0x22FFFFFF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: h.color.withValues(alpha: 0.7)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(h.name,
                      style: const TextStyle(
                          fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 4),
                  Text('${h.force}·${h.hp}',
                      style: TextStyle(fontSize: 10, color: h.color.withValues(alpha: 0.9))),
                  const SizedBox(width: 4),
                  Text(h.skills.map((s) => s.name).join('/'),
                      style: const TextStyle(fontSize: 9.5, color: Colors.white54)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// 顶部阶段条（选将 / 抢地主）
  Widget _buildDraftBar() {
    final bool isBid = _draftPhase == 'BID';
    final Color accent = isBid ? const Color(0xFFE0A93B) : const Color(0xFF4FC3F7);
    final String phaseLabel = switch (_draftPhase) {
      'PREVIEW' => '先看将面',
      'MAIN_PICK' => '主公选将',
      'OTHERS_PICK' => '其余玩家选将',
      'ALL_PICK' => '同步选将',
      'BID' => '抢地主 · 叫分',
      _ => '开局准备',
    };
    final picks = _draftPicks.values.toList();
    return Container(
      key: const ValueKey('draft-bar'),
      constraints: const BoxConstraints(maxWidth: 720),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          accent.withValues(alpha: 0.92),
          const Color(0xFF1B1C24).withValues(alpha: 0.94),
        ]),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.8), width: 1.4),
        boxShadow: [
          BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 16),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(isBid ? Icons.monetization_on : Icons.auto_awesome,
                  size: 16, color: Colors.white),
              const SizedBox(width: 6),
              Text(
                phaseLabel,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 0.6,
                ),
              ),
              const Spacer(),
              if (_draftTotal > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xCC000000),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${_draftSecondsLeft}s',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _draftSecondsLeft <= 5
                          ? const Color(0xFFFF5252)
                          : Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          if (_draftHint.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _draftHint +
                    (isBid && _bidHighest > 0 ? '（当前最高 $_bidHighest 分 · $_bidLeader）' : ''),
                style: const TextStyle(fontSize: 11.5, color: Color(0xFFE8E8E8)),
              ),
            ),
          if (picks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final v in picks)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0x33FFFFFF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0x66FFFFFF)),
                      ),
                      child: Text(
                        _draftPickLabel(v),
                        style: const TextStyle(fontSize: 11, color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// `玩家名|武将名|阵营` → 「玩家名 · 武将名」
  String _draftPickLabel(String raw) {
    final p = raw.split('|');
    if (p.length < 2) return raw;
    final camp = p.length > 2 ? p[2].trim() : '';
    final campText = switch (camp) {
      'WARM' => '暖 ',
      'COLD' => '冷 ',
      'MAIN' => '主 ',
      _ => '',
    };
    return '$campText${p[0]} · ${p[1]}';
  }
}
