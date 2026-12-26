import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/components/table_seat_card.dart';

/// 【防御马槽位动态距离显示】回归：
/// 1) 未装备防御马但技能提供 +x 时，在 +1 马槽位显示 +x（如 +2）；
/// 2) 已装备防御马时，把马名与技能加成合并显示为「马名 +(x+1)」（如 的卢 +2）；
/// 3) x == 0 的普通武将不显示 +0 / 不新增空行。
void main() {
  Widget host({required String equips, required int extraDefDistance}) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: TableSeatCard(
            id: 'p1',
            name: '星黄忠',
            hero: '星黄忠',
            hp: 4,
            maxHp: 4,
            handCount: 2,
            equips: equips,
            judges: const <String>[],
            marks: const <String>[],
            isMe: false,
            extraDefDistance: extraDefDistance,
          ),
        ),
      ),
    );
  }

  testWidgets('未装备防御马：+1 马槽位直接显示技能 +x', (tester) async {
    await tester.pumpWidget(host(equips: '', extraDefDistance: 2));
    await tester.pump();

    expect(find.text('+2'), findsOneWidget);
    expect(find.text('+0'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('已装备防御马：马名与技能加成合并为 +(x+1)', (tester) async {
    await tester.pumpWidget(
      host(equips: 'DEFENSIVE_HORSE:的卢:CLUB:5', extraDefDistance: 1),
    );
    await tester.pump();

    expect(find.text('的卢 +2'), findsOneWidget);
    expect(find.text('+1'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('普通武将 x == 0：不显示防御距离加成', (tester) async {
    await tester.pumpWidget(host(equips: '', extraDefDistance: 0));
    await tester.pump();

    expect(find.text('+0'), findsNothing);
    expect(find.textContaining('防御距离'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
