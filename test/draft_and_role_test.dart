import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/components/table_seat_card.dart';
import 'package:three_kingdom_client/views/hero_select_screen.dart';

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

  testWidgets('叫分按钮：不高于当前最高分时禁用，可点的档位才回调', (tester) async {
    final tapped = <String>[];
    await tester.pumpWidget(host(Row(
      children: [
        BidScoreButton(
          label: '100 分',
          enabled: false,
          onTap: () => tapped.add('100'),
          color: const Color(0xFF8D6E63),
        ),
        BidScoreButton(
          label: '300 分',
          enabled: true,
          onTap: () => tapped.add('300'),
          color: const Color(0xFFFFB300),
        ),
      ],
    )));

    await tester.tap(find.text('100 分'), warnIfMissed: false);
    expect(tapped, isEmpty);

    await tester.tap(find.text('300 分'));
    expect(tapped, ['300']);
  });
}