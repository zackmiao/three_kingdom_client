import 'dart:async';

import '../network/command.dart';
import '../network/packet.dart';
import '../network/socket_service.dart';
import 'admin_config_store.dart';
import 'user_service.dart';

/// 管理员鉴权、配置同步与强化测试指令的发送端（客户端）。
///
/// 协议（全部为 [Command] 枚举，与 `com.threekingdom.network.protocol.Command` 对齐）：
/// - `ADMIN_LOGIN`：data = 口令 → 回复 `ADMIN_LOGIN_RESULT`（`OK|说明` 或 `FAIL|原因`），成功后服务端还会补发一次 `ADMIN_CONFIG_SYNC`；
/// - `ADMIN_UPDATE_CONFIG`：data = `AdminConfigStore.toJson()` → 服务端落盘 `admin_overrides.json` 并向所有在线客户端广播 `ADMIN_CONFIG_SYNC`；
/// - `DEBUG_*`：data 见各方法注释；服务端执行后回 `ADMIN_RESULT`（`OK|说明` / `FAIL|原因`）。
class AdminService {
  AdminService._();

  static final AdminService instance = AdminService._();

  final SocketService _socket = SocketService();

  bool _autoRestoreBound = false;
  bool _restoring = false;

  /// 管理员口令认证（成功后持久化口令，下次启动/重开大厅静默续验）：
  /// 成功返回 null，失败返回原因文本。
  Future<String?> login(String password) async {
    final String pwd = password.trim();
    final String? err = await _verify(pwd);
    if (err == null) {
      await AppSettings.instance.saveAdminCredential(pwd);
    }
    return err;
  }

  /// 绑定自动续验（大厅初始化时调用，幂等）：
  /// 1）立即尝试一次（当前已有连接）；
  /// 2）之后每次连接成功（`CONNECT_SUCCESS`）自动静默重验。
  void bindAutoRestore() {
    if (!_autoRestoreBound) {
      _autoRestoreBound = true;
      _socket.packetStream.listen((Packet p) {
        if (p.command == Command.CONNECT_SUCCESS) {
          _restoreIfAvailable();
        }
      });
    }
    _restoreIfAvailable();
  }

  /// 静默续验：读取本地保存的管理员口令并向服务端认证。
  /// 只有服务端明确返回「口令不正确」才清除本地凭证；
  /// 网络超时/断线等临时错误保留凭证，等下次连接成功再试。
  Future<void> _restoreIfAvailable() async {
    if (_restoring || AdminConfigStore.instance.isAdmin) return;
    if (!_socket.isConnected) return;
    final String pwd = AppSettings.instance.savedAdminPassword;
    if (pwd.isEmpty) return;
    _restoring = true;
    try {
      final String? err = await _verify(pwd);
      if (err != null && err.contains('管理员口令不正确')) {
        await AppSettings.instance.clearAdminCredential();
        AdminConfigStore.instance.setAdmin(false);
      }
    } finally {
      _restoring = false;
    }
  }

  /// 真正的 `ADMIN_LOGIN` 往返（不读写本地凭证）。
  Future<String?> _verify(String password) async {
    final Completer<String?> completer = Completer<String?>();
    late StreamSubscription<Packet> sub;
    sub = _socket.packetStream.listen((Packet p) {
      if (p.command == Command.ADMIN_LOGIN_RESULT && !completer.isCompleted) {
        completer.complete(p.data);
      }
    });
    _socket.sendPacket(Packet(
      command: Command.ADMIN_LOGIN,
      senderId: _socket.playerId ?? '',
      data: password.trim(),
    ));
    try {
      final String? res =
          await completer.future.timeout(const Duration(seconds: 6));
      final String text = res ?? '';
      if (text.startsWith('OK')) {
        AdminConfigStore.instance.setAdmin(true);
        return null;
      }
      if (text.startsWith('FAIL|')) return text.substring(5);
      return '管理员认证失败（服务端未返回有效结果）';
    } on TimeoutException {
      return '管理员认证超时，请检查与服务器的连接';
    } catch (_) {
      return '管理员认证失败，请稍后重试';
    } finally {
      await sub.cancel();
    }
  }

  /// 保存并同步：提交当前内存配置 → 服务端落盘并广播 `ADMIN_CONFIG_SYNC`。
  void saveConfig() {
    _socket.sendPacket(Packet(
      command: Command.ADMIN_UPDATE_CONFIG,
      senderId: _socket.playerId ?? '',
      data: AdminConfigStore.instance.toJson(),
    ));
  }

  /// 发送强化测试指令（仅管理员 + testModeEnabled 时服务端放行）。
  void debug(Command command, String data) {
    _socket.sendPacket(Packet(
      command: command,
      senderId: _socket.playerId ?? '',
      data: data,
    ));
  }

  /// 退出管理员：清除本地保存的口令凭证并收起管理员身份；
  /// 下次打开大厅需重新输入口令（服务端也会要求重新认证）。
  Future<void> logout() async {
    await AppSettings.instance.clearAdminCredential();
    AdminConfigStore.instance.setAdmin(false);
  }
}
