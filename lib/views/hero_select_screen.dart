// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:async';

import 'package:flutter/material.dart';

import '../models/hero_model.dart';
import '../network/command.dart';
import '../services/audio_service.dart';
import '../network/packet.dart';
import '../network/socket_service.dart';
import 'components/hero_portrait.dart';
import 'game_room_screen.dart';
import 'ui_scale.dart';

/// 全屏独立的「选将 / 抢地主」界面。
///
/// 牌桌（GameRoomScreen）在这一页之前完全不加载：所有玩家（含 AI）选定武将、
/// 服务端广播 `DRAFT_DONE` 之后，才用 pushReplacement 进入牌桌并开始发牌。
class HeroSelectScreen extends StatefulWidget {
  final String playerId;
  final String playerName;

  const HeroSelectScreen({super.key, required this.playerId, required this.playerName});

  @override
  State<HeroSelectScreen> createState() => _HeroSelectScreenState();
}

class _HeroSelectScreenState extends State<HeroSelectScreen> {
  final SocketService _socket = SocketService();
  StreamSubscription<Packet>? _subscription;

  // ===== 阶段状态 =====
  String _phase = '';
  String _hint = '';
  int _secondsTotal = 0;
  int _secondsLeft = 0;
  Timer? _timer;
  bool _navigating = false;

  // ===== 我的身份 / 模式 =====
  String _roleKey = '';
  String _modeKey = 'IDENTITY';

  // ===== 候选武将 =====
  List<HeroModel> _heroes = const <HeroModel>[];
  int? _selected;
  final Set<int> _rerolledSlots = <int>{};
  /// 已发出但还没收到新候选列表的换将槽位（null 表示没有进行中的换将）
  int? _rerollPending;
  Timer? _rerollTimer;
  bool _pickSent = false;
  bool _canPick = false;

  // ===== 其它玩家（气泡） =====
  final Map<String, String> _names = <String, String>{};
  final Map<String, String> _picks = <String, String>{};
  final Map<String, int> _bids = <String, int>{};
  int _bidHighest = 0;
  String _bidLeader = '';
  bool _bidPromptOpen = false;
  int? _myBid;
  /// 叫分历史（按叫分顺序）：`1号位（玩家A）：1分`
  final List<String> _bidOrder = [];

  @override
  void initState() {
    super.initState();
    _names[widget.playerId] = widget.playerName;
    _subscription = _socket.packetStream.listen(_handlePacket);
    // 进入选将/牌局流程：立刻停掉大厅音乐并切到对局音乐
    AudioService.instance.playBgm('classic');
  }

  @override
  void dispose() {
    _timer?.cancel();
    _rerollTimer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  // ==================== 网络 ====================

  void _handlePacket(Packet packet) {
    switch (packet.command) {
      case Command.DRAFT_PHASE:
        _handlePhase(packet.data);
        break;
      case Command.HERO_CANDIDATES:
        _handleCandidates(packet.data);
        break;
      case Command.DRAFT_PICK:
        _handlePick(packet.data);
        break;
      case Command.LANDLORD_BID:
        _handleBidPrompt(packet.data);
        break;
      case Command.BID_STATE:
        _handleBidState(packet.data);
        break;
      case Command.LANDLORD_CHOSEN:
        _handleLandlordChosen(packet.data);
        break;
      case Command.DRAFT_DONE:
        _goToTable();
        break;
      default:
        break;
    }
  }

  void _send(String text) {
    _socket.sendPacket(Packet(
      command: Command.RESPOND_CARD,
      senderId: widget.playerId,
      data: text,
    ));
  }

  // ==================== 包解析 ====================

  /// `阶段key|说明|时限秒|我的角色key|模式key`
  void _handlePhase(String data) {
    final p = data.split('|');
    final phase = p.isNotEmpty ? p[0].trim() : '';
    final hint = p.length > 1 ? p[1].trim() : '';
    final secs = p.length > 2 ? (int.tryParse(p[2].trim()) ?? 0) : 0;
    final role = p.length > 3 ? p[3].trim() : '';
    final mode = p.length > 4 ? p[4].trim() : '';
    _timer?.cancel();
    setState(() {
      _phase = phase;
      _hint = hint;
      _secondsTotal = secs;
      _secondsLeft = secs;
      if (role.isNotEmpty) _roleKey = role;
      if (mode.isNotEmpty) _modeKey = mode;
      if (phase == 'ALL_PICK') {
        _canPick = true;
        _pickSent = false;
      }
    });
    if (secs > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        if (_secondsLeft <= 1) {
          t.cancel();
          setState(() => _secondsLeft = 0);
        } else {
          setState(() => _secondsLeft = _secondsLeft - 1);
        }
      });
    }
  }

  void _handleCandidates(String data) {
    String body = data;
    if (body.startsWith('DRAW|')) {
      body = body.substring(5);
      _canPick = true;
      _pickSent = false;
    } else if (body.startsWith('PREVIEW|')) {
      body = body.substring(8);
    }
    final heroes = HeroModel.parseAll(body);
    if (heroes.isEmpty) return;
    final pending = _rerollPending;
    final before = _heroes.map((h) => h.name).join(',');
    final after = heroes.map((h) => h.name).join(',');
    setState(() {
      _heroes = heroes;
      if (_selected != null && _selected! >= heroes.length) _selected = null;
      if (pending != null) {
        // 只有候选真的变了才锁死该槽位；没变说明服务端没有可替换的武将，
        // 把按钮放回去让玩家可以再点，而不是显示「已换」却什么都没变。
        if (before != after) {
          _rerolledSlots.add(pending);
        }
        _rerollPending = null;
      }
    });
    if (before == after && pending != null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('本局可选武将已经抽完，无法再换将了'),
        duration: Duration(seconds: 2),
      ));
    }
  }

  /// `玩家id|玩家名|武将名|阵营key`
  void _handlePick(String data) {
    final p = data.split('|');
    if (p.length < 3) return;
    final id = p[0].trim();
    setState(() {
      _names[id] = p[1].trim();
      _picks[id] = p[2].trim();
    });
  }

  void _handleBidPrompt(String prompt) {
    setState(() {
      _bidPromptOpen = true;
      _hint = prompt;
    });
  }

  /// `座位号|玩家id|玩家名|叫分|当前最高叫分|最高叫分者名|历史`
  /// 历史项格式 `座位号|玩家名|叫分`，用 `;` 分隔（老服务端没有第 7 段时退化为逐条累积）。
  void _handleBidState(String data) {
    final p = data.split('|');
    if (p.length < 6) return;
    final id = p[1].trim();
    final bid = int.tryParse(p[3].trim()) ?? 0;
    final highest = int.tryParse(p[4].trim()) ?? 0;
    setState(() {
      _names[id] = p[2].trim();
      _bids[id] = bid;
      _bidHighest = highest;
      _bidLeader = p[5].trim() == '-' ? '' : p[5].trim();
      if (p.length >= 7 && p[6].trim().isNotEmpty) {
        // 服务端给出完整历史：直接覆盖，保证顺序与座次一致
        _bidOrder
          ..clear()
          ..addAll(p[6].trim().split(';').map(_formatBidHistory).whereType<String>());
      } else {
        final seatNo = int.tryParse(p[0].trim()) ?? 0;
        _bidOrder.add(_bidLine(seatNo, p[2].trim(), bid));
      }
      if (id == widget.playerId) {
        _myBid = bid;
        _bidPromptOpen = false;
      }
    });
  }

  String? _formatBidHistory(String token) {
    final t = token.split('|');
    if (t.length < 3) return null;
    final seatNo = int.tryParse(t[0].trim()) ?? 0;
    final bid = int.tryParse(t[2].trim()) ?? 0;
    return _bidLine(seatNo, t[1].trim(), bid);
  }

  String _bidLine(int seatNo, String name, int bid) =>
      '$seatNo号位（$name）：${bid == 0 ? '不叫' : '$bid 分'}';

  /// `玩家id|玩家名|叫分`
  void _handleLandlordChosen(String data) {
    final p = data.split('|');
    if (p.length < 2) return;
    final id = p[0].trim();
    final name = p[1].trim();
    setState(() {
      _names[id] = name;
      _roleKey = id == widget.playerId ? 'LORD' : 'FARMER';
      _bidPromptOpen = false;
      _hint = id == widget.playerId ? '你是地主 · 候选扩至 5 张' : '地主：$name · 你与另一名农民 3 选 1';
    });
  }

  void _goToTable() {
    if (_navigating) return;
    _navigating = true;
    _timer?.cancel();
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => GameRoomScreen(playerId: widget.playerId, playerName: widget.playerName),
    ));
  }

  // ==================== 动作 ====================

  void _confirmPick() {
    if (_selected == null || _pickSent) return;
    final hero = _heroes[_selected!];
    setState(() => _pickSent = true);
    _send(hero.name);
  }

  void _rerollSlot(int index) {
    if (_rerolledSlots.contains(index) || _rerollPending != null) return;
    // 换将走独立指令：不占用 RESPOND_CARD 应答队列，避免回包被服务端
    // 「清空过期应答」吃掉导致点了没反应。
    setState(() => _rerollPending = index);
    _socket.sendPacket(Packet(
      command: Command.REROLL_HERO,
      senderId: widget.playerId,
      data: '$index',
    ));
    // 兜底：服务端没有回新候选（例如选将已结束）时别把按钮永久锁在「换将中…」
    _rerollTimer?.cancel();
    _rerollTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      if (_rerollPending == index) setState(() => _rerollPending = null);
    });
  }

  void _bid(int score) {
    if (score != 0 && score <= _bidHighest) return;
    setState(() => _bidPromptOpen = false);
    _send('$score');
  }

  // ==================== UI ====================

  String get _modeLabel => switch (_modeKey) {
        'IDENTITY' => '身份场',
        'TEAM_2V2' => '2v2 排位',
        'LANDLORD' => '斗地主',
        'TEST' => '测试模式',
        _ => '对局',
      };

  String get _roleLabel => switch (_roleKey) {
        'MAIN' => '主公',
        'LOYAL' => '忠臣',
        'REBEL' => '反贼',
        'TRAITOR' => '内奸',
        'WARM' => '暖方',
        'COLD' => '冷方',
        'LORD' => '地主',
        'FARMER' => '农民',
        _ => '身份保密',
      };

  Color get _roleColor => switch (_roleKey) {
        'MAIN' => const Color(0xFFFFD54F),
        'LOYAL' => const Color(0xFF79C7FF),
        'REBEL' => const Color(0xFFFF6B6B),
        'TRAITOR' => const Color(0xFFC08BFF),
        'WARM' => const Color(0xFFFF8A5B),
        'COLD' => const Color(0xFF64B5F6),
        'LORD' => const Color(0xFFFFC94D),
        'FARMER' => const Color(0xFF66D38A),
        _ => const Color(0xFF9E9E9E),
      };

  String get _phaseLabel => switch (_phase) {
        'PREVIEW' => '先看将面',
        'MAIN_PICK' => '主公选将',
        'OTHERS_PICK' => '其余玩家选将',
        'ALL_PICK' => '同步选将',
        'BID' => '抢地主 · 叫分',
        _ => '开局准备',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF10121A),
      body: ScaledStage(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.4),
              radius: 1.1,
              colors: [Color(0xFF1D2740), Color(0xFF0C0E14)],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 18, 28, 18),
            child: Column(
              children: [
                _buildTopBar(),
                const SizedBox(height: 10),
                _buildOpponentBubbles(),
                const SizedBox(height: 8),
                Expanded(child: _buildCardArea()),
                const SizedBox(height: 10),
                _buildBottomBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0x33FFFFFF),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0x66FFC107)),
          ),
          child: Text('$_modeLabel · $_phaseLabel',
              style: const TextStyle(
                  color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
        ),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              _roleColor.withValues(alpha: 0.9),
              _roleColor.withValues(alpha: 0.45),
            ]),
            borderRadius: BorderRadius.circular(10),
            boxShadow: [BoxShadow(color: _roleColor.withValues(alpha: 0.4), blurRadius: 12)],
          ),
          child: Text('我的身份：$_roleLabel',
              style: const TextStyle(
                  color: Colors.black, fontSize: 15, fontWeight: FontWeight.w900)),
        ),
        const SizedBox(width: 12),
        if (_hint.isNotEmpty)
          Expanded(
            child: Text(_hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFFB9C4D6), fontSize: 13)),
          )
        else
          const Spacer(),
        if (_secondsTotal > 0) _buildCountdown(),
      ],
    );
  }

  Widget _buildCountdown() {
    final ratio = _secondsTotal == 0 ? 0.0 : (_secondsLeft / _secondsTotal).clamp(0.0, 1.0);
    final urgent = _secondsLeft <= 5;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 74,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: const Color(0x33FFFFFF),
              valueColor: AlwaysStoppedAnimation(
                  urgent ? const Color(0xFFFF1744) : const Color(0xFF4FC3F7)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text('$_secondsLeft s',
            style: TextStyle(
                color: urgent ? const Color(0xFFFF5252) : Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w900)),
      ],
    );
  }

  /// 其它玩家的叫分气泡 / 预选武将
  Widget _buildOpponentBubbles() {
    final others = <String, String>{};
    for (final e in _picks.entries) {
      if (e.key != widget.playerId) others[e.key] = '预选 ${e.value}';
    }
    for (final e in _bids.entries) {
      if (e.key != widget.playerId) {
        others[e.key] = e.value <= 0 ? '不叫' : '叫分 ${e.value}';
      }
    }
    if (others.isEmpty) return const SizedBox(height: 26);
    return SizedBox(
      height: 26,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final e in others.entries)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xCC1B1F2B),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: const Color(0x55FFC107)),
              ),
              child: Text('${_names[e.key] ?? '玩家'} · ${e.value}',
                  style: const TextStyle(color: Color(0xFFFFE082), fontSize: 12)),
            ),
          if (_bidHighest > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0x33FFC107),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text('当前最高 $_bidHighest 分${_bidLeader.isEmpty ? '' : ' · $_bidLeader'}',
                  style: const TextStyle(color: Colors.white, fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Widget _buildCardArea() {
    if (_heroes.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 46,
              height: 46,
              child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFFFC107)),
            ),
            const SizedBox(height: 14),
            Text(
              _phase == 'MAIN_PICK' ? '主公正在选将，请稍候…' : '等待服务端发放候选武将…',
              style: const TextStyle(color: Colors.white70, fontSize: 15),
            ),
          ],
        ),
      );
    }
    final count = _heroes.length;
    final double cardW = count >= 5 ? 186 : (count == 4 ? 208 : 232);
    return LayoutBuilder(builder: (context, box) {
      return SingleChildScrollView(
        child: Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              for (int i = 0; i < count; i++)
                SizedBox(
                  width: cardW,
                  child: HeroPickCard(
                    key: ValueKey('hero-slot-$i-${_heroes[i].name}'),
                    hero: _heroes[i],
                    slot: i,
                    selected: _selected == i,
                    height: box.maxHeight.clamp(300.0, 520.0),
                    onTap: _canPick
                        ? () => setState(() {
                              _selected = i;
                              _pickSent = false;
                            })
                        : null,
                    onReroll: _canPick &&
                            !_rerolledSlots.contains(i) &&
                            _rerollPending == null
                        ? () => _rerollSlot(i)
                        : null,
                    rerolled: _rerolledSlots.contains(i),
                    pending: _rerollPending == i,
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildBottomBar() {
    // 斗地主叫分：只在询到我时显示按钮
    if (_phase == 'BID' && _bidPromptOpen) {
      return _buildBidRow();
    }
    if (_canPick) {
      final hero = _selected == null ? null : _heroes[_selected!];
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _pickSent
                ? '已提交，等待其他玩家选将…'
                : (hero == null ? '点击一名武将卡选中，再确认出战' : '已选中【${hero.name}】'),
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(width: 16),
          ElevatedButton.icon(
            onPressed: (_selected == null || _pickSent) ? null : _confirmPick,
            icon: const Icon(Icons.check_circle, size: 18),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFC107),
              foregroundColor: Colors.black,
              disabledBackgroundColor: const Color(0x33FFFFFF),
              disabledForegroundColor: Colors.white38,
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
            ),
            label: const Text('确认出战',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          ),
        ],
      );
    }
    return SizedBox(
      height: 46,
      child: Center(
        child: Text(
          _phase == 'BID'
              ? (_myBid == null ? '等待其他玩家叫分…' : '你已叫分 ${_myBid == 0 ? '不叫' : '$_myBid 分'}，等待结果…')
              : '全员选定后自动进入牌局',
          style: const TextStyle(color: Colors.white54, fontSize: 13.5),
        ),
      ),
    );
  }

  Widget _buildBidRow() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 排在自己前面（以及已经叫过）的玩家的叫分结果，按叫分顺序逐条列出
        if (_bidOrder.isNotEmpty) ...[
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final line in _bidOrder)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0x33FFC94D),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: const Color(0x55FFC94D)),
                  ),
                  child: Text(line,
                      style: const TextStyle(color: Color(0xFFE8D9B0), fontSize: 12)),
                ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        Text('当前最高叫分：$_bidHighest 分${_bidLeader.isEmpty ? '（尚无人叫分）' : '（$_bidLeader）'}',
            style: const TextStyle(color: Color(0xFFFFE082), fontSize: 13)),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            BidScoreButton(
              label: '不叫',
              enabled: true,
              onTap: () => _bid(0),
              color: const Color(0xFF546E7A),
            ),
            for (final lv in const [100, 200, 300])
              BidScoreButton(
                label: '$lv 分',
                enabled: lv > _bidHighest,
                onTap: () => _bid(lv),
                color: lv >= 300 ? const Color(0xFFFFB300) : const Color(0xFF8D6E63),
              ),
          ],
        ),
      ],
    );
  }
}

/// 一张完整的候选武将牌（立绘 + 势力体力 + 技能预览 + 卡下【换将】按钮）
class HeroPickCard extends StatelessWidget {
  final HeroModel hero;
  final int slot;
  final bool selected;
  final double height;
  final VoidCallback? onTap;
  final VoidCallback? onReroll;
  final bool rerolled;
  /// 换将请求已发出、正在等待服务端下发新候选
  final bool pending;

  const HeroPickCard({
    super.key,
    required this.hero,
    required this.slot,
    required this.selected,
    required this.height,
    required this.onTap,
    required this.onReroll,
    required this.rerolled,
    this.pending = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = hero.color;
    final portraitH = (height * 0.46).clamp(140.0, 250.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? const Color(0xFFFFD54F) : color.withValues(alpha: 0.65),
                width: selected ? 3 : 1.4,
              ),
              boxShadow: [
                if (selected)
                  const BoxShadow(color: Color(0x99FFC107), blurRadius: 22, spreadRadius: 2),
              ],
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF262833), Color(0xFF14151B)],
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: portraitH, child: HeroPortrait(hero: hero.name)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(hero.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900)),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.28),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: color.withValues(alpha: 0.8)),
                              ),
                              child: Text('${hero.force} · ${hero.hp} 血',
                                  style: TextStyle(color: color, fontSize: 11.5)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        for (final s in hero.skills)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              '【${s.name}】${s.desc}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: s.isActive ? const Color(0xFFFFD54F) : Colors.white60,
                                fontSize: 11,
                                height: 1.25,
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
        ),
        const SizedBox(height: 7),
        SizedBox(
          height: 30,
          child: ElevatedButton.icon(
            onPressed: onReroll,
            icon: Icon(
              pending
                  ? Icons.hourglass_bottom
                  : (rerolled ? Icons.lock_outline : Icons.swap_horiz),
              size: 15,
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  (rerolled || pending) ? const Color(0xFF2A2A2A) : const Color(0xFF402C10),
              foregroundColor:
                  (rerolled || pending) ? Colors.white38 : const Color(0xFFFFD54F),
              disabledBackgroundColor: const Color(0xFF232323),
              disabledForegroundColor: Colors.white24,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
                side: BorderSide(
                    color: (rerolled || pending)
                        ? Colors.white12
                        : const Color(0xFFC9A227),
                    width: 1.1),
              ),
            ),
            label: Text(
                pending
                    ? '换将中…'
                    : (rerolled ? '已换' : '换将'),
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
          ),
        ),
      ],
    );
  }
}

class BidScoreButton extends StatelessWidget {
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  final Color color;

  const BidScoreButton({
    super.key,
    required this.label,
    required this.enabled,
    required this.onTap,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7),
      child: ElevatedButton(
        onPressed: enabled ? onTap : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF2A2A2A),
          disabledForegroundColor: Colors.white24,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
      ),
    );
  }
}
