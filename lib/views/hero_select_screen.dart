// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:async';

import 'package:flutter/material.dart';

import '../models/hero_model.dart';
import '../models/hero_tier.dart';
import '../heroes/skill_rarity_table.dart';
import '../network/command.dart';
import '../services/admin_config_store.dart';
import '../services/audio_service.dart';
import '../network/packet.dart';
import '../network/socket_service.dart';
import '../utils/screen_layout.dart';
import 'components/global_overlay.dart';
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
  /// 倒计时用独立 ValueNotifier 驱动顶部进度条/秒数，避免每秒 setState 整页重建。
  final ValueNotifier<int> _secondsLeftVN = ValueNotifier<int>(0);
  Timer? _timer;
  bool _navigating = false;

  /// 顶栏 / 底部栏的局部刷新通道（选中武将、提交确认、他人预选等不改整页）。
  final ValueNotifier<int> _controlsRev = ValueNotifier<int>(0);

  // ===== 我的身份 / 模式 =====
  String _roleKey = '';
  String _modeKey = 'IDENTITY';

  // ===== 座次 / 阵营信息（服务端 DRAFT_PHASE 追加字段）=====
  int _seatNo = 0;
  int _seatTotal = 0;
  int _lordSeat = 0;
  int _mateSeat = 0;
  final Map<String, int> _seats = <String, int>{};
  int? _firstBidSeat;

  // ===== 候选武将 =====
  List<HeroModel> _heroes = const <HeroModel>[];
  int? _selected;
  final Set<int> _rerolledSlots = <int>{};
  /// 已发出但还没收到新候选列表的换将槽位（null 表示没有进行中的换将）
  int? _rerollPending;
  Timer? _rerollTimer;
  bool _pickSent = false;
  bool _canPick = false;
  /// 管理员测试模式全量候选时的搜索关键字
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  /// 每个候选格独立的刷新通道：换将/选中只通知对应格子，不触发整页 setState。
  List<_HeroSlotController> _slots = <_HeroSlotController>[];
  /// 已发起过预加载的原画 key，避免重复解码。
  final Set<String> _precachedPortraits = <String>{};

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
    _searchCtrl.dispose();
    _secondsLeftVN.dispose();
    _controlsRev.dispose();
    for (final s in _slots) {
      s.dispose();
    }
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

  /// `阶段key|说明|时限秒|我的角色key|模式key[|座次|总座次|主公座次|2v2队友座次]`
  void _handlePhase(String data) {
    final p = data.split('|');
    final phase = p.isNotEmpty ? p[0].trim() : '';
    final hint = p.length > 1 ? p[1].trim() : '';
    final secs = p.length > 2 ? (int.tryParse(p[2].trim()) ?? 0) : 0;
    final role = p.length > 3 ? p[3].trim() : '';
    final mode = p.length > 4 ? p[4].trim() : '';
    final seat = p.length > 5 ? (int.tryParse(p[5].trim()) ?? 0) : 0;
    final seatTotal = p.length > 6 ? (int.tryParse(p[6].trim()) ?? 0) : 0;
    final lordSeat = p.length > 7 ? (int.tryParse(p[7].trim()) ?? 0) : 0;
    final mateSeat = p.length > 8 ? (int.tryParse(p[8].trim()) ?? 0) : 0;
    final oldPhase = _phase;
    _timer?.cancel();
    _secondsLeftVN.value = secs;
    setState(() {
      _phase = phase;
      _hint = hint;
      _secondsTotal = secs;
      if (role.isNotEmpty) _roleKey = role;
      if (mode.isNotEmpty) _modeKey = mode;
      if (seat > 0) _seatNo = seat;
      if (seatTotal > 0) _seatTotal = seatTotal;
      if (lordSeat > 0) _lordSeat = lordSeat;
      _mateSeat = mateSeat;
      if (phase == 'BID' && oldPhase != 'BID') _firstBidSeat = null;
      if (phase == 'ALL_PICK') {
        _canPick = true;
        _pickSent = false;
      }
    });
    if (phase == 'BID') {
      final m = RegExp(r'当前首叫：(\d+)\s*号位').firstMatch(hint);
      if (m != null) _firstBidSeat = int.tryParse(m.group(1)!);
    }
    // 阶段变化后只通知每个格子的可点/禁用状态（仅字段确实变化的格子会重绘）。
    _syncSlotFlags();
    _controlsRev.value++;
    if (secs > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        if (_secondsLeftVN.value <= 1) {
          t.cancel();
          _secondsLeftVN.value = 0;
        } else {
          _secondsLeftVN.value = _secondsLeftVN.value - 1;
        }
      });
    }
  }

  /// 比较新旧候选名单，返回发生变化的格子下标（长度不同时新增的也计入）。
  List<int> _diffSlots(List<HeroModel> next) {
    final changed = <int>[];
    final n = next.length < _heroes.length ? next.length : _heroes.length;
    for (int i = 0; i < n; i++) {
      if (_heroes[i].name != next[i].name) changed.add(i);
    }
    for (int i = n; i < next.length; i++) {
      changed.add(i);
    }
    return changed;
  }

  void _handleCandidates(String data) {
    // 服务端等待切片：候选列表没有变化（全量候选很大，不再每秒重发）
    if (data.startsWith('WAIT|')) return;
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
    final changed = _diffSlots(heroes);
    final namesChanged = changed.isNotEmpty;
    final sameShape =
        heroes.length == _heroes.length && _slots.length == heroes.length;

    // 无变化的名单刷新（例如 DRAW| 重复下发）：只同步按钮可用态。
    if (!namesChanged && pending == null) {
      _heroes = heroes;
      _syncSlotFlags();
      _controlsRev.value++;
      _precacheHeroes(heroes);
      return;
    }

    // 同形状列表：一次换将只替换一个格 → 只 notify 那个格子，绝不重建整页。
    if (sameShape && (pending != null || changed.length == 1)) {
      _heroes = heroes;
      for (final i in changed) {
        _slots[i].setHero(heroes[i]);
      }
      if (pending != null) {
        if (namesChanged) {
          _rerolledSlots.add(pending);
          if (pending < _slots.length) _slots[pending].setRerolled(true);
        }
        _rerollPending = null;
        _rerollTimer?.cancel();
        if (pending < _slots.length) _slots[pending].setPending(false);
      }
      _syncSlotFlags();
      _controlsRev.value++;
      _precacheHeroes(heroes);
      if (pending != null && !namesChanged) {
        _showSnack('本局可选武将已经抽完，无法再换将了');
      }
      return;
    }

    // 结构性变化（首次发牌 / 数量变化）：整页重建一次并重建每格控制器。
    setState(() {
      _heroes = heroes;
      if (_selected != null && _selected! >= heroes.length) _selected = null;
      if (pending != null) {
        if (namesChanged) _rerolledSlots.add(pending);
        _rerollPending = null;
      }
      _rebuildSlots();
    });
    _rerollTimer?.cancel();
    _controlsRev.value++;
    _precacheHeroes(heroes);
    if (pending != null && !namesChanged) {
      _showSnack('本局可选武将已经抽完，无法再换将了');
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      duration: const Duration(seconds: 2),
    ));
  }

  /// 为当前 `_heroes` 重建每格控制器（结构性变化时调用，旧控制器帧后释放）。
  void _rebuildSlots() {
    final old = _slots;
    _slots = <_HeroSlotController>[
      for (int i = 0; i < _heroes.length; i++)
        _HeroSlotController(
          slot: i,
          hero: _heroes[i],
          selected: _selected == i,
          rerolled: _rerolledSlots.contains(i),
          pending: _rerollPending == i,
          canPick: _canPick,
        ),
    ];
    if (old.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final c in old) {
          c.dispose();
        }
      });
    }
  }

  /// 把选中的格子 / 可点状态同步到每格控制器（只通知字段变化的格子）。
  void _syncSlotFlags() {
    for (int i = 0; i < _slots.length; i++) {
      _slots[i].applyFlags(
        selected: _selected == i,
        rerolled: _rerolledSlots.contains(i),
        pending: _rerollPending == i,
        canPick: _canPick,
      );
    }
  }

  /// 异步预加载候选立绘（去重、限制解码宽度 520px），避免 build 时读盘解码。
  void _precacheHeroes(Iterable<HeroModel> heroes) {
    for (final h in heroes) {
      final id = HeroPortrait.assetIdOf(h.name);
      if (id == null) continue;
      final key = 'assets/heroes/$id.jpg';
      if (!_precachedPortraits.add(key)) continue;
      // 用与卡片相同的 ResizeImage 参数，保证命中同一份缓存。
      precacheImage(
        ResizeImage(AssetImage(key), width: 520),
        context,
        onError: (_, __) {},
      );
    }
  }

  /// `玩家id|玩家名|武将名|阵营key[|座次]`
  void _handlePick(String data) {
    final p = data.split('|');
    if (p.length < 3) return;
    final id = p[0].trim();
    final seat = p.length > 4 ? (int.tryParse(p[4].trim()) ?? 0) : 0;
    _names[id] = p[1].trim();
    _picks[id] = p[2].trim();
    if (seat > 0) _seats[id] = seat;
    _controlsRev.value++;
  }

  void _handleBidPrompt(String prompt) {
    _bidPromptOpen = true;
    _hint = prompt;
    _controlsRev.value++;
  }

  /// `座位号|玩家id|玩家名|叫分|当前最高叫分|最高叫分者名|历史`
  /// 历史项格式 `座位号|玩家名|叫分`，用 `;` 分隔（老服务端没有第 7 段时退化为逐条累积）。
  void _handleBidState(String data) {
    final p = data.split('|');
    if (p.length < 6) return;
    final id = p[1].trim();
    final seatNo = int.tryParse(p[0].trim()) ?? 0;
    final bid = int.tryParse(p[3].trim()) ?? 0;
    final highest = int.tryParse(p[4].trim()) ?? 0;
    _names[id] = p[2].trim();
    _bids[id] = bid;
    if (seatNo > 0) {
      _seats[id] = seatNo;
      _firstBidSeat ??= seatNo;
    }
    _bidHighest = highest;
    _bidLeader = p[5].trim() == '-' ? '' : p[5].trim();
    if (p.length >= 7 && p[6].trim().isNotEmpty) {
      // 服务端给出完整历史：直接覆盖，保证顺序与座次一致
      _bidOrder
        ..clear()
        ..addAll(p[6].trim().split(';').map(_formatBidHistory).whereType<String>());
    } else {
      _bidOrder.add(_bidLine(seatNo, p[2].trim(), bid));
    }
    if (id == widget.playerId) {
      _myBid = bid;
      _bidPromptOpen = false;
    }
    _controlsRev.value++;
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
    _names[id] = name;
    _roleKey = id == widget.playerId ? 'LORD' : 'FARMER';
    _bidPromptOpen = false;
    _hint = id == widget.playerId ? '你是地主 · 候选扩至 5 张' : '地主：$name · 你与另一名农民 3 选 1';
    _controlsRev.value++;
  }

  void _goToTable() {
    if (_navigating) return;
    _navigating = true;
    _timer?.cancel();
    // 淡入淡出过渡：选将结束→牌桌不闪白、不卡顿。
    Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, __, ___) => GameRoomScreen(
        playerId: widget.playerId,
        playerName: widget.playerName,
      ),
      transitionsBuilder: (_, animation, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    ));
  }

  // ==================== 动作 ====================

  /// 指针事件（鼠标/触屏）触发状态更新与导航时统一延后到帧后，
  /// 避免在 MouseTracker 的指针分发周期中重建导致 Windows 端断言。
  void _afterPointer(VoidCallback action) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) action();
    });
  }

  void _onSlotTap(int index) => _afterPointer(() => _selectSlot(index));

  void _onSlotReroll(int index) => _afterPointer(() => _rerollSlot(index));

  void _selectSlot(int index) {
    if (!_canPick) return;
    _selected = index;
    _pickSent = false;
    _syncSlotFlags();
    _controlsRev.value++;
  }

  void _confirmPick() {
    if (_selected == null || _pickSent || !_canPick) return;
    final hero = _heroes[_selected!];
    _pickSent = true;
    _canPick = false;
    _syncSlotFlags();
    _controlsRev.value++;
    _send(hero.name);
  }

  void _rerollSlot(int index) {
    if (_rerolledSlots.contains(index) || _rerollPending != null) return;
    // 换将走独立指令：不占用 RESPOND_CARD 应答队列，避免回包被服务端
    // 「清空过期应答」吃掉导致点了没反应。
    _rerollPending = index;
    if (index < _slots.length) _slots[index].setPending(true);
    _controlsRev.value++;
    _socket.sendPacket(Packet(
      command: Command.REROLL_HERO,
      senderId: widget.playerId,
      data: '$index',
    ));
    // 兜底：服务端没有回新候选（例如选将已结束）时别把按钮永久锁在「换将中…」
    _rerollTimer?.cancel();
    _rerollTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      if (_rerollPending == index) {
        _rerollPending = null;
        if (index < _slots.length) _slots[index].setPending(false);
        _controlsRev.value++;
      }
    });
  }

  void _bid(int score) {
    if (score != 0 && score <= _bidHighest) return;
    _bidPromptOpen = false;
    _controlsRev.value++;
    _send('$score');
  }

  /// 技能详情浮层（品阶徽章只在这里显示，候选卡上不显示技能品阶）。
  void _previewSkills(HeroModel hero) {
    GlobalOverlays.instance.push<void>(
      (_) => OverlayShell(
        title: '${hero.name} · 技能预览',
        subtitle: '${hero.force} · ${hero.hpDisplay} 体力'
            '${hero.initialShield > 0 ? ' · 初始护盾 ${hero.initialShield}' : ''}'
            ' · ${hero.pack}',
        width: 640,
        height: 540,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final s in hero.skills)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  decoration: BoxDecoration(
                    color: const Color(0x33FFFFFF),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0x33D4AF37)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('【${s.name}】',
                                style: const TextStyle(
                                    color: Color(0xFFFFE08A),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                  color: const Color(0xFFC9A227).withValues(alpha: 0.8)),
                            ),
                            child: Text(
                              (AdminConfigStore.instance.rarityOf(s.name) ??
                                      SkillRarityTable.of(hero.name, s.name))
                                  .label,
                              style: const TextStyle(
                                  color: Color(0xFFFFD56A), fontSize: 11.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            s.isActive ? '主动' : (s.type.isEmpty ? '' : s.type),
                            style: const TextStyle(color: Colors.white54, fontSize: 11.5),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(s.desc,
                          style: const TextStyle(
                              color: Color(0xFFE8E2D6), fontSize: 13, height: 1.45)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: [
          OverlayButton(
            label: '关闭',
            width: 108,
            onTap: () => GlobalOverlays.instance.pop<void>(),
          ),
        ],
      ),
      name: 'hero:preview:${hero.name}',
      scrim: true,
    );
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

  String get _progressText {
    switch (_phase) {
      case 'MAIN_PICK':
        return _roleKey == 'MAIN' ? '主公选将 · 请选择出战武将' : '等待主公选将';
      case 'OTHERS_PICK':
        return '其余玩家选将中';
      case 'ALL_PICK':
        return '全员同步选将';
      case 'BID':
        return _firstBidSeat == null
            ? '叫地主阶段 · 等待首叫'
            : '叫地主阶段 · 当前首叫：$_firstBidSeat号位';
      case 'PREVIEW':
        return '先看将面';
      default:
        return _phaseLabel;
    }
  }

  /// 座次说明：1 号位首轮先手，其余注明本轮顺序。
  String get _seatOrderHint {
    if (_seatNo <= 0) return '座次同步中…';
    if (_seatNo == 1) {
      return _seatTotal > 0 ? '首轮先手 · 行动顺序 1→$_seatTotal' : '首轮先手';
    }
    return '本轮顺序：第 $_seatNo 位';
  }

  /// 2v2 队友预选状态 / 身份场主公座次等补充信息。
  String get _seatDetail {
    if (_modeKey == 'TEAM_2V2') {
      final mateNo = _mateSeat;
      if (mateNo <= 0) return _seatOrderHint;
      String mateId = '';
      _seats.forEach((id, seat) {
        if (seat == mateNo && id != widget.playerId) mateId = id;
      });
      final pick = mateId.isEmpty ? null : _picks[mateId];
      final mateState = pick == null ? '队友尚未预选' : '队友已预选【$pick】';
      return '$_seatNo号位 · 队友 $mateNo号位 · $mateState';
    }
    if (_modeKey == 'IDENTITY' && _lordSeat > 0) {
      return '$_seatOrderHint · 主公在 $_lordSeat号位';
    }
    return _seatOrderHint;
  }

  IconData get _roleIcon => switch (_roleKey) {
        'MAIN' => Icons.stars_rounded,
        'LOYAL' => Icons.shield_rounded,
        'REBEL' => Icons.local_fire_department_rounded,
        'TRAITOR' => Icons.theater_comedy_rounded,
        'WARM' => Icons.wb_sunny_rounded,
        'COLD' => Icons.ac_unit_rounded,
        'LORD' => Icons.workspace_premium_rounded,
        'FARMER' => Icons.agriculture_rounded,
        _ => Icons.help_outline_rounded,
      };

  // ==================== 竖屏手机端（安卓）适配 ====================

  Widget _buildMobileBody() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3B2316), Color(0xFF1E130C), Color(0xFF0B0705)],
          stops: [0.0, 0.52, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -1.05),
                  radius: 0.95,
                  colors: [Color(0x55C98A3C), Color(0x00C98A3C)],
                ),
              ),
            ),
          ),
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 1.15,
                  colors: [Color(0x00000000), Color(0xAA000000)],
                  stops: [0.62, 1.0],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(
                children: [
                  ValueListenableBuilder<int>(
                    valueListenable: _controlsRev,
                    builder: (_, __, ___) => _buildMobileIdentityHeader(),
                  ),
                  const SizedBox(height: 6),
                  ValueListenableBuilder<int>(
                    valueListenable: _controlsRev,
                    builder: (_, __, ___) => _buildOpponentBubbles(),
                  ),
                  const SizedBox(height: 4),
                  Expanded(child: _buildMobileCardArea()),
                  const SizedBox(height: 8),
                  ValueListenableBuilder<int>(
                    valueListenable: _controlsRev,
                    builder: (_, __, ___) => _buildMobileBottomBar(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 竖屏紧凑铭牌：座次 + 身份/阵营 + 模式进度 + 倒计时。
  Widget _buildMobileIdentityHeader() {
    final rc = _roleColor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCountdownBar(),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xF224160D), Color(0xF0170E08), Color(0xF2241409)],
            ),
            border: Border.all(color: const Color(0x99D4AF37)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('你是 ',
                      style: TextStyle(
                          color: Color(0xFFD9C7A0), fontSize: 12, fontWeight: FontWeight.w600)),
                  Text('${_seatNo > 0 ? _seatNo : '?'}',
                      style: const TextStyle(
                          color: Color(0xFFFFE08A),
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          height: 1.0)),
                  const Text(' 号位',
                      style: TextStyle(
                          color: Color(0xFFFFE08A), fontSize: 14, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 8),
                  Container(width: 1, height: 26, color: const Color(0x66D4AF37)),
                  const SizedBox(width: 8),
                  Icon(_roleIcon, size: 16, color: rc),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(_roleLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: rc, fontSize: 14, fontWeight: FontWeight.w900)),
                  ),
                  const Spacer(),
                  if (_secondsTotal > 0)
                    ValueListenableBuilder<int>(
                      valueListenable: _secondsLeftVN,
                      builder: (_, left, __) => _buildCountdown(left),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text('$_modeLabel · $_progressText',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Color(0xFFF3E3BE), fontSize: 11.5, fontWeight: FontWeight.w800)),
              const SizedBox(height: 1),
              Text(_hint.isEmpty ? _seatDetail : '$_seatDetail · $_hint',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFFB9A785), fontSize: 10.5)),
            ],
          ),
        ),
      ],
    );
  }

  /// 竖屏候选区：默认 2 列网格；全量自选（管理员测试模式）沿用搜索网格。
  Widget _buildMobileCardArea() {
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
    final int count = _heroes.length;
    if (count > 8) return _buildFullRoster();
    return LayoutBuilder(builder: (context, box) {
      const double spacing = 10;
      final double itemW = (box.maxWidth - spacing) / 2;
      final double itemH = (itemW / 0.58).clamp(255.0, 380.0);
      return GridView.builder(
        padding: const EdgeInsets.only(bottom: 4),
        physics: const ClampingScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: spacing,
          mainAxisSpacing: 10,
          childAspectRatio: itemW / itemH,
        ),
        itemCount: count,
        itemBuilder: (context, i) => i < _slots.length
            ? _HeroSlotView(host: this, controller: _slots[i], height: itemH)
            : HeroPickCard(
                key: ValueKey('hero-slot-$i-${_heroes[i].name}'),
                hero: _heroes[i],
                slot: i,
                selected: _selected == i,
                height: itemH,
                onTap: _canPick ? () => _onSlotTap(i) : null,
                onReroll: _canPick &&
                        !_rerolledSlots.contains(i) &&
                        _rerollPending == null
                    ? () => _onSlotReroll(i)
                    : null,
                rerolled: _rerolledSlots.contains(i),
                pending: _rerollPending == i,
                onPreview: () => _previewSkills(_heroes[i]),
              ),
      );
    });
  }

  /// 竖屏底部固定区：叫分（不叫/100/200/300）或确认出战。
  Widget _buildMobileBottomBar() {
    if (_phase == 'BID' && _bidPromptOpen) {
      return _buildMobileBidBar();
    }
    if (_canPick || _pickSent) {
      final hero = _selected == null ? null : _heroes[_selected!];
      final String status = _pickSent
          ? '已确认 · 等待其他玩家…'
          : (hero == null ? '点击一名武将卡选中，再确认出战' : '已选中【${hero.name}】');
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(status,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFFE8D9B0), fontSize: 13)),
          const SizedBox(height: 6),
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: (!_canPick || _selected == null || _pickSent)
                  ? null
                  : () => _afterPointer(_confirmPick),
              icon: const Icon(Icons.check_circle, size: 18),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFC107),
                foregroundColor: Colors.black,
                disabledBackgroundColor: const Color(0x33FFFFFF),
                disabledForegroundColor: Colors.white38,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              label: const Text('确认出战',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            ),
          ),
        ],
      );
    }
    return SizedBox(
      height: 48,
      child: Center(
        child: Text(
          _phase == 'BID'
              ? (_myBid == null ? '等待其他玩家叫分…' : '你已叫分 ${_myBid == 0 ? '不叫' : '$_myBid 分'}，等待结果…')
              : '全员选定后自动进入牌局',
          style: const TextStyle(color: Colors.white54, fontSize: 13),
        ),
      ),
    );
  }

  /// 竖屏叫分栏：4 个按钮等宽铺满，热区 48dp。
  Widget _buildMobileBidBar() {
    Widget btn(String label, bool enabled, VoidCallback onTap, Color color) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: enabled ? onTap : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFF2A2A2A),
                disabledForegroundColor: Colors.white24,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_bidOrder.isNotEmpty) ...[
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final line in _bidOrder)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0x33FFC94D),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: const Color(0x55FFC94D)),
                  ),
                  child: Text(line,
                      style: const TextStyle(color: Color(0xFFE8D9B0), fontSize: 11)),
                ),
            ],
          ),
          const SizedBox(height: 4),
        ],
        Text(
            '当前最高叫分：$_bidHighest 分${_bidLeader.isEmpty ? '（尚无人叫分）' : '（$_bidLeader）'}',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFFFFE082), fontSize: 12)),
        const SizedBox(height: 6),
        Row(
          children: [
            btn('不叫', true, () => _afterPointer(() => _bid(0)), const Color(0xFF546E7A)),
            btn('100 分', 100 > _bidHighest, () => _afterPointer(() => _bid(100)),
                const Color(0xFF8D6E63)),
            btn('200 分', 200 > _bidHighest, () => _afterPointer(() => _bid(200)),
                const Color(0xFF8D6E63)),
            btn('300 分', 300 > _bidHighest, () => _afterPointer(() => _bid(300)),
                const Color(0xFFFFB300)),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool mobile = ScreenLayout.isPortraitMobile(context);
    return Scaffold(
      backgroundColor: const Color(0xFF0B0705),
      body: mobile ? _buildMobileBody() : ScaledStage(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF3B2316), Color(0xFF1E130C), Color(0xFF0B0705)],
              stops: [0.0, 0.52, 1.0],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 顶部赤金暖光（预制渐变，无实时高斯模糊）
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0, -1.05),
                      radius: 0.95,
                      colors: [Color(0x55C98A3C), Color(0x00C98A3C)],
                    ),
                  ),
                ),
              ),
              // 四周暗角
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.center,
                      radius: 1.15,
                      colors: [Color(0x00000000), Color(0xAA000000)],
                      stops: [0.62, 1.0],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 12, 26, 12),
                child: Column(
                  children: [
                    ValueListenableBuilder<int>(
                      valueListenable: _controlsRev,
                      builder: (_, __, ___) => _buildIdentityHeader(),
                    ),
                    const SizedBox(height: 8),
                    ValueListenableBuilder<int>(
                      valueListenable: _controlsRev,
                      builder: (_, __, ___) => _buildOpponentBubbles(),
                    ),
                    const SizedBox(height: 6),
                    Expanded(child: _buildCardArea()),
                    const SizedBox(height: 8),
                    ValueListenableBuilder<int>(
                      valueListenable: _controlsRev,
                      builder: (_, __, ___) => _buildBottomBar(),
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

  /// 顶部全宽金边倒计时条。
  Widget _buildCountdownBar() {
    return ValueListenableBuilder<int>(
      valueListenable: _secondsLeftVN,
      builder: (_, left, __) {
        if (_secondsTotal <= 0) return const SizedBox(height: 6);
        final ratio = (left / _secondsTotal).clamp(0.0, 1.0);
        final urgent = left <= 5;
        return SizedBox(
          height: 6,
          child: LayoutBuilder(builder: (_, box) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: Color(0x44120804)),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    width: box.maxWidth * ratio,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: urgent
                          ? const [Color(0xFFFF6B4A), Color(0xFFFF1744)]
                          : const [Color(0xFF8C6A2A), Color(0xFFFFD56A)]),
                    ),
                  ),
                ],
              ),
            );
          }),
        );
      },
    );
  }

  /// 古风鎏金「座次 + 身份」铭牌栏（替换旧顶栏）。
  Widget _buildIdentityHeader() {
    final rc = _roleColor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCountdownBar(),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 7, 14, 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xF224160D), Color(0xF0170E08), Color(0xF2241409)],
            ),
            border: Border.all(color: const Color(0x99D4AF37)),
            boxShadow: const [
              BoxShadow(color: Color(0x44000000), blurRadius: 8, offset: Offset(0, 3)),
            ],
          ),
          child: Row(
            children: [
              // 座次大号
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      const Text('你是 ',
                          style: TextStyle(
                              color: Color(0xFFD9C7A0), fontSize: 13.5, fontWeight: FontWeight.w600)),
                      Text('${_seatNo > 0 ? _seatNo : '?'}',
                          style: const TextStyle(
                              color: Color(0xFFFFE08A),
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              height: 1.0)),
                      const Text(' 号位',
                          style: TextStyle(
                              color: Color(0xFFFFE08A), fontSize: 17, fontWeight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(_seatOrderHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Color(0xFFB9A785), fontSize: 11.5, fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(width: 14),
              Container(width: 1, height: 44, color: const Color(0x66D4AF37)),
              const SizedBox(width: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [rc.withValues(alpha: 0.34), rc.withValues(alpha: 0.08)],
                  ),
                  border: Border.all(color: rc.withValues(alpha: 0.85), width: 1.2),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      right: -6,
                      bottom: -10,
                      child: Icon(_roleIcon, size: 34, color: rc.withValues(alpha: 0.14)),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_roleIcon, size: 15, color: rc),
                        const SizedBox(width: 6),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('我的身份',
                                style: TextStyle(
                                    color: rc.withValues(alpha: 0.72),
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w600,
                                    height: 1.1)),
                            Text(_roleLabel,
                                style: TextStyle(
                                    color: rc,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    height: 1.15)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$_modeLabel · $_progressText',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Color(0xFFF3E3BE), fontSize: 13.5, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(
                        _hint.isEmpty ? _seatDetail : '$_seatDetail · $_hint',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFFB9A785), fontSize: 11.5)),
                  ],
                ),
              ),
              if (_secondsTotal > 0) ...[
                const SizedBox(width: 10),
                ValueListenableBuilder<int>(
                  valueListenable: _secondsLeftVN,
                  builder: (_, left, __) => _buildCountdown(left),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCountdown(int left) {
    final urgent = left <= 5;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.hourglass_bottom_rounded,
            size: 15, color: urgent ? const Color(0xFFFF5252) : const Color(0xFFFFD56A)),
        const SizedBox(width: 4),
        Text('$left s',
            style: TextStyle(
                color: urgent ? const Color(0xFFFF5252) : const Color(0xFFFFE6A8),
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
      // 强化测试模式：管理员候选为全部已注册武将（数量远超 5）→ 搜索 + 紧凑网格自选
      if (count > 8) return _buildFullRoster();
      final cardH = box.maxHeight.clamp(250.0, 560.0);
      return SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              for (int i = 0; i < count; i++)
                SizedBox(
                  width: cardW,
                  child: i < _slots.length
                      ? _HeroSlotView(host: this, controller: _slots[i], height: cardH)
                      : HeroPickCard(
                          key: ValueKey('hero-slot-$i-${_heroes[i].name}'),
                          hero: _heroes[i],
                          slot: i,
                          selected: _selected == i,
                          height: cardH,
                          onTap: _canPick ? () => _onSlotTap(i) : null,
                          onReroll: _canPick &&
                                  !_rerolledSlots.contains(i) &&
                                  _rerollPending == null
                              ? () => _onSlotReroll(i)
                              : null,
                          rerolled: _rerolledSlots.contains(i),
                          pending: _rerollPending == i,
                          onPreview: () => _previewSkills(_heroes[i]),
                        ),
                ),
            ],
          ),
        ),
      );
    });
  }

  /// 全量已注册武将自选：搜索框 + 紧凑网格（管理员测试模式专用）。
  Widget _buildFullRoster() {
    final q = _query;
    final visible = <int>[];
    for (int i = 0; i < _heroes.length; i++) {
      final h = _heroes[i];
      if (q.isEmpty ||
          h.name.contains(q) ||
          h.force.contains(q) ||
          h.skills.any((s) => s.name.contains(q))) {
        visible.add(i);
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0x33FFC107),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: const Color(0x66FFC107)),
              ),
              child: Text('共 ${_heroes.length} 名已注册武将 · 自选任意一名',
                  style: const TextStyle(
                      color: Color(0xFFFFE082), fontSize: 12.5, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 38,
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: '搜索武将 / 势力 / 技能…',
                    hintStyle: const TextStyle(color: Colors.white38, fontSize: 12.5),
                    prefixIcon: const Icon(Icons.search, size: 18, color: Colors.white54),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0x33000000),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0x55FFC107)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0x55FFC107)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFFFD54F), width: 1.4),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: visible.isEmpty
              ? Center(
                  child: Text('没有匹配「$q」的武将',
                      style: const TextStyle(color: Colors.white60, fontSize: 14)),
                )
              : GridView.builder(
                  padding: const EdgeInsets.only(bottom: 6),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 176,
                    mainAxisExtent: 168,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: visible.length,
                  itemBuilder: (context, k) {
                    final i = visible[k];
                    final h = _heroes[i];
                    if (i >= _slots.length) {
                      return _HeroRosterTile(
                        key: ValueKey('hero-roster-$i-${h.name}'),
                        hero: h,
                        selected: _selected == i,
                        onTap: _canPick ? () => _onSlotTap(i) : null,
                      );
                    }
                    final c = _slots[i];
                    return AnimatedBuilder(
                      key: ValueKey('hero-roster-$i-${h.name}'),
                      animation: c,
                      builder: (context, _) => _HeroRosterTile(
                        hero: c.hero,
                        selected: c.selected,
                        onTap: c.canPick ? () => _onSlotTap(c.slot) : null,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildBottomBar() {
    // 斗地主叫分：只在询到我时显示按钮
    if (_phase == 'BID' && _bidPromptOpen) {
      return _buildBidRow();
    }
    if (_canPick || _pickSent) {
      final hero = _selected == null ? null : _heroes[_selected!];
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: Text(
              _pickSent
                  ? '已确认 · 等待其他玩家…'
                  : (hero == null ? '点击一名武将卡选中，再确认出战' : '已选中【${hero.name}】'),
              key: ValueKey('pick-state-${_pickSent ? 'sent' : hero?.name ?? 'none'}'),
              style: const TextStyle(color: Color(0xFFE8D9B0), fontSize: 14),
            ),
          ),
          const SizedBox(width: 16),
          ElevatedButton.icon(
            onPressed:
                (!_canPick || _selected == null || _pickSent) ? null : () => _afterPointer(_confirmPick),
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
              onTap: () => _afterPointer(() => _bid(0)),
              color: const Color(0xFF546E7A),
            ),
            for (final lv in const [100, 200, 300])
              BidScoreButton(
                label: '$lv 分',
                enabled: lv > _bidHighest,
                onTap: () => _afterPointer(() => _bid(lv)),
                color: lv >= 300 ? const Color(0xFFFFB300) : const Color(0xFF8D6E63),
              ),
          ],
        ),
      ],
    );
  }
}

/// 全量武将自选用的紧凑武将格（立绘 + 名称 + 势力体力 + 强度徽章）。
class _HeroRosterTile extends StatelessWidget {
  final HeroModel hero;
  final bool selected;
  final VoidCallback? onTap;

  const _HeroRosterTile({
    super.key,
    required this.hero,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = hero.color;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFFFFD54F) : color.withValues(alpha: 0.65),
            width: selected ? 3 : 1.4,
          ),
          boxShadow: [
            if (selected) const BoxShadow(color: Color(0x99FFC107), blurRadius: 16, spreadRadius: 1),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              HeroPortrait(hero: hero.name),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(7, 16, 7, 6),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xE60B0A08)],
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(hero.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 1),
                      Row(
                        children: [
                          Flexible(
                            child: Text('${hero.force} · ${hero.hpDisplay} 血',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: color,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700)),
                          ),
                          if (hero.initialShield > 0) ...[
                            const SizedBox(width: 4),
                            const Icon(Icons.shield_rounded,
                                size: 11, color: Color(0xFF7FDFDA)),
                            Text('${hero.initialShield}',
                                style: const TextStyle(
                                    color: Color(0xFFBFF4F0),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700)),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 6,
                top: 6,
                child: AnimatedBuilder(
                  animation: AdminConfigStore.instance,
                  builder: (context, _) {
                    final HeroTier tier =
                        AdminConfigStore.instance.tierOf(hero.name) ?? HeroTiers.of(hero);
                    final Color tc = Color(tier.colorValue);
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xCC0E0B08),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: tc, width: 1),
                      ),
                      child: Text('${tier.label} ${tier.tag}',
                          style: TextStyle(color: tc, fontSize: 9.5, fontWeight: FontWeight.w800)),
                    );
                  },
                ),
              ),
              if (selected)
                const Positioned(
                  right: 6,
                  top: 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: Color(0xFFFFD54F), shape: BoxShape.circle),
                    child: Padding(
                      padding: EdgeInsets.all(3),
                      child: Icon(Icons.check, size: 13, color: Color(0xFF1A1200)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 一张完整的候选武将牌：全幅立绘 + 底部渐变信息条 + 图鉴强度徽章；
/// 卡片下方是独立的【技能预览】与【换将】按钮。
class HeroPickCard extends StatefulWidget {
  final HeroModel hero;
  final int slot;
  final bool selected;
  final double height;
  final VoidCallback? onTap;
  final VoidCallback? onReroll;
  final bool rerolled;
  /// 换将请求已发出、正在等待服务端下发新候选
  final bool pending;
  /// 打开技能详情浮层（品阶徽章只在详情里展示）
  final VoidCallback? onPreview;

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
    this.onPreview,
  });

  @override
  State<HeroPickCard> createState() => _HeroPickCardState();
}

class _HeroPickCardState extends State<HeroPickCard> {
  bool _hover = false;

  void _setHover(bool value) {
    if (_hover == value) return;
    // 悬停只影响本卡片状态：延后到帧后更新，避开指针分发周期。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _hover != value) setState(() => _hover = value);
    });
  }

  Widget _actionButton({
    required String label,
    required IconData icon,
    required bool enabled,
    required bool gold,
    required VoidCallback? onTap,
  }) {
    final Color bg = !enabled
        ? const Color(0xFF231B14)
        : (gold ? const Color(0xFF4A3210) : const Color(0xFF2A2018));
    final Color fg = !enabled
        ? Colors.white30
        : (gold ? const Color(0xFFFFE08A) : const Color(0xFFD9C7A0));
    final Color border = !enabled ? const Color(0x33FFFFFF) : const Color(0x99C9A227);
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(color: border, width: 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: enabled ? onTap : null,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 4),
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hero = widget.hero;
    final forceColor = hero.color;
    final selected = widget.selected;
    final bool mobile = ScreenLayout.isPortraitMobile(context);
    final double actionH = mobile ? 44 : 32;
    final cardH = (widget.height - (actionH + 7)).clamp(200.0, 540.0);
    final bool disabled = widget.pending || widget.rerolled;
    final forceChar = hero.force.isEmpty ? '?' : hero.force.substring(0, 1);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MouseRegion(
          cursor: widget.onTap != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onEnter: (_) => _setHover(true),
          onExit: (_) => _setHover(false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: AnimatedScale(
              scale: selected ? 1.04 : (_hover ? 1.015 : 1.0),
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOut,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                height: cardH,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFFFFE08A)
                        : (_hover ? const Color(0xCCE0B655) : const Color(0x66C9A227)),
                    width: selected ? 2.6 : 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: selected ? const Color(0x66FFC107) : const Color(0x66000000),
                      blurRadius: selected ? 14 : 8,
                      offset: const Offset(0, 3),
                      spreadRadius: selected ? 1 : 0,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // 换将时立绘淡出淡入（轻量翻牌感，无整页重建）
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 240),
                        switchInCurve: Curves.easeOut,
                        switchOutCurve: Curves.easeIn,
                        child: KeyedSubtree(
                          key: ValueKey<String>(hero.name),
                          child: HeroPortrait(
                            hero: hero.name,
                            fit: BoxFit.cover,
                            cacheWidth: 520,
                          ),
                        ),
                      ),
                      // 底部柔和黑色渐变条：名字 / 势力 / 体力勾玉
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(10, 26, 10, 9),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x00000000), Color(0xE60A0705)],
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 20,
                                    height: 20,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: forceColor.withValues(alpha: 0.88),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: const Color(0xFFE6C878), width: 1),
                                    ),
                                    child: Text(
                                      forceChar,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w900,
                                          height: 1.0),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(hero.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 0.5)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (hero.hasSpecialHp)
                                    Text(hero.hpDisplay,
                                        style: const TextStyle(
                                            color: Color(0xFFE8F5E9),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800))
                                  else
                                    _HpGourds(count: hero.hp),
                                  if (hero.initialShield > 0) ...[
                                    const SizedBox(width: 5),
                                    const Icon(Icons.shield_rounded,
                                        size: 12, color: Color(0xFF7FDFDA)),
                                    Text('${hero.initialShield}',
                                        style: const TextStyle(
                                            color: Color(0xFFBFF4F0),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800)),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      // 图鉴强度评级（唯一徽章；技能品阶不显示在卡片上）
                      Positioned(
                        left: 8,
                        top: 8,
                        child: AnimatedBuilder(
                          animation: AdminConfigStore.instance,
                          builder: (context, _) {
                            final HeroTier tier =
                                AdminConfigStore.instance.tierOf(hero.name) ?? HeroTiers.of(hero);
                            final Color tc = Color(tier.colorValue);
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: const Color(0xD90E0B08),
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(color: tc.withValues(alpha: 0.9), width: 1),
                              ),
                              child: Text(tier.label,
                                  style: TextStyle(
                                      color: tc,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.4)),
                            );
                          },
                        ),
                      ),
                      if (widget.pending)
                        const Positioned.fill(
                          child: IgnorePointer(
                            child: ColoredBox(
                              color: Color(0x88120C06),
                              child: Center(
                                child: SizedBox(
                                  width: 26,
                                  height: 26,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2.4, color: Color(0xFFFFD56A)),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (selected)
                        const Positioned(
                          right: 8,
                          top: 8,
                          child: DecoratedBox(
                            decoration:
                                BoxDecoration(color: Color(0xFFFFD54F), shape: BoxShape.circle),
                            child: Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Icons.check, size: 15, color: Color(0xFF1A1200)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 7),
        SizedBox(
          height: actionH,
          child: Row(
            children: [
              Expanded(
                child: _actionButton(
                  label: '技能预览',
                  icon: Icons.auto_stories_outlined,
                  enabled: widget.onPreview != null,
                  gold: false,
                  onTap: widget.onPreview,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _actionButton(
                  label: widget.pending ? '换将中…' : (widget.rerolled ? '已换' : '换将'),
                  icon: widget.pending
                      ? Icons.hourglass_bottom_rounded
                      : (widget.rerolled ? Icons.lock_outline_rounded : Icons.swap_horiz_rounded),
                  enabled: widget.onReroll != null,
                  gold: !disabled,
                  onTap: widget.onReroll,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 体力勾玉（自绘小水滴，不依赖图片资源）。
class _HpGourds extends StatelessWidget {
  final int count;

  const _HpGourds({required this.count});

  @override
  Widget build(BuildContext context) {
    final n = count.clamp(0, 8);
    if (n == 0) return const SizedBox(height: 10);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < n; i++)
          const Padding(
            padding: EdgeInsets.only(right: 3),
            child: CustomPaint(size: Size(9, 10), painter: _GourdPainter()),
          ),
      ],
    );
  }
}

class _GourdPainter extends CustomPainter {
  const _GourdPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.5, size.height * 0.06)
      ..cubicTo(size.width * 0.96, size.height * 0.3, size.width * 0.96, size.height * 0.7,
          size.width * 0.5, size.height * 0.96)
      ..cubicTo(size.width * 0.04, size.height * 0.7, size.width * 0.04, size.height * 0.3,
          size.width * 0.5, size.height * 0.06)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF3E9B58));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0xFF16351F),
    );
    canvas.drawCircle(Offset(size.width * 0.36, size.height * 0.36), size.width * 0.11,
        Paint()..color = const Color(0x66D8FFE0));
  }

  @override
  bool shouldRepaint(covariant _GourdPainter oldDelegate) => false;
}

/// 单个候选格的局部刷新控制器：换将/选中只通知这一格重绘。
class _HeroSlotController extends ChangeNotifier {
  _HeroSlotController({
    required this.slot,
    required this.hero,
    required this.selected,
    required this.rerolled,
    required this.pending,
    required this.canPick,
  });

  final int slot;
  HeroModel hero;
  bool selected;
  bool rerolled;
  bool pending;
  bool canPick;

  void setHero(HeroModel h) {
    hero = h;
    notifyListeners();
  }

  void setRerolled(bool v) {
    if (rerolled == v) return;
    rerolled = v;
    notifyListeners();
  }

  void setPending(bool v) {
    if (pending == v) return;
    pending = v;
    notifyListeners();
  }

  void applyFlags({
    required bool selected,
    required bool rerolled,
    required bool pending,
    required bool canPick,
  }) {
    if (this.selected == selected &&
        this.rerolled == rerolled &&
        this.pending == pending &&
        this.canPick == canPick) {
      return;
    }
    this.selected = selected;
    this.rerolled = rerolled;
    this.pending = pending;
    this.canPick = canPick;
    notifyListeners();
  }
}

class _HeroSlotView extends StatelessWidget {
  final _HeroSelectScreenState host;
  final _HeroSlotController controller;
  final double height;

  const _HeroSlotView({required this.host, required this.controller, required this.height});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) => HeroPickCard(
        key: ValueKey('hero-slot-${c.slot}'),
        hero: c.hero,
        slot: c.slot,
        selected: c.selected,
        height: height,
        onTap: c.canPick ? () => host._onSlotTap(c.slot) : null,
        onReroll: (c.canPick && !c.rerolled && !c.pending)
            ? () => host._onSlotReroll(c.slot)
            : null,
        rerolled: c.rerolled,
        pending: c.pending,
        onPreview: () => host._previewSkills(c.hero),
      ),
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
