import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/hero_model.dart';
import '../models/hero_tier.dart';
import '../models/room_member_model.dart';
import '../network/command.dart';
import '../network/packet.dart';
import '../network/socket_service.dart';
import '../services/user_service.dart';
import '../utils/screen_layout.dart';
import 'hero_select_screen.dart';

import 'components/global_overlay.dart';
import 'hero_book_screen.dart';
import 'lobby_screen.dart';

class RoomScreen extends StatefulWidget {
  final String playerId;
  final String playerName;
  final String initialRoomRaw;

  const RoomScreen({
    super.key,
    required this.playerId,
    required this.playerName,
    required this.initialRoomRaw,
  });

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  final SocketService _socket = SocketService();
  StreamSubscription<Packet>? _subscription;

  String _roomId = "";
  String _roomName = "";
  int _maxPlayers = 4;
  String _hostId = "";
  String _state = "WAITING";
  String _mode = "IDENTITY";

  /// 房主设置的「出牌/响应思考时间」（秒）；0 = 不限时（测试模式）。
  int _responseSeconds = 25;

  /// 房间配置（ROOM_SYNC 第 9~12 段）：将池档位 / 牌堆份数 / 扩展包 / 扩展包元数据。
  Set<String> _allowedTiers = {'BOSS', 'S', 'A', 'B', 'C'};
  int _deckCopies = 1;
  Set<String> _deckPacks = {'STANDARD'};
  List<_DeckPackMeta> _deckPackMetas = const [];
  final ValueNotifier<int> _roomConfigRev = ValueNotifier<int>(0);
  List<RoomMemberModel> _members = [];
  final ValueNotifier<List<HeroModel>> _candidates = ValueNotifier<List<HeroModel>>(const []);
  final Set<String> _avatarRequested = <String>{};
  bool _navigating = false;

  // ==================== 2v2 换位确认条 ====================
  String? _swapRequesterId;
  String _swapRequesterName = '';
  int _swapOtherSeat = 0;
  int _swapCountdown = 0;
  Timer? _swapTimer;

  bool get _isTeam2v2 => _mode == 'TEAM_2V2';

  static const Map<String, String> _modeLabels = {
    'IDENTITY': '身份场',
    'TEAM_2V2': '2v2 排位',
    'LANDLORD': '斗地主',
    'TEST': '测试模式',
  };

  /// 房主可切换的模式（测试模式仅内测账号可见）
  ///
  /// 注意：[_modeLabels] 是 `const` 常量字面量，本身是**不可修改**的 map，
  /// 直接对它做 `remove('TEST')` 会抛 `UnsupportedError: Cannot modify unmodifiable map`；
  /// 所以这里先用 `Map<String, String>.of(...)` 复制出一份可变副本再删键。
  Map<String, String> get _visibleModeLabels {
    final labels = Map<String, String>.of(_modeLabels);
    if (!Account.instance.beta) {
      labels.remove('TEST');
    }
    return labels;
  }

  String get _modeLabel => _modeLabels[_mode] ?? '身份场';

  @override
  void initState() {
    super.initState();
    _parseRoomData(widget.initialRoomRaw);
    _maybeGoToGame();

    _subscription = _socket.packetStream.listen((packet) {
      if (!mounted) return;
      if (packet.command == Command.ROOM_SYNC) {
        _parseRoomData(packet.data);
        _requestMissingAvatars();
        setState(() {});
        _maybeGoToGame();
      } else if (packet.command == Command.HERO_LIST) {
        HeroCatalog.instance.update(packet.data);
      } else if (packet.command == Command.HERO_CANDIDATES) {
        // 房间级候选（开局后由对局内的「选将阶段」用 DRAW| 前缀另行下发）
        if (!packet.data.startsWith('DRAW|')) {
          _candidates.value = HeroModel.parseAll(packet.data);
        }
      } else if (packet.command == Command.AVATAR) {
        _onAvatar(packet.data);
      } else if (packet.command == Command.LEAVE_ROOM) {
        _backToLobby();
      } else if (packet.command == Command.SWAP_ASK) {
        _onSwapAsk(packet.data);
      } else if (packet.command == Command.SWAP_RESULT) {
        _onSwapResult(packet.data);
      }
    });
  }

  /// 房间里有服务器账号的玩家就拉一次头像
  void _requestMissingAvatars() {
    for (final m in _members) {
      if (m.isAi || m.name.isEmpty) continue;
      if (Account.instance.avatarOf(m.name) != null) continue;
      if (_avatarRequested.contains(m.name)) continue;
      _avatarRequested.add(m.name);
      _socket.sendPacket(Packet(
        command: Command.GET_AVATAR,
        senderId: widget.playerId,
        data: m.name,
      ));
    }
  }

  void _onAvatar(String data) {
    final seg = data.split('|');
    if (seg.length < 2 || seg[1].isEmpty) return;
    try {
      Account.instance.cacheAvatar(seg[0], base64Decode(seg[1]));
      setState(() {});
    } catch (_) {
      // 头像数据异常就跳过，不影响房间
    }
  }

  /// 房间席位上的小头像（没有账号头像时用默认人像）
  Widget _memberAvatar(String name) {
    final bytes = Account.instance.avatarOf(name);
    return CircleAvatar(
      radius: 11,
      backgroundColor: const Color(0xFF3C3F4A),
      backgroundImage: bytes == null ? null : MemoryImage(bytes),
      child: bytes == null
          ? const Icon(Icons.person, size: 14, color: Colors.white38)
          : null,
    );
  }

  void _maybeGoToGame() {
    if (_state != "PLAYING" || _navigating) return;
    _navigating = true;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => HeroSelectScreen(playerId: widget.playerId, playerName: widget.playerName),
    ));
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _swapTimer?.cancel();
    _candidates.dispose();
    _roomConfigRev.dispose();
    super.dispose();
  }

  void _parseRoomData(String raw) {
    final parts = raw.split('|');
    if (parts.length < 5) return;

    _roomId = parts[0];
    _roomName = parts[1];
    _maxPlayers = int.tryParse(parts[2]) ?? 4;
    _hostId = parts[3];
    _state = parts[4];
    if (parts.length > 6 && parts[6].trim().isNotEmpty) {
      _mode = parts[6].trim();
    }
    // 第 8 段：房主设置的「出牌/响应思考时间」（秒），0 表示不限时（测试模式）
    if (parts.length > 7 && parts[7].trim().isNotEmpty) {
      _responseSeconds = int.tryParse(parts[7].trim()) ?? _responseSeconds;
    }
    // 第 9~12 段：将池档位（逗号分隔）、牌堆份数、扩展包（逗号分隔）、扩展包元数据
    if (parts.length > 8 && parts[8].trim().isNotEmpty) {
      _allowedTiers = parts[8]
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet();
    }
    if (parts.length > 9 && parts[9].trim().isNotEmpty) {
      _deckCopies = (int.tryParse(parts[9].trim()) ?? _deckCopies).clamp(1, 3);
    }
    if (parts.length > 10 && parts[10].trim().isNotEmpty) {
      _deckPacks = parts[10]
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet();
    }
    if (parts.length > 11) {
      _deckPackMetas = _DeckPackMeta.parseAll(parts[11]);
    }

    final memRaw = parts.length > 5 ? parts[5].trim() : "";
    _members = memRaw.isEmpty
        ? []
        : memRaw
            .split(';')
            .map((t) => RoomMemberModel.parse(t))
            .whereType<RoomMemberModel>()
            .toList();
    _roomConfigRev.value++;
  }

  void _setMode(String modeKey) {
    _socket.sendPacket(
        Packet(command: Command.SET_MODE, senderId: widget.playerId, data: modeKey));
  }

  // ==================== 2v2 固定席位与换位 ====================

  /// 点击席位卡：空位直接申请移过去，有人则发起换位请求。
  void _onSeatTap(int idx) {
    if (!_isTeam2v2) return;
    if (idx >= _members.length || _members[idx].id.isEmpty) {
      _socket.sendPacket(Packet(
        command: Command.SWITCH_SEAT,
        senderId: widget.playerId,
        data: 'SWITCH_SEAT:$idx',
      ));
    } else if (_members[idx].id != widget.playerId) {
      _socket.sendPacket(Packet(
        command: Command.SWAP_REQUEST,
        senderId: widget.playerId,
        data: 'SWAP_REQUEST:${_members[idx].id}',
      ));
    }
  }

  /// `请求者id|请求者名|我的座位|请求者座位|秒数` —— 弹出 8 秒轻量确认条。
  void _onSwapAsk(String data) {
    final p = data.split('|');
    if (p.length < 4) return;
    _swapTimer?.cancel();
    setState(() {
      _swapRequesterId = p[0].trim();
      _swapRequesterName = p[1].trim();
      _swapOtherSeat = int.tryParse(p[3].trim()) ?? 0;
      _swapCountdown = p.length > 4 ? (int.tryParse(p[4].trim()) ?? 8) : 8;
    });
    _swapTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_swapCountdown <= 1) {
        t.cancel();
        _answerSwap(false);
        return;
      }
      setState(() => _swapCountdown--);
    });
  }

  void _answerSwap(bool agree) {
    final rid = _swapRequesterId;
    _swapTimer?.cancel();
    if (rid != null) {
      _socket.sendPacket(Packet(
        command: Command.SWAP_REPLY,
        senderId: widget.playerId,
        data: 'SWAP_REPLY:$rid:${agree ? 1 : 0}',
      ));
    }
    if (!mounted) return;
    setState(() {
      _swapRequesterId = null;
      _swapCountdown = 0;
    });
  }

  /// `1|说明` 成功 / `0|说明` 失败
  void _onSwapResult(String data) {
    if (!mounted) return;
    final msg = data.contains('|') ? data.substring(data.indexOf('|') + 1) : data;
    if (msg.trim().isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  /// 房主调整「响应时间」（每次 ±5 秒，服务端限制 5~600 秒）
  void _bumpResponseSeconds(int delta) {
    final next = (_responseSeconds + delta).clamp(5, 600);
    if (next == _responseSeconds) return;
    _socket.sendPacket(Packet(
        command: Command.SET_ROOM_SETTING,
        senderId: widget.playerId,
        data: '$next'));
  }

  Widget _stepChip(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0x44FFD9A0)),
        ),
        child: Text(label,
            style: const TextStyle(
                color: Color(0xFFFFE0B2), fontSize: 14, fontWeight: FontWeight.bold)),
      ),
    );
  }

  // ==================== 房间配置：将池与牌堆 ====================

  void _openRoomConfig() {
    GlobalOverlays.instance.push<void>(
      (_) => OverlayShell(
        title: '房间配置 · 将池与牌堆',
        subtitle: '仅房主可修改，改动会实时同步给房间内所有玩家',
        width: 720,
        height: 600,
        actions: [
          OverlayButton(
            label: '关闭',
            width: 108,
            onTap: () => GlobalOverlays.instance.pop<void>(),
          ),
        ],
        child: ValueListenableBuilder<int>(
          valueListenable: _roomConfigRev,
          builder: (context, _, __) => _buildRoomConfigBody(),
        ),
      ),
      name: 'room:config',
      scrim: true,
    );
  }

  Widget _buildRoomConfigBody() {
    final isHost = widget.playerId == _hostId;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isHost ? '你是房主：点击下方选项即可修改。' : '仅房主可修改（当前为只读）。',
            style: TextStyle(
                color: isHost ? const Color(0xFFFFD9A0) : Colors.white38,
                fontSize: 12),
          ),
          const SizedBox(height: 14),
          _buildTierSection(isHost),
          const SizedBox(height: 18),
          Container(height: 1, color: const Color(0x33D4AF37)),
          const SizedBox(height: 14),
          _buildDeckSection(isHost),
        ],
      ),
    );
  }

  Widget _buildTierSection(bool isHost) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('将池筛选（武将强度档位）',
            style: TextStyle(
                color: Color(0xFFFFE08A), fontSize: 14, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('多选允许出场的强度档位；修改后会自动替换不合规的已选武将，并重新抽取各玩家候选。',
            style: TextStyle(color: Colors.white54, fontSize: 12)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final tier in HeroTiers.displayOrder)
              _configChip(
                label: '${tier.label} ${tier.tag}',
                selected: _allowedTiers.contains(tier.tag),
                enabled: isHost,
                onTap: () => _toggleTier(tier.tag),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildDeckSection(bool isHost) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('牌堆配置',
            style: TextStyle(
                color: Color(0xFFFFE08A), fontSize: 14, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            const Text('初始牌堆份数：',
                style: TextStyle(color: Colors.white70, fontSize: 13)),
            _configStepButton('-',
                isHost && _deckCopies > 1 ? () => _sendRoomConfig(copies: _deckCopies - 1) : null),
            Text('$_deckCopies 份 · 共 ${_deckCopies * 160} 张',
                style: const TextStyle(
                    color: Color(0xFFFFD9A0), fontSize: 13, fontWeight: FontWeight.w700)),
            _configStepButton('+',
                isHost && _deckCopies < 3 ? () => _sendRoomConfig(copies: _deckCopies + 1) : null),
            const Text('（每份 = 标准军争 160 张，最多 3 份）',
                style: TextStyle(color: Colors.white38, fontSize: 11)),
          ],
        ),
        const SizedBox(height: 14),
        const Text('牌堆扩展包（模块化开关；后续新增扩展包会自动出现在这里）',
            style: TextStyle(color: Colors.white54, fontSize: 12)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (_deckPackMetas.isEmpty)
              _configChip(label: '标准军争（必选）', selected: true, enabled: false),
            for (final meta in _deckPackMetas)
              _configChip(
                label: meta.required ? '${meta.label}（必选）' : meta.label,
                selected: _deckPacks.contains(meta.key),
                enabled: isHost && !meta.required,
                onTap: meta.required ? null : () => _togglePack(meta.key),
                tooltip: meta.description,
              ),
          ],
        ),
        if (isHost) ...[
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: OverlayButton(
              label: '重置为默认',
              width: 132,
              onTap: _resetRoomConfig,
            ),
          ),
        ],
      ],
    );
  }

  Widget _configChip({
    required String label,
    required bool selected,
    required bool enabled,
    VoidCallback? onTap,
    String? tooltip,
  }) {
    final bool mobile = ScreenLayout.isPortraitMobile(context);
    final chip = InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: mobile ? 11 : 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF5A3E12) : const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: selected ? const Color(0xFFE0B655) : const Color(0x33FFFFFF)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: enabled ? Colors.white : Colors.white54,
            fontSize: 13,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ),
    );
    return tooltip == null || tooltip.isEmpty ? chip : Tooltip(message: tooltip, child: chip);
  }

  Widget _configStepButton(String label, VoidCallback? onTap) {
    final enabled = onTap != null;
    final bool mobile = ScreenLayout.isPortraitMobile(context);
    final double side = mobile ? 42 : 30;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: side,
        height: side,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
              color: enabled ? const Color(0x88D4AF37) : const Color(0x22FFFFFF)),
        ),
        child: Text(label,
            style: TextStyle(
                color: enabled ? const Color(0xFFFFE0B2) : Colors.white24,
                fontSize: 16,
                fontWeight: FontWeight.bold)),
      ),
    );
  }

  void _toggleTier(String tag) {
    final next = Set<String>.of(_allowedTiers);
    if (next.contains(tag)) {
      if (next.length <= 1) {
        _toastHint('将池至少保留一个强度档位');
        return;
      }
      next.remove(tag);
    } else {
      next.add(tag);
    }
    _sendRoomConfig(tiers: next);
  }

  void _togglePack(String key) {
    final next = Set<String>.of(_deckPacks);
    if (next.contains(key)) {
      next.remove(key);
    } else {
      next.add(key);
    }
    _sendRoomConfig(packs: next);
  }

  void _resetRoomConfig() {
    _sendRoomConfig(
      tiers: {'BOSS', 'S', 'A', 'B', 'C'},
      copies: 1,
      packs: {'STANDARD'},
    );
  }

  void _toastHint(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
    );
  }

  void _sendRoomConfig({Set<String>? tiers, int? copies, Set<String>? packs}) {
    final parts = <String>[];
    if (tiers != null) {
      final ordered = HeroTiers.displayOrder
          .where((t) => tiers.contains(t.tag))
          .map((t) => t.tag);
      parts.add('tiers=${ordered.join(',')}');
    }
    if (copies != null) parts.add('deck=$copies');
    if (packs != null) parts.add('packs=${packs.join(',')}');
    if (parts.isEmpty) return;
    _socket.sendPacket(Packet(
      command: Command.SET_ROOM_CONFIG,
      senderId: widget.playerId,
      data: parts.join('|'),
    ));
  }

  void _leaveRoom() {
    _socket.sendPacket(Packet(command: Command.LEAVE_ROOM, senderId: widget.playerId, data: "LEAVE"));
    _backToLobby();
  }

  void _backToLobby() {
    if (!mounted || _navigating) return;
    _navigating = true;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => LobbyScreen(playerId: widget.playerId, playerName: widget.playerName),
    ));
  }

  /// ==================== 竖屏手机端（安卓）适配 ====================

  /// 竖屏专用顶栏：房间名/房间号一行，设置与添加 AI 收进图标按钮。
  PreferredSizeWidget _buildMobileAppBar(bool isHost) {
    return AppBar(
      backgroundColor: const Color(0xFF24252E),
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.redAccent),
        tooltip: '退出房间',
        onPressed: _leaveRoom,
      ),
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _roomName.isEmpty ? '房间 $_roomId' : _roomName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            '房间号 $_roomId · ${_members.length}/$_maxPlayers 人 · $_modeLabel',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, color: Colors.white60),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: '将池/牌堆',
          icon: const Icon(Icons.tune, color: Color(0xFFFFD9A0)),
          onPressed: _openRoomConfig,
        ),
        if (isHost)
          IconButton(
            tooltip: '添加AI人机',
            icon: Icon(Icons.smart_toy,
                color: _members.length < _maxPlayers
                    ? Colors.cyanAccent
                    : Colors.white24),
            onPressed: _members.length < _maxPlayers
                ? () {
                    _socket.sendPacket(Packet(
                        command: Command.ADD_AI,
                        senderId: widget.playerId,
                        data: "ADD_AI"));
                  }
                : null,
          ),
      ],
    );
  }

  /// 将池摘要（竖屏摘要行使用）。
  String _tierSummaryText() {
    final List<String> parts = <String>[];
    for (final tier in HeroTiers.displayOrder) {
      if (_allowedTiers.contains(tier.tag)) parts.add(tier.label);
    }
    if (parts.length == HeroTiers.displayOrder.length) return '全档';
    return parts.isEmpty ? '未选择' : parts.join('/');
  }

  /// 牌堆扩展包摘要（竖屏摘要行使用）。
  String _packSummaryText() {
    final List<String> labels = <String>[];
    for (final meta in _deckPackMetas) {
      if (_deckPacks.contains(meta.key)) labels.add(meta.label);
    }
    if (labels.isEmpty) return '标准军争';
    return labels.join('+');
  }

  /// 竖屏紧凑小胶囊（最小热区 40dp 高）。
  Widget _mobileChip(String label, {bool selected = false, VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: const BoxConstraints(minHeight: 40, minWidth: 44),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF5A3E12) : const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: selected ? const Color(0xFFE0B655) : const Color(0x33FFFFFF)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: onTap == null ? Colors.white70 : Colors.white,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  /// 竖屏步进按钮（最小热区 44×40）。
  Widget _mobileStepChip(String label, VoidCallback? onTap) {
    final bool enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 44,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: enabled ? const Color(0x88D4AF37) : const Color(0x22FFFFFF)),
        ),
        child: Text(label,
            style: TextStyle(
                color: enabled ? const Color(0xFFFFE0B2) : Colors.white24,
                fontSize: 18,
                fontWeight: FontWeight.bold)),
      ),
    );
  }

  /// 竖屏顶部摘要区：将池 / 牌堆 / 模式 / 响应时间 / 图鉴入口。
  Widget _buildMobileSummary(bool isHost) {
    return Container(
      key: const ValueKey('room-mobile-summary'),
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1F27),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _mobileChip('将池 ${_tierSummaryText()}', onTap: _openRoomConfig),
              _mobileChip('牌堆 $_deckCopies 份 · ${_packSummaryText()}', onTap: _openRoomConfig),
              _mobileChip('候选中 ${_candidates.value.length} 名'),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const Text('模式：', style: TextStyle(color: Colors.white54, fontSize: 12)),
                if (isHost)
                  for (final entry in _visibleModeLabels.entries)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _mobileChip(entry.value,
                          selected: _mode == entry.key,
                          onTap: () => _setMode(entry.key)),
                    )
                else
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _mobileChip(_modeLabel),
                  ),
                const SizedBox(width: 4),
                const Text('响应：', style: TextStyle(color: Colors.white54, fontSize: 12)),
                if (isHost) ...[
                  _mobileStepChip('-', _responseSeconds > 0 ? () => _bumpResponseSeconds(-5) : null),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: Text(
                      _responseSeconds <= 0 ? '不限时' : '${_responseSeconds}s',
                      style: const TextStyle(
                          color: Color(0xFFFFD9A0),
                          fontSize: 12,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  _mobileStepChip('+', () => _bumpResponseSeconds(5)),
                ] else ...[
                  Text(
                    _responseSeconds <= 0 ? '不限时' : '${_responseSeconds}s',
                    style: const TextStyle(
                        color: Color(0xFFFFD9A0),
                        fontSize: 12,
                        fontWeight: FontWeight.bold),
                  ),
                ],
                const SizedBox(width: 8),
                _mobileChip('武将图鉴', onTap: () => HeroBookScreen.show(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 竖屏底部固定按钮：退出房间 + 准备/开始游戏（minHeight 48）。
  Widget _buildMobileFooter(bool isHost, RoomMemberModel myMember) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: const BoxDecoration(
        color: Color(0xFF24252E),
        border: Border(top: BorderSide(color: Color(0x22FFFFFF))),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: Colors.redAccent,
                  side: const BorderSide(color: Color(0x66FF5252)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.exit_to_app, size: 18),
                label: const Text('退出房间', style: TextStyle(fontWeight: FontWeight.w700)),
                onPressed: _leaveRoom,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: isHost
                  ? ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber[800],
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 22),
                      label: const Text('开始游戏',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                      onPressed: () {
                        _socket.sendPacket(Packet(
                            command: Command.START_GAME,
                            senderId: widget.playerId,
                            data: "START"));
                      },
                    )
                  : ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            myMember.isReady ? Colors.grey[700] : Colors.green[700],
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () {
                        _socket.sendPacket(Packet(
                            command: Command.TOGGLE_READY,
                            senderId: widget.playerId,
                            data: "TOGGLE"));
                      },
                      child: Text(myMember.isReady ? '取消准备' : '准备就绪',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool mobile = ScreenLayout.isPortraitMobile(context);
    final isHost = widget.playerId == _hostId;
    final RoomMemberModel myMember = _members.firstWhere(
      (m) => m.id == widget.playerId,
      orElse: () => RoomMemberModel(
          id: widget.playerId, name: widget.playerName, isAi: false, heroName: "刘备", isReady: false),
    );

    return Scaffold(
      backgroundColor: const Color(0xFF181920),
      appBar: mobile ? _buildMobileAppBar(isHost) : AppBar(
        title: Text(
            '$_roomName ($_roomId)  [$_modeLabel · ${_members.length}/$_maxPlayers 人 · '
            '响应${_responseSeconds <= 0 ? '不限时' : '${_responseSeconds}s'}]'),
        backgroundColor: const Color(0xFF24252E),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.redAccent),
          tooltip: '退出房间',
          onPressed: _leaveRoom,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2.0),
            child: TextButton.icon(
              icon: const Icon(Icons.tune, size: 16, color: Color(0xFFFFD9A0)),
              label: const Text('将池/牌堆',
                  style: TextStyle(color: Color(0xFFFFD9A0), fontSize: 12)),
              onPressed: _openRoomConfig,
            ),
          ),
          if (isHost && _members.length < _maxPlayers)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 8.0),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo[800]),
                icon: const Icon(Icons.smart_toy, size: 16, color: Colors.cyanAccent),
                label: const Text('添加AI人机', style: TextStyle(fontSize: 12, color: Colors.white)),
                onPressed: () {
                  _socket.sendPacket(
                      Packet(command: Command.ADD_AI, senderId: widget.playerId, data: "ADD_AI"));
                },
              ),
            ),
          TextButton.icon(
            icon: const Icon(Icons.exit_to_app, color: Colors.redAccent, size: 18),
            label: const Text('退出', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            onPressed: _leaveRoom,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Column(
        children: [
          if (mobile) _buildMobileSummary(isHost),
          Expanded(
            child: GridView.builder(
              padding: EdgeInsets.all(mobile ? 12 : 16),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: mobile ? 2 : 4,
                childAspectRatio: mobile ? 1.05 : 0.82,
                crossAxisSpacing: mobile ? 10 : 16,
                mainAxisSpacing: mobile ? 10 : 16,
              ),
              itemCount: _maxPlayers,
              itemBuilder: (context, idx) {
                final RoomMemberModel? raw = idx < _members.length ? _members[idx] : null;
                // 服务端 2v2 固定席位会下发 "#空位#" 占位记录，同样视为空位
                final bool vacant =
                    raw == null || raw.id.isEmpty || raw.id == '#空位#' || raw.name == '#空位#';
                // 2v2：0 / 3 号为 A 队（蓝方），1 / 2 号为 B 队（红方）
                final bool teamA = idx == 0 || idx == 3;
                final Color teamColor = _isTeam2v2
                    ? (teamA ? const Color(0xFF64B5F6) : const Color(0xFFE57373))
                    : Colors.white24;
                if (vacant) {
                  return InkWell(
                    onTap: _isTeam2v2 ? () => _onSeatTap(idx) : null,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black12,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: teamColor.withValues(alpha: 0.35)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_isTeam2v2)
                            Text('${teamA ? 'A 队 · 蓝方' : 'B 队 · 红方'} · ${idx + 1} 号位',
                                style: TextStyle(color: teamColor, fontSize: 11)),
                          const SizedBox(height: 4),
                          Text(_isTeam2v2 ? '空位 · 点击入座' : '等待加入...',
                              style: const TextStyle(color: Colors.white24)),
                        ],
                      ),
                    ),
                  );
                }
                final m = raw;
                final bool isThisHost = m.id == _hostId;
                final bool isMe = m.id == widget.playerId;

                return InkWell(
                  onTap: (_isTeam2v2 && !isMe) ? () => _onSeatTap(idx) : null,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                  decoration: BoxDecoration(
                      color: isMe ? const Color(0xFF1E2838) : const Color(0xFF262732),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: isMe
                              ? Colors.cyanAccent
                              : (isThisHost
                                  ? Colors.amberAccent
                                  : (m.isReady ? Colors.greenAccent : Colors.white24)),
                          width: 2),
                    ),
                    child: Stack(
                      children: [
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _memberAvatar(m.name),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(m.name + (isMe ? " (你)" : ""),
                                      style: TextStyle(
                                          color: isMe ? Colors.cyanAccent : Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13),
                                      overflow: TextOverflow.ellipsis),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            // 2v2：标注队伍与号位，点击可发起换位
                            if (_isTeam2v2)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                    '${teamA ? 'A 队 · 蓝方' : 'B 队 · 红方'} · ${idx + 1} 号位'
                                    '${isMe ? '' : ' · 点击换位'}',
                                    style: TextStyle(color: teamColor, fontSize: 10.5)),
                              ),
                            // 出战武将改为开局后选将，房间内不再展示
                            const SizedBox(height: 2),
                            Text(
                                isThisHost
                                    ? "【房主】"
                                    : (m.isAi ? "AI 已就绪" : (m.isReady ? "已就绪" : "未准备")),
                                style: TextStyle(
                                    color: isThisHost
                                        ? Colors.amber
                                        : (m.isReady ? Colors.greenAccent : Colors.redAccent),
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                        if (isHost && m.isAi)
                          Positioned(
                            top: 4,
                            right: 4,
                            child: IconButton(
                              icon: const Icon(Icons.remove_circle, color: Colors.redAccent, size: 20),
                              tooltip: '移除人机',
                              onPressed: () {
                                _socket.sendPacket(
                                    Packet(command: Command.REMOVE_AI, senderId: widget.playerId, data: m.id));
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          mobile
              ? _buildMobileFooter(isHost, myMember)
              : Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            color: const Color(0xFF24252E),
            child: Row(
              children: [
                // 选将在开局后进行，房间里只保留图鉴入口
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  decoration: BoxDecoration(
                    color: const Color(0x33FFFFFF),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0x33FFD9A0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.style, color: Color(0xFFFFD9A0), size: 18),
                      const SizedBox(width: 7),
                      Text('开局后选将 · 候选中 ${_candidates.value.length} 名',
                          style: const TextStyle(color: Color(0xFFFFE0B2), fontSize: 13)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white24),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
                  icon: const Icon(Icons.menu_book, color: Colors.white70, size: 18),
                  label: const Text('武将图鉴', style: TextStyle(color: Colors.white70)),
                  onPressed: () => HeroBookScreen.show(context),
                ),
                const SizedBox(width: 16),
                if (isHost)
                  Flexible(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          const Text('模式：',
                              style: TextStyle(color: Colors.white38, fontSize: 12)),
                          for (final entry in _visibleModeLabels.entries)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _ModeChip(
                                label: entry.value,
                                selected: _mode == entry.key,
                                onTap: () => _setMode(entry.key),
                              ),
                            ),
                          const SizedBox(width: 6),
                          const Text('响应时间：',
                              style: TextStyle(color: Colors.white38, fontSize: 12)),
                          _stepChip('-', () => _bumpResponseSeconds(-5)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 7),
                            child: Text(
                              _responseSeconds <= 0 ? '不限时' : '${_responseSeconds}s',
                              style: const TextStyle(
                                  color: Color(0xFFFFD9A0),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                          _stepChip('+', () => _bumpResponseSeconds(5)),
                        ],
                      ),
                    ),
                  ),
                const Spacer(),
                Row(
                  children: [
                    if (!isHost)
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: myMember.isReady ? Colors.grey[700] : Colors.green[700],
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        ),
                        onPressed: () {
                          _socket.sendPacket(
                              Packet(command: Command.TOGGLE_READY, senderId: widget.playerId, data: "TOGGLE"));
                        },
                        child: Text(myMember.isReady ? '取消准备' : '准备就绪',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                    if (isHost)
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber[800],
                          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                        ),
                        onPressed: () {
                          _socket.sendPacket(
                              Packet(command: Command.START_GAME, senderId: widget.playerId, data: "START"));
                        },
                        child: const Text('开始游戏',
                            style: TextStyle(
                                color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                      ),
                  ],
                )
              ],
            ),
          ),
        ],
      ),
          ),
      // 2v2 换位请求：轻量悬浮确认条（8 秒倒计时，超时自动拒绝）
      if (_swapRequesterId != null)
        Positioned(
          left: 0,
          right: 0,
          bottom: mobile ? 78 : 86,
          child: Center(child: _buildSwapBar()),
        ),
      ],
      ),
    );
  }
  /// 换位确认条：纯色暗金边框、无阴影、无 Intrinsic，避免任何布局抖动。
  Widget _buildSwapBar() {
    return Container(
      constraints: const BoxConstraints(maxWidth: 620),
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF14100A),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.swap_horiz, color: Color(0xFFD4AF37), size: 18),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '【$_swapRequesterName】请求与你交换位置（${_swapOtherSeat + 1} 号位 ↔ 你的席位）',
              style: const TextStyle(color: Color(0xFFF0E3C2), fontSize: 13),
            ),
          ),
          const SizedBox(width: 10),
          Text('$_swapCountdown s',
              style: const TextStyle(color: Color(0xFFFFC94D), fontSize: 12)),
          const SizedBox(width: 10),
          _swapButton('拒绝', const Color(0xFF546E7A), () => _answerSwap(false)),
          const SizedBox(width: 8),
          _swapButton('同意', const Color(0xFF3A2C10), () => _answerSwap(true)),
        ],
      ),
    );
  }

  Widget _swapButton(String label, Color color, VoidCallback onTap) {
    final bool mobile = ScreenLayout.isPortraitMobile(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: mobile ? 84 : 74,
        height: mobile ? 42 : 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0x88D4AF37)),
        ),
        child: Text(label,
            style: const TextStyle(
                color: Color(0xFFF0E3C2), fontSize: 13, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

/// 牌堆扩展包元数据（来自服务端 ROOM_SYNC 第 12 段：`key~名称~必选1/0~说明`）。
class _DeckPackMeta {
  final String key;
  final String label;
  final bool required;
  final String description;

  const _DeckPackMeta({
    required this.key,
    required this.label,
    required this.required,
    required this.description,
  });

  static List<_DeckPackMeta> parseAll(String raw) {
    final out = <_DeckPackMeta>[];
    for (final token in raw.split(';')) {
      final t = token.trim();
      if (t.isEmpty) continue;
      final sp = t.split('~');
      if (sp.length < 3) continue;
      out.add(_DeckPackMeta(
        key: sp[0].trim(),
        label: sp[1].trim(),
        required: sp[2].trim() == '1',
        description: sp.length > 3 ? sp.sublist(3).join('~') : '',
      ));
    }
    return out;
  }
}

/// 房间底栏的模式选择小按钮（仅房主可见）。
class _ModeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Colors.amber[800] : Colors.white10,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? Colors.amberAccent : Colors.white24),
        ),
        child: Text(label,
            style: TextStyle(
                color: selected ? Colors.white : Colors.white60,
                fontSize: 12,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal)),
      ),
    );
  }
}
