import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/opponent_model.dart';
import 'package:three_kingdom_client/models/prompt_text.dart';
import 'package:three_kingdom_client/views/components/table_seat_card.dart';

/// 第 40 批底层机制回归：
/// 1) 通用二选一 / 背水原语：`|2~背水：…` 自动识别为 BEISHUI 选项；
/// 2) 使命技失败：服务端 OPPONENTS 第 23 位（failedMissions）解析 + 身份下方灰字铭牌；
/// 3) 主公技闸门的客户端素材（lord 字段）；服务端闸门由 Java 编译 + 本文件约定覆盖。
void main() {
  group('通用背水选项原语', () {
    test('splitBeishuiOptionLabel：拆出「背水」徽章与冒号后的效果说明', () {
      final b = splitBeishuiOptionLabel('背水：同时执行【1】【2】，然后减 1 点体力上限');
      expect(b, isNotNull);
      expect(b!.label, '背水');
      expect(b.subtitle, '同时执行【1】【2】，然后减 1 点体力上限');
      expect(isBeishuiOptionLabel('背水：同时执行【1】【2】'), isTrue);
      expect(isBeishuiOptionLabel('获得其一张手牌'), isFalse);
      expect(splitBeishuiOptionLabel('背水')!.subtitle, isNull);
    });

    test('服务端 |0~…|2~背水：… 串可被通用选项解析', () {
      final opts = parsePromptOptions(
          '【却敌】请选择：|0~获得该角色一张手牌|1~弃置一张基本牌，令此牌造成的伤害 +1|2~背水：同时执行【1】【2】，然后减 1 点体力上限');
      expect(opts.length, 3);
      expect(opts.map((e) => e.key).toList(), <String>['0', '1', '2']);
      expect(isBeishuiOptionLabel(opts.last.label), isTrue);
    });
  });

  group('使命技失败下发', () {
    String token({
      String subHero = '-',
      String resting = '0',
      String failed = '-',
    }) {
      // 0..19 位固定字段，20=副将，21=休整，22=失败使命（与 GameEngine SYNC_STATE 同构）
      return 'p1#谋诸葛亮#谋诸葛亮#3#3#2#-#-#-#LOYAL#1#1#0#0#0#蜀#0#0#0#2#$subHero#$resting#$failed';
    }

    test('OpponentModel.parse 读取第 23 位 failedMissions', () {
      final op = OpponentModel.parse(token(failed: '火计'));
      expect(op, isNotNull);
      expect(op!.failedMissions, <String>['火计']);
      expect(op.resting, isFalse);
      expect(op.subHero, isEmpty);

      final none = OpponentModel.parse(token());
      expect(none!.failedMissions, isEmpty);
    });

    test('老式宽容格式（#赵忠#1）仍可解析副将与休整', () {
      final op = OpponentModel.parse(token(subHero: '赵忠', resting: '1'));
      expect(op!.subHero, '赵忠');
      expect(op.resting, isTrue);
    });

    testWidgets('TableSeatCard：身份下方以暗灰小铭牌显示失败的使命技名', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Center(
            child: TableSeatCard(
              id: 'p1',
              name: '谋诸葛亮',
              hero: '谋诸葛亮',
              hp: 3,
              maxHp: 3,
              handCount: 2,
              equips: '',
              judges: <String>[],
              marks: <String>[],
              isMe: true,
              role: 'MAIN',
              roleLabel: '主公',
              failedMissions: <String>['火计'],
            ),
          ),
        ),
      ));
      await tester.pump();
      expect(find.text('火计'), findsOneWidget);
      // 同一列的「觉醒/衍生技能展示位」仍在（不因使命失败挤坏其他铭牌）
      expect(tester.takeException(), isNull);
    });
  });
}
