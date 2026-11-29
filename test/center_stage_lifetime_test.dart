import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/views/components/card_face.dart';
import 'package:three_kingdom_client/views/components/center_stage_view.dart';

void main() {
  testWidgets('PlayedCard 记录进入中央结算区的时间（用于 3 秒后自动淡出）', (tester) async {
    final before = DateTime.now();
    final card = PlayedCard(name: '闪', typeKey: 'SHAN', sourceName: '谋吕布 对 我');
    final after = DateTime.now();

    expect(card.createdAt.isBefore(before), isFalse);
    expect(card.createdAt.isAfter(after), isFalse);

    final older = DateTime.now().subtract(const Duration(seconds: 5));
    final old = PlayedCard(
      name: '闪',
      typeKey: 'SHAN',
      sourceName: '响应 · 谋吕布',
      createdAt: older,
    );
    expect(old.createdAt, older);
  });

  testWidgets('从中央列表移除的牌（含响应牌）不会常驻：淡出后彻底消失', (tester) async {
    final active = PlayedCard(
        name: '杀', typeKey: 'SHA', sourceName: '我', targetNames: const ['谋吕布']);
    final response = PlayedCard(name: '闪', typeKey: 'SHAN', sourceName: '响应 · 谋吕布');

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: CenterStageView(cards: [active, response])),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(CardFace), findsNWidgets(2));

    // 模拟 3 秒清扫器移除过期的响应牌
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: CenterStageView(cards: [active])),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.byType(CardFace), findsOneWidget,
        reason: '被移除的响应牌必须真的离开中央（不再常驻）');
  });
}
