import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'network/packet.dart';
import 'network/protocol_info.dart';
import 'network/socket_service.dart';
import 'network/command.dart';
import 'config/app_config.dart';
import 'services/audio_service.dart';
import 'services/feature_flags.dart';
import 'services/file_dialog.dart';
import 'services/user_service.dart';
import 'views/lobby_screen.dart';
import 'views/components/global_overlay.dart';
import 'views/dialogs/settings_dialog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 手机端：锁定横屏（U 型席位在竖屏下会被压扁）+ 沉浸式全屏（隐藏状态栏与手势条）。
  // 桌面端（Windows）这两条是空操作，不影响现有桌面布局。
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  // 正式版运行日志：启动横幅（玩家反馈问题时可直接附上控制台输出）
  stdout.writeln('[启动] ${AppConfig.appName} ${AppConfig.displayVersion} '
      '(build ${AppConfig.buildNumber})');
  // 预热音频：提前解压 wav 到临时目录，避免第一声牌音卡顿
  unawaited(AudioService.instance.init());
  // 读取本地设置（音量 / 动画速度 / 缩放 / 记住的账号）
  // 必须先 await，否则登录页拿不到「上次登录的账号」去做自动登录
  await AppSettings.instance.load();
  // 模块热插拔开关（config/feature_flags.json）：读不到就全部按开启处理
  await FeatureFlags.instance.load();
  runApp(const ThreeKingdomApp());
}

class ThreeKingdomApp extends StatelessWidget {
  const ThreeKingdomApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '三国杀局域网联机',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF1E1E24),
      ),
      // 允许鼠标拖动滚动（火攻/五谷等横向牌阵在桌面端也划得动）
      // 同时把全局浮层（SettingsDialog / 确认框 / 选择层）挂到 App 根节点，
      // 这样大厅、房间、对局用的是同一套浮层，任何界面都能秒开设置。
      builder: (context, child) => ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
            PointerDeviceKind.trackpad,
            PointerDeviceKind.stylus,
          },
        ),
        child: Stack(
          children: [
            child ?? const SizedBox.shrink(),
            const GlobalOverlayLayer(),
            const _ProtocolMismatchGuard(),
          ],
        ),
      ),
      home: const LoginScreen(),
    );
  }
}

/// 监听握手协议版本不一致事件（[SocketService.protocolMismatch]），
/// 在任意界面弹出「请更新到最新版本」提示。
class _ProtocolMismatchGuard extends StatefulWidget {
  const _ProtocolMismatchGuard();

  @override
  State<_ProtocolMismatchGuard> createState() => _ProtocolMismatchGuardState();
}

class _ProtocolMismatchGuardState extends State<_ProtocolMismatchGuard> {
  final SocketService _socket = SocketService();

  @override
  void initState() {
    super.initState();
    _socket.protocolMismatch.addListener(_onMismatch);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onMismatch());
  }

  @override
  void dispose() {
    _socket.protocolMismatch.removeListener(_onMismatch);
    super.dispose();
  }

  void _onMismatch() {
    final msg = _socket.protocolMismatch.value;
    if (msg == null || !mounted) return;
    _socket.protocolMismatch.value = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(GlobalOverlays.instance.info(title: '版本不兼容', body: msg));
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _ipController = TextEditingController(text: "127.0.0.1");
  final TextEditingController _portController = TextEditingController(text: "9050");
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _connecting = false;
  String _statusMsg = "";
  StreamSubscription<Packet>? _sub;

  /// 记住我：下次启动直接自动登录
  bool _rememberMe = true;
  bool _autoLoginTried = false;

  @override
  void initState() {
    super.initState();
    final s = AppSettings.instance;
    _ipController.text = s.lastHost;
    _portController.text = s.lastPort;
    _nameController.text = s.savedUser;
    _passwordController.text = s.savedPassword;
    _rememberMe = s.autoLogin;
    if (_rememberMe && s.savedUser.isNotEmpty && s.savedPassword.isNotEmpty) {
      _statusMsg = "正在自动登录 ${s.savedUser}…";
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _autoLoginTried) return;
        _autoLoginTried = true;
        _accountAction(register: false);
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _ipController.dispose();
    _portController.dispose();
    _nameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// 建立连接 + 完成握手，返回服务端分配的会话 ID（失败返回 null）
  Future<String?> _handshake(String displayName) async {
    final host = _ipController.text.trim() == "localhost" ? "127.0.0.1" : _ipController.text.trim();
    final port = int.tryParse(_portController.text.trim()) ?? 9050;
    final socket = SocketService();
    try {
      await socket.connect(host, port);
    } catch (e) {
      setState(() => _statusMsg = "连接失败: $e");
      return null;
    }

    final myId = "P_${DateTime.now().millisecondsSinceEpoch}";
    socket.playerId = myId;
    socket.playerName = displayName;
    final completer = Completer<String?>();
    String? failureMsg;
    _sub?.cancel();
    _sub = socket.packetStream.listen((packet) {
      if (packet.command == Command.PROTOCOL_MISMATCH && !completer.isCompleted) {
        final msg = packet.data.trim();
        failureMsg = msg.isEmpty ? kProtocolMismatchTip : msg;
        if (mounted) {
          setState(() => _statusMsg = failureMsg!);
        }
        completer.complete(null);
        return;
      }
      if (packet.command == Command.CONNECT_SUCCESS && !completer.isCompleted) {
        final raw = packet.data;
        // 服务端未带协议版本（旧服务端）或版本不一致：拒绝进入，提示升级
        if (protocolVersionOf(raw) != kProtocolVersion) {
          failureMsg = kProtocolMismatchTip;
          if (mounted) setState(() => _statusMsg = kProtocolMismatchTip);
          completer.complete(null);
          return;
        }
        final myId = protocolBaseOf(raw);
        socket.playerId = myId;
        completer.complete(myId);
      }
    });
    socket.sendPacket(Packet(
      command: Command.CONNECT_SUCCESS,
      senderId: myId,
      data: protocolAttach(displayName),
    ));
    final id = await completer.future.timeout(const Duration(seconds: 8),
        onTimeout: () => null);
    if (id == null) {
      // 版本不兼容时保留「请更新到最新版本」，不要被超时文案覆盖
      if (failureMsg == null && mounted) {
        setState(() => _statusMsg = "握手超时，请确认服务端已启动");
      }
      return null;
    }
    return id;
  }

  /// 账号登录 / 注册后进入大厅
  Future<void> _accountAction({required bool register}) async {
    final name = _nameController.text.trim();
    final pwd = _passwordController.text.trim();
    if (name.isEmpty) {
      setState(() => _statusMsg = "请填写账号");
      return;
    }
    if (pwd.length < 3) {
      setState(() => _statusMsg = "密码至少 3 位");
      return;
    }
    setState(() {
      _connecting = true;
      _statusMsg = register ? "正在注册..." : "正在登录...";
    });

    final id = await _handshake(name);
    if (id == null) {
      setState(() => _connecting = false);
      return;
    }
    final socket = SocketService();
    final completer = Completer<String?>();
    final sub = socket.packetStream.listen((packet) {
      if (packet.command == Command.ACCOUNT_RESULT && !completer.isCompleted) {
        completer.complete(packet.data);
      }
    });
    socket.sendPacket(Packet(
      command: register ? Command.REGISTER : Command.LOGIN,
      senderId: id,
      data: "$name|$pwd",
    ));
    final result = await completer.future.timeout(const Duration(seconds: 10),
        onTimeout: () => null);
    await sub.cancel();
    if (result == null) {
      setState(() {
        _connecting = false;
        _statusMsg = "账号服务无响应";
      });
      return;
    }
    if (!result.startsWith("OK")) {
      final reason = result.contains("|") ? result.split("|")[1] : result;
      setState(() {
        _connecting = false;
        _statusMsg = reason;
      });
      return;
    }
    final parts = result.split("|");
    Uint8List? avatar;
    if (parts.length > 2 && parts[2].isNotEmpty) {
      try {
        avatar = base64Decode(parts[2]);
      } catch (_) {
        avatar = null;
      }
    }
    Account.instance.signIn(
      name,
      avatarBytes: avatar,
      isBeta: parts.length > 3 && parts[3].trim() == "1",
    );
    // 记住账号：下次启动自动登录（关闭「记住我」则只记服务器地址）
    await AppSettings.instance.saveLogin(
      name: name,
      password: pwd,
      host: _ipController.text.trim(),
      port: _portController.text.trim(),
    );
    _enterLobby(id, name);
  }

  /// 游客模式：不注册账号直接玩
  Future<void> _guestEnter() async {
    final name = _nameController.text.trim().isEmpty
        ? "玩家${DateTime.now().second}"
        : _nameController.text.trim();
    setState(() {
      _connecting = true;
      _statusMsg = "正在连接服务端...";
    });
    final id = await _handshake(name);
    if (id == null) {
      setState(() => _connecting = false);
      return;
    }
    Account.instance.signOut();
    await AppSettings.instance.saveServer(
      host: _ipController.text.trim(),
      port: _portController.text.trim(),
    );
    _enterLobby(id, name);
  }

  void _enterLobby(String id, String name) {
    _sub?.cancel();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => LobbyScreen(playerId: id, playerName: name),
      ),
    );
  }

  /// 上传头像：选本地图片 → base64 → 发服务端保存
  Future<void> _uploadAvatar() async {
    final path = FileDialog.pickOpenFile(title: '选择头像图片');
    if (path == null) return;
    try {
      final bytes = await File(path).readAsBytes();
      if (bytes.length > 1024 * 1024) {
        setState(() => _statusMsg = "图片太大（请选 1MB 以内）");
        return;
      }
      final b64 = base64Encode(bytes);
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
        data: b64,
      ));
      final result = await completer.future
          .timeout(const Duration(seconds: 10), onTimeout: () => null);
      await sub.cancel();
      if (result != null && result.startsWith("OK")) {
        Account.instance.signIn(_nameController.text.trim(), avatarBytes: bytes);
        setState(() => _statusMsg = "头像已更新");
      } else {
        setState(() => _statusMsg = "头像上传失败");
      }
    } catch (e) {
      setState(() => _statusMsg = "读取图片失败: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final avatar = Account.instance.avatar;
    // 手机横屏宽 800dp 左右、竖屏/窄窗更小：登录卡片宽度跟着屏幕收缩，
    // 桌面端仍锁定 400。
    final double screenW = MediaQuery.sizeOf(context).width;
    final double cardW = screenW > 432 ? 400 : (screenW - 32).clamp(240.0, 400.0);
    return Scaffold(
      body: SafeArea(
        child: Stack(
        children: [
          Center(
            child: SingleChildScrollView(
              child: Container(
                width: cardW,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF2B2C34),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white24),
                  boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 10)],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('三国杀 · 局域网联机',
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.amberAccent)),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: Account.instance.loggedIn ? _uploadAvatar : null,
                          child: Tooltip(
                            message: Account.instance.loggedIn
                                ? '点击上传头像'
                                : '登录后可上传头像',
                            child: CircleAvatar(
                              radius: 28,
                              backgroundColor: const Color(0xFF3C3F4A),
                              backgroundImage:
                                  avatar == null ? null : MemoryImage(avatar),
                              child: avatar == null
                                  ? const Icon(Icons.person,
                                      size: 30, color: Colors.white38)
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                Account.instance.loggedIn
                                    ? '已登录：${Account.instance.name}'
                                    : '未登录（可用游客模式）',
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.white54),
                              ),
                              const SizedBox(height: 4),
                              if (Account.instance.loggedIn)
                                TextButton(
                                  onPressed: _uploadAvatar,
                                  style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: const Size(0, 24),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap),
                                  child: const Text('上传头像',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFFFFC107))),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _ipController,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      enableSuggestions: false,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                          labelText: '服务器 IP（局域网如 192.168.x.x，本机 127.0.0.1）',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _portController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                          labelText: '端口 (默认 9050)',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _nameController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                          labelText: '账号 / 昵称 (1~16 字)',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      style: const TextStyle(color: Colors.white),
                      onSubmitted: (_) => _accountAction(register: false),
                      decoration: const InputDecoration(
                          labelText: '密码 (游客模式可留空)',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Checkbox(
                          value: _rememberMe,
                          activeColor: Colors.amber[700],
                          onChanged: _connecting
                              ? null
                              : (v) async {
                                  setState(() => _rememberMe = v ?? false);
                                  AppSettings.instance.autoLogin = _rememberMe;
                                  if (!_rememberMe) {
                                    await AppSettings.instance.clearLogin();
                                  } else {
                                    await AppSettings.instance.save();
                                  }
                                },
                        ),
                        const Expanded(
                          child: Text('记住我（下次启动自动登录）',
                              style: TextStyle(
                                  color: Colors.white70, fontSize: 13)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.amber[800]),
                        onPressed: _connecting
                            ? null
                            : () => _accountAction(register: false),
                        child: _connecting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2))
                            : const Text('登录并进入',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed:
                                _connecting ? null : () => _accountAction(register: true),
                            child: const Text('注册新账号'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _connecting ? null : _guestEnter,
                            child: const Text('游客进入'),
                          ),
                        ),
                      ],
                    ),
                    if (_statusMsg.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 12.0),
                        child: Text(_statusMsg,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.redAccent, fontSize: 12)),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 16,
            top: 16,
            child: IconButton(
              tooltip: '设置',
              icon: const Icon(Icons.settings, color: Colors.white54),
              onPressed: () => SettingsDialog.show(context),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
