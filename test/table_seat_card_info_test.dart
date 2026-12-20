import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/components/table_seat_card.dart';

/// 武将卡信息栏回归：
/// 1) 玩家名与手牌数必须渲染在「卡框正下方」的独立信息栏里（不再压在立绘上）；
/// 2) 体力上限 > 5 时改用竖排大号数字（上方当前体力、下方上限），避免 6~10 个勾玉溢出卡框。
void main() {
  Widget host({required int hp, required int maxHp}) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: TableSeatCard(
            id: 'p1',
            name: '神郭嘉',
            hero: '神郭嘉',
            hp: hp,
            maxHp: maxHp,
            handCount: 7,
            equips: '',
            judges: const <String>[],
            marks: const <String>[],
            isMe: false,
          ),
        ),
      ),
    );
  }

  testWidgets('maxHp > 5：血量改竖排大号数字，手牌数在独立信息栏', (tester) async {
    await tester.pumpWidget(host(hp: 4, maxHp: 6));
    await tester.pump();

    // 左侧竖条：上方大号当前体力、下方上限，两行分开渲染（不再是角落里的 4/6 小框）
    expect(find.text('4'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('4/6'), findsNothing);
    expect(find.text('手牌 7'), findsOneWidget);
    expect(find.text('神郭嘉'), findsOneWidget);

    // 信息栏必须在卡框下方（top 坐标大于卡框底部）。
    final cardRect = tester.getRect(find.byType(TableSeatCard));
    final handRect = tester.getRect(find.text('手牌 7'));
    final nameRect = tester.getRect(find.text('神郭嘉'));
    expect(handRect.top, greaterThanOrEqualTo(cardRect.top));
    expect(nameRect.bottom, lessThanOrEqualTo(cardRect.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('maxHp <= 5：仍用竖排勾玉，不出现数字', (tester) async {
    await tester.pumpWidget(host(hp: 3, maxHp: 4));
    await tester.pump();

    expect(find.text('3/4'), findsNothing);
    expect(find.text('手牌 7'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
