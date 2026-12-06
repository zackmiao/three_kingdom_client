import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/card_model.dart';
import 'package:three_kingdom_client/views/components/hand_card_area.dart';

CardModel _card(int idx, String typeKey, String name) => CardModel(
      index: idx,
      typeKey: typeKey,
      suitKey: 'HEART',
      points: '7',
      cardId: 100 + idx,
      name: name,
    );

Widget _host(Widget child) => MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.black,
        body: SizedBox(width: 900, height: 260, child: child),
      ),
    );

void main() {
  testWidgets('模式二：唯一可声明牌型时，可转化手牌下半部分贴横向铭牌', (tester) async {
    await tester.pumpWidget(_host(HandCardArea(
      handCards: [_card(0, 'SHA', '杀'), _card(1, 'SHAN', '闪')],
      selectedIndices: const <int>{},
      onCardTap: (_) {},
      isPlayable: (c) => c.typeKey == 'SHAN',
      conversionBadge: '殺',
    )));

    // 只有「闪」可转化，因此只出现一枚铭牌
    expect(find.text('殺'), findsOneWidget);
  });

  testWidgets('模式一：选中手牌后中央铭牌仍可用', (tester) async {
    await tester.pumpWidget(_host(HandCardArea(
      handCards: [_card(0, 'SHAN', '闪')],
      selectedIndices: const <int>{0},
      onCardTap: (_) {},
      isPlayable: (_) => true,
      conversionLabel: '火殺',
    )));

    expect(find.text('火殺'), findsOneWidget);
  });

  testWidgets('两个铭牌参数都不给时不出现任何转化铭牌', (tester) async {
    await tester.pumpWidget(_host(HandCardArea(
      handCards: [_card(0, 'SHAN', '闪')],
      selectedIndices: const <int>{},
      onCardTap: (_) {},
      isPlayable: (_) => true,
    )));

    expect(find.text('殺'), findsNothing);
    expect(find.text('閃'), findsNothing);
  });
}
