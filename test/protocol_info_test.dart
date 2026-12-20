import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/network/protocol_info.dart';

void main() {
  group('协议版本握手（protocol_info）', () {
    test('attach 追加版本后缀，baseOf 可还原，versionOf 可解析', () {
      final attached = protocolAttach('P_1234');
      expect(attached, 'P_1234|pv=$kProtocolVersion');
      expect(protocolBaseOf(attached), 'P_1234');
      expect(protocolVersionOf(attached), kProtocolVersion);
    });

    test('带 | 的昵称也能正确还原', () {
      final attached = protocolAttach('玩家|小明');
      expect(protocolBaseOf(attached), '玩家|小明');
      expect(protocolVersionOf(attached), kProtocolVersion);
    });

    test('旧端 data（无版本后缀）解析为 null / 不兼容', () {
      expect(protocolVersionOf('P_1234'), isNull);
      expect(protocolVersionOf('张三'), isNull);
      expect(protocolBaseOf('张三'), '张三');
      expect(kProtocolMismatchTip, '请更新到最新版本');
    });

    test('错误的版本号不会被误判为兼容', () {
      expect(protocolVersionOf('P_1|pv=${kProtocolVersion - 1}'), isNot(kProtocolVersion));
      expect(protocolVersionOf('P_1|pv=abc'), isNull);
      expect(protocolVersionOf('P_1|pv='), isNull);
    });
  });
}
