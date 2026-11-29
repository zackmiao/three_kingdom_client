import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/game/game_log_parser.dart';

void main() {
  group('GameLogParser 牌属性', () {
    test('类型键映射到属性', () {
      expect(GameLogParser.natureOf('SHA'), 'SHA');
      expect(GameLogParser.natureOf('FIRE_SHA'), 'FIRE');
      expect(GameLogParser.natureOf('THUNDER_SHA'), 'THUNDER');
      expect(GameLogParser.natureOf('GUO_HE_CHAI_QIAO'), 'DISMANTLE');
      expect(GameLogParser.natureOf('TAO'), 'OTHER');
    });

    test('杀类判定与配色', () {
      expect(GameLogParser.isShaNature('FIRE'), isTrue);
      expect(GameLogParser.isShaNature('DISMANTLE'), isFalse);
      expect(GameLogParser.natureColor('FIRE'), const Color(0xFFFF9100));
      expect(GameLogParser.natureColor('NOPE'), const Color(0xFFFFC107));
    });

    test('花色中文名', () {
      expect(GameLogParser.suitCn('HEART'), '红桃');
      expect(GameLogParser.suitCn('spade'), '黑桃');
      expect(GameLogParser.suitCn(''), '同花色');
    });
  });

  group('GameLogParser 判定播报', () {
    test('乐不思蜀判定生效 → 红色跳过出牌提示', () {
      final r = GameLogParser.judgeReport(
          '张三|乐不思蜀|乐不思蜀【黑桃6】|LE_BU_SI_SHU|SPADE|6|非红桃 → 判定生效：跳过出牌阶段');
      expect(r, isNotNull);
      expect(r!.who, '张三');
      final hint = GameLogParser.judgeSeatHint(r);
      expect(hint, isNotNull);
      expect(hint!.text, '❌ 跳过出牌');
      expect(hint.color, const Color(0xFFFF5252));
    });

    test('兵粮寸断 → 跳过摸牌', () {
      final r = GameLogParser.judgeReport(
          '李四|兵粮寸断|兵粮寸断【方块3】|BING_LIANG_CUN_DUAN|DIAMOND|3|非梅花 → 判定生效：跳过摸牌阶段');
      expect(GameLogParser.judgeSeatHint(r!)!.text, '❌ 跳过摸牌');
    });

    test('八卦阵红判 → 八卦抵消', () {
      final r = GameLogParser.judgeReport(
          '王五|八卦阵|闪【红桃7】|SHAN|HEART|7|红色 → 视为打出一张【闪】，抵免这次【杀】');
      expect(GameLogParser.judgeSeatHint(r!)!.text, '🔮 八卦抵消');
    });

    test('无提示的判定返回 null，段数不足也返回 null', () {
      final r = GameLogParser.judgeReport(
          '甲|闪电|闪【黑桃3】|SHAN|SPADE|3|非黑桃 2~9 → 判定失效');
      expect(GameLogParser.judgeSeatHint(r!), isNull);
      expect(GameLogParser.judgeReport('段数|不足'), isNull);
    });
  });
}
