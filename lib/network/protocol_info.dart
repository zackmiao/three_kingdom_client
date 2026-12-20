/// 双端握手协议版本（与服务端 com.threekingdom.network.protocol.ProtocolInfo 保持一致）。
///
/// 客户端在 `CONNECT_SUCCESS` 的 data 末尾附带 `|pv=<版本号>`，服务端在应答的
/// 会话 id 末尾附带同样的版本后缀。任一方发现版本缺失或不一致，都直接提示
/// [kProtocolMismatchTip]，避免旧端 / 新端混用导致协议字段错位。
const int kProtocolVersion = 2;

/// 版本不一致时统一展示的提示。
const String kProtocolMismatchTip = '请更新到最新版本';

final RegExp _pvSuffix = RegExp(r'\|pv=(\d+)\s*$');

/// 在 data 末尾附加协议版本后缀。
String protocolAttach(String base) => '$base|pv=$kProtocolVersion';

/// 去掉 data 末尾的协议版本后缀（没有则原样返回）。
String protocolBaseOf(String data) =>
    data.replaceFirst(_pvSuffix, '');

/// 解析 data 末尾的协议版本号；缺失或非法返回 null。
int? protocolVersionOf(String data) {
  final m = _pvSuffix.firstMatch(data);
  if (m == null) return null;
  return int.tryParse(m.group(1)!);
}
