import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../network/command.dart';
import '../network/packet.dart';
import '../network/socket_service.dart';
import 'hero_book_screen.dart';
import 'room_screen.dart';
import '../services/user_service.dart';
import '../services/feature_flags.dart';
import '../services/audio_service.dart';
import '../services/update_service.dart';
import '../services/file_dialog.dart';
import '../services/admin_config_store.dart';
import '../services/admin_service.dart';
import '../utils/screen_layout.dart';
import '../config/app_config.dart';
import '../models/hero_model.dart';
import '../models/hero_tier.dart';
import '../models/skill_rarity.dart';
import '../heroes/skill_rarity_table.dart';
import 'components/global_overlay.dart';
import 'dialogs/settings_dialog.dart';
import 'dialogs/update_dialog.dart';

part 'lobby/lobby_theme.dart';
part 'lobby/lobby_sidebar.dart';
part 'lobby/lobby_top_bar.dart';
part 'lobby/lobby_battle_page.dart';
part 'lobby/lobby_profile_page.dart';
part 'lobby/lobby_craft_page.dart';
part 'lobby/lobby_admin_panel.dart';
part 'lobby/lobby_feedback_panel.dart';

/// 主大厅：左侧常驻导航边栏 + 右侧主内容区（顶部精简状态栏）。
///
/// 右侧内容区四页：
/// 0 对战大厅（模式卡片 / 创建房间 / 加入房间 / 房间列表）
/// 1 武将图鉴（复用 [HeroBookScreen] 的嵌入模式）
/// 2 个人信息（原 ProfileDialog 升级为页面）
/// 3 制作武将（占位页，暂不实现）
class LobbyScreen extends StatefulWidget {
  final String playerId;
  final String playerName;

  const LobbyScreen({super.key, required this.playerId, required this.playerName});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  final SocketService _socket = SocketService();
  final TextEditingController _roomNameController = TextEditingController(text: "三国杀标准房间");
  final TextEditingController _joinRoomIdController = TextEditingController();
  final TextEditingController _maxPlayersController = TextEditingController(text: "4");
  final TextEditingController _roomIdController = TextEditingController();

  /// 选择的游戏模式：IDENTITY / TEAM_2V2 / LANDLORD
  String _mode = "IDENTITY";

  static const List<_ModeInfo> _modes = [
    _ModeInfo('IDENTITY', '身份场', '主公 / 忠臣 / 反贼 / 内奸', '2~8 人', Color(0xFFE0B54A),
        Icons.gavel_outlined),
    _ModeInfo('TEAM_2V2', '2v2 排位', '暖方 2 人 对 冷方 2 人（交叉座次 1-2-2-1）', '4 人',
        Color(0xFF4FB3A6), Icons.groups_outlined),
    _ModeInfo('LANDLORD', '斗地主', '地主 1 人 对 农民 2 人', '3 人', Color(0xFFD9824B),
        Icons.agriculture_outlined),
    // 测试模式只对内测权限账号展示（服务端也会再校验一次）
    _ModeInfo('TEST', '测试模式', '自定义对局，可自选任意武将', '1~8 人', Color(0xFF7FBF6A),
        Icons.science_outlined),
  ];

  /// 当前账号可见的模式列表（测试模式仅内测账号可见；管理员认证通过后也自动解锁；
  /// 另外受 config/feature_flags.json 的 `mode.<KEY>` 热开关控制，关掉即从大厅隐藏）
  List<_ModeInfo> get _visibleModes => _modes
      .where((m) => Account.instance.beta || AdminConfigStore.instance.isAdmin || m.key != 'TEST')
      .where((m) => FeatureFlags.instance.isModeEnabled(m.key))
      .toList();

  /// 左侧栏管理面板是否展开（仅管理员可见）
  bool _adminOpen = false;

  /// 管理员面板展开/收起；未认证时先弹出口令认证浮层。
  Future<void> _openAdmin() async {
    final AdminConfigStore store = AdminConfigStore.instance;
    if (store.isAdmin) {
      setState(() => _adminOpen = !_adminOpen);
      return;
    }
    final String? pwd = await showAdminLoginOverlay();
    if (pwd == null || pwd.trim().isEmpty) return;
    if (!mounted) return;
    final String? err = await AdminService.instance.login(pwd);
    if (!mounted) return;
    if (err == null) {
      setState(() => _adminOpen = true);
      _toast('已通过管理员认证');
    } else {
      _toast(err, error: true);
    }
  }

  void _onAdminConfigChanged() {
    if (!mounted) return;
    setState(() {});
  }

  /// 打开「问题反馈」浮层面板（入口在大厅左侧边栏「制作武将」正下方）。
  Future<void> _openFeedback() async {
    final String? msg = await showFeedbackOverlay(
      Account.instance.name ?? widget.playerName,
    );
    if (!mounted) return;
    if (msg != null) _toast(msg);
  }

  _ModeInfo get _curMode => _modes.firstWhere((m) => m.key == _mode, orElse: () => _modes.first);

  void _pickMode(String key) {
    setState(() {
      _mode = key;
      if (key == 'TEAM_2V2') _maxPlayersController.text = "4";
      if (key == 'LANDLORD') _maxPlayersController.text = "3";
      if (key == 'TEST') _maxPlayersController.text = "2";
    });
  }

  StreamSubscription<Packet>? _subscription;
  StreamSubscription<String>? _disconnectSub;
  bool _busy = false;
  String _status = "";
  /// 大厅可见的房间列表
  List<_RoomInfo> _rooms = const [];

  /// 右侧内容区当前页：0 对战大厅 / 1 武将图鉴 / 2 个人信息 / 3 制作武将
  final ValueNotifier<int> _tab = ValueNotifier<int>(0);

  /// 已经打开过的页（未打开过的页不构建，避免首次进大厅就加载整本图鉴）
  final Set<int> _visitedTabs = <int>{0};

  static const List<String> _tabTitles = <String>['对战大厅', '武将图鉴', '个人信息', '制作武将'];

  /// 与服务端的连接状态（顶部状态栏 + 边栏名片共用，避免整树 setState）
  final ValueNotifier<bool> _online = ValueNotifier<bool>(false);
  Timer? _onlineTimer;

  /// 是否正在上传头像（个人信息页）
  bool _uploadingAvatar = false;

  void _setTab(int index) {
    if (_tab.value == index) return;
    _visitedTabs.add(index);
    _tab.value = index;
  }

  void _parseRoomList(String raw) {
    final List<_RoomInfo> list = [];
    for (final seg in raw.split(';')) {
      if (seg.trim().isEmpty) continue;
      final p = seg.split('|');
      if (p.length < 6) continue;
      list.add(_RoomInfo(
        id: p[0],
        name: p[1],
        players: int.tryParse(p[2]) ?? 0,
        maxPlayers: int.tryParse(p[3]) ?? 0,
        mode: p[4],
        state: p[5],
      ));
    }
    if (mounted) setState(() => _rooms = list);
  }

  @override
  void initState() {
    super.initState();
    AdminConfigStore.instance.addListener(_onAdminConfigChanged);
    // 管理员认证持久化：启动/重开大厅时自动读取本地口令并向服务端静默续验
    AdminService.instance.bindAutoRestore();
    // 大厅背景音乐
    AudioService.instance.playBgm('lobby');
    _socket.playerId ??= widget.playerId;
    _socket.playerName ??= widget.playerName;

    _online.value = _socket.isConnected;
    _onlineTimer = Timer.periodic(const Duration(milliseconds: 1200), (_) {
      final bool on = _socket.isConnected;
      if (on != _online.value) _online.value = on;
    });

    _subscription = _socket.packetStream.listen((packet) {
      if (!mounted) return;
      if (packet.command == Command.ROOM_SYNC) {
        Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => RoomScreen(
            playerId: widget.playerId,
            playerName: widget.playerName,
            initialRoomRaw: packet.data,
          ),
        ));
      } else if (packet.command == Command.BROADCAST_MSG) {
        setState(() => _status = packet.data);
        if (packet.data.contains("ERROR") || packet.data.contains("无法") || packet.data.contains("暂无")) {
          _toast(packet.data, error: true);
        }
      } else if (packet.command == Command.ROOM_LIST) {
        _parseRoomList(packet.data);
      }
    });

    _disconnectSub = _socket.disconnectStream.listen((reason) {
      if (!mounted) return;
      _toast(reason, error: true);
    });

    // 进大厅就拉一次房间列表
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshRooms();
    });
    // 延迟 500ms 静默检查一次更新（发现新版本才弹窗，失败只写日志不打扰）
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _checkUpdate(silent: true);
    });
  }

  /// 是否正在检查更新（避免重复点击）
  bool _checkingUpdate = false;

  /// 检查 GitHub Releases 更新。
  /// [silent] 为 true 时（启动自动检查）只在发现新版本时弹窗，其余情况不打扰玩家。
  Future<void> _checkUpdate({bool silent = false}) async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    if (!silent) {
      showUpdateSnack(context, '正在检查更新…（${AppConfig.latestReleaseApi}）',
          color: const Color(0xFF33691E));
    }
    try {
      final outcome = await UpdateService.instance.checkForUpdate();
      if (!mounted) return;

      // ① 未配置更新源：绝不假装「已是最新」
      if (outcome.notConfigured) {
        debugPrint('[更新] ${outcome.error}');
        if (!silent) {
          showUpdateSnack(
            context,
            '未配置更新源：${outcome.error}',
            color: const Color(0xFF8E0000),
          );
        }
        return;
      }

      // ② 请求失败：把真实原因（含状态码）告诉用户
      if (outcome.failed) {
        debugPrint('[更新] 检查失败：${outcome.error}');
        if (!silent) {
          showUpdateSnack(
            context,
            '检查失败：${outcome.error}',
            color: const Color(0xFF8E0000),
            helpUrl: outcome.helpUrl,
          );
        }
        return;
      }

      final result = outcome.result!;
      // ③ 已是最新
      if (result.level == UpdateLevel.none) {
        if (!silent) {
          showUpdateSnack(
            context,
            '当前已是最新版本 ${AppConfig.displayVersion}（远端 v${normalizeVersion(result.release.tagName)}）',
          );
        }
        return;
      }

      // ④ 有新版本
      if (!silent) {
        showUpdateSnack(
          context,
          '发现新版本 v${normalizeVersion(result.release.tagName)}',
          color: result.level == UpdateLevel.forced
              ? const Color(0xFFB71C1C)
              : const Color(0xFF33691E),
        );
      }
      await UpdateDialog.show(context, result);
    } catch (e) {
      debugPrint('[更新] 未捕获异常：$e');
      if (!silent && mounted) {
        showUpdateSnack(context, '检查失败：$e', color: const Color(0xFF8E0000));
      }
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  void _refreshRooms() {
    if (!_socket.isConnected) return;
    _socket.sendPacket(Packet(
      command: Command.ROOM_LIST,
      senderId: widget.playerId,
      data: "",
    ));
  }

  @override
  void dispose() {
    AdminConfigStore.instance.removeListener(_onAdminConfigChanged);
    _onlineTimer?.cancel();
    _tab.dispose();
    _online.dispose();
    _subscription?.cancel();
    _disconnectSub?.cancel();
    _roomNameController.dispose();
    _joinRoomIdController.dispose();
    _maxPlayersController.dispose();
    _roomIdController.dispose();
    super.dispose();
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? Colors.redAccent : Colors.teal,
      duration: const Duration(seconds: 3),
    ));
  }

  /// 断线后自动重连，保证「返回大厅再开一局」可用
  Future<bool> _ensureConnection() async {
    if (_socket.isConnected) return true;
    setState(() => _busy = true);
    final ok = await _socket.ensureConnected();
    if (!mounted) return ok;
    setState(() {
      _busy = false;
      _status = ok ? "已重新连接到服务端" : "重连失败，请返回登录页重新连接";
    });
    if (!ok) _toast("重连失败，请返回登录页重新连接", error: true);
    return ok;
  }

  Future<void> _createRoom() async {
    if (!await _ensureConnection()) return;
    String name = _roomNameController.text.trim();
    if (name.isEmpty) name = "三国杀房间";
    final maxPlayers = (int.tryParse(_maxPlayersController.text.trim()) ?? 4).clamp(2, 8);
    final roomId = _roomIdController.text.trim();
    setState(() => _busy = true);
    _socket.sendPacket(Packet(
      command: Command.CREATE_ROOM,
      senderId: widget.playerId,
      data: "$name,$maxPlayers,$_mode,$roomId",
    ));
    await Future.delayed(const Duration(milliseconds: 600));
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _joinRoom([String? roomId]) async {
    if (!await _ensureConnection()) return;
    final rId = (roomId ?? _joinRoomIdController.text).trim();
    // 留空表示自动加入一个还在等待的房间
    _socket.sendPacket(Packet(command: Command.JOIN_ROOM, senderId: widget.playerId, data: rId));
  }

  /// 上传头像（个人信息页）：与原 ProfileDialog 同一套协议流程。
  Future<void> _uploadAvatar() async {
    if (!Account.instance.loggedIn) {
      _toast('游客模式不能上传头像，请用账号登录后再试');
      return;
    }
    final path = FileDialog.pickOpenFile(title: '选择头像图片');
    if (path == null) return;
    setState(() => _uploadingAvatar = true);
    try {
      final bytes = await File(path).readAsBytes();
      if (bytes.length > 1024 * 1024) {
        _toast('图片太大（请选 1MB 以内）');
        return;
      }
      final socket = SocketService();
      final completer = Completer<String?>();
      final sub = socket.packetStream.listen((packet) {
        if (packet.command == Command.AVATAR_RESULT && !completer.isCompleted) {
          completer.complete(packet.data);
        }
      });
      socket.sendPacket(Packet(
        command: Command.UPDATE_AVATAR,
        senderId: socket.playerId ?? '',
        data: base64Encode(bytes),
      ));
      final result = await completer.future
          .timeout(const Duration(seconds: 10), onTimeout: () => null);
      await sub.cancel();
      if (!mounted) return;
      if (result != null && result.startsWith('OK')) {
        Account.instance.signIn(
          Account.instance.name ?? widget.playerName,
          avatarBytes: bytes,
          isBeta: Account.instance.beta,
        );
        _toast('头像已更新');
      } else {
        _toast(result == null ? '头像上传超时' : result.replaceFirst('FAIL|', ''));
      }
    } catch (e) {
      _toast('读取图片失败：$e');
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  /// 修改昵称入口（当前协议没有改名指令，先给出明确说明，不做假保存）。
  Future<void> _editNickname() async {
    final bool loggedIn = Account.instance.loggedIn;
    await GlobalOverlays.instance.info(
      title: '修改昵称',
      body: loggedIn
          ? '昵称当前与登录账号绑定，服务端尚未提供改名指令，改名功能正在筹备中，\n'
              '将在后续版本开放。\n\n如需更换显示名，可退出登录后使用新的昵称重新注册。'
          : '游客模式的昵称在连接时确定，暂不支持在大厅内修改；\n'
              '请返回登录页重新输入昵称。',
      width: 460,
    );
  }

  Future<void> _signOut() async {
    Account.instance.signOut();
    // 退出登录后不再记住账号，下次启动回到登录页
    await AppSettings.instance.clearLogin();
    if (!mounted) return;
    setState(() {});
    _toast('已退出登录');
  }

  @override
  Widget build(BuildContext context) {
    // 手机竖屏：底部导航 + 顶部紧凑入口；桌面端保持左侧常驻边栏。
    if (ScreenLayout.isPortraitMobile(context)) return _buildMobileScaffold();
    return Scaffold(
      backgroundColor: const Color(0xFF0B0806),
      body: Stack(
        children: [
          const Positioned.fill(child: _LobbyBackdrop()),
          Positioned.fill(
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, c) {
                  final double sidebarW = c.maxWidth < 1040 ? 190 : 216;
                  return Row(
                    children: [
                      _LobbySidebar(
                        tab: _tab,
                        onSelect: _setTab,
                        fallbackName: widget.playerName,
                        online: _online,
                        width: sidebarW,
                        onAdmin: _openAdmin,
                        adminOpen: _adminOpen,
                        onFeedback: _openFeedback,
                      ),
                      if (_adminOpen)
                        SizedBox(
                          width: (c.maxWidth * 0.34).clamp(260.0, 360.0).toDouble(),
                          child: _AdminSidebarPanel(
                            onClose: () => setState(() => _adminOpen = false),
                          ),
                        ),
                      Expanded(
                        child: Column(
                          children: [
                            ValueListenableBuilder<int>(
                              valueListenable: _tab,
                              builder: (context, tab, _) => _LobbyTopBar(
                                title: _tabTitles[tab],
                                checking: _checkingUpdate,
                                onCheckUpdate: _checkingUpdate ? null : () => _checkUpdate(),
                                onSettings: () => SettingsDialog.show(context),
                                online: _online,
                              ),
                            ),
                            Expanded(child: _buildTabContent()),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 手机竖屏大厅：顶部紧凑栏（管理员 / 问题反馈 / 设置）+ 中部内容 + 底部四页导航。
  /// 管理面板在窄屏改为全屏浮层，保留全部条目与保存按钮。
  Widget _buildMobileScaffold() {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0806),
      body: Stack(
        children: [
          const Positioned.fill(child: _LobbyBackdrop()),
          Positioned.fill(
            child: SafeArea(
              child: Column(
                children: [
                  _buildMobileTopBar(),
                  Expanded(child: _buildTabContent()),
                  _buildMobileBottomNav(),
                ],
              ),
            ),
          ),
          if (_adminOpen)
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0xF70B0806),
                child: SafeArea(
                  child: _AdminSidebarPanel(
                    onClose: () => setState(() => _adminOpen = false),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMobileTopBar() {
    Widget action({
      required IconData icon,
      required String tooltip,
      required VoidCallback onTap,
      Color color = _kLobbyMuted,
    }) {
      return IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Icon(icon, size: 22, color: color),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      );
    }

    return Container(
      height: 52,
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: const BoxDecoration(
        color: Color(0xCC0C0906),
        border: Border(bottom: BorderSide(color: _kLobbyGoldLine)),
      ),
      child: ValueListenableBuilder<int>(
        valueListenable: _tab,
        builder: (context, tab, _) {
          return Row(
            children: [
              Expanded(
                child: Text(
                  _tabTitles[tab],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _kLobbyText,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: AdminConfigStore.instance,
                builder: (context, _) {
                  final bool admin = AdminConfigStore.instance.isAdmin;
                  return action(
                    icon: Icons.admin_panel_settings_outlined,
                    tooltip: admin ? '管理员面板' : '管理员认证',
                    onTap: _openAdmin,
                    color: admin ? _kLobbyGold : _kLobbyMuted,
                  );
                },
              ),
              action(
                icon: Icons.feedback_outlined,
                tooltip: '问题反馈',
                onTap: _openFeedback,
              ),
              action(
                icon: Icons.settings_outlined,
                tooltip: '设置',
                onTap: () => SettingsDialog.show(context),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMobileBottomNav() {
    const List<IconData> icons = <IconData>[
      Icons.sports_esports_outlined,
      Icons.menu_book_outlined,
      Icons.person_outline,
      Icons.handyman_outlined,
    ];
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xE60C0906),
        border: Border(top: BorderSide(color: _kLobbyGoldLine)),
      ),
      child: ValueListenableBuilder<int>(
        valueListenable: _tab,
        builder: (context, tab, _) {
          return Row(
            children: [
              for (int i = 0; i < _tabTitles.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: tab == i,
                    label: _tabTitles[i],
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _setTab(i),
                      child: SizedBox(
                        height: 54,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(icons[i],
                                size: 22,
                                color: tab == i ? _kLobbyGold : _kLobbyMuted),
                            const SizedBox(height: 2),
                            Text(
                              _tabTitles[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: tab == i ? _kLobbyGold : _kLobbyMuted,
                                fontSize: 10.5,
                                fontWeight:
                                    tab == i ? FontWeight.w800 : FontWeight.w500,
                              ),
                            ),
                          ],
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

  /// 右侧内容区：用 IndexedStack 保留各页状态（图鉴筛选/滚动位置），
  /// 切页只重建这一层，左侧边栏与顶部栏的选中态各自只监听 [_tab]。
  Widget _buildTabContent() {
    return ValueListenableBuilder<int>(
      valueListenable: _tab,
      builder: (context, tab, _) {
        return IndexedStack(
          index: tab,
          sizing: StackFit.expand,
          children: [
            for (int i = 0; i < _tabTitles.length; i++)
              if (_visitedTabs.contains(i)) _tabPage(i) else const SizedBox.shrink(),
          ],
        );
      },
    );
  }

  Widget _tabPage(int index) {
    switch (index) {
      case 1:
        return const HeroBookScreen(embedded: true);
      case 2:
        return _buildProfilePage();
      case 3:
        return _buildCraftPage();
      default:
        return _buildBattlePage();
    }
  }
}

/// 大厅房间列表条目。
class _RoomInfo {
  final String id;
  final String name;
  final int players;
  final int maxPlayers;
  final String mode;
  final String state;

  const _RoomInfo({
    required this.id,
    required this.name,
    required this.players,
    required this.maxPlayers,
    required this.mode,
    required this.state,
  });

  String get modeLabel {
    switch (mode) {
      case 'TEAM_2V2':
        return '2v2 排位';
      case 'LANDLORD':
        return '斗地主';
      default:
        return '身份场';
    }
  }
}

/// 大厅里的模式元数据。
class _ModeInfo {
  final String key;
  final String title;
  final String desc;
  final String seatLabel;
  final Color color;
  final IconData icon;

  const _ModeInfo(this.key, this.title, this.desc, this.seatLabel, this.color, this.icon);
}
