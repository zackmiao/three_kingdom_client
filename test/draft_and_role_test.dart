import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/components/table_seat_card.dart';
import 'package:three_kingdom_client/views/dialogs/landlord_bid_dialog.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
        home: Scaffold(body: Center(child: child)),
      );

  TableSeatCard seat({String roleMark = '', VoidCallback? onRoleTap}) => TableSeatCard(
        id: 'P2',
        seatNo: 2,
        name: '玩家二',
        hero: '谋曹操',
        hp: 4,
        maxHp: 4,
        handCount: 3,
        equips: '无,无,无,无',
        judges: const [],
        marks: const [],
        isMe: false,
        role: 'HIDDEN',
        roleLabel: '？',
        roleMark: roleMark,
        onRoleTap: onRoleTap,
      );

  testWidgets('身份未知时角标显示「？」，本地标记后显示猜测身份', (tester) async {
    await tester.pumpWidget(host(seat()));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('？'), findsOneWidget);

    await tester.pumpWidget(host(seat(roleMark: '反')));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('？'), findsNothing);
    expect(find.text('反'), findsWidgets);
  });

  testWidgets('点击身份角标回调 onRoleTap', (tester) async {
    int taps = 0;
    await tester.pumpWidget(host(seat(onRoleTap: () => taps++)));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.text('？'));
    expect(taps, 1);
  });

  testWidgets('抢地主弹窗：低于当前最高分的档位禁用，点 300 返回 300', (tester) async {
    int? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await LandlordBidDialog.show(
                context,
                prompt: '请选择叫分',
                currentHighest: 200,
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('100 分'), findsOneWidget);
    expect(find.text('200 分'), findsOneWidget);
    expect(find.text('300 分'), findsOneWidget);
    expect(find.text('不叫'), findsOneWidget);

    // 100 / 200 不高于当前最高 200 → 不可点，点击无效
    await tester.tap(find.text('100 分'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('300 分'), findsOneWidget);

    await tester.tap(find.text('300 分'));
    await tester.pumpAndSettle();
    expect(result, 300);
  });
}
