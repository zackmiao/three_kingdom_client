import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/card_model.dart';
import 'package:three_kingdom_client/models/hand_order.dart';
import 'package:three_kingdom_client/views/components/card_face.dart';
import 'package:three_kingdom_client/views/components/hand_card_area.dart';

/// 手牌手动理牌 / 本地顺序锚定回归测试。
CardModel _card(int idx) => CardModel(
      index: idx,
      typeKey: 'SHA',
      suitKey: 'HEART',
      points: '7',
      cardId: 200 + idx,
      name: '杀',
    );

void main() {
  test('HandOrder.reconcile：保留手动理牌顺序、新摸到的牌追加右侧、已打出的牌移除', () {
    final List<int> order = <int>[202, 200, 201];

    // 服务端按完全不同的顺序重发同一批牌：玩家排好的顺序不能被覆盖
    HandOrder.reconcile([_card(2), _card(0), _card(1)], order);
    expect(order, <int>[202, 200, 201]);

    // 202 被打出、新摸到 203：旧相对位置不变，新牌追加到最右侧
    HandOrder.reconcile([_card(1), _card(0), _card(3)], order);
    expect(order, <int>[200, 201, 203]);

    // apply 按本地顺序映射（服务端顺序为 3,1,0）
    final List<CardModel> shown =
        HandOrder.apply([_card(3), _card(1), _card(0)], order);
    expect(shown.map((CardModel c) => c.cardId).toList(), <int>[200, 201, 203]);
  });

  test('HandOrder.apply：本地顺序里的过期 id 自动跳过，未登记的牌按原序补在末尾', () {
    final List<CardModel> cards = <CardModel>[_card(1), _card(2)];
    final List<CardModel> shown = HandOrder.apply(cards, <int>[999, 202]);
    expect(shown.map((CardModel c) => c.cardId).toList(), <int>[202, 201]);
  });

  testWidgets('手牌区横向拖拽理牌：回传新的 cardId 顺序且不触发出牌点击', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(900, 400);

    List<int>? reordered;
    int taps = 0;
    final List<CardModel> cards = <CardModel>[
      _card(0),
      _card(1),
      _card(2),
      _card(3),
    ];

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.black,
        body: SizedBox(
          width: 900,
          height: 300,
          child: HandCardArea(
            handCards: cards,
            selectedIndices: const <int>{},
            onCardTap: (_) => taps++,
            isPlayable: (_) => true,
            onReorderCards: (List<int> ids) => reordered = ids,
          ),
        ),
      ),
    ));

    final Offset start = tester.getCenter(find.byType(CardFace).at(0));
    final TestGesture gesture = await tester.startGesture(start);
    for (int i = 0; i < 12; i++) {
      await gesture.moveBy(const Offset(16, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(reordered, isNotNull);
    expect(reordered, <int>[201, 200, 202, 203]);
    expect(taps, 0);
  });

  testWidgets('手牌区未提供 onReorderCards 时横向拖动不触发理牌回调', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(900, 400);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.black,
        body: SizedBox(
          width: 900,
          height: 300,
          child: HandCardArea(
            handCards: <CardModel>[_card(0), _card(1)],
            selectedIndices: const <int>{},
            onCardTap: (_) {},
            isPlayable: (_) => true,
          ),
        ),
      ),
    ));

    final Offset start = tester.getCenter(find.byType(CardFace).at(0));
    final TestGesture gesture = await tester.startGesture(start);
    for (int i = 0; i < 12; i++) {
      await gesture.moveBy(const Offset(16, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    // 没有理牌回调时手牌保持服务端顺序
    expect(tester.takeException(), isNull);
  });
}
